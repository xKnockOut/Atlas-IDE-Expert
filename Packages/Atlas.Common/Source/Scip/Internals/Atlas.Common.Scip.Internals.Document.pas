/// <summary>Vorkommen einer Unit für den SCIP-Export.</summary>
/// <remarks>
/// Framework-Feature Scip (#3959): Jeder Bezeichner der Datei wird wie bei find_references über die Namensauflösung
/// seinem Ziel zugeordnet (TReferences.Targets); steht das Ziel im Index, bekommt das Vorkommen dessen globalen
/// Symbolnamen (TScipTargets), sonst (Parameter, lokale Variablen) ein lokales Symbol des Dokuments. Am Ziel selbst
/// trägt es die Rolle Definition, sonst die Art des Zugriffs (schreibend, lesend). Typparameter (TScipTypeParameters)
/// und Unit-Namen (TScipUnitNames) kommen aus dem Baum dazu. Self ist wie bei find_references kein Vorkommen der
/// Klasse, zu der es auflöst. Gelesen werden wie bei find_references alle Zweige der bedingten Übersetzung;
/// Deklarationen inaktiver Zweige benennt TScipDeclarations. Result ist am Schlüsselwort seiner Funktion definiert,
/// weil der Name dahinter schon die Funktion selbst definiert.</remarks>
unit Atlas.Common.Scip.Internals.Document;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.FlowSignatures,
  Atlas.Common.Semantics.Definitions,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Scip.Contract,
  Atlas.Common.Scip.Internals.Declarations,
  Atlas.Common.Scip.Internals.Targets,
  Atlas.Common.Scip.Internals.TypeParameters,
  Atlas.Common.Scip.Internals.UnitNames;

type
  /// <summary>Ein Dokument im Aufbau: Vorkommen, dazu die Symbolinformationen, die nicht im Index stehen.</summary>
  TScipDocumentRun = class
  private
    FTargets: TScipTargets;
    FTable: TScipUnitTargets;
    FResolver: TNameResolver;
    FIndex: ISymbolIndex;
    FTree: TSyntaxTree;
    FFileName: string;
    FLookup: TFlowSignatureLookup;
    FDeclarations: TScipDeclarations;
    FTypeParameters: TScipTypeParameters;
    FUnits: TScipUnitNames;
    /// <summary>Nummern der lokalen Symbole nach Anfang ihres Namens (TScipPaths.PositionKey).</summary>
    FLocals: TDictionary<Int64, Integer>;
    /// <summary>Symbolinformation der lokalen Symbole in der Reihenfolge ihrer Nummern.</summary>
    FLocalInfos: TList<TScipSymbolInformation>;
    FOccurrences: TList<TScipOccurrence>;
    /// <summary>Hält FResolver den Baum?</summary>
    FPinned: Boolean;
    /// <summary>Ziele des Bezeichners ATokenIndex; leer, wenn nichts auflöst.</summary>
    function TargetsAt(ATokenIndex: Integer): TArray<TDefinitionTarget>;
    /// <summary>Lokales Symbol zum Namen an APosition in dieser Datei; beim ersten Mal mit Symbolinformation.
    /// </summary>
    function LocalSymbol(const APosition: TTextPosition; const AName: string): string;
    /// <summary>Globales Ziel zu ADefinition: im Index oder in einem inaktiven Zweig dieser Datei.</summary>
    function FindGlobal(const ADefinition: TDefinitionTarget; out ATarget: TScipTarget): Boolean;
    /// <summary>Rollen des Bezeichners ATokenIndex mit dem Ziel ADefinition; ATarget: dessen globales Ziel, leer bei
    /// lokalen Namen.</summary>
    function RolesOf(ATokenIndex: Integer; const ADefinition: TDefinitionTarget;
      const ATarget: TScipTarget): Integer;
    /// <summary>Vorkommen von AFirst bis ALast mit dem Symbol ASymbol und den Rollen ARoles.</summary>
    procedure Add(AFirst, ALast: Integer; const ASymbol: string; ARoles: Integer);
    /// <summary>Ist der Bezeichner ATokenIndex das eingebaute Self, das zum Typ ATarget auflöst?</summary>
    function IsBuiltinSelf(ATokenIndex: Integer; const ATarget: TScipTarget): Boolean;
    /// <summary>Letztes Token des Unit-Namens, der an ATokenIndex beginnt und auf ADefinition zeigt: Die Teile von
    /// Firma.Kern sind ein Vorkommen.</summary>
    function UnitNameEnd(ATokenIndex: Integer; const ADefinition: TDefinitionTarget): Integer;
    /// <summary>Vorkommen für den Bezeichner ATokenIndex, wenn er auflöst; Ergebnis: letztes Token des Vorkommens,
    /// sonst ATokenIndex.</summary>
    function AddToken(ATokenIndex: Integer): Integer;
    /// <summary>Trägt je lokalem Result die Definition am Schlüsselwort seines Funktionskopfs ein.</summary>
    procedure AddResultDefinitions;
  public
    /// <summary>Dokument der Unit von ATable mit dem Baum ATree; alle Teile gehören dem Aufrufer.</summary>
    constructor Create(ATargets: TScipTargets; ATable: TScipUnitTargets; AResolver: TNameResolver;
      const AIndex: ISymbolIndex; ATree: TSyntaxTree);
    destructor Destroy; override;
    /// <summary>Vorkommen aller Bezeichner der Datei in Quelltextreihenfolge.</summary>
    function Occurrences: TArray<TScipOccurrence>;
    /// <summary>Symbolinformation der Unit; vorn im Dokument.</summary>
    function UnitInformation: TScipSymbolInformation;
    /// <summary>Symbolinformationen der inaktiven Deklarationen, Typparameter und lokalen Symbole aus Occurrences.
    /// </summary>
    function Informations: TArray<TScipSymbolInformation>;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Defaults,
  Atlas.Text.PathKeys,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Index.Accesses,
  Atlas.Common.Semantics.References,
  Atlas.Common.Semantics.ResolvedSignatures,
  Atlas.Common.Scip.Internals.Symbols;

constructor TScipDocumentRun.Create(ATargets: TScipTargets; ATable: TScipUnitTargets; AResolver: TNameResolver;
  const AIndex: ISymbolIndex; ATree: TSyntaxTree);
begin
  inherited Create;
  FTargets := ATargets;
  FTable := ATable;
  FResolver := AResolver;
  FIndex := AIndex;
  FTree := ATree;
  FFileName := ATable.UnitIndex.FileName;
  FLocals := TDictionary<Int64, Integer>.Create;
  FLocalInfos := TList<TScipSymbolInformation>.Create;
  FOccurrences := TList<TScipOccurrence>.Create;
  // Den Baum einmal auswerten statt je Bezeichner (wie HitsInTree der Referenzsuche).
  FResolver.PinTree(FTree, FFileName);
  FPinned := True;
  FDeclarations := TScipDeclarations.Create(ATable, FResolver.ExtractedUnit(FTree, FFileName));
  FTypeParameters := TScipTypeParameters.Create(ATree, FDeclarations);
  FUnits := TScipUnitNames.Create(ATree, ATargets, AResolver, ATable.UnitIndex);
end;

destructor TScipDocumentRun.Destroy;
begin
  if FPinned then
  begin
    FResolver.UnpinTree;
  end;
  FUnits.Free;
  FTypeParameters.Free;
  FDeclarations.Free;
  FOccurrences.Free;
  FLocalInfos.Free;
  FLocals.Free;
  inherited;
end;

function TScipDocumentRun.TargetsAt(ATokenIndex: Integer): TArray<TDefinitionTarget>;
begin
  Result := TReferences.Targets(FResolver, FIndex, FTree, FFileName, FTree.Tokens[ATokenIndex].StartPos);
end;

function TScipDocumentRun.LocalSymbol(const APosition: TTextPosition; const AName: string): string;
var
  mId: Integer;
  mInfo: TScipSymbolInformation;
begin
  if not FLocals.TryGetValue(TScipPaths.PositionKey(APosition), mId) then
  begin
    mId := FLocals.Count;
    FLocals.Add(TScipPaths.PositionKey(APosition), mId);
    // scip lint verlangt auch für lokale Symbole eine Symbolinformation; die Art kennt der Index nicht.
    mInfo := Default(TScipSymbolInformation);
    mInfo.Symbol := TScipSymbols.Local(mId);
    mInfo.DisplayName := AName;
    FLocalInfos.Add(mInfo);
  end;
  Result := TScipSymbols.Local(mId);
end;

function TScipDocumentRun.FindGlobal(const ADefinition: TDefinitionTarget; out ATarget: TScipTarget): Boolean;
begin
  Result := FTargets.Find(FTable, ADefinition, ATarget) or (TPathKeys.Same(ADefinition.FileName, FFileName) and
    FDeclarations.Find(ADefinition.SelectionRange.StartPos, ADefinition.Container, ATarget));
end;

function TScipDocumentRun.RolesOf(ATokenIndex: Integer; const ADefinition: TDefinitionTarget;
  const ATarget: TScipTarget): Integer;
var
  mAccess: TIndexAccess;
begin
  // Ein Rumpf, dessen Deklaration in einer Include-Datei steht, zeigt auf sich selbst und ist trotzdem Verwendung.
  if ((ATarget.Symbol = '') or ATarget.IsDeclaration) and
    (ADefinition.SelectionRange.StartPos = FTree.Tokens[ATokenIndex].StartPos) and
    TPathKeys.Same(ADefinition.FileName, FFileName) then
  begin
    Exit(cScipRoleDefinition);
  end;
  // Art wie in find_references: aus dem Baum, verfeinert nach der Art des Ziels.
  mAccess := TIndexAccesses.At(FTree, ATokenIndex, FLookup);
  if ATarget.Symbol <> '' then
  begin
    mAccess := TIndexAccesses.Refined(mAccess, ATarget.Kind);
  end;
  case mAccess of
    TIndexAccess.Write:
      Result := cScipRoleWriteAccess;
    TIndexAccess.Read:
      Result := cScipRoleReadAccess;
  else
    Result := 0;
  end;
end;

procedure TScipDocumentRun.Add(AFirst, ALast: Integer; const ASymbol: string; ARoles: Integer);
var
  mOccurrence: TScipOccurrence;
begin
  mOccurrence.Range := TTextRange.Create(FTree.Tokens[AFirst].StartPos, FTree.Tokens[ALast].EndPos);
  mOccurrence.Symbol := ASymbol;
  mOccurrence.Roles := ARoles;
  FOccurrences.Add(mOccurrence);
end;

function TScipDocumentRun.UnitNameEnd(ATokenIndex: Integer; const ADefinition: TDefinitionTarget): Integer;
var
  mNext: Integer;
  mTargets: TArray<TDefinitionTarget>;
begin
  Result := ATokenIndex;
  mNext := FUnits.PartAfter(Result);
  while mNext >= 0 do
  begin
    mTargets := TargetsAt(mNext);
    if (mTargets = nil) or not mTargets[0].IsWholeUnit or not SameText(mTargets[0].UnitName, ADefinition.UnitName) then
    begin
      Break;
    end;
    Result := mNext;
    mNext := FUnits.PartAfter(Result);
  end;
end;

function TScipDocumentRun.IsBuiltinSelf(ATokenIndex: Integer; const ATarget: TScipTarget): Boolean;
const
  cSelf = 'Self';
begin
  Result := SameText(FTree.Tokens[ATokenIndex].Text, cSelf) and not SameText(ATarget.Name, cSelf);
end;

function TScipDocumentRun.AddToken(ATokenIndex: Integer): Integer;
var
  mTargets: TArray<TDefinitionTarget>;
  mTarget: TScipTarget;
  mOccurrence: TScipOccurrence;
  mSymbol: string;
  mDefinition: Boolean;
begin
  Result := ATokenIndex;
  // Deklarationen und Rümpfe kennt die Tabelle selbst. Die Namensauflösung fände zum Rumpf eines Klassenoperators
  // den ersten mit denselben Parametern, auch wenn er ein anderes Ergebnis hat.
  if FDeclarations.Find(FTree.Tokens[ATokenIndex].StartPos, '', mTarget) then
  begin
    Add(ATokenIndex, ATokenIndex, mTarget.Symbol, cScipRoleDefinition * Ord(mTarget.IsDeclaration));
    Exit;
  end;
  mTargets := TargetsAt(ATokenIndex);
  if FTypeParameters.SymbolAt(ATokenIndex, mTargets, mSymbol, mDefinition) then
  begin
    Add(ATokenIndex, ATokenIndex, mSymbol, cScipRoleDefinition * Ord(mDefinition));
  end
  else if mTargets = nil then
  begin
    if FUnits.UnknownAt(ATokenIndex, mOccurrence, Result) then
    begin
      FOccurrences.Add(mOccurrence);
    end
    else
    begin
      Result := ATokenIndex;
    end;
  end
  else if mTargets[0].IsWholeUnit then
  begin
    Result := UnitNameEnd(ATokenIndex, mTargets[0]);
    // Ohne Punkt dahinter ist es ein anderer Name, den die Auflösung nicht kennt (Parameter eines Prozedurtyps).
    if FUnits.IsQualifier(Result) then
    begin
      Add(ATokenIndex, Result, FTargets.OfUnit(mTargets[0].FileName, mTargets[0].UnitName), 0);
    end
    else
    begin
      Result := ATokenIndex;
    end;
  end
  else if FindGlobal(mTargets[0], mTarget) then
  begin
    if not IsBuiltinSelf(ATokenIndex, mTarget) then
    begin
      Add(ATokenIndex, ATokenIndex, mTarget.Symbol, RolesOf(ATokenIndex, mTargets[0], mTarget));
    end;
  end
  else if TPathKeys.Same(mTargets[0].FileName, FFileName) then
  begin
    // Parameter, lokale Variablen und lokale Routinen: nur im eigenen Dokument.
    mSymbol := LocalSymbol(mTargets[0].SelectionRange.StartPos, FTree.Tokens[ATokenIndex].Text);
    Add(ATokenIndex, ATokenIndex, mSymbol, RolesOf(ATokenIndex, mTargets[0], mTarget));
  end;
end;

procedure TScipDocumentRun.AddResultDefinitions;
const
  cClass = 'class';
var
  mIndex, mKeyword, mId: Integer;
begin
  for mIndex := 0 to High(FTree.Tokens) do
  begin
    if (FTree.Tokens[mIndex].Kind = TPascalTokenKind.Keyword) and
      FLocals.TryGetValue(TScipPaths.PositionKey(FTree.Tokens[mIndex].StartPos), mId) then
    begin
      mKeyword := mIndex;
      // class function: am zweiten Wort.
      if SameText(FTree.Tokens[mIndex].Text, cClass) then
      begin
        mKeyword := NextCodeAfter(FTree.Tokens, mIndex);
      end;
      Add(mKeyword, mKeyword, TScipSymbols.Local(mId), cScipRoleDefinition);
    end;
  end;
end;

function TScipDocumentRun.Occurrences: TArray<TScipOccurrence>;
var
  mIndex: Integer;
  mOccurrence: TScipOccurrence;
begin
  FOccurrences.Clear;
  FLookup := TResolvedSignatures.Lookup(FResolver, FTree, FFileName);
  try
    mIndex := 0;
    while mIndex <= High(FTree.Tokens) do
    begin
      if FTree.Tokens[mIndex].Kind = TPascalTokenKind.Identifier then
      begin
        if FUnits.EntryAt(mIndex, mOccurrence, mIndex) then
        begin
          FOccurrences.Add(mOccurrence);
        end
        else
        begin
          mIndex := AddToken(mIndex);
        end;
      end;
      Inc(mIndex);
    end;
  finally
    FLookup := nil;
  end;
  AddResultDefinitions;
  Result := FOccurrences.ToArray;
  TArray.Sort<TScipOccurrence>(Result, TComparer<TScipOccurrence>.Construct(
    function(const ALeft, ARight: TScipOccurrence): Integer
    begin
      Result := TTextPosition.Compare(ALeft.Range.StartPos, ARight.Range.StartPos);
    end));
end;

function TScipDocumentRun.UnitInformation: TScipSymbolInformation;
begin
  Result := FUnits.Information;
end;

function TScipDocumentRun.Informations: TArray<TScipSymbolInformation>;
begin
  Result := FDeclarations.Infos + FTypeParameters.Infos + FLocalInfos.ToArray;
end;

end.
