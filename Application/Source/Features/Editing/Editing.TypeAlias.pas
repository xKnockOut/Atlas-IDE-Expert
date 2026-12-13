unit Editing.TypeAlias;

// Typ-Alias einführen und auflösen (#681):
//   - Targets: Typausdrücke an einer Stelle, für die ein Alias lohnt
//     (generische Typen mit Argumenten, Arrays, Mengen, Methodenreferenzen
//     und prozedurale Typen), der äußere zuerst; mit Namensvorschlag aus
//     dem Zusammenhang (Feld FGroups mit TList<TKunde> -> TKundeGroups).
//     Offene generische Parameter (TList<T> in TBox<T>) ergeben keinen
//     Alias, Delphi kennt keine generischen Aliase; OpenParams nennt sie.
//   - Introduce: schreibt "TName = Ausdruck;" in den type-Abschnitt vor der
//     ersten Verwendung (bei Bedarf mit Vorwärtsdeklaration der eigenen
//     Klasse), im Projekt immer in den interface-Teil, und ersetzt die
//     Stelle, alle gleichen Ausdrücke der Unit oder des Projekts. Gleich
//     heißt: gleiche aufgelöste Typen (TTypeAliasLookup.Key), nicht gleicher
//     Text. Andere Units nur, wenn sie die Unit einbinden.
//   - InlineAlias: ersetzt die Verwendungen eines Alias X = Y durch Y und
//     entfernt ihn, wenn keine bleibt. Ohne Typnamen (Array, Menge,
//     prozeduraler Typ) nur dort, wo Delphi einen Typausdruck annimmt
//     (Feld, Variable, Konstante, Typdeklaration, Element eines Arrays);
//     Parameter, Ergebnisse, Properties, Typargumente und Ausdrücke behalten
//     den Alias. X = type Y ist ein eigener Typ und wird nicht aufgelöst.
// Atlas schreibt immer die zuweisungsverträgliche Form X = Y.

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Editing.SourceFiles;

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
    class function Create(const APosition: TTextPosition; const AName: string; AScope: TTypeAliasScope;
      const ALookup: TTypeAliasLookup): TTypeAliasRequest; static;
  end;

  TTypeAlias = class
  public
    class function IntroduceTitle: string; static;
    class function HereTitle: string; static;
    class function UnitTitle: string; static;
    class function ProjectTitle: string; static;
    class function InlineTitle: string; static;
    /// <summary>Grund bei offenen generischen Parametern (%s: die Parameter).</summary>
    class function OpenParamsReason: string; static;
    class function CompatibilityNote: string; static;
    /// <summary>Typausdrücke an APosition, für die ein Alias lohnt: der äußere zuerst, dann der innerste, wenn
    /// er ein anderer ist. Leer ohne Treffer.</summary>
    class function Targets(const AText: string; ATree: TSyntaxTree; const AFileName: string;
      const APosition: TTextPosition; const ALookup: TTypeAliasLookup): TArray<TTypeAliasTarget>; static;
    /// <summary>Schlüssel für die Gleichheit von Typausdrücken: aufgelöste Namen, Typargumente und der Text der
    /// übrigen Teile ohne Groß-/Kleinschreibung und Kommentare.</summary>
    class function KeyOf(ATree: TSyntaxTree; const AFileName: string; ANode: TSyntaxNode;
      const ALookup: TTypeAliasLookup): string; static;
    /// <summary>Alias ARequest.Name für den Ausdruck, der an ARequest.Position beginnt (aus Targets), in
    /// ADeclaring; im Projekt auch gleiche Ausdrücke in AOthers. False mit Grund, wenn es nicht geht.</summary>
    class function Introduce(const ADeclaring: TTypeAliasSource; const AOthers: TArray<TTypeAliasSource>;
      const ARequest: TTypeAliasRequest; out AResult: TTypeAliasResult; out AReason: string): Boolean; static;
    /// <summary>Alias X = Y, dessen Name in der Deklaration APosition enthält.</summary>
    class function InlineTarget(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
      out ATarget: TInlineAliasTarget; out AReason: string): Boolean; static;
    /// <summary>Löst den Alias an APosition (Name in der Deklaration in ADeclaring) auf; die Verwendungen stehen in
    /// den Offsets von ADeclaring und AOthers.</summary>
    class function InlineAlias(const ADeclaring: TTypeAliasSource; const AOthers: TArray<TTypeAliasSource>;
      const APosition: TTextPosition; const ALookup: TTypeAliasLookup; out AResult: TTypeAliasResult;
      out AReason: string): Boolean; static;
    /// <summary>Name der Reichweite für Befehlsargumente und Einstellungen: here, unit, project.</summary>
    class function ScopeName(AScope: TTypeAliasScope): string; static;
    class function ScopeOf(const AName: string; out AScope: TTypeAliasScope): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.Contract,
  Editing.TypeAlias.Texts,
  Editing.TypeAlias.Names,
  Editing.TypeAlias.Shared,
  Editing.TypeAlias.Introduction,
  Editing.TypeAlias.Inlining,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Text.Names;

{ TTypeAlias }

class function TTypeAlias.IntroduceTitle: string;
begin
  Result := cTexts[TEditingTypeAliasText.IntroduceTypeAlias].Text;
end;

class function TTypeAlias.HereTitle: string;
begin
  Result := cTexts[TEditingTypeAliasText.IntroduceTypeAliasThisPlace].Text;
end;

class function TTypeAlias.UnitTitle: string;
begin
  Result := cTexts[TEditingTypeAliasText.IntroduceTypeAliasInThe].Text;
end;

class function TTypeAlias.ProjectTitle: string;
begin
  Result := cTexts[TEditingTypeAliasText.IntroduceTypeAliasInThe2].Text;
end;

class function TTypeAlias.InlineTitle: string;
begin
  Result := cTexts[TEditingTypeAliasText.ResolveAlias].Text;
end;

class function TTypeAlias.OpenParamsReason: string;
begin
  Result := cTexts[TEditingTypeAliasText.NoTypeAliasTheExpression].Text;
end;

class function TTypeAlias.CompatibilityNote: string;
begin
  Result := cTexts[TEditingTypeAliasText.AtlasWritesXYAssignment].Text;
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

{ TTypeAlias }

class function TTypeAlias.ScopeName(AScope: TTypeAliasScope): string;
begin
  case AScope of
    TTypeAliasScope.Here:
      Result := 'here';
    TTypeAliasScope.Project:
      Result := 'project';
  else
    Result := 'unit';
  end;
end;

class function TTypeAlias.ScopeOf(const AName: string; out AScope: TTypeAliasScope): Boolean;
begin
  Result := True;
  if SameText(AName, 'here') then
  begin
    AScope := TTypeAliasScope.Here;
  end
  else if SameText(AName, 'unit') then
  begin
    AScope := TTypeAliasScope.InUnit;
  end
  else if SameText(AName, 'project') then
  begin
    AScope := TTypeAliasScope.Project;
  end
  else
  begin
    AScope := TTypeAliasScope.InUnit;
    Result := False;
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
      mParts := mParts + [TTypeAlias.KeyOf(ATree, AFileName, mArgs[mIndex], ALookup)];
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
      mParts := mParts + [TTypeAlias.KeyOf(ATree, AFileName, mChild, ALookup)];
      mSkip := mChild.EndOffset;
    end
    else
    begin
      mParts := mParts + [LowerCase(mToken.Text)];
    end;
  end;
  Result := string.Join(' ', mParts);
end;

class function TTypeAlias.KeyOf(ATree: TSyntaxTree; const AFileName: string; ANode: TSyntaxNode;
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

class function TTypeAlias.Targets(const AText: string; ATree: TSyntaxTree; const AFileName: string;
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

class function TTypeAlias.Introduce(const ADeclaring: TTypeAliasSource; const AOthers: TArray<TTypeAliasSource>;
  const ARequest: TTypeAliasRequest; out AResult: TTypeAliasResult; out AReason: string): Boolean;
begin
  Result := IntroduceCore(ADeclaring, AOthers, ARequest, AResult, AReason);
end;

class function TTypeAlias.InlineTarget(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
  out ATarget: TInlineAliasTarget; out AReason: string): Boolean;
begin
  Result := InlineTargetCore(AText, ATree, APosition, ATarget, AReason);
end;

class function TTypeAlias.InlineAlias(const ADeclaring: TTypeAliasSource; const AOthers: TArray<TTypeAliasSource>;
  const APosition: TTextPosition; const ALookup: TTypeAliasLookup; out AResult: TTypeAliasResult;
  out AReason: string): Boolean;
begin
  Result := InlineAliasCore(ADeclaring, AOthers, APosition, ALookup, AResult, AReason);
end;

end.
