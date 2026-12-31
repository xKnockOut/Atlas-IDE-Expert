/// <summary>„In private Methode umwandeln“ und „Aus Routine herauslösen“: eine lokale Routine wandert aus ihrer äußeren
/// Routine heraus.</summary>
/// <remarks>
/// „In private Methode umwandeln“ und „Aus Routine herauslösen“ (#663): Eine lokale Routine wandert als private
/// Methode bzw. freie Routine aus ihrer äußeren Routine heraus; genutzte Namen der äußeren werden Parameter.</remarks>
unit Editing.Internals.NestedRoutines.Extraction;

interface

uses
  Atlas.Common.CodeActions.Contract,
  Editing.Internals.NestedRoutines.Shared;

/// <summary>Umwandlung für die lokale Routine, deren Kopf ARequest.Position enthält; AReason nennt, warum es nicht
/// geht. Liegt sie in einer anderen lokalen Routine, ist AAction.Disabled der Hinweis.</summary>
function ExtractCore(const ARequest: TNestedRoutineRequest; out AAction: TCodeAction; out AReason: string): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.RoutineLocals,
  Editing.Internals.RoutineParts,
  Editing.Internals.CreateMethod,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.SyntaxNodes;

type
  /// <summary>Name der äußeren Routine, den die lokale nutzt.</summary>
  TCaptured = record
    Local: TRoutineLocal;
    Written: Boolean;
    /// <summary>In einer anonymen Methode benutzt (darf kein var-Parameter werden).</summary>
    InAnonymous: Boolean;
  end;

{ Umwandlung: lokale Routine heraus }

/// <summary>Modifizierer des neuen Parameters für den Namen ACaptured.</summary>
function ModeOf(const ACaptured: TCaptured; const ALookup: TNestedRoutineLookup; AOffset: Integer): string;
begin
  Result := '';
  if ACaptured.Written then
  begin
    Result := 'var';
  end
  else if TCreateMethod.WantsConst(ACaptured.Local.TypeText, False, False) or
    (Assigned(ALookup.ConstType) and ALookup.ConstType(ACaptured.Local.TypeText, AOffset)) then
  begin
    Result := 'const';
  end;
end;

/// <summary>Bearbeitung für den Aufruf ACall mit Klammern; False, wenn die schließende Klammer nicht zu finden ist.
/// </summary>
function ParenthesizedCallEdit(const ATokens: TArray<TPascalToken>; ANode, ACall: TSyntaxNode;
  const ANewName, AArguments: string; var AEdits: TArray<TOffsetEdit>): Boolean;
var
  mClose: Integer;
begin
  Result := True;
  if not SameText(ANode.Name, ANewName) then
  begin
    AEdits := AEdits + [TOffsetEdit.Create(ANode.StartOffset, ANode.EndOffset, ANewName)];
  end;
  if AArguments = '' then
  begin
    Exit;
  end;
  if ACall.ChildCount > 1 then
  begin
    AEdits := AEdits + [TOffsetEdit.Create(ACall[ACall.ChildCount - 1].EndOffset,
      ACall[ACall.ChildCount - 1].EndOffset, ', ' + AArguments)];
  end
  else
  begin
    mClose := PreviousCode(ATokens, TRoutineBody.TokenAt(ATokens, ACall.EndOffset));
    Result := (mClose >= 0) and ATokens[mClose].IsSymbol(')');
    if Result then
    begin
      AEdits := AEdits + [TOffsetEdit.Create(ATokens[mClose].Offset, ATokens[mClose].Offset, AArguments)];
    end;
  end;
end;

/// <summary>Darf der Bezeichner ANode ohne Klammern unter AParent ein Aufruf sein? Als Anweisung, bei Funktionen
/// auch in Ausdrücken; nicht als Wert (@X, Argument, Ziel einer Zuweisung).</summary>
function IsBareCall(ANode, AParent: TSyntaxNode; AIsFunction: Boolean): Boolean;
begin
  if (AParent = nil) or (AParent.Kind in [TSyntaxKind.AddressOf, TSyntaxKind.Call, TSyntaxKind.MemberAccess]) then
  begin
    Exit(False);
  end;
  if AParent.Kind = TSyntaxKind.AssignStatement then
  begin
    Exit(AIsFunction and (AParent[0] <> ANode));
  end;
  Result := (AParent.Kind = TSyntaxKind.CallStatement) or AIsFunction;
end;

/// <summary>Bearbeitung, die AArguments an den Aufruf des Bezeichners ANode anhängt bzw. ihn in ANewName
/// umbenennt; False, wenn die Routine dort nicht aufgerufen, sondern anders benutzt wird.</summary>
function CallEdit(const ATokens: TArray<TPascalToken>; ANode: TSyntaxNode; AIsFunction: Boolean;
  const ANewName, AArguments: string; var AEdits: TArray<TOffsetEdit>): Boolean;
var
  mParent: TSyntaxNode;
begin
  mParent := ANode.Parent;
  if (mParent <> nil) and (mParent.Kind = TSyntaxKind.Call) and (mParent[0] = ANode) then
  begin
    Exit(ParenthesizedCallEdit(ATokens, ANode, mParent, ANewName, AArguments, AEdits));
  end;
  Result := IsBareCall(ANode, mParent, AIsFunction);
  if not Result then
  begin
    Exit;
  end;
  if AArguments <> '' then
  begin
    AEdits := AEdits + [TOffsetEdit.Create(ANode.StartOffset, ANode.EndOffset, ANewName + '(' + AArguments + ')')];
  end
  else if not SameText(ANode.Name, ANewName) then
  begin
    AEdits := AEdits + [TOffsetEdit.Create(ANode.StartOffset, ANode.EndOffset, ANewName)];
  end;
end;

/// <summary>Bearbeitungen AEdits als Textbearbeitungen über ALines.</summary>
function TextEdits(const ALines: TLineTable; const AEdits: TArray<TOffsetEdit>): TArray<TTextEdit>;
var
  mEdit: TOffsetEdit;
begin
  Result := nil;
  for mEdit in AEdits do
  begin
    Result := Result + [TTextEdit.Create(TTextRange.Create(ALines.PositionAt(mEdit.Start),
      ALines.PositionAt(mEdit.Stop)), mEdit.Text)];
  end;
end;

type
  /// <summary>Arbeitsstand von „In private Methode umwandeln“ bzw. „Aus Routine herauslösen“: die lokale Routine
  /// Inner der Routine Outer, die Namen Captured der äußeren, die sie nutzt, die neuen Parameter und Argumente und
  /// die Bearbeitungen in der lokalen (InnerEdits) und der äußeren Routine (OuterEdits).</summary>
  TExtraction = record
    Request: TNestedRoutineRequest;
    Lines: TLineTable;
    Tokens: TArray<TPascalToken>;
    Inner: TSyntaxNode;
    Outer: TSyntaxNode;
    Header: TSyntaxNode;
    TypeBody: TSyntaxNode;
    QualifiedClass: string;
    IsMethod: Boolean;
    IsClass: Boolean;
    InnerIsFunction: Boolean;
    LineBreak: string;
    InnerIndent: string;
    Cache: TLocalsCache;
    OuterLocals: TArray<TRoutineLocal>;
    Captured: TArray<TCaptured>;
    Parameters: TArray<TParameterText>;
    Arguments: string;
    ConstLines: string;
    NewName: string;
    QualifiedName: string;
    Declaration: string;
    Calls: Integer;
    InnerEdits: TArray<TOffsetEdit>;
    OuterEdits: TArray<TOffsetEdit>;
    /// <summary>Lokale Routine mit Kopf an APosition und ihre äußere Routine.</summary>
    function LocateIssue(const APosition: TTextPosition): string;
    /// <summary>Liegt die äußere Routine selbst in einer Routine?</summary>
    function InNested: Boolean;
    function Title: string;
    /// <summary>Rumpf, Modifizierer, with und Klasse in der Datei.</summary>
    function FormIssue: string;
    /// <summary>Verbietet der Name ANode die Umwandlung (Result der äußeren Funktion, Aufruf der äußeren)?
    /// </summary>
    function NameIssue(ANode: TSyntaxNode): string;
    /// <summary>Darf die lokale Routine die äußere Lokale ALocal sehen (Parameter oder davor deklariert)?</summary>
    function IsVisible(const ALocal: TRoutineLocal): Boolean;
    /// <summary>Index der äußeren Lokalen zum Bezeichner ANode; -1 ohne.</summary>
    function OuterLocalOf(ANode: TSyntaxNode): Integer;
    /// <summary>Nutzt ANode eine andere lokale Routine oder einen lokalen Typ der äußeren?</summary>
    function OuterDeclarationIssue(ANode: TSyntaxNode): string;
    /// <summary>Merkt die äußere Lokale AFound als genutzt durch ANode.</summary>
    procedure Capture(ANode: TSyntaxNode; AFound: Integer);
    /// <summary>Namen der lokalen Routine, die die äußere deklariert.</summary>
    function CaptureIssue: string;
    /// <summary>Lokale Typen der äußeren Routine auch in Typangaben.</summary>
    function TypeIssue: string;
    function AddConstant(const ACaptured: TCaptured): string;
    function AddParameter(const ACaptured: TCaptured): string;
    /// <summary>Neue Parameter; untypisierte Konstanten wandern als Konstanten mit.</summary>
    function ParameterIssue: string;
    function CallIssue(ANode: TSyntaxNode; var AEdits: TArray<TOffsetEdit>): string;
    /// <summary>Rekursion: Ein innerer Name verdeckt die Routine oder ein neues Argument.</summary>
    function RecursiveCallIssue(ANode: TSyntaxNode): string;
    /// <summary>Verdeckt eine Inline- oder Schleifenvariable gleichen Namens die Routine bei ANode?</summary>
    function ShadowedByLocal(ANode: TSyntaxNode): Boolean;
    /// <summary>Meint der Name des neuen Arguments ACaptured bei ANode etwas anderes?</summary>
    function ArgumentShadowed(ANode: TSyntaxNode; const ACaptured: TCaptured): Boolean;
    function OuterCallIssue(ANode: TSyntaxNode): string;
    /// <summary>Aufrufe in der äußeren Routine (auch in den anderen lokalen Routinen) und in der lokalen selbst.
    /// </summary>
    function CallsIssue: string;
    /// <summary>Hat die äußere Klassenmethode static? Dann hat auch die neue kein Self.</summary>
    function OuterIsStatic: Boolean;
    /// <summary>Kopf und Deklaration der neuen Routine.</summary>
    function HeadIssue: string;
    /// <summary>Text: ganze Zeilen samt Kommentaren darüber, eingerückt wie die äußere Routine.</summary>
    function MovedText: string;
    /// <summary>Entfernen, mit einer der Leerzeilen um die Routine; folgt dann begin, auch die Leerzeile davor.
    /// </summary>
    function RemovalEdit: TTextEdit;
    function EditsIssue(var AAction: TCodeAction): string;
    function Run(var AAction: TCodeAction): string;
  end;

{ TExtraction }

function TExtraction.LocateIssue(const APosition: TTextPosition): string;
begin
  if (Request.Tree = nil) or (Request.Tree.Root = nil) then
  begin
    Exit(cTexts[TNestedRoutinesText.NoTree].Text);
  end;
  Lines := TLineTable.Build(Request.Text);
  Inner := TRoutineParts.RoutineWithHeaderAt(Request.Tree, Lines.OffsetAt(APosition));
  if (Inner = nil) or (Inner.Parent = nil) or (Inner.Parent.Kind <> TSyntaxKind.RoutineDecl) then
  begin
    Exit(cTexts[TNestedRoutinesText.NoLocalRoutine].Text);
  end;
  Outer := Inner.Parent;
  QualifiedClass := TRoutineBody.QualifierOf(Outer.Name);
  IsMethod := QualifiedClass <> '';
  Result := '';
end;

function TExtraction.InNested: Boolean;
begin
  Result := (Outer.Parent <> nil) and (Outer.Parent.Kind = TSyntaxKind.RoutineDecl);
end;

function TExtraction.Title: string;
begin
  if IsMethod then
  begin
    Result := ToMethodTitle;
  end
  else
  begin
    Result := ToUnitRoutineTitle;
  end;
end;

function TExtraction.FormIssue: string;
var
  mOuterHeader: TSyntaxNode;
begin
  Tokens := Request.Tree.Tokens;
  Header := TRoutineParts.HeaderOf(Inner);
  mOuterHeader := TRoutineParts.HeaderOf(Outer);
  if (Header = nil) or (mOuterHeader = nil) or (TRoutineBody.BodyOf(Inner) = nil) then
  begin
    Exit(cTexts[TNestedRoutinesText.RoutineWithoutBody].Text);
  end;
  if TRoutineParts.HasWord(Tokens, Header, ['forward', 'external', 'overload', 'assembler']) or
    TRoutineLocals.HasKind(Inner, TSyntaxKind.WithStatement) or (Pos('<', QualifiedClass) > 0) then
  begin
    Exit(cTexts[TNestedRoutinesText.UnsupportedForm].Text);
  end;
  IsClass := TRoutineParts.IsClassHeader(Tokens, mOuterHeader);
  InnerIsFunction := TRoutineParts.IsFunction(Inner);
  LineBreak := TTextLines.LineBreakOf(Request.Text);
  InnerIndent := TTextLines.IndentOf(Request.Text, Inner.StartPos.Line);
  TypeBody := nil;
  Result := '';
  if IsMethod then
  begin
    TypeBody := TRoutineBody.TypeBody(Request.Tree, TRoutineBody.ShortNameOf(QualifiedClass));
    if TypeBody = nil then
    begin
      Result := cTexts[TNestedRoutinesText.ClassNotInTheFile].Fmt([QualifiedClass]);
    end;
  end;
end;

function TExtraction.NameIssue(ANode: TSyntaxNode): string;
begin
  Result := '';
  if SameText(ANode.Name, 'Result') and TRoutineParts.IsFunction(Outer) then
  begin
    Result := cTexts[TNestedRoutinesText.ResultOfTheOuterRoutine].Text;
  end
  else if not IsMethod and SameText(ANode.Name, Outer.Name) then
  begin
    Result := cTexts[TNestedRoutinesText.CallsTheOuterRoutine].Text;
  end;
end;

function TExtraction.IsVisible(const ALocal: TRoutineLocal): Boolean;
begin
  Result := (ALocal.Kind = TRoutineLocalKind.Parameter) or ((ALocal.Kind in [TRoutineLocalKind.Variable,
    TRoutineLocalKind.Constant]) and (ALocal.Decl.StartOffset < Inner.StartOffset));
end;

function TExtraction.OuterLocalOf(ANode: TSyntaxNode): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(OuterLocals) do
  begin
    if SameText(OuterLocals[mIndex].Name, ANode.Name) and IsVisible(OuterLocals[mIndex]) then
    begin
      Result := mIndex;
    end;
  end;
end;

function TExtraction.OuterDeclarationIssue(ANode: TSyntaxNode): string;
var
  mIndex: Integer;
  mChild: TSyntaxNode;
begin
  for mIndex := 0 to Outer.ChildCount - 1 do
  begin
    mChild := Outer[mIndex];
    if (mChild = Inner) or (mChild.StartOffset >= Inner.StartOffset) then
    begin
      Continue;
    end;
    if (mChild.Kind = TSyntaxKind.RoutineDecl) and SameText(mChild.Name, ANode.Name) then
    begin
      Exit(cTexts[TNestedRoutinesText.UsesTheLocalRoutine].Text + mChild.Name);
    end;
    if (mChild.Kind = TSyntaxKind.TypeSection) and (IndexText(ANode.Name, TRoutineParts.ChildNames(mChild)) >= 0) then
    begin
      Exit(cTexts[TNestedRoutinesText.UsesTheLocalType].Text + ANode.Name);
    end;
  end;
  Result := '';
end;

procedure TExtraction.Capture(ANode: TSyntaxNode; AFound: Integer);
var
  mIndex: Integer;
  mCaptured: TCaptured;
begin
  mIndex := 0;
  while (mIndex <= High(Captured)) and not SameText(Captured[mIndex].Local.Name, OuterLocals[AFound].Name) do
  begin
    Inc(mIndex);
  end;
  if mIndex > High(Captured) then
  begin
    mCaptured := Default(TCaptured);
    mCaptured.Local := OuterLocals[AFound];
    Captured := Captured + [mCaptured];
  end;
  if TRoutineLocals.AccessOf(ANode, Request.Lookup.Flow) <> TLocalAccess.Read then
  begin
    Captured[mIndex].Written := True;
  end;
  if TRoutineParts.InAnonymous(ANode, Inner) then
  begin
    Captured[mIndex].InAnonymous := True;
  end;
end;

function TExtraction.CaptureIssue: string;
var
  mNode: TSyntaxNode;
  mFound: Integer;
begin
  Result := '';
  OuterLocals := Cache.Locals(Outer);
  Captured := nil;
  for mNode in TSyntaxNodes.OfKind(Inner, TSyntaxKind.Identifier) do
  begin
    if TRoutineParts.Shadowed(Cache, mNode, Inner, mNode.Name, True) or SameText(mNode.Name, Inner.Name) then
    begin
      Continue;
    end;
    Result := NameIssue(mNode);
    mFound := OuterLocalOf(mNode);
    if (Result = '') and (mFound < 0) then
    begin
      Result := OuterDeclarationIssue(mNode);
    end
    else if Result = '' then
    begin
      Capture(mNode, mFound);
    end;
    if Result <> '' then
    begin
      Exit;
    end;
  end;
end;

function TExtraction.TypeIssue: string;
var
  mNode, mChild: TSyntaxNode;
  mIndex: Integer;
begin
  for mNode in TSyntaxNodes.OfKind(Inner, TSyntaxKind.TypeReference) do
  begin
    for mIndex := 0 to Outer.ChildCount - 1 do
    begin
      mChild := Outer[mIndex];
      if (mChild.Kind = TSyntaxKind.TypeSection) and (IndexText(mNode.Name, TRoutineParts.ChildNames(mChild)) >= 0) and
        not TRoutineParts.Shadowed(Cache, mNode, Inner, mNode.Name, True) then
      begin
        Exit(cTexts[TNestedRoutinesText.UsesTheLocalType].Text + mNode.Name);
      end;
    end;
  end;
  Result := '';
end;

function TExtraction.AddConstant(const ACaptured: TCaptured): string;
begin
  if ACaptured.Written then
  begin
    Exit(cTexts[TNestedRoutinesText.WritesTheConstant].Text + ACaptured.Local.Name);
  end;
  if ConstLines = '' then
  begin
    ConstLines := LineBreak + InnerIndent + 'const';
  end;
  ConstLines := ConstLines + LineBreak + InnerIndent + TRoutineBody.IndentUnit(Request.Style) +
    TRoutineBody.TextOf(Request.Text, ACaptured.Local.Decl);
  Result := '';
end;

function TExtraction.AddParameter(const ACaptured: TCaptured): string;
var
  mParameter: TParameterText;
begin
  if ACaptured.Local.TypeText = '' then
  begin
    Exit(ACaptured.Local.Name + cTexts[TNestedRoutinesText.HasNoType].Text);
  end;
  mParameter := Default(TParameterText);
  mParameter.Modifier := ModeOf(ACaptured, Request.Lookup, Inner.StartOffset);
  if (mParameter.Modifier = 'var') and ACaptured.InAnonymous then
  begin
    Exit(cTexts[TNestedRoutinesText.AnAnonymousMethodCaptures].Fmt([ACaptured.Local.Name]));
  end;
  mParameter.Name := ACaptured.Local.Name;
  mParameter.Rest := ': ' + ACaptured.Local.TypeText;
  Parameters := Parameters + [mParameter];
  if Arguments <> '' then
  begin
    Arguments := Arguments + ', ';
  end;
  Arguments := Arguments + ACaptured.Local.Name;
  Result := '';
end;

function TExtraction.ParameterIssue: string;
var
  mCaptured: TCaptured;
begin
  Parameters := TRoutineParts.ParameterTexts(Request.Text, Header);
  if UnreadableParameters(Header, Parameters) then
  begin
    Exit(cTexts[TNestedRoutinesText.UnsupportedParameters].Text);
  end;
  Arguments := '';
  ConstLines := '';
  Result := '';
  for mCaptured in Captured do
  begin
    if mCaptured.Local.Kind = TRoutineLocalKind.Constant then
    begin
      Result := AddConstant(mCaptured);
    end
    else
    begin
      Result := AddParameter(mCaptured);
    end;
    if Result <> '' then
    begin
      Exit;
    end;
  end;
end;

function TExtraction.CallIssue(ANode: TSyntaxNode; var AEdits: TArray<TOffsetEdit>): string;
begin
  Result := '';
  if not CallEdit(Tokens, ANode, InnerIsFunction, NewName, Arguments, AEdits) then
  begin
    Result := Inner.Name + cTexts[TNestedRoutinesText.IsNotOnlyCalled].Text;
  end;
end;

function TExtraction.RecursiveCallIssue(ANode: TSyntaxNode): string;
var
  mCaptured: TCaptured;
begin
  if TRoutineParts.Shadowed(Cache, ANode, Inner, ANode.Name, True) then
  begin
    Exit('');
  end;
  for mCaptured in Captured do
  begin
    if TRoutineParts.Shadowed(Cache, ANode, Inner, mCaptured.Local.Name, False) then
    begin
      Exit(cTexts[TNestedRoutinesText.ANameHides].Text + mCaptured.Local.Name);
    end;
  end;
  Result := CallIssue(ANode, InnerEdits);
end;

function TExtraction.ShadowedByLocal(ANode: TSyntaxNode): Boolean;
var
  mFound: Integer;
begin
  mFound := TRoutineLocals.IndexOf(OuterLocals, ANode.Name, ANode.StartOffset);
  Result := (mFound >= 0) and (OuterLocals[mFound].Kind in [TRoutineLocalKind.InlineVariable,
    TRoutineLocalKind.LoopVariable]);
end;

function TExtraction.ArgumentShadowed(ANode: TSyntaxNode; const ACaptured: TCaptured): Boolean;
var
  mFound: Integer;
begin
  if TRoutineParts.Shadowed(Cache, ANode, Outer, ACaptured.Local.Name, False) then
  begin
    Exit(True);
  end;
  mFound := TRoutineLocals.IndexOf(OuterLocals, ACaptured.Local.Name, ANode.StartOffset);
  Result := (mFound >= 0) and (OuterLocals[mFound].Decl <> ACaptured.Local.Decl);
end;

function TExtraction.OuterCallIssue(ANode: TSyntaxNode): string;
var
  mCaptured: TCaptured;
begin
  if TRoutineParts.Shadowed(Cache, ANode, Outer, ANode.Name, False) or ShadowedByLocal(ANode) then
  begin
    Exit('');
  end;
  for mCaptured in Captured do
  begin
    if ArgumentShadowed(ANode, mCaptured) then
    begin
      Exit(cTexts[TNestedRoutinesText.ANameHides].Text + mCaptured.Local.Name);
    end;
  end;
  Result := CallIssue(ANode, OuterEdits);
  if Result = '' then
  begin
    Inc(Calls);
  end;
end;

function TExtraction.CallsIssue: string;
var
  mNode: TSyntaxNode;
begin
  Calls := 0;
  InnerEdits := nil;
  OuterEdits := nil;
  Result := '';
  for mNode in TSyntaxNodes.OfKind(Outer, TSyntaxKind.Identifier) do
  begin
    if not SameText(mNode.Name, Inner.Name) then
    begin
      Continue;
    end;
    if TRoutineBody.Within(mNode, Inner) then
    begin
      Result := RecursiveCallIssue(mNode);
    end
    else
    begin
      Result := OuterCallIssue(mNode);
    end;
    if Result <> '' then
    begin
      Exit;
    end;
  end;
end;

function TExtraction.OuterIsStatic: Boolean;
var
  mIndex: Integer;
  mChild: TSyntaxNode;
begin
  for mIndex := 0 to TypeBody.ChildCount - 1 do
  begin
    mChild := TypeBody[mIndex];
    if (mChild.Kind = TSyntaxKind.RoutineHeader) and SameText(mChild.Name, TRoutineBody.ShortNameOf(Outer.Name)) and
      TRoutineParts.HasWord(Tokens, mChild, ['static']) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TExtraction.HeadIssue: string;
var
  mNameFirst, mNameLast: Integer;
begin
  if not TRoutineParts.NameTokens(Tokens, Header, mNameFirst, mNameLast) then
  begin
    Exit(cTexts[TNestedRoutinesText.HeaderNotReadable].Text);
  end;
  QualifiedName := NewName;
  if IsMethod then
  begin
    QualifiedName := QualifiedClass + '.' + NewName;
  end;
  InnerEdits := InnerEdits + [TOffsetEdit.Create(Header.StartOffset, Header.EndOffset,
    TRoutineParts.HeadText(Request.Text, Header, QualifiedName, Parameters, IsClass) + ConstLines)];
  Declaration := TRoutineParts.HeadText(Request.Text, Header, NewName, Parameters, IsClass);
  // Eine statische Klassenmethode hat kein Self: die neue auch nicht.
  if IsClass and OuterIsStatic then
  begin
    Declaration := Declaration + ' static;';
  end;
  Result := '';
end;

function TExtraction.MovedText: string;
var
  mStart: Integer;
begin
  mStart := Lines.OffsetAt(TTextPosition.Create(TRoutineBody.RoutineInsertLine(Request.Text, Inner), 0));
  Result := TRoutineParts.ApplyEdits(Copy(Request.Text, mStart + 1, Inner.EndOffset - mStart), mStart, InnerEdits);
  Result := TRoutineBody.Reindent(TrimLeft(Result), InnerIndent, TTextLines.IndentOf(Request.Text,
    Outer.StartPos.Line), LineBreak);
end;

function TExtraction.RemovalEdit: TTextEdit;
var
  mTextLines: TArray<string>;
  mStart, mEnd: Integer;
begin
  mTextLines := TTextLines.SplitLines(Request.Text);
  mStart := TRoutineBody.RoutineInsertLine(Request.Text, Inner);
  mEnd := Inner.EndPos.Line + 1;
  if TRoutineParts.LineIsBlank(mTextLines, mStart - 1) and TRoutineParts.LineIsBlank(mTextLines, mEnd) then
  begin
    Inc(mEnd);
  end;
  if TRoutineParts.LineIsBlank(mTextLines, mStart - 1) and (mEnd = TRoutineBody.BodyOf(Outer).StartPos.Line) then
  begin
    Dec(mStart);
  end;
  Result := TTextEdit.Create(TTextRange.Create(mStart, 0, mEnd, 0), '');
end;

function TExtraction.EditsIssue(var AAction: TCodeAction): string;
var
  mEdits: TArray<TTextEdit>;
  mEdit: TTextEdit;
  mMoved: string;
  mInsertLine: Integer;
begin
  mMoved := MovedText;
  mEdits := TArray<TTextEdit>.Create(RemovalEdit) + TextEdits(Lines, OuterEdits);
  if IsMethod then
  begin
    mInsertLine := Outer.EndPos.Line + 1;
    mEdits := mEdits + [TTextEdit.Create(TTextRange.Create(mInsertLine, 0, mInsertLine, 0),
      LineBreak + mMoved + LineBreak)];
    if not TRoutineBody.MemberDeclaration(Request.Text, Request.Tree, TypeBody,
      TMemberEntry.Create('private', Declaration), Request.Style, mEdit) then
    begin
      Exit(cTexts[TNestedRoutinesText.ClassDeclarationCannotBeExtended].Text);
    end;
    mEdits := mEdits + [mEdit];
  end
  else
  begin
    mInsertLine := TRoutineBody.RoutineInsertLine(Request.Text, Outer);
    mEdits := mEdits + [TTextEdit.Create(TTextRange.Create(mInsertLine, 0, mInsertLine, 0),
      mMoved + LineBreak + LineBreak)];
  end;
  AAction.Edits := mEdits;
  AAction.Preview := cTexts[TNestedRoutinesText.NewSignature].Fmt([TRoutineParts.HeadText(Request.Text, Header,
    QualifiedName,
    Parameters, IsClass)]) + LineBreak + cTexts[TNestedRoutinesText.ChangedCalls].Fmt([Calls]);
  Result := '';
end;

function TExtraction.Run(var AAction: TCodeAction): string;
begin
  Result := CaptureIssue;
  if Result = '' then
  begin
    Result := TypeIssue;
  end;
  if Result = '' then
  begin
    Result := ParameterIssue;
  end;
  if Result = '' then
  begin
    // Freier Name.
    if IsMethod then
    begin
      NewName := TRoutineParts.FreeName(Inner.Name, TRoutineBody.MemberNames(TypeBody));
    end
    else
    begin
      NewName := TRoutineParts.FreeName(Inner.Name, TRoutineParts.UnitNames(Request.Tree.Root));
    end;
    Result := CallsIssue;
  end;
  if Result = '' then
  begin
    Result := HeadIssue;
  end;
  if Result = '' then
  begin
    Result := EditsIssue(AAction);
  end;
end;

function ExtractCore(const ARequest: TNestedRoutineRequest; out AAction: TCodeAction; out AReason: string): Boolean;
var
  mWork: TExtraction;
begin
  AAction := Default(TCodeAction);
  mWork := Default(TExtraction);
  mWork.Request := ARequest;
  AReason := mWork.LocateIssue(ARequest.Position);
  if AReason <> '' then
  begin
    Exit(False);
  end;
  AAction.Title := mWork.Title;
  AAction.Kind := cRewriteKind;
  if mWork.InNested then
  begin
    // Hinweis statt Aktion: Die mittlere Routine müsste erst selbst heraus.
    AAction.Disabled := cTexts[TNestedRoutinesText.LiesInTheLocalRoutine].Fmt([mWork.Inner.Name,
      mWork.Outer.Name]);
    Exit(True);
  end;
  AReason := mWork.FormIssue;
  if AReason = '' then
  begin
    mWork.Cache := TLocalsCache.Create(ARequest.Text, ARequest.Tree);
    try
      AReason := mWork.Run(AAction);
    finally
      mWork.Cache.Free;
    end;
  end;
  Result := AReason = '';
end;

end.
