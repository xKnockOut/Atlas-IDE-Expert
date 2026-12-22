/// <summary>Symbolindex als SCIP-Dokumente: Vorkommen über die Namensauflösung, Symbole aus dem Index.</summary>
/// <remarks>
/// Platform-Feature Scip (#3959): baut je Unit des Projekts ein SCIP-Dokument. Jeder Bezeichner wird wie bei
/// find_references über die Namensauflösung seinem Ziel zugeordnet (TReferences.Targets); steht das Ziel im Index,
/// bekommt das Vorkommen dessen globalen Symbolnamen (TScipSymbols), sonst (Parameter, lokale Variablen) ein lokales
/// Symbol des Dokuments. Am Ziel selbst trägt es die Rolle Definition, sonst die Art des Zugriffs (schreibend,
/// lesend) wie in find_references. Je Symbol der Unit Signatur und Doku-Kommentar als Hover-Text, bei Typen Vorfahr
/// und Interfaces als Beziehung (Implementierung). Ziele in Bibliotheks-Units und in Units, die kein Dokument werden
/// (nicht in Files), werden externe Symbole mit Name und Art, ohne Signatur und Doku (nichts aus RTL- oder
/// VCL-Quelltexten).</remarks>
unit Atlas.Common.Scip.Export;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.References,
  Atlas.Common.Scip.Contract;

type
  /// <summary>Woraus der Export liest: Index, Namensauflösung (gehört dem Aufrufer), Dateitexte und die Wurzel, zu
  /// der Pfade relativ werden.</summary>
  TScipExportSource = record
    Index: ISymbolIndex;
    Resolver: TNameResolver;
    ReadText: TReferenceReadText;
    Root: string;
    /// <summary>Dateien, die Dokumente werden; Ziele in anderen Units sind externe Symbole.</summary>
    Files: TArray<string>;
  end;

  /// <summary>Globales Ziel eines Vorkommens: Symbolname, Art, Anzeigename und ob es extern ist (Bibliothek oder
  /// Unit ohne Dokument).</summary>
  TScipTarget = record
    Symbol: string;
    Kind: TIndexSymbolKind;
    DisplayName: string;
    IsExternal: Boolean;
  end;

  /// <summary>Ein Exportlauf; sammelt die externen Symbole über alle Dokumente.</summary>
  TScipExport = class
  private
    FSource: TScipExportSource;
    /// <summary>Globale Ziele nach Datei und Anfang des Namens (KeyOf).</summary>
    FTargets: TDictionary<string, TScipTarget>;
    /// <summary>Dateien, deren Symbole schon in FTargets stehen (Schlüssel wie FileKey).</summary>
    FFiles: TDictionary<string, Boolean>;
    /// <summary>Externe Symbole nach Symbolname.</summary>
    FExternals: TDictionary<string, TScipSymbolInformation>;
    /// <summary>Dateien, die Dokumente werden (Schlüssel wie FileKey).</summary>
    FDocumentFiles: TDictionary<string, Boolean>;
    /// <summary>Trägt die Symbole von AUnit in FTargets ein.</summary>
    procedure AddUnit(const AUnit: TUnitIndex);
    /// <summary>Trägt die Symbole der Unit zu AFileName ein, wenn der Index sie kennt (einmal je Datei).</summary>
    procedure EnsureFile(const AFileName: string);
    /// <summary>Symbolinformation von ASymbol aus AUnit mit dem Namen AName: Hover-Text und Beziehungen.</summary>
    function InformationOf(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol;
      const AName: string): TScipSymbolInformation;
    /// <summary>Symbolinformationen der Symbole von AUnit in ihrer eigenen Datei, je Name nur die erste (die
    /// Deklaration, nicht der Rumpf).</summary>
    function UnitInformation(const AUnit: TUnitIndex): TArray<TScipSymbolInformation>;
    /// <summary>Vorfahr bzw. Interface AName eines Typs aus AUnit als Beziehung; False, wenn der Index keinen Typ
    /// dieses Namens kennt.</summary>
    function AncestorOf(const AUnit: TUnitIndex; const AName: string; out ARelationship: TScipRelationship): Boolean;
    /// <summary>Globales Ziel an AFileName und APosition (Anfang des Namens der Deklaration); merkt Ziele aus
    /// Bibliotheken als externe Symbole. False, wenn dort kein Symbol des Index steht.</summary>
    function TargetAt(const AFileName: string; const APosition: TTextPosition; out ATarget: TScipTarget): Boolean;
    /// <summary>Daten des Laufs.</summary>
    property Source: TScipExportSource read FSource;
  public
    /// <summary>Export über die Daten aus ASource; Dokumente entstehen erst je Unit in Document.
    /// Bibliotheks-Units und Dateien außerhalb von ASource.Files gelten als extern.</summary>
    constructor Create(const ASource: TScipExportSource);
    destructor Destroy; override;
    /// <summary>Dokument der Unit AUnit; False, wenn ihre Datei nicht lesbar ist.</summary>
    function Document(const AUnit: TUnitIndex; out ADocument: TScipDocument): Boolean;
    /// <summary>Bibliothekssymbole, auf die die bisherigen Dokumente verweisen, nach Namen sortiert.</summary>
    function ExternalSymbols: TArray<TScipSymbolInformation>;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.FlowSignatures,
  Atlas.Common.Index.Accesses,
  Atlas.Common.Semantics.Definitions,
  Atlas.Common.Semantics.ResolvedSignatures,
  Atlas.Common.Scip.Symbols;

type
  /// <summary>Ein Dokument im Aufbau: Baum, lokale Symbole und Vorkommen.</summary>
  TScipDocumentRun = class
  private
    FExport: TScipExport;
    FFileName: string;
    FTree: TSyntaxTree;
    FLookup: TFlowSignatureLookup;
    /// <summary>Nummern der lokalen Symbole nach Anfang ihres Namens.</summary>
    FLocals: TDictionary<string, Integer>;
    /// <summary>Symbolinformation der lokalen Symbole in der Reihenfolge ihrer Nummern.</summary>
    FLocalInfos: TList<TScipSymbolInformation>;
    FOccurrences: TList<TScipOccurrence>;
    /// <summary>Anfang der ersten Deklaration der Datei; davor steht nur der Unit-Name.</summary>
    FFirstDeclaration: TTextPosition;
    /// <summary>Symbolname zum Ziel ADefinition des Bezeichners AName: global aus dem Index oder lokal in dieser
    /// Datei; AHasKind, wenn der Index die Art kennt. False für Ziele in anderen Dateien ohne Symbol und für den
    /// Unit-Namen im Kopf.</summary>
    function SymbolOf(const ADefinition: TDefinitionTarget; const AName: string; out ASymbol: string;
      out AKind: TIndexSymbolKind; out AHasKind: Boolean): Boolean;
    /// <summary>Lokales Symbol zum Namen an APosition in dieser Datei; beim ersten Mal mit Symbolinformation.
    /// </summary>
    function LocalSymbol(const APosition: TTextPosition; const AName: string): string;
    /// <summary>Rollen des Bezeichners ATokenIndex mit dem Ziel ADefinition.</summary>
    function RolesOf(ATokenIndex: Integer; const ADefinition: TDefinitionTarget; AKind: TIndexSymbolKind;
      AHasKind: Boolean): Integer;
    /// <summary>Vorkommen für den Bezeichner ATokenIndex, wenn er auflöst.</summary>
    procedure AddToken(ATokenIndex: Integer);
  public
    /// <summary>Lauf für AFileName mit dem Baum ATree; AFirstDeclaration: Anfang der ersten Deklaration.</summary>
    constructor Create(AExport: TScipExport; const AFileName: string; ATree: TSyntaxTree;
      const AFirstDeclaration: TTextPosition);
    destructor Destroy; override;
    /// <summary>Vorkommen aller Bezeichner der Datei.</summary>
    function Occurrences: TArray<TScipOccurrence>;
    /// <summary>Symbolinformation der lokalen Symbole aus Occurrences.</summary>
    function Locals: TArray<TScipSymbolInformation>;
  end;

/// <summary>Datei als Schlüssel: Schrägstriche angeglichen, Groß-/Kleinschreibung egal.</summary>
function FileKey(const AFileName: string): string;
begin
  Result := AnsiUpperCase(StringReplace(AFileName, '\', '/', [rfReplaceAll]));
end;

/// <summary>Schlüssel einer Stelle: Datei, Zeile und Spalte.</summary>
function KeyOf(const AFileName: string; const APosition: TTextPosition): string;
begin
  Result := FileKey(AFileName) + '|' + IntToStr(APosition.Line) + ':' + IntToStr(APosition.Character);
end;

/// <summary>AFileName relativ zu ARoot mit Schrägstrichen; außerhalb von ARoot der ganze Pfad.</summary>
function RelativeTo(const ARoot, AFileName: string): string;
var
  mRoot: string;
begin
  Result := StringReplace(AFileName, '\', '/', [rfReplaceAll]);
  mRoot := StringReplace(ARoot, '\', '/', [rfReplaceAll]);
  if (mRoot <> '') and not mRoot.EndsWith('/') then
  begin
    mRoot := mRoot + '/';
  end;
  if (mRoot <> '') and SameText(Copy(Result, 1, Length(mRoot)), mRoot) then
  begin
    Result := Copy(Result, Length(mRoot) + 1, MaxInt);
  end;
end;

/// <summary>Ist AKind ein Typ (Vorfahr, Interface)?</summary>
function IsTypeKind(AKind: TIndexSymbolKind): Boolean;
begin
  Result := AKind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType, TIndexSymbolKind.EnumType,
    TIndexSymbolKind.TypeAlias];
end;

/// <summary>Hover-Text: Signatur als Codeblock, dann der Doku-Kommentar.</summary>
function DocumentationOf(const ASymbol: TIndexSymbol): TArray<string>;
begin
  Result := nil;
  if ASymbol.Signature <> '' then
  begin
    Result := Result + ['```pascal'#10 + ASymbol.Signature + #10'```'];
  end;
  if ASymbol.Summary <> '' then
  begin
    Result := Result + [ASymbol.Summary];
  end;
end;

{ TScipDocumentRun }

constructor TScipDocumentRun.Create(AExport: TScipExport; const AFileName: string; ATree: TSyntaxTree;
  const AFirstDeclaration: TTextPosition);
begin
  inherited Create;
  FExport := AExport;
  FFileName := AFileName;
  FTree := ATree;
  FFirstDeclaration := AFirstDeclaration;
  FLocals := TDictionary<string, Integer>.Create;
  FLocalInfos := TList<TScipSymbolInformation>.Create;
  FOccurrences := TList<TScipOccurrence>.Create;
end;

destructor TScipDocumentRun.Destroy;
begin
  FOccurrences.Free;
  FLocalInfos.Free;
  FLocals.Free;
  inherited;
end;

function TScipDocumentRun.LocalSymbol(const APosition: TTextPosition; const AName: string): string;
var
  mKey: string;
  mId: Integer;
  mInfo: TScipSymbolInformation;
begin
  mKey := KeyOf(FFileName, APosition);
  if not FLocals.TryGetValue(mKey, mId) then
  begin
    mId := FLocals.Count;
    FLocals.Add(mKey, mId);
    // scip lint verlangt auch für lokale Symbole eine Symbolinformation; die Art kennt der Index nicht.
    mInfo := Default(TScipSymbolInformation);
    mInfo.Symbol := TScipSymbols.Local(mId);
    mInfo.DisplayName := AName;
    FLocalInfos.Add(mInfo);
  end;
  Result := TScipSymbols.Local(mId);
end;

function TScipDocumentRun.Locals: TArray<TScipSymbolInformation>;
begin
  Result := FLocalInfos.ToArray;
end;

function TScipDocumentRun.SymbolOf(const ADefinition: TDefinitionTarget; const AName: string; out ASymbol: string;
  out AKind: TIndexSymbolKind; out AHasKind: Boolean): Boolean;
var
  mTarget: TScipTarget;
begin
  AHasKind := FExport.TargetAt(ADefinition.FileName, ADefinition.SelectionRange.StartPos, mTarget);
  AKind := mTarget.Kind;
  if AHasKind then
  begin
    ASymbol := mTarget.Symbol;
    Exit(True);
  end;
  // Parameter, lokale Variablen und lokale Routinen: nur im eigenen Dokument; vor der ersten Deklaration steht
  // nur der Unit-Name, der ist kein lokales Symbol.
  Result := SameText(ADefinition.FileName, FFileName) and
    (TTextPosition.Compare(ADefinition.SelectionRange.StartPos, FFirstDeclaration) >= 0);
  if Result then
  begin
    ASymbol := LocalSymbol(ADefinition.SelectionRange.StartPos, AName);
  end;
end;

function TScipDocumentRun.RolesOf(ATokenIndex: Integer; const ADefinition: TDefinitionTarget;
  AKind: TIndexSymbolKind; AHasKind: Boolean): Integer;
var
  mAccess: TIndexAccess;
begin
  if SameText(ADefinition.FileName, FFileName) and
    (ADefinition.SelectionRange.StartPos = FTree.Tokens[ATokenIndex].StartPos) then
  begin
    Exit(cScipRoleDefinition);
  end;
  // Art wie in find_references: aus dem Baum, verfeinert nach der Art des Ziels.
  mAccess := TIndexAccesses.At(FTree, ATokenIndex, FLookup);
  if AHasKind then
  begin
    mAccess := TIndexAccesses.Refined(mAccess, AKind);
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

procedure TScipDocumentRun.AddToken(ATokenIndex: Integer);
var
  mTargets: TArray<TDefinitionTarget>;
  mOccurrence: TScipOccurrence;
  mKind: TIndexSymbolKind;
  mHasKind: Boolean;
begin
  mTargets := TReferences.Targets(FExport.Source.Resolver, FExport.Source.Index, FTree, FFileName,
    FTree.Tokens[ATokenIndex].StartPos);
  if (Length(mTargets) = 0) or not SymbolOf(mTargets[0], FTree.Tokens[ATokenIndex].Text, mOccurrence.Symbol,
    mKind, mHasKind) then
  begin
    Exit;
  end;
  mOccurrence.Range := TTextRange.Create(FTree.Tokens[ATokenIndex].StartPos, FTree.Tokens[ATokenIndex].EndPos);
  mOccurrence.Roles := RolesOf(ATokenIndex, mTargets[0], mKind, mHasKind);
  FOccurrences.Add(mOccurrence);
end;

function TScipDocumentRun.Occurrences: TArray<TScipOccurrence>;
var
  mIndex: Integer;
begin
  // Den Baum einmal auswerten statt je Bezeichner (wie HitsInTree der Referenzsuche).
  FExport.Source.Resolver.PinTree(FTree, FFileName);
  try
    FLookup := TResolvedSignatures.Lookup(FExport.Source.Resolver, FTree, FFileName);
    for mIndex := 0 to High(FTree.Tokens) do
    begin
      if FTree.Tokens[mIndex].Kind = TPascalTokenKind.Identifier then
      begin
        AddToken(mIndex);
      end;
    end;
  finally
    FLookup := nil;
    FExport.Source.Resolver.UnpinTree;
  end;
  Result := FOccurrences.ToArray;
end;

/// <summary>Schlüssel für Überladungen: voll qualifizierter Name ohne Groß-/Kleinschreibung.</summary>
function OverloadKey(const ASymbol: TIndexSymbol): string;
begin
  Result := AnsiUpperCase(ASymbol.QualifiedName);
end;

/// <summary>Globale Namen der Symbole von AUnit in deren Reihenfolge. Der Rumpf einer überladenen Methode trägt
/// die Direktive overload nicht; er bekommt dieselbe Unterscheidung wie seine Deklaration.</summary>
function GlobalNames(const AUnit: TUnitIndex): TArray<string>;
var
  mOverloaded: TDictionary<string, Boolean>;
  mSymbol: TIndexSymbol;
  mIndex: Integer;
begin
  mOverloaded := TDictionary<string, Boolean>.Create;
  try
    for mSymbol in AUnit.Symbols do
    begin
      if mSymbol.HasDirective('overload') then
      begin
        mOverloaded.AddOrSetValue(OverloadKey(mSymbol), True);
      end;
    end;
    SetLength(Result, Length(AUnit.Symbols));
    for mIndex := 0 to High(AUnit.Symbols) do
    begin
      mSymbol := AUnit.Symbols[mIndex];
      if not mSymbol.HasDirective('overload') and mOverloaded.ContainsKey(OverloadKey(mSymbol)) then
      begin
        mSymbol.Directives := mSymbol.Directives + ['overload'];
      end;
      Result[mIndex] := TScipSymbols.Global(AUnit.UnitName, mSymbol);
    end;
  finally
    mOverloaded.Free;
  end;
end;

/// <summary>Anfang der ersten Deklaration von AUnit in ihrer eigenen Datei; ohne Deklaration das Ende.</summary>
function FirstDeclarationOf(const AUnit: TUnitIndex): TTextPosition;
var
  mSymbol: TIndexSymbol;
begin
  Result := TTextPosition.Create(MaxInt, 0);
  for mSymbol in AUnit.Symbols do
  begin
    if SameText(AUnit.SymbolFile(mSymbol), AUnit.FileName) and
      (TTextPosition.Compare(mSymbol.SelectionRange.StartPos, Result) < 0) then
    begin
      Result := mSymbol.SelectionRange.StartPos;
    end;
  end;
end;

{ TScipExport }

constructor TScipExport.Create(const ASource: TScipExportSource);
var
  mFile: string;
begin
  inherited Create;
  FSource := ASource;
  FTargets := TDictionary<string, TScipTarget>.Create;
  FFiles := TDictionary<string, Boolean>.Create;
  FExternals := TDictionary<string, TScipSymbolInformation>.Create;
  FDocumentFiles := TDictionary<string, Boolean>.Create;
  for mFile in ASource.Files do
  begin
    FDocumentFiles.AddOrSetValue(FileKey(mFile), True);
  end;
end;

destructor TScipExport.Destroy;
begin
  FDocumentFiles.Free;
  FExternals.Free;
  FFiles.Free;
  FTargets.Free;
  inherited;
end;

procedure TScipExport.AddUnit(const AUnit: TUnitIndex);
var
  mSymbol: TIndexSymbol;
  mTarget: TScipTarget;
  mNames: TArray<string>;
  mIndex: Integer;
begin
  FFiles.AddOrSetValue(FileKey(AUnit.FileName), True);
  mNames := GlobalNames(AUnit);
  for mIndex := 0 to High(AUnit.Symbols) do
  begin
    mSymbol := AUnit.Symbols[mIndex];
    mTarget.Symbol := mNames[mIndex];
    mTarget.Kind := mSymbol.Kind;
    mTarget.DisplayName := mSymbol.Name;
    mTarget.IsExternal := AUnit.Library_ or not FDocumentFiles.ContainsKey(FileKey(AUnit.FileName));
    FTargets.AddOrSetValue(KeyOf(AUnit.SymbolFile(mSymbol), mSymbol.SelectionRange.StartPos), mTarget);
  end;
end;

procedure TScipExport.EnsureFile(const AFileName: string);
var
  mUnit: TUnitIndex;
begin
  if FFiles.ContainsKey(FileKey(AFileName)) then
  begin
    Exit;
  end;
  FFiles.Add(FileKey(AFileName), True);
  if FSource.Index.FindFile(AFileName, mUnit) then
  begin
    AddUnit(mUnit);
  end;
end;

function TScipExport.TargetAt(const AFileName: string; const APosition: TTextPosition;
  out ATarget: TScipTarget): Boolean;
var
  mInfo: TScipSymbolInformation;
begin
  EnsureFile(AFileName);
  Result := FTargets.TryGetValue(KeyOf(AFileName, APosition), ATarget);
  if Result and ATarget.IsExternal and not FExternals.ContainsKey(ATarget.Symbol) then
  begin
    // Nur Name und Art: nichts aus dem Quelltext von Bibliotheken.
    mInfo := Default(TScipSymbolInformation);
    mInfo.Symbol := ATarget.Symbol;
    mInfo.Kind := TScipSymbols.KindOf(ATarget.Kind);
    mInfo.DisplayName := ATarget.DisplayName;
    FExternals.Add(ATarget.Symbol, mInfo);
  end;
end;

/// <summary>Rang eines Kandidaten für einen Vorfahren: genannte Unit vor eigener Unit vor Unit aus den uses-Listen.
/// </summary>
function AncestorRank(const AUnit: TUnitIndex; const ACandidate: TSymbolLocation; const AQualifier: string): Integer;
var
  mUses: string;
begin
  Result := 0;
  if (AQualifier <> '') and SameText(ACandidate.UnitName, AQualifier) then
  begin
    Exit(3);
  end;
  if SameText(ACandidate.UnitName, AUnit.UnitName) then
  begin
    Exit(2);
  end;
  for mUses in AUnit.InterfaceUses + AUnit.ImplementationUses do
  begin
    if SameText(mUses, ACandidate.UnitName) then
    begin
      Exit(1);
    end;
  end;
end;

function TScipExport.AncestorOf(const AUnit: TUnitIndex; const AName: string;
  out ARelationship: TScipRelationship): Boolean;
var
  mName, mQualifier: string;
  mCandidate, mBest: TSymbolLocation;
  mRank, mBestRank, mDot: Integer;
  mTarget: TScipTarget;
begin
  // Typargumente gehören nicht zum Namen; ein Unit-Präfix bestimmt die Unit.
  mName := AName;
  if Pos('<', mName) > 0 then
  begin
    mName := Copy(mName, 1, Pos('<', mName) - 1);
  end;
  mDot := LastDelimiter('.', mName);
  mQualifier := Copy(mName, 1, mDot - 1);
  mName := Copy(mName, mDot + 1, MaxInt);
  mBest := Default(TSymbolLocation);
  mBestRank := -1;
  for mCandidate in FSource.Index.FindSymbols(mName) do
  begin
    mRank := AncestorRank(AUnit, mCandidate, mQualifier);
    if (mCandidate.Symbol.Container = '') and IsTypeKind(mCandidate.Symbol.Kind) and (mRank > mBestRank) then
    begin
      mBest := mCandidate;
      mBestRank := mRank;
    end;
  end;
  Result := (mBestRank >= 0) and TargetAt(mBest.FileName, mBest.Symbol.SelectionRange.StartPos, mTarget);
  if Result then
  begin
    ARelationship := Default(TScipRelationship);
    ARelationship.Symbol := mTarget.Symbol;
    ARelationship.IsImplementation := True;
  end;
end;

function TScipExport.InformationOf(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol;
  const AName: string): TScipSymbolInformation;
var
  mAncestor: string;
  mRelationship: TScipRelationship;
begin
  Result := Default(TScipSymbolInformation);
  Result.Symbol := AName;
  Result.Kind := TScipSymbols.KindOf(ASymbol.Kind);
  Result.DisplayName := ASymbol.Name;
  Result.Documentation := DocumentationOf(ASymbol);
  if not IsTypeKind(ASymbol.Kind) then
  begin
    Exit;
  end;
  for mAncestor in ASymbol.Ancestors do
  begin
    if AncestorOf(AUnit, mAncestor, mRelationship) then
    begin
      Result.Relationships := Result.Relationships + [mRelationship];
    end;
  end;
end;

function TScipExport.UnitInformation(const AUnit: TUnitIndex): TArray<TScipSymbolInformation>;
var
  mNames: TArray<string>;
  mSeen: TDictionary<string, Boolean>;
  mIndex: Integer;
begin
  Result := nil;
  mNames := GlobalNames(AUnit);
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mIndex := 0 to High(AUnit.Symbols) do
    begin
      if SameText(AUnit.SymbolFile(AUnit.Symbols[mIndex]), AUnit.FileName) and
        not mSeen.ContainsKey(mNames[mIndex]) then
      begin
        mSeen.Add(mNames[mIndex], True);
        Result := Result + [InformationOf(AUnit, AUnit.Symbols[mIndex], mNames[mIndex])];
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

function TScipExport.Document(const AUnit: TUnitIndex; out ADocument: TScipDocument): Boolean;
var
  mText: string;
  mTree: TSyntaxTree;
  mRun: TScipDocumentRun;
begin
  ADocument := Default(TScipDocument);
  Result := Assigned(FSource.ReadText) and FSource.ReadText(AUnit.FileName, mText);
  if not Result then
  begin
    Exit;
  end;
  ADocument.RelativePath := RelativeTo(FSource.Root, AUnit.FileName);
  // Wie find_references: alle Zweige der bedingten Übersetzung.
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    mRun := TScipDocumentRun.Create(Self, AUnit.FileName, mTree, FirstDeclarationOf(AUnit));
    try
      ADocument.Occurrences := mRun.Occurrences;
      ADocument.Symbols := mRun.Locals;
    finally
      mRun.Free;
    end;
  finally
    mTree.Free;
  end;
  ADocument.Symbols := UnitInformation(AUnit) + ADocument.Symbols;
end;

function TScipExport.ExternalSymbols: TArray<TScipSymbolInformation>;
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  mNames := FExternals.Keys.ToArray;
  TArray.Sort<string>(mNames);
  SetLength(Result, Length(mNames));
  for mIndex := 0 to High(mNames) do
  begin
    Result[mIndex] := FExternals[mNames[mIndex]];
  end;
end;

end.
