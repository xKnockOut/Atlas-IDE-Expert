/// <summary>„Als lokale Routine einbetten“ und „In lokale Routine umwandeln“: eine private Methode bzw. freie Routine
/// mit genau einem Aufruf wird lokale Routine ihres Aufrufers.</summary>
/// <remarks>
/// „Als lokale Routine einbetten“ und „In lokale Routine umwandeln“ (#663): Eine private Methode bzw. freie Routine
/// mit genau einem Aufruf wird lokale Routine ihres Aufrufers, auf Wunsch ohne durchgereichte Parameter.</remarks>
unit Editing.Internals.NestedRoutines.Embedding;

interface

uses
  Atlas.Common.CodeActions.Contract,
  Editing.Internals.NestedRoutines.Shared;

/// <summary>Umwandlung für die Routine, deren Kopf ARequest.Position enthält; mit ARemovePassThrough ohne die
/// durchgereichten Parameter. AReason nennt, warum es nicht geht.</summary>
function EmbedCore(const ARequest: TNestedRoutineRequest; ARemovePassThrough: Boolean; out AAction: TCodeAction;
  out AReason: string): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.FlowSignatures,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.RoutineLocals,
  Editing.Internals.RoutineParts,
  Atlas.Common.Pascal.SyntaxNodes;

/// <summary>Kommt ein Bezeichner AName unter AIdentifiers vor?</summary>
function UsesName(const AIdentifiers: TArray<TSyntaxNode>; const AName: string): Boolean;
var
  mNode: TSyntaxNode;
begin
  for mNode in AIdentifiers do
  begin
    if SameText(mNode.Name, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Schreibt der Rumpf von ARoutine den eigenen Namen AName (Zuweisung, var-Argument, @)?</summary>
function WritesName(ACache: TLocalsCache; const AIdentifiers: TArray<TSyntaxNode>; ARoutine: TSyntaxNode;
  const AName: string; const AFlow: TFlowSignatureLookup): Boolean;
var
  mNode: TSyntaxNode;
begin
  for mNode in AIdentifiers do
  begin
    if SameText(mNode.Name, AName) and not TRoutineParts.Shadowed(ACache, mNode, ARoutine, AName, False) and
      (TRoutineLocals.AccessOf(mNode, AFlow) <> TLocalAccess.Read) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ Umwandlung: Routine hinein }

type
  /// <summary>Arbeitsstand von „Als lokale Routine einbetten“ bzw. „In lokale Routine umwandeln“: die Routine
  /// Routine (Deklaration Declaration in der Klasse), ihr einziger Bezug Reference im Rumpf von Caller, die
  /// Argumente des Aufrufs Call und die durchgereichten Parameter (Removed, Renamed: Parameter → Name des
  /// Aufrufers).</summary>
  TEmbedding = record
    Request: TNestedRoutineRequest;
    RemovePassThrough: Boolean;
    Lines: TLineTable;
    Tokens: TArray<TPascalToken>;
    Routine: TSyntaxNode;
    Declaration: TSyntaxNode;
    Header: TSyntaxNode;
    TypeBody: TSyntaxNode;
    Short: string;
    QualifiedClass: string;
    IsMethod: Boolean;
    IsClass: Boolean;
    Cache: TLocalsCache;
    Renamed: TDictionary<string, string>;
    Reference: TSyntaxNode;
    Recursive: Boolean;
    Caller: TSyntaxNode;
    CallerBody: TSyntaxNode;
    Call: TSyntaxNode;
    Arguments: TArray<TSyntaxNode>;
    Parameters: TArray<TParameterText>;
    Removed: TArray<Boolean>;
    Identifiers: TArray<TSyntaxNode>;
    CallerLocals: TArray<TRoutineLocal>;
    LineBreak: string;
    /// <summary>Routine der Implementierung mit Kopf an APosition.</summary>
    function LocateIssue(const APosition: TTextPosition): string;
    /// <summary>Die einzige Deklaration der Methode in der Klasse; sonst der Grund.</summary>
    function FindDeclaration: string;
    /// <summary>Private, nicht virtuelle Methode einer Klasse der Datei.</summary>
    function MethodDeclarationIssue: string;
    /// <summary>Deklariert ASection die Routine noch einmal?</summary>
    function DeclaredIn(ASection: TSyntaxNode): Boolean;
    /// <summary>Im interface oder vorab deklariert: von außen bzw. vor der Implementierung sichtbar.</summary>
    function UnitDeclarationIssue: string;
    function DeclarationIssue: string;
    /// <summary>Self.Name innerhalb einer Methode?</summary>
    function IsSelfAccess(ANode: TSyntaxNode): Boolean;
    /// <summary>Bezüge: genau ein Aufruf außerhalb der Routine.</summary>
    function ReferenceIssue: string;
    /// <summary>Nur Aufrufe, kein Methodenzeiger oder Ereignis.</summary>
    function UsageIssue: string;
    /// <summary>Aufrufer: Routine bzw. Methode derselben Art in der Implementierung.</summary>
    function CallerIssue: string;
    /// <summary>Schreibt der Rumpf den Parameter AIndex, der dann kein var ist?</summary>
    function ParameterWritten(AIndex: Integer): Boolean;
    /// <summary>Meint ATarget im Rumpf schon etwas anderes?</summary>
    function TargetTaken(AIndex: Integer; const ATarget: string): Boolean;
    /// <summary>Argument AIndex ist eine Variable oder ein Parameter des Aufrufers mit demselben Typ; ATarget ist
    /// ihr Name.</summary>
    function IsPassThrough(AIndex: Integer; out ATarget: string): Boolean;
    function PassThroughIssue: string;
    function ParametersIssue: string;
    /// <summary>Lokale Namen der Klasse des Aufrufers, wenn eine freie Routine in eine Methode wandert.</summary>
    function CallerMembers: TArray<string>;
    function BodyNameIssue(ANode: TSyntaxNode; const AMembers: TArray<string>): string;
    /// <summary>Typangaben samt Kopf: ein lokaler Typ des Aufrufers verdeckte sie.</summary>
    function TypeShadowIssue: string;
    /// <summary>Namen des Rumpfs, die der Aufrufer anders belegt, änderten ihre Bedeutung.</summary>
    function ShadowIssue: string;
    function KeptParameters: TArray<TParameterText>;
    /// <summary>Rumpf: Kopf ohne Klasse, durchgereichte Parameter durch die Namen des Aufrufers ersetzt.</summary>
    function BodyEdits(const AKept: TArray<TParameterText>): TArray<TOffsetEdit>;
    function MovedText(const AKept: TArray<TParameterText>): string;
    function RemovalEdits: TArray<TTextEdit>;
    function InsertEdit(const AMoved: string; ABeginLine: Integer): TTextEdit;
    function ArgumentText: string;
    /// <summary>Aufruf: Self. entfällt, durchgereichte Argumente auch.</summary>
    function CallEdits: TArray<TTextEdit>;
    function Title: string;
    function BuildIssue(var AAction: TCodeAction): string;
    function Run(var AAction: TCodeAction): string;
  end;

{ TEmbedding }

function TEmbedding.LocateIssue(const APosition: TTextPosition): string;
begin
  if (Request.Tree = nil) or (Request.Tree.Root = nil) then
  begin
    Exit(cTexts[TNestedRoutinesText.NoTree].Text);
  end;
  Lines := TLineTable.Build(Request.Text);
  Tokens := Request.Tree.Tokens;
  Routine := TRoutineParts.TopRoutineAt(Request.Tree, Lines.OffsetAt(APosition), Declaration);
  if (Routine = nil) or (Routine.Parent = nil) or (Routine.Parent.Kind <> TSyntaxKind.ImplementationSection) then
  begin
    Exit(cTexts[TNestedRoutinesText.NoRoutineOfTheImplementation].Text);
  end;
  Header := TRoutineParts.HeaderOf(Routine);
  if (Header = nil) or (TRoutineBody.BodyOf(Routine) = nil) then
  begin
    Exit(cTexts[TNestedRoutinesText.RoutineWithoutBody].Text);
  end;
  Short := TRoutineBody.ShortNameOf(Routine.Name);
  QualifiedClass := TRoutineBody.QualifierOf(Routine.Name);
  IsMethod := QualifiedClass <> '';
  IsClass := TRoutineParts.IsClassHeader(Tokens, Header);
  Result := '';
  if TRoutineParts.HasWord(Tokens, Header, ['overload', 'forward', 'external', 'export', 'assembler']) or
    (Pos('<', QualifiedClass) > 0) or (Pos('.', QualifiedClass) > 0) then
  begin
    Result := cTexts[TNestedRoutinesText.UnsupportedForm].Text;
  end;
end;

function TEmbedding.FindDeclaration: string;
var
  mIndex: Integer;
begin
  Declaration := nil;
  for mIndex := 0 to TypeBody.ChildCount - 1 do
  begin
    if (TypeBody[mIndex].Kind <> TSyntaxKind.RoutineHeader) or not SameText(TypeBody[mIndex].Name, Short) then
    begin
      Continue;
    end;
    if Declaration <> nil then
    begin
      Exit(cTexts[TNestedRoutinesText.Overloaded].Text);
    end;
    Declaration := TypeBody[mIndex];
  end;
  Result := '';
  if Declaration = nil then
  begin
    Result := cTexts[TNestedRoutinesText.DeclarationMissing].Text;
  end;
end;

function TEmbedding.MethodDeclarationIssue: string;
begin
  TypeBody := TRoutineBody.TypeBody(Request.Tree, QualifiedClass);
  if TypeBody = nil then
  begin
    Exit(cTexts[TNestedRoutinesText.ClassNotInTheFile].Fmt([QualifiedClass]));
  end;
  Result := FindDeclaration;
  if (Result = '') and not MatchText(TRoutineBody.VisibilityOf(TypeBody, Declaration),
    ['private', 'strict private']) then
  begin
    Result := cTexts[TNestedRoutinesText.NotPrivate].Text;
  end;
  if (Result = '') and TRoutineParts.HasWord(Tokens, Declaration, ['virtual', 'dynamic', 'override', 'abstract',
    'message', 'overload', 'reintroduce', 'final', 'static']) then
  begin
    Result := cTexts[TNestedRoutinesText.VirtualMessageOrOverloaded].Text;
  end;
end;

function TEmbedding.DeclaredIn(ASection: TSyntaxNode): Boolean;
var
  mIndex: Integer;
  mChild: TSyntaxNode;
begin
  for mIndex := 0 to ASection.ChildCount - 1 do
  begin
    mChild := ASection[mIndex];
    if (mChild <> Routine) and (mChild.Kind in [TSyntaxKind.RoutineHeader, TSyntaxKind.RoutineDecl]) and
      SameText(mChild.Name, Short) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TEmbedding.UnitDeclarationIssue: string;
var
  mSection: TSyntaxNode;
begin
  for mSection in TArray<TSyntaxNode>.Create(Request.Tree.Root.FindChild(TSyntaxKind.InterfaceSection),
    Routine.Parent) do
  begin
    if (mSection <> nil) and DeclaredIn(mSection) then
    begin
      Exit(cTexts[TNestedRoutinesText.AlsoDeclaredElsewhere].Text);
    end;
  end;
  Result := '';
end;

function TEmbedding.DeclarationIssue: string;
begin
  if IsMethod then
  begin
    Result := MethodDeclarationIssue;
  end
  else
  begin
    Result := UnitDeclarationIssue;
  end;
end;

function TEmbedding.IsSelfAccess(ANode: TSyntaxNode): Boolean;
begin
  Result := IsMethod and (ANode[0].Kind = TSyntaxKind.Identifier) and SameText(ANode[0].Name, 'Self');
end;

function TEmbedding.ReferenceIssue: string;
var
  mNode: TSyntaxNode;
  mReferences, mCandidates: TArray<TSyntaxNode>;
begin
  mReferences := nil;
  Recursive := False;
  mCandidates := TSyntaxNodes.OfKind(Request.Tree.Root, TSyntaxKind.Identifier) +
    TSyntaxNodes.OfKind(Request.Tree.Root, TSyntaxKind.MemberAccess);
  for mNode in mCandidates do
  begin
    if not SameText(mNode.Name, Short) then
    begin
      Continue;
    end;
    if (mNode.Kind = TSyntaxKind.MemberAccess) and not IsSelfAccess(mNode) then
    begin
      Exit(cTexts[TNestedRoutinesText.UsedViaAnotherObject].Text);
    end;
    if (mNode.Kind <> TSyntaxKind.MemberAccess) and TRoutineParts.Shadowed(Cache, mNode, nil, Short, False) then
    begin
      Continue;
    end;
    if TRoutineBody.Within(mNode, Routine) then
    begin
      Recursive := True;
      Continue;
    end;
    mReferences := mReferences + [mNode];
  end;
  if Length(mReferences) <> 1 then
  begin
    Exit(cTexts[TNestedRoutinesText.NotExactlyOneCall].Text);
  end;
  Reference := mReferences[0];
  Result := '';
end;

function TEmbedding.UsageIssue: string;
var
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  Call := nil;
  Arguments := nil;
  Result := '';
  mNode := Reference.Parent;
  if (mNode.Kind = TSyntaxKind.Call) and (mNode[0] = Reference) then
  begin
    Call := mNode;
    for mIndex := 1 to Call.ChildCount - 1 do
    begin
      Arguments := Arguments + [Call[mIndex]];
    end;
  end
  else if (mNode.Kind <> TSyntaxKind.CallStatement) and (not TRoutineParts.IsFunction(Routine) or
    (mNode.Kind in [TSyntaxKind.AssignStatement, TSyntaxKind.Call, TSyntaxKind.AddressOf])) then
  begin
    Result := cTexts[TNestedRoutinesText.NotUsedAsACall].Text;
  end;
end;

function TEmbedding.CallerIssue: string;
begin
  Caller := Reference.Parent;
  while (Caller <> nil) and (Caller.Kind <> TSyntaxKind.RoutineDecl) do
  begin
    Caller := Caller.Parent;
  end;
  if (Caller = nil) or (Caller = Routine) or (Caller.Parent <> Routine.Parent) or
    not TRoutineBody.Within(Reference, TRoutineBody.BodyOf(Caller)) then
  begin
    Exit(cTexts[TNestedRoutinesText.CallerIsNotARoutine].Text);
  end;
  if IsMethod and (not SameText(TRoutineBody.QualifierOf(Caller.Name), QualifiedClass) or
    (TRoutineParts.IsClassHeader(Tokens, TRoutineParts.HeaderOf(Caller)) <> IsClass)) then
  begin
    Exit(cTexts[TNestedRoutinesText.CallerIsNotAMethod].Text);
  end;
  CallerBody := TRoutineBody.BodyOf(Caller);
  Result := UsageIssue;
end;

function TEmbedding.ParameterWritten(AIndex: Integer): Boolean;
begin
  Result := (Parameters[AIndex].Modifier = '') and WritesName(Cache, Identifiers, Routine, Parameters[AIndex].Name,
    Request.Lookup.Flow);
end;

function TEmbedding.TargetTaken(AIndex: Integer; const ATarget: string): Boolean;
begin
  Result := not SameText(ATarget, Parameters[AIndex].Name) and (Cache.Declares(Routine, ATarget, MaxInt) or
    UsesName(Identifiers, ATarget));
end;

function TEmbedding.IsPassThrough(AIndex: Integer; out ATarget: string): Boolean;
var
  mFound: Integer;
  mType: string;
begin
  ATarget := '';
  if Arguments[AIndex].Kind <> TSyntaxKind.Identifier then
  begin
    Exit(False);
  end;
  mFound := TRoutineLocals.IndexOf(CallerLocals, Arguments[AIndex].Name, Arguments[AIndex].StartOffset);
  if (mFound < 0) or not (CallerLocals[mFound].Kind in [TRoutineLocalKind.Parameter, TRoutineLocalKind.Variable]) then
  begin
    Exit(False);
  end;
  mType := Trim(Copy(Parameters[AIndex].Rest, 2, MaxInt));
  ATarget := CallerLocals[mFound].Name;
  Result := (mType <> '') and SameText(mType, CallerLocals[mFound].TypeText) and not TargetTaken(AIndex, ATarget) and
    not ParameterWritten(AIndex);
end;

function TEmbedding.PassThroughIssue: string;
var
  mIndex: Integer;
  mTarget: string;
  mAny: Boolean;
begin
  if Recursive then
  begin
    Exit(cTexts[TNestedRoutinesText.Recursive].Text);
  end;
  mAny := False;
  for mIndex := 0 to Min(High(Parameters), High(Arguments)) do
  begin
    if IsPassThrough(mIndex, mTarget) then
    begin
      Removed[mIndex] := True;
      Renamed.AddOrSetValue(LowerCase(Parameters[mIndex].Name), mTarget);
      mAny := True;
    end;
  end;
  Result := '';
  if not mAny then
  begin
    Result := cTexts[TNestedRoutinesText.NoParametersPassedThrough].Text;
  end;
end;

function TEmbedding.ParametersIssue: string;
var
  mIndex: Integer;
begin
  Parameters := TRoutineParts.ParameterTexts(Request.Text, Header);
  if UnreadableParameters(Header, Parameters) then
  begin
    Exit(cTexts[TNestedRoutinesText.UnsupportedParameters].Text);
  end;
  SetLength(Removed, Length(Parameters));
  for mIndex := 0 to High(Removed) do
  begin
    Removed[mIndex] := False;
  end;
  Identifiers := TSyntaxNodes.OfKind(TRoutineBody.BodyOf(Routine), TSyntaxKind.Identifier);
  CallerLocals := Cache.Locals(Caller);
  Result := '';
  // Durchgereichte Parameter: Argument ist eine Variable oder ein Parameter des Aufrufers mit demselben Typ.
  if RemovePassThrough then
  begin
    Result := PassThroughIssue;
  end;
end;

function TEmbedding.CallerMembers: TArray<string>;
var
  mQualifier: string;
  mTypeBody: TSyntaxNode;
begin
  Result := nil;
  mQualifier := TRoutineBody.QualifierOf(Caller.Name);
  if IsMethod or (mQualifier = '') then
  begin
    Exit;
  end;
  mTypeBody := TRoutineBody.TypeBody(Request.Tree, mQualifier);
  if mTypeBody <> nil then
  begin
    Result := TRoutineBody.MemberNames(mTypeBody);
  end;
end;

function TEmbedding.BodyNameIssue(ANode: TSyntaxNode; const AMembers: TArray<string>): string;
begin
  if TRoutineParts.Shadowed(Cache, ANode, Routine, ANode.Name, True) or Renamed.ContainsValue(ANode.Name) then
  begin
    Exit('');
  end;
  Result := '';
  if Cache.Declares(Caller, ANode.Name, CallerBody.StartOffset - 1) and not SameText(ANode.Name, 'Result') then
  begin
    Result := Caller.Name + cTexts[TNestedRoutinesText.Hides].Text + ANode.Name;
  end
  else if IndexText(ANode.Name, AMembers) >= 0 then
  begin
    Result := cTexts[TNestedRoutinesText.AMemberOfTheClass].Text + ANode.Name;
  end;
end;

function TEmbedding.TypeShadowIssue: string;
var
  mNode: TSyntaxNode;
begin
  for mNode in TSyntaxNodes.OfKind(Routine, TSyntaxKind.TypeReference) do
  begin
    if not TRoutineParts.Shadowed(Cache, mNode, Routine, mNode.Name, True) and Cache.Declares(Caller, mNode.Name,
      CallerBody.StartOffset - 1) then
    begin
      Exit(Caller.Name + cTexts[TNestedRoutinesText.Hides].Text + mNode.Name);
    end;
  end;
  Result := '';
end;

function TEmbedding.ShadowIssue: string;
var
  mMembers: TArray<string>;
  mNode: TSyntaxNode;
begin
  if Cache.Declares(Caller, Short, CallerBody.StartOffset - 1) then
  begin
    Exit(Caller.Name + cTexts[TNestedRoutinesText.AlreadyKnows].Text + Short);
  end;
  mMembers := CallerMembers;
  for mNode in Identifiers do
  begin
    Result := BodyNameIssue(mNode, mMembers);
    if Result <> '' then
    begin
      Exit;
    end;
  end;
  Result := TypeShadowIssue;
  if (Result = '') and SameText(Short, 'Result') then
  begin
    Result := cTexts[TNestedRoutinesText.NameResult].Text;
  end;
end;

function TEmbedding.KeptParameters: TArray<TParameterText>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(Parameters) do
  begin
    if not Removed[mIndex] then
    begin
      Result := Result + [Parameters[mIndex]];
    end;
  end;
end;

function TEmbedding.BodyEdits(const AKept: TArray<TParameterText>): TArray<TOffsetEdit>;
var
  mNode: TSyntaxNode;
  mTarget: string;
begin
  Result := TArray<TOffsetEdit>.Create(TOffsetEdit.Create(Header.StartOffset, Header.EndOffset,
    TRoutineParts.HeadText(Request.Text, Header, Short, AKept, False)));
  for mNode in Identifiers do
  begin
    if Renamed.TryGetValue(LowerCase(mNode.Name), mTarget) and
      not TRoutineParts.Shadowed(Cache, mNode, Routine, mNode.Name, False) and not SameText(mNode.Name, mTarget) then
    begin
      Result := Result + [TOffsetEdit.Create(mNode.StartOffset, mNode.EndOffset, mTarget)];
    end;
  end;
end;

function TEmbedding.MovedText(const AKept: TArray<TParameterText>): string;
var
  mStart: Integer;
  mIndent: string;
begin
  mStart := Lines.OffsetAt(TTextPosition.Create(TRoutineBody.RoutineInsertLine(Request.Text, Routine), 0));
  Result := TRoutineParts.ApplyEdits(Copy(Request.Text, mStart + 1, Routine.EndOffset - mStart), mStart,
    BodyEdits(AKept));
  mIndent := TTextLines.IndentOf(Request.Text, Caller.StartPos.Line) + TRoutineBody.IndentUnit(Request.Style);
  Result := TRoutineBody.Reindent(TrimLeft(Result), TTextLines.IndentOf(Request.Text, Routine.StartPos.Line),
    mIndent, LineBreak);
end;

function TEmbedding.RemovalEdits: TArray<TTextEdit>;
var
  mTextLines: TArray<string>;
  mFirstLine, mEnd: Integer;
begin
  mTextLines := TTextLines.SplitLines(Request.Text);
  mFirstLine := TRoutineBody.RoutineInsertLine(Request.Text, Routine);
  mEnd := Routine.EndPos.Line + 1;
  if TRoutineParts.LineIsBlank(mTextLines, mFirstLine - 1) and TRoutineParts.LineIsBlank(mTextLines, mEnd) then
  begin
    Inc(mEnd);
  end;
  Result := TArray<TTextEdit>.Create(TTextEdit.Create(TTextRange.Create(mFirstLine, 0, mEnd, 0), ''));
  if Declaration <> nil then
  begin
    Result := Result + [TTextEdit.Create(TTextRange.Create(Declaration.StartPos.Line, 0,
      Declaration.EndPos.Line + 1, 0), '')];
  end;
end;

function TEmbedding.InsertEdit(const AMoved: string; ABeginLine: Integer): TTextEdit;
var
  mText: string;
begin
  if TRoutineParts.LineIsBlank(TTextLines.SplitLines(Request.Text), ABeginLine - 1) then
  begin
    mText := AMoved + LineBreak + LineBreak;
  end
  else
  begin
    mText := LineBreak + AMoved + LineBreak + LineBreak;
  end;
  Result := TTextEdit.Create(TTextRange.Create(ABeginLine, 0, ABeginLine, 0), mText);
end;

function TEmbedding.ArgumentText: string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(Arguments) do
  begin
    if (mIndex <= High(Removed)) and Removed[mIndex] then
    begin
      Continue;
    end;
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + TRoutineBody.TextOf(Request.Text, Arguments[mIndex]);
  end;
  if Result <> '' then
  begin
    Result := '(' + Result + ')';
  end;
end;

function TEmbedding.CallEdits: TArray<TTextEdit>;
begin
  Result := nil;
  if Reference.Kind = TSyntaxKind.MemberAccess then
  begin
    Result := Result + [TTextEdit.Create(TTextRange.Create(Reference.StartPos, Reference.EndPos), Short)];
  end;
  if RemovePassThrough then
  begin
    Result := Result + [TTextEdit.Create(TTextRange.Create(Call[0].EndPos, Call.EndPos), ArgumentText)];
  end;
end;

function TEmbedding.Title: string;
begin
  if IsMethod then
  begin
    Result := EmbedMethodTitle;
  end
  else
  begin
    Result := EmbedRoutineTitle;
  end;
  if RemovePassThrough then
  begin
    Result := Result + PassThroughSuffix;
  end;
end;

function TEmbedding.BuildIssue(var AAction: TCodeAction): string;
var
  mKept: TArray<TParameterText>;
  mMoved: string;
  mBeginLine: Integer;
begin
  LineBreak := TTextLines.LineBreakOf(Request.Text);
  mKept := KeptParameters;
  mMoved := MovedText(mKept);
  mBeginLine := CallerBody.StartPos.Line;
  if CallerBody.StartPos.Character <> Length(TTextLines.IndentOf(Request.Text, mBeginLine)) then
  begin
    Exit(cTexts[TNestedRoutinesText.BeginOfTheCallerIs].Text);
  end;
  AAction.Title := Title;
  AAction.Kind := cRewriteKind;
  AAction.Edits := RemovalEdits + [InsertEdit(mMoved, mBeginLine)] + CallEdits;
  AAction.Preview := cTexts[TNestedRoutinesText.NewLocalRoutineIn].Fmt([Caller.Name,
    TRoutineParts.HeadText(Request.Text, Header, Short, mKept, False)]) + LineBreak +
      cTexts[TNestedRoutinesText.ChangedCalls1].Text;
  Result := '';
end;

function TEmbedding.Run(var AAction: TCodeAction): string;
begin
  Result := ReferenceIssue;
  if Result = '' then
  begin
    Result := CallerIssue;
  end;
  if Result = '' then
  begin
    Result := ParametersIssue;
  end;
  if Result = '' then
  begin
    Result := ShadowIssue;
  end;
  if Result = '' then
  begin
    Result := BuildIssue(AAction);
  end;
end;

function EmbedCore(const ARequest: TNestedRoutineRequest; ARemovePassThrough: Boolean; out AAction: TCodeAction;
  out AReason: string): Boolean;
var
  mWork: TEmbedding;
begin
  AAction := Default(TCodeAction);
  mWork := Default(TEmbedding);
  mWork.Request := ARequest;
  mWork.RemovePassThrough := ARemovePassThrough;
  AReason := mWork.LocateIssue(ARequest.Position);
  if AReason = '' then
  begin
    AReason := mWork.DeclarationIssue;
  end;
  if AReason = '' then
  begin
    mWork.Cache := TLocalsCache.Create(ARequest.Text, ARequest.Tree);
    mWork.Renamed := TDictionary<string, string>.Create;
    try
      AReason := mWork.Run(AAction);
    finally
      mWork.Renamed.Free;
      mWork.Cache.Free;
    end;
  end;
  Result := AReason = '';
end;

end.
