/// <summary>Gemeinsames von „Typ-Alias einführen und auflösen“: Hilfen für Knoten, Abschnitte und generische
/// Parameter.</summary>
/// <remarks>
/// Gemeinsames von „Typ-Alias einführen und auflösen“ (#681): Hilfen für Knoten, Abschnitte und generische
/// Parameter, die Zielsuche, Einführen und Auflösen brauchen, und das Sammeln der Änderungen je Datei. Dazu die
/// Typen der Familie, Schlüssel und Zielsuche; die Fassade Editing.Internals.TypeAlias leitet sie nur weiter (#3901).</remarks>
unit Editing.Internals.TypeAlias.Shared;

interface

uses
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Internals.SourceFiles;

type
  /// <summary>Was ersetzt wird: nur die Stelle, alle gleichen Ausdrücke der Unit oder des Projekts.</summary>
  TTypeAliasScope = (Here, InUnit, Project);

  /// <summary>Schlüssel des Typnamens an ANode (TypeReference, ohne Typargumente) in ATree der Datei AFileName:
  /// Unit und Name des aufgelösten Typs; '' = unbekannt, dann zählt der Name.</summary>
  TTypeKeyFunc = reference to function(ATree: TSyntaxTree; const AFileName: string; ANode: TSyntaxNode): string;
  /// <summary>Ist AName an AOffset in ATree schon sichtbar vergeben?</summary>
  TTypeNameTakenFunc = reference to function(ATree: TSyntaxTree; const AFileName, AName: string;
    AOffset: Integer): Boolean;
  /// <summary>Unit, die den Typnamen an ANode deklariert; '' = eingebaut oder unbekannt. AImplementation: nur im
  /// implementation-Teil dieser Unit deklariert.</summary>
  TTypeUnitFunc = reference to function(ATree: TSyntaxTree; const AFileName: string; ANode: TSyntaxNode;
    out AImplementation: Boolean): string;

  TTypeAliasLookup = record
    Key: TTypeKeyFunc;
    NameTaken: TTypeNameTakenFunc;
    UnitOf: TTypeUnitFunc;
    /// <summary>Nur aus dem Baum: Schlüssel ist der letzte Teil des Namens, vergeben ist ein in der Unit
    /// deklarierter Name, Units unbekannt.</summary>
    class function FromTree: TTypeAliasLookup; static;
  end;

  TTypeAliasTarget = record
    StartOffset: Integer;
    EndOffset: Integer;
    Range: TTextRange;
    /// <summary>Der Ausdruck wie im Quelltext.</summary>
    TypeText: string;
    Kind: TSyntaxKind;
    /// <summary>Vorgeschlagener Name, in der Unit noch frei.</summary>
    Suggestion: string;
    /// <summary>Generische Parameter, die der Ausdruck nutzt, durch Komma getrennt; '' = keine.</summary>
    OpenParams: string;
  end;

  /// <summary>Eine Datei; Offsets nur beim Auflösen: Anfang jeder Verwendung des Alias (0-basiert).</summary>
  TTypeAliasSource = TEditingSourceFile;

  TTypeAliasFileEdits = record
    FileName: string;
    Edits: TArray<TTextEdit>;
  end;

  TTypeAliasResult = record
    Files: TArray<TTypeAliasFileEdits>;
    Warnings: TArray<string>;
    /// <summary>Ersetzte Stellen.</summary>
    Places: Integer;
    /// <summary>Was geschieht, dazu je Stelle "Datei, Zeile n".</summary>
    Preview: string;
  end;

  /// <summary>Ein Alias X = Y, der sich auflösen lässt.</summary>
  TInlineAliasTarget = record
    Name: string;
    TypeText: string;
    Kind: TSyntaxKind;
    NamePosition: TTextPosition;
  end;

  /// <summary>Was Introduce einführt: Alias Name für den Ausdruck, der an Position beginnt, mit Reichweite Scope.
  /// </summary>
  TTypeAliasRequest = record
    Position: TTextPosition;
    Name: string;
    Scope: TTypeAliasScope;
    Lookup: TTypeAliasLookup;
    /// <summary>Anfrage für den Typausdruck an APosition mit dem Aliasnamen AName, Umfang AScope und Namensauflösung
    /// ALookup.</summary>
    class function Create(const APosition: TTextPosition; const AName: string; AScope: TTypeAliasScope;
      const ALookup: TTypeAliasLookup): TTypeAliasRequest; static;
  end;

/// <summary>Schlüssel für die Gleichheit von Typausdrücken: aufgelöste Namen, Typargumente und der Text der
/// übrigen Teile ohne Groß-/Kleinschreibung und Kommentare.</summary>
function TypeKeyOf(ATree: TSyntaxTree; const AFileName: string; ANode: TSyntaxNode;
  const ALookup: TTypeAliasLookup): string;

/// <summary>Typausdrücke an APosition, für die ein Alias lohnt (Arbeit von TTypeAlias.Targets).</summary>
function AliasTargets(const AText: string; ATree: TSyntaxTree; const AFileName: string;
  const APosition: TTextPosition; const ALookup: TTypeAliasLookup): TArray<TTypeAliasTarget>;

/// <summary>Setzt AOut auf AReason; immer False.</summary>
function Fail(const AReason: string; out AOut: string): Boolean;

/// <summary>„Datei, Zeile n“ für Vorschau und Warnungen.</summary>
function Where(const AFileName: string; ALine: Integer): string;

/// <summary>Quelltext von ANode.</summary>
function NodeText(const AText: string; ANode: TSyntaxNode): string;

/// <summary>Darf ANode ein Alias werden? Nicht als ganze Typdeklaration (das ist schon einer) und nicht als offenes
/// Array eines Parameters (array of X wäre danach ein dynamisches Array).</summary>
function Allowed(ANode: TSyntaxNode): Boolean;

/// <summary>Generische Parameter der umgebenden Typen und Routinen von ANode.</summary>
function GenericParamsAround(ANode: TSyntaxNode): TArray<string>;

/// <summary>Die Namen aus AParams, die ANode als Typ nutzt, durch Komma getrennt.</summary>
function UsedParams(ANode: TSyntaxNode; const AParams: TArray<string>): string;

/// <summary>Abschnitt (interface, implementation) bzw. Wurzel, in dem ANode steht.</summary>
function SectionOf(ANode: TSyntaxNode): TSyntaxNode;

/// <summary>Steht ANode im interface-Teil?</summary>
function InInterface(ANode: TSyntaxNode): Boolean;

/// <summary>Typnamen in ANode (auch in Typargumenten und Elementen).</summary>
function NamesIn(ANode: TSyntaxNode): TArray<TSyntaxNode>;

type
  TFileChange = record
    FileName: string;
    Text: string;
    Tree: TSyntaxTree;
    Edits: TArray<TTextEdit>;
  end;

/// <summary>Prüft, dass jede Datei nach den Änderungen so fehlerfrei parst wie vorher, und baut das Ergebnis.
/// </summary>
function Finish(const AChanges: TArray<TFileChange>; var AResult: TTypeAliasResult; out AReason: string): Boolean;

/// <summary>Ersetzt den Bereich AStart..AStop durch AText.</summary>
function Edit(const ALines: TLineTable; AStart, AStop: Integer; const AText: string): TTextEdit;

/// <summary>Änderung an der Datei ASource, noch ohne Edits.</summary>
function FileChange(const ASource: TTypeAliasSource): TFileChange;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Text.Names,
  Editing.Internals.TypeAlias.Texts,
  Editing.Internals.TypeAlias.Names;

function Fail(const AReason: string; out AOut: string): Boolean;
begin
  AOut := AReason;
  Result := False;
end;

function Where(const AFileName: string; ALine: Integer): string;
begin
  Result := cTexts[TEditingTypeAliasText.Line].Fmt([ExtractFileName(AFileName), ALine + 1]);
end;

function NodeText(const AText: string; ANode: TSyntaxNode): string;
begin
  Result := Copy(AText, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
end;

function Allowed(ANode: TSyntaxNode): Boolean;
var
  mParent: TSyntaxNode;
begin
  mParent := ANode.Parent;
  Result := (mParent <> nil) and (mParent.Kind <> TSyntaxKind.TypeDecl) and
    not ((ANode.Kind = TSyntaxKind.ArrayType) and (mParent.Kind = TSyntaxKind.Parameter));
  if Result and not TTypeAliasNames.IsTypeNode(mParent) and (mParent.Kind <> TSyntaxKind.GenericArgs) then
  begin
    Result := mParent.Kind in TTypeAliasNames.cDeclarationContexts;
  end;
end;

function GenericParamsAround(ANode: TSyntaxNode): TArray<string>;
var
  mCurrent, mParams: TSyntaxNode;
  mIndex: Integer;
begin
  Result := nil;
  mCurrent := ANode.Parent;
  while mCurrent <> nil do
  begin
    mParams := nil;
    if mCurrent.Kind in [TSyntaxKind.TypeDecl, TSyntaxKind.RoutineHeader] then
    begin
      mParams := mCurrent.FindChild(TSyntaxKind.GenericParams);
    end;
    if (mParams = nil) and (mCurrent.Kind = TSyntaxKind.RoutineDecl) and
      (mCurrent.FindChild(TSyntaxKind.RoutineHeader) <> nil) then
    begin
      mParams := mCurrent.FindChild(TSyntaxKind.RoutineHeader).FindChild(TSyntaxKind.GenericParams);
    end;
    if mParams <> nil then
    begin
      for mIndex := 0 to mParams.ChildCount - 1 do
      begin
        Result := Result + [mParams[mIndex].Name];
      end;
    end;
    mCurrent := mCurrent.Parent;
  end;
end;

function UsedParams(ANode: TSyntaxNode; const AParams: TArray<string>): string;
var
  mUsed: TArray<string>;
  mName: string;
begin
  Result := '';
  if AParams = nil then
  begin
    Exit;
  end;
  mUsed := nil;
  ANode.Walk(
    function(AChild: TSyntaxNode): Boolean
    begin
      if (AChild.Kind = TSyntaxKind.TypeReference) and (Pos('.', AChild.Name) = 0) and
        (IndexText(AChild.Name, AParams) >= 0) and (IndexText(AChild.Name, mUsed) < 0) then
      begin
        mUsed := mUsed + [AChild.Name];
      end;
      Result := True;
    end);
  for mName in mUsed do
  begin
    if Result = '' then
    begin
      Result := mName;
    end
    else
    begin
      Result := Result + ', ' + mName;
    end;
  end;
end;

function SectionOf(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := ANode;
  while (Result.Parent <> nil) and not (Result.Kind in [TSyntaxKind.InterfaceSection,
    TSyntaxKind.ImplementationSection]) do
  begin
    Result := Result.Parent;
  end;
end;

function InInterface(ANode: TSyntaxNode): Boolean;
begin
  Result := SectionOf(ANode).Kind = TSyntaxKind.InterfaceSection;
end;

function NamesIn(ANode: TSyntaxNode): TArray<TSyntaxNode>;
var
  mNames: TArray<TSyntaxNode>;
begin
  mNames := nil;
  ANode.Walk(
    function(AChild: TSyntaxNode): Boolean
    begin
      if AChild.Kind = TSyntaxKind.TypeReference then
      begin
        mNames := mNames + [AChild];
      end;
      Result := True;
    end);
  Result := mNames;
end;

function Finish(const AChanges: TArray<TFileChange>; var AResult: TTypeAliasResult; out AReason: string): Boolean;
var
  mChange: TFileChange;
  mItem: TTypeAliasFileEdits;
  mDiagnostic: TSyntaxDiagnostic;
begin
  for mChange in AChanges do
  begin
    if mChange.Edits = nil then
    begin
      Continue;
    end;
    // Vorher und nachher aus allen Zweigen (#3136): der Baum der eigenen Datei ist der aktive.
    if TSyntaxTreeCache.MoreErrors(mChange.Text, TTextChanges.Apply(mChange.Text, mChange.Edits), mDiagnostic) then
    begin
      Exit(Fail(cTexts[TEditingTypeAliasText.AfterTheChangeNoLonger].Fmt([ExtractFileName(mChange.FileName),
        mDiagnostic.StartPos.Line + 1, mDiagnostic.Message]), AReason));
    end;
    mItem.FileName := mChange.FileName;
    mItem.Edits := mChange.Edits;
    AResult.Files := AResult.Files + [mItem];
  end;
  Result := True;
end;

function Edit(const ALines: TLineTable; AStart, AStop: Integer; const AText: string): TTextEdit;
begin
  Result := TTextEdit.Create(TTextRange.Create(ALines.PositionAt(AStart), ALines.PositionAt(AStop)), AText);
end;

function FileChange(const ASource: TTypeAliasSource): TFileChange;
begin
  Result := Default(TFileChange);
  Result.FileName := ASource.FileName;
  Result.Text := ASource.Text;
  Result.Tree := ASource.Tree;
end;

{ TTypeAliasLookup }

class function TTypeAliasLookup.FromTree: TTypeAliasLookup;
begin
  Result.Key :=
    function(ATree: TSyntaxTree; const AFileName: string; ANode: TSyntaxNode): string
    begin
      Result := '';
    end;
  Result.NameTaken :=
    function(ATree: TSyntaxTree; const AFileName, AName: string; AOffset: Integer): Boolean
    var
      Taken: Boolean;
    begin
      Taken := False;
      ATree.Root.Walk(
        function(ANode: TSyntaxNode): Boolean
        begin
          if (ANode.Kind in [TSyntaxKind.TypeDecl, TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl,
            TSyntaxKind.RoutineDecl, TSyntaxKind.Field, TSyntaxKind.PropertyDecl]) and
            SameText(TTextNames.LastPart(ANode.Name), AName) then
          begin
            Taken := True;
          end;
          Result := not Taken;
        end);
      Result := Taken;
    end;
  Result.UnitOf :=
    function(ATree: TSyntaxTree; const AFileName: string; ANode: TSyntaxNode; out AImplementation: Boolean): string
    begin
      AImplementation := False;
      Result := '';
    end;
end;

{ TTypeAliasRequest }

class function TTypeAliasRequest.Create(const APosition: TTextPosition; const AName: string;
  AScope: TTypeAliasScope; const ALookup: TTypeAliasLookup): TTypeAliasRequest;
begin
  Result.Position := APosition;
  Result.Name := AName;
  Result.Scope := AScope;
  Result.Lookup := ALookup;
end;

/// <summary>Lohnt ein Alias für ANode?</summary>
function Worth(ANode: TSyntaxNode): Boolean;
begin
  case ANode.Kind of
    TSyntaxKind.TypeReference:
      Result := ANode.FindChild(TSyntaxKind.GenericArgs) <> nil;
    TSyntaxKind.ArrayType, TSyntaxKind.SetType, TSyntaxKind.ProcedureType:
      Result := True;
  else
    Result := False;
  end;
end;

/// <summary>Gehört ANode zu einem Typausdruck: Typ, Typargumente oder Parameter eines prozeduralen Typs?</summary>
function InTypeChain(ANode: TSyntaxNode): Boolean;
begin
  case ANode.Kind of
    TSyntaxKind.GenericArgs:
      Result := True;
    TSyntaxKind.Parameters:
      Result := (ANode.Parent <> nil) and (ANode.Parent.Kind = TSyntaxKind.ProcedureType);
    TSyntaxKind.Parameter:
      Result := (ANode.Parent <> nil) and InTypeChain(ANode.Parent);
  else
    Result := ANode.Kind in TTypeAliasNames.cTypeKinds;
  end;
end;

/// <summary>Schlüssel eines Typnamens mit seinen Typargumenten.</summary>
function ReferenceKey(ATree: TSyntaxTree; const AFileName: string; ANode: TSyntaxNode;
  const ALookup: TTypeAliasLookup): string;
var
  mArgs: TSyntaxNode;
  mIndex: Integer;
  mName: string;
  mParts: TArray<string>;
begin
  mName := '';
  if Assigned(ALookup.Key) then
  begin
    mName := ALookup.Key(ATree, AFileName, ANode);
  end;
  if mName = '' then
  begin
    mName := TTextNames.LastPart(ANode.Name);
  end;
  Result := LowerCase(mName);
  mArgs := ANode.FindChild(TSyntaxKind.GenericArgs);
  if mArgs <> nil then
  begin
    mParts := nil;
    for mIndex := 0 to mArgs.ChildCount - 1 do
    begin
      mParts := mParts + [TypeKeyOf(ATree, AFileName, mArgs[mIndex], ALookup)];
    end;
    Result := Result + '<' + string.Join(',', mParts) + '>';
  end;
end;

/// <summary>Äußerste Typnamen unter ANode (ohne ANode selbst).</summary>
function InnerReferences(ANode: TSyntaxNode): TArray<TSyntaxNode>;
var
  mInner: TArray<TSyntaxNode>;
begin
  mInner := nil;
  ANode.Walk(
    function(AChild: TSyntaxNode): Boolean
    begin
      Result := True;
      if (AChild <> ANode) and (AChild.Kind = TSyntaxKind.TypeReference) then
      begin
        mInner := mInner + [AChild];
        Result := False;
      end;
    end);
  Result := mInner;
end;

/// <summary>Letzter Knoten aus ANodes, der AOffset enthält; nil ohne.</summary>
function NodeCovering(const ANodes: TArray<TSyntaxNode>; AOffset: Integer): TSyntaxNode;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(ANodes) do
  begin
    if (AOffset >= ANodes[mIndex].StartOffset) and (AOffset < ANodes[mIndex].EndOffset) then
    begin
      Result := ANodes[mIndex];
    end;
  end;
end;

/// <summary>Zählt AToken zum Schlüssel von ANode: in ANode, hinter ASkip und kein Kommentar?</summary>
function InKeyRange(const AToken: TPascalToken; ANode: TSyntaxNode; ASkip: Integer): Boolean;
begin
  Result := (AToken.Offset >= ANode.StartOffset) and (AToken.Offset < ANode.EndOffset) and
    (AToken.Offset >= ASkip) and (AToken.Kind <> TPascalTokenKind.Comment);
end;

/// <summary>Schlüssel übriger Ausdrücke: Text ohne Kommentare, Typnamen darin über ihren Schlüssel.</summary>
function ExpressionKey(ATree: TSyntaxTree; const AFileName: string; ANode: TSyntaxNode;
  const ALookup: TTypeAliasLookup): string;
var
  mInner: TArray<TSyntaxNode>;
  mParts: TArray<string>;
  mIndex, mSkip: Integer;
  mToken: TPascalToken;
  mChild: TSyntaxNode;
begin
  mInner := InnerReferences(ANode);
  mParts := nil;
  mSkip := -1;
  for mIndex := ATree.FirstTokenFrom(ANode.StartOffset) to High(ATree.Tokens) do
  begin
    mToken := ATree.Tokens[mIndex];
    if not InKeyRange(mToken, ANode, mSkip) then
    begin
      Continue;
    end;
    mChild := NodeCovering(mInner, mToken.Offset);
    if mChild <> nil then
    begin
      mParts := mParts + [TypeKeyOf(ATree, AFileName, mChild, ALookup)];
      mSkip := mChild.EndOffset;
    end
    else
    begin
      mParts := mParts + [LowerCase(mToken.Text)];
    end;
  end;
  Result := string.Join(' ', mParts);
end;

function TypeKeyOf(ATree: TSyntaxTree; const AFileName: string; ANode: TSyntaxNode;
  const ALookup: TTypeAliasLookup): string;
begin
  if ANode.Kind = TSyntaxKind.TypeReference then
  begin
    Result := ReferenceKey(ATree, AFileName, ANode, ALookup);
  end
  else
  begin
    Result := ExpressionKey(ATree, AFileName, ANode, ALookup);
  end;
end;

/// <summary>Freier Name ab ABase: ABase, ABase2, ABase3 …</summary>
function FreeName(ATree: TSyntaxTree; const AFileName, ABase: string; AOffset: Integer;
  const ALookup: TTypeAliasLookup): string;
var
  mNumber: Integer;
begin
  Result := ABase;
  mNumber := 1;
  while Assigned(ALookup.NameTaken) and ALookup.NameTaken(ATree, AFileName, Result, AOffset) and (mNumber < 50) do
  begin
    Inc(mNumber);
    Result := ABase + IntToStr(mNumber);
  end;
end;

function MakeTarget(const AText: string; ATree: TSyntaxTree; const AFileName: string; ANode: TSyntaxNode;
  const ALookup: TTypeAliasLookup): TTypeAliasTarget;
begin
  Result := Default(TTypeAliasTarget);
  Result.StartOffset := ANode.StartOffset;
  Result.EndOffset := ANode.EndOffset;
  Result.Range := TTextRange.Create(ANode.StartPos, ANode.EndPos);
  Result.TypeText := NodeText(AText, ANode);
  Result.Kind := ANode.Kind;
  Result.OpenParams := UsedParams(ANode, GenericParamsAround(ANode));
  Result.Suggestion := FreeName(ATree, AFileName, TTypeAliasNames.Suggest(ANode), ANode.StartOffset, ALookup);
end;

function AliasTargets(const AText: string; ATree: TSyntaxTree; const AFileName: string;
  const APosition: TTextPosition; const ALookup: TTypeAliasLookup): TArray<TTypeAliasTarget>;
var
  mLines: TLineTable;
  mNode, mOuter, mInner: TSyntaxNode;
begin
  Result := nil;
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit;
  end;
  mLines := TLineTable.Build(AText);
  mNode := TSyntaxNodes.DeepestAt(ATree.Root, mLines.OffsetAt(APosition));
  mOuter := nil;
  mInner := nil;
  while (mNode <> nil) and InTypeChain(mNode) do
  begin
    if (mNode.Kind in TTypeAliasNames.cTypeKinds) and Worth(mNode) and Allowed(mNode) then
    begin
      if mInner = nil then
      begin
        mInner := mNode;
      end;
      mOuter := mNode;
    end;
    mNode := mNode.Parent;
  end;
  if mOuter = nil then
  begin
    Exit;
  end;
  Result := [MakeTarget(AText, ATree, AFileName, mOuter, ALookup)];
  if mInner <> mOuter then
  begin
    Result := Result + [MakeTarget(AText, ATree, AFileName, mInner, ALookup)];
  end;
end;

end.
