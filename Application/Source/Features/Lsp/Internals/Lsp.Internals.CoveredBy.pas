/// <summary>„Getestet von“ (#1778): welche DUnitX-Tests die Methoden einer normalen Unit prüfen, rückwärts über die
/// Aufrufhierarchie wie die betroffenen Tests einer Änderung (#1353).</summary>
/// <remarks>
/// „Getestet von“ (#1778): Welche DUnitX-Tests prüfen die Methoden einer
/// normalen Unit? Rückwärts wie die betroffenen Tests einer Änderung (#1353):
/// Jede Methode mit Rumpf ist ein Startpunkt der Auswirkungsanalyse (#1120,
/// TImpactAnalysis.AnalyzeEach); Tests bis zur gewählten Tiefe (Vorgabe 1 =
/// Tests, die die Methode direkt aufrufen) gehören zu ihr.
///
/// Welche Methoden: Routinen mit Rumpf im implementation-Teil (keine lokalen
/// Routinen, keine Destruktoren: die ruft Free, nicht der Test). Ohne
/// IncludePrivate nur öffentliche: Methoden mit Sichtbarkeit public oder
/// published einer Klasse aus dem interface-Teil und Routinen, die im
/// interface-Teil deklariert sind. Die Marke steht am Namen im Kopf des Rumpfs.
///
/// Testunits (Name nach testUnits.pattern, uses eines Testprogramms oder mit
/// DUnitX-Fixtures) bekommen keine Marken: Dort steht die Testlinse (#69).
/// HasTestUnit sagt, ob eine Testunit die Unit verwendet (#1783: ohne keine
/// Marke „n von m Methoden getestet“).
///
/// Ungetestete Methoden des Projekts (#1783): Dieselbe Bestimmung über alle
/// Units des Projekts (ohne Testunits). Units ohne Testunit werden nicht
/// analysiert, ihre Methoden gelten als ungetestet; eine Gesamtzeit begrenzt
/// den Lauf, übrige Units zählen als ausgelassen.
///
/// LSP: atlas/coveredBy {textDocument, text?, depth?, includePrivate?},
/// atlas/untestedMethods {textDocument, depth?, includePrivate?}.</remarks>
unit Lsp.Internals.CoveredBy;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.Hierarchies,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.Semantics.References;

type
  /// <summary>Ein Test, der eine Methode erreicht.</summary>
  TCoveredTest = record
    /// <summary>Unit.Fixture.Methode.</summary>
    Name: string;
    /// <summary>Namen für --run bzw. run_tests (bei [TestCase] je Fall).</summary>
    RunNames: TArray<string>;
    FileName: string;
    /// <summary>Kopf der Testmethode, 0-basiert.</summary>
    Line: Integer;
    /// <summary>1 = ruft die Methode direkt auf, 2 und mehr = über andere Routinen.</summary>
    Level: Integer;
    /// <summary>Ein Schritt des Wegs ist erschlossen (#1119), nicht sicher.</summary>
    Inferred: Boolean;
  end;

  TCoveredMethod = record
    /// <summary>TFoo.Bar bzw. Bar bei Routinen.</summary>
    Name: string;
    /// <summary>Startpunkt der Analyse: der Rumpf.</summary>
    Item: THierarchyItem;
    Visibility: TIndexVisibility;
    /// <summary>Öffentlich (public/published einer Klasse aus dem interface-Teil, Routine im interface-Teil).
    /// </summary>
    IsPublic: Boolean;
    Tests: TArray<TCoveredTest>;
    /// <summary>Zeile und Spalte des Namens im Kopf des Rumpfs, 0-basiert.</summary>
    function Line: Integer;
    /// <summary>Spalte des Namens im Kopf des Rumpfs, 0-basiert (Startpunkt der Auswahl von Item).</summary>
    function Character: Integer;
  end;

  TCoveredRequest = record
    /// <summary>Projektdateien aller Projekte (Referenzsuche).</summary>
    Files: TArray<string>;
    /// <summary>Liest eine der Dateien (Puffer des Editors oder Datei).</summary>
    ReadText: TReferenceReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    /// <summary>Tiefe, Treffersicherheit, Testunits und Zeitlimit.</summary>
    Options: TImpactOptions;
    /// <summary>Auch private und protected Methoden sowie Routinen nur im implementation-Teil.</summary>
    IncludePrivate: Boolean;
    /// <summary>Ohne Testunit nicht analysieren (#1783): alle Methoden gelten als ungetestet.</summary>
    OnlyWithTestUnit: Boolean;
  end;

  TCoveredResult = record
    UnitName: string;
    Depth: Integer;
    /// <summary>Die Unit ist selbst eine Testunit: keine Methoden.</summary>
    IsTestUnit: Boolean;
    /// <summary>Eine Testunit verwendet die Unit (uses).</summary>
    HasTestUnit: Boolean;
    Methods: TArray<TCoveredMethod>;
    Limits: TImpactLimits;
    /// <summary>Methoden mit mindestens einem Test.</summary>
    function Tested: Integer;
  end;

  /// <summary>Stand einer Unit des Projekts (#1783).</summary>
  TUntestedUnit = record
    FileName: string;
    UnitName: string;
    HasTestUnit: Boolean;
    Tested: Integer;
    Total: Integer;
    /// <summary>Methoden ohne Test, in Reihenfolge des Quelltexts.</summary>
    Untested: TArray<TCoveredMethod>;
  end;

  TUntestedResult = record
    Units: TArray<TUntestedUnit>;
    Limits: TImpactLimits;
    /// <summary>Units, die die Gesamtzeit nicht mehr erreichte.</summary>
    Skipped: Integer;
  end;

  TCoveredBy = class
  public const
    cMethod = 'atlas/coveredBy';
    cProjectMethod = 'atlas/untestedMethods';
    cDefaultDepth = 1;
    /// <summary>Gesamtzeit für atlas/untestedMethods.</summary>
    cProjectTimeoutMs = 60000;
  public
    /// <summary>Methoden mit Rumpf der Unit AText (Datei AFileName) in Reihenfolge des Quelltexts; ohne
    /// AIncludePrivate nur öffentliche.</summary>
    class function Methods(const AFileName, AText: string; const ASourceOf: TPascalSourceFunc;
      AIncludePrivate: Boolean): TArray<TCoveredMethod>; static;
    /// <summary>Ist die Unit eine Testunit (Muster, uses eines Testprogramms, DUnitX-Fixtures)?</summary>
    class function IsTestUnit(const AUnitName, AText: string; const AScope: TImpactTestScope): Boolean; static;
    /// <summary>Verwendet eine Testunit aus AScope die Unit AUnitName (laut Index)?</summary>
    class function HasTestUnit(const AIndex: ISymbolIndex; const AUnitName: string;
      const AScope: TImpactTestScope): Boolean; static;
    /// <summary>Tests je Methode der Unit AText (Datei AFileName).</summary>
    class function Determine(AResolver: TNameResolver; const AIndex: ISymbolIndex; const AFileName, AText: string;
      const ARequest: TCoveredRequest; const ACancellation: IJsonRpcCancellationToken): TCoveredResult; static;
    /// <summary>Stand der Unit AResult (Datei AFileName) für die Liste des Projekts.</summary>
    class function UntestedOf(const AResult: TCoveredResult; const AFileName: string): TUntestedUnit; static;
    /// <summary>Ungetestete Methoden aller Units aus ARequest.Files (nur .pas, ohne Testunits und ohne Units ohne
    /// Methoden); höchstens ABudgetMs insgesamt.</summary>
    class function Project(AResolver: TNameResolver; const AIndex: ISymbolIndex; const ARequest: TCoveredRequest;
      const ACancellation: IJsonRpcCancellationToken; ABudgetMs: Integer): TUntestedResult; static;
    /// <summary>Antwort von atlas/untestedMethods; der Aufrufer übernimmt das Objekt.</summary>
    class function ProjectToJson(const AResult: TUntestedResult): TJSONObject; static;
    /// <summary>"public", "published", "protected", "private".</summary>
    class function VisibilityName(AVisibility: TIndexVisibility): string; static;
    /// <summary>Antwort von atlas/coveredBy; der Aufrufer übernimmt das Objekt.</summary>
    class function ToJson(const AResult: TCoveredResult): TJSONObject; static;
  end;

implementation

uses
  System.StrUtils,
  System.Math,
  System.Diagnostics,
  Atlas.Common.Documents.Contract,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Extractor,
  Atlas.Text.Lines,
  Atlas.Text.DUnitX,
  Atlas.Text.Names;

const
  cTypeKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.HelperType];
  cMethodKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_];

{ TCoveredMethod }

function TCoveredMethod.Line: Integer;
begin
  Result := Item.SelectionRange.StartPos.Line;
end;

function TCoveredMethod.Character: Integer;
begin
  Result := Item.SelectionRange.StartPos.Character;
end;

{ TCoveredResult }

function TCoveredResult.Tested: Integer;
var
  mMethod: TCoveredMethod;
begin
  Result := 0;
  for mMethod in Methods do
  begin
    if Length(mMethod.Tests) > 0 then
    begin
      Inc(Result);
    end;
  end;
end;

{ Methoden der Unit }

/// <summary>Letzter Teil eines qualifizierten Typnamens (TAussen.TInnen → TInnen), ohne Typparameter.</summary>
function LastTypeName(const AName: string): string;
var
  mPlain: string;
begin
  mPlain := TTextNames.WithoutGenerics(AName);
  Result := Copy(mPlain, LastDelimiter('.', mPlain) + 1, MaxInt);
end;

/// <summary>Routinen mit Rumpf auf Unit-Ebene, ohne lokale Routinen, in Reihenfolge des Quelltexts.</summary>
function BodyNodes(ATree: TSyntaxTree): TArray<TSyntaxNode>;
var
  mFound: TArray<TSyntaxNode>;
begin
  mFound := nil;
  ATree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if ANode.Kind = TSyntaxKind.RoutineDecl then
      begin
        if ANode.FindChild(TSyntaxKind.Block) <> nil then
        begin
          mFound := mFound + [ANode];
        end;
        // Lokale Routinen und Rümpfe anonymer Methoden gehören zur Routine.
        Exit(False);
      end;
      // Typdeklarationen enthalten nur Köpfe.
      Result := ANode.Kind <> TSyntaxKind.TypeDecl;
    end);
  Result := mFound;
end;

/// <summary>Beginnt der Kopf mit destructor (auch nach class)?</summary>
function IsDestructor(const ALines: TArray<string>; ANode: TSyntaxNode): Boolean;
var
  mText: string;
begin
  Result := False;
  if (ANode.StartPos.Line < 0) or (ANode.StartPos.Line > High(ALines)) then
  begin
    Exit;
  end;
  mText := LowerCase(TrimLeft(Copy(ALines[ANode.StartPos.Line], ANode.StartPos.Character + 1, MaxInt)));
  if StartsStr('class ', mText) then
  begin
    mText := TrimLeft(Copy(mText, Length('class ') + 1, MaxInt));
  end;
  Result := StartsStr('destructor', mText);
end;

function Inside(const AOuter, AInner: TTextRange): Boolean;
begin
  Result := ((AOuter.StartPos.Line < AInner.StartPos.Line) or ((AOuter.StartPos.Line = AInner.StartPos.Line) and
    (AOuter.StartPos.Character <= AInner.StartPos.Character))) and ((AInner.StartPos.Line < AOuter.EndPos.Line) or
    ((AInner.StartPos.Line = AOuter.EndPos.Line) and (AInner.StartPos.Character <= AOuter.EndPos.Character)));
end;

/// <summary>Sichtbarkeit der Rümpfe einer Unit laut Deklaration; die Tabellen entstehen einmal je Unit, statt je
/// Methode alle Symbole zu durchsuchen (große Units haben Tausende).</summary>
type
  TUnitVisibilities = class
  private
    FUnit: TUnitIndex;
    /// <summary>Routinen im interface ohne Klasse, Name in Großbuchstaben.</summary>
    FPublicRoutines: TDictionary<string, Boolean>;
    /// <summary>Erster Typ je Name ohne generische Parameter, in Großbuchstaben: Index in FUnit.Symbols.</summary>
    FTypes: TDictionary<string, Integer>;
    /// <summary>Methodendeklarationen in Klassen je Name in Großbuchstaben: Indizes in FUnit.Symbols.</summary>
    FMethods: TObjectDictionary<string, TList<Integer>>;
  public
    constructor Create(const AUnit: TUnitIndex);
    destructor Destroy; override;
    /// <summary>Sichtbarkeit des Rumpfs AItem laut Deklaration in der Klasse; APublic = von anderen Units
    /// aufrufbar.</summary>
    procedure Find(const AItem: THierarchyItem; out AVisibility: TIndexVisibility; out APublic: Boolean);
  end;

constructor TUnitVisibilities.Create(const AUnit: TUnitIndex);
var
  mIndex: Integer;
  mSymbol: TIndexSymbol;
  mKey: string;
  mList: TList<Integer>;
begin
  inherited Create;
  FUnit := AUnit;
  FPublicRoutines := TDictionary<string, Boolean>.Create;
  FTypes := TDictionary<string, Integer>.Create;
  FMethods := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  for mIndex := 0 to High(AUnit.Symbols) do
  begin
    mSymbol := AUnit.Symbols[mIndex];
    if (mSymbol.Kind = TIndexSymbolKind.Routine) and (mSymbol.Container = '') and mSymbol.InInterface then
    begin
      FPublicRoutines.AddOrSetValue(UpperCase(mSymbol.Name), True);
    end
    else if mSymbol.Kind in cTypeKinds then
    begin
      mKey := UpperCase(TTextNames.WithoutGenerics(mSymbol.Name));
      if not FTypes.ContainsKey(mKey) then
      begin
        FTypes.Add(mKey, mIndex);
      end;
    end
    else if (mSymbol.Kind in cMethodKinds) and (mSymbol.FileName = '') then
    begin
      // Nur die Deklaration in der Klasse, nicht der Rumpf im implementation-Teil.
      mKey := UpperCase(mSymbol.Name);
      mList := nil;
      if not FMethods.TryGetValue(mKey, mList) then
      begin
        mList := TList<Integer>.Create;
        FMethods.Add(mKey, mList);
      end;
      mList.Add(mIndex);
    end;
  end;
end;

destructor TUnitVisibilities.Destroy;
begin
  FMethods.Free;
  FTypes.Free;
  FPublicRoutines.Free;
  inherited;
end;

procedure TUnitVisibilities.Find(const AItem: THierarchyItem; out AVisibility: TIndexVisibility;
  out APublic: Boolean);
var
  mTypeIndex, mIndex: Integer;
  mList: TList<Integer>;
  mFound: Boolean;
begin
  AVisibility := TIndexVisibility.Private;
  APublic := False;
  if AItem.Container = '' then
  begin
    if FPublicRoutines.ContainsKey(UpperCase(AItem.Name)) then
    begin
      AVisibility := TIndexVisibility.Public;
      APublic := True;
    end;
    Exit;
  end;
  mTypeIndex := -1;
  mList := nil;
  if not FTypes.TryGetValue(UpperCase(LastTypeName(AItem.Container)), mTypeIndex) or
    not FMethods.TryGetValue(UpperCase(AItem.Name), mList) then
  begin
    Exit;
  end;
  mFound := False;
  for mIndex in mList do
  begin
    if not Inside(FUnit.Symbols[mTypeIndex].Range, FUnit.Symbols[mIndex].SelectionRange) then
    begin
      Continue;
    end;
    // Überladungen mit verschiedener Sichtbarkeit: die sichtbarste.
    if not mFound or (Ord(FUnit.Symbols[mIndex].Visibility) < Ord(AVisibility)) then
    begin
      AVisibility := FUnit.Symbols[mIndex].Visibility;
    end;
    mFound := True;
  end;
  APublic := mFound and (AVisibility in [TIndexVisibility.Public, TIndexVisibility.Published]) and
    FUnit.Symbols[mTypeIndex].InInterface;
end;

{ TCoveredBy }

class function TCoveredBy.Methods(const AFileName, AText: string; const ASourceOf: TPascalSourceFunc;
  AIncludePrivate: Boolean): TArray<TCoveredMethod>;
var
  mTree: TSyntaxTree;
  mUnit: TUnitIndex;
  mLines: TArray<string>;
  mNode: TSyntaxNode;
  mMethod: TCoveredMethod;
  mVisibilities: TUnitVisibilities;
  mFound: TList<TCoveredMethod>;
begin
  Result := nil;
  mLines := TTextLines.SplitLines(AText);
  mVisibilities := nil;
  mFound := TList<TCoveredMethod>.Create;
  mTree := TSyntaxTreeCache.ParseFile(AFileName, AText, ASourceOf);
  try
    mUnit := TIndexExtractor.Extract(mTree, AFileName);
    mVisibilities := TUnitVisibilities.Create(mUnit);
    for mNode in BodyNodes(mTree) do
    begin
      if IsDestructor(mLines, mNode) or mNode.IsMethodResolution then
      begin
        Continue;
      end;
      mMethod := Default(TCoveredMethod);
      mMethod.Item := THierarchies.RoutineOf(mTree, AFileName, mNode);
      mMethod.Item.UnitName := mUnit.UnitName;
      if mMethod.Item.Container <> '' then
      begin
        mMethod.Name := mMethod.Item.Container + '.' + mMethod.Item.Name;
      end
      else
      begin
        mMethod.Name := mMethod.Item.Name;
      end;
      mVisibilities.Find(mMethod.Item, mMethod.Visibility, mMethod.IsPublic);
      if mMethod.IsPublic or AIncludePrivate then
      begin
        mFound.Add(mMethod);
      end;
    end;
    Result := mFound.ToArray;
  finally
    mTree.Free;
    mVisibilities.Free;
    mFound.Free;
  end;
end;

class function TCoveredBy.IsTestUnit(const AUnitName, AText: string; const AScope: TImpactTestScope): Boolean;
begin
  Result := AScope.Contains(AUnitName) or
    (Length(TDUnitXSource.Scan(TTextLines.SplitLines(AText)).Fixtures) > 0);
end;

class function TCoveredBy.HasTestUnit(const AIndex: ISymbolIndex; const AUnitName: string;
  const AScope: TImpactTestScope): Boolean;
var
  mUnit: TUnitIndex;
begin
  Result := False;
  if (AIndex = nil) or (AUnitName = '') then
  begin
    Exit;
  end;
  for mUnit in AIndex.Units do
  begin
    if not mUnit.Library_ and AScope.Contains(mUnit.UnitName) and
      (IndexText(AUnitName, mUnit.InterfaceUses + mUnit.ImplementationUses) >= 0) then
    begin
      Exit(True);
    end;
  end;
end;

{ Tests je Methode }

/// <summary>Ist ein Schritt von der Stelle APlace zurück zum Symbol erschlossen?</summary>
function PathInferred(const AFound: TImpactResult; APlace: Integer): Boolean;
var
  mStep: Integer;
begin
  Result := False;
  mStep := APlace;
  while mStep >= 0 do
  begin
    Result := Result or not AFound.Places[mStep].Confidence.IsSure;
    mStep := AFound.Places[mStep].Cause;
  end;
end;

/// <summary>Tests aus AFound ohne Doppelte, nach Name (ohne Groß-/Kleinschreibung, bei Gleichstand ordinal).
/// </summary>
function TestsOf(const AFound: TImpactResult): TArray<TCoveredTest>;
var
  mIndex: Integer;
  mTest: TCoveredTest;
  mSeen: TDictionary<string, Boolean>;
begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mIndex := 0 to High(AFound.Tests) do
    begin
      if mSeen.ContainsKey(UpperCase(AFound.Tests[mIndex].Name)) then
      begin
        Continue;
      end;
      mSeen.Add(UpperCase(AFound.Tests[mIndex].Name), True);
      mTest := Default(TCoveredTest);
      mTest.Name := AFound.Tests[mIndex].Name;
      mTest.RunNames := AFound.Tests[mIndex].RunNames;
      mTest.FileName := AFound.Tests[mIndex].FileName;
      mTest.Line := AFound.Tests[mIndex].Line;
      mTest.Level := AFound.Tests[mIndex].Level;
      mTest.Inferred := PathInferred(AFound, AFound.PlaceOfTest(mIndex));
      Result := Result + [mTest];
    end;
  finally
    mSeen.Free;
  end;
  TArray.Sort<TCoveredTest>(Result, TComparer<TCoveredTest>.Construct(
    function(const A, B: TCoveredTest): Integer
    begin
      Result := CompareText(A.Name, B.Name);
      if Result = 0 then
      begin
        Result := CompareStr(A.Name, B.Name);
      end;
    end));
end;

class function TCoveredBy.Determine(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  const AFileName, AText: string; const ARequest: TCoveredRequest;
  const ACancellation: IJsonRpcCancellationToken): TCoveredResult;
var
  mOptions: TImpactOptions;
  mStarts: TArray<THierarchyItem>;
  mFound: TArray<TImpactResult>;
  mIndex: Integer;
begin
  Result := Default(TCoveredResult);
  mOptions := ARequest.Options;
  mOptions.Depth := TImpactAnalysis.ClampDepth(mOptions.Depth);
  Result.Depth := mOptions.Depth;
  Result.Methods := Methods(AFileName, AText, ARequest.SourceOf, ARequest.IncludePrivate);
  Result.UnitName := ChangeFileExt(ExtractFileName(AFileName), '');
  if Length(Result.Methods) > 0 then
  begin
    Result.UnitName := Result.Methods[0].Item.UnitName;
  end;
  Result.IsTestUnit := IsTestUnit(Result.UnitName, AText, mOptions.Tests);
  if Result.IsTestUnit then
  begin
    Result.Methods := nil;
    Exit;
  end;
  Result.HasTestUnit := HasTestUnit(AIndex, Result.UnitName, mOptions.Tests);
  if ARequest.OnlyWithTestUnit and not Result.HasTestUnit then
  begin
    Exit;
  end;
  mStarts := nil;
  for mIndex := 0 to High(Result.Methods) do
  begin
    mStarts := mStarts + [Result.Methods[mIndex].Item];
  end;
  if mStarts = nil then
  begin
    Exit;
  end;
  mFound := TImpactAnalysis.AnalyzeEach(AResolver, AIndex, mStarts, TImpactSources.Create(ARequest.Files,
    ARequest.ReadText, ARequest.SourceOf), mOptions, ACancellation);
  for mIndex := 0 to High(mFound) do
  begin
    Result.Limits := Result.Limits + mFound[mIndex].Limits;
    Result.Methods[mIndex].Tests := TestsOf(mFound[mIndex]);
  end;
  // Die Tiefe ist gewollt, keine Grenze.
  Result.Limits := Result.Limits - [TImpactLimit.Depth];
end;

{ JSON }

class function TCoveredBy.UntestedOf(const AResult: TCoveredResult; const AFileName: string): TUntestedUnit;
var
  mMethod: TCoveredMethod;
begin
  Result := Default(TUntestedUnit);
  Result.FileName := AFileName;
  Result.UnitName := AResult.UnitName;
  Result.HasTestUnit := AResult.HasTestUnit;
  Result.Tested := AResult.Tested;
  Result.Total := Length(AResult.Methods);
  for mMethod in AResult.Methods do
  begin
    if Length(mMethod.Tests) = 0 then
    begin
      Result.Untested := Result.Untested + [mMethod];
    end;
  end;
end;

function TestJson(const ATest: TCoveredTest): TJSONObject;
var
  mRun: TJSONArray;
  mName: string;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', ATest.Name);
  mRun := TJSONArray.Create;
  Result.AddPair('run', mRun);
  for mName in ATest.RunNames do
  begin
    mRun.Add(mName);
  end;
  Result.AddPair('uri', TDocumentUris.FromPath(ATest.FileName));
  Result.AddPair('line', TJSONNumber.Create(ATest.Line));
  Result.AddPair('level', TJSONNumber.Create(ATest.Level));
  Result.AddPair('inferred', TJSONBool.Create(ATest.Inferred));
end;

function MethodJson(const AMethod: TCoveredMethod): TJSONObject;
var
  mTests: TJSONArray;
  mTest: TCoveredTest;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', AMethod.Name);
  Result.AddPair('line', TJSONNumber.Create(AMethod.Line));
  Result.AddPair('character', TJSONNumber.Create(AMethod.Character));
  Result.AddPair('visibility', TCoveredBy.VisibilityName(AMethod.Visibility));
  Result.AddPair('public', TJSONBool.Create(AMethod.IsPublic));
  mTests := TJSONArray.Create;
  Result.AddPair('tests', mTests);
  for mTest in AMethod.Tests do
  begin
    mTests.AddElement(TestJson(mTest));
  end;
end;

function LimitsJson(const ALimits: TImpactLimits): TJSONArray;
var
  mLimit: TImpactLimit;
begin
  Result := TJSONArray.Create;
  for mLimit := Low(TImpactLimit) to High(TImpactLimit) do
  begin
    if mLimit in ALimits then
    begin
      Result.Add(TImpactAnalysis.LimitName(mLimit));
    end;
  end;
end;

class function TCoveredBy.ProjectToJson(const AResult: TUntestedResult): TJSONObject;
var
  mUnits, mMethods: TJSONArray;
  mUnit: TUntestedUnit;
  mMethod: TCoveredMethod;
  mEntry, mItem: TJSONObject;
begin
  Result := TJSONObject.Create;
  mUnits := TJSONArray.Create;
  Result.AddPair('units', mUnits);
  for mUnit in AResult.Units do
  begin
    mEntry := TJSONObject.Create;
    mUnits.AddElement(mEntry);
    mEntry.AddPair('uri', TDocumentUris.FromPath(mUnit.FileName));
    mEntry.AddPair('unit', mUnit.UnitName);
    mEntry.AddPair('hasTestUnit', TJSONBool.Create(mUnit.HasTestUnit));
    mEntry.AddPair('tested', TJSONNumber.Create(mUnit.Tested));
    mEntry.AddPair('total', TJSONNumber.Create(mUnit.Total));
    mMethods := TJSONArray.Create;
    mEntry.AddPair('untested', mMethods);
    for mMethod in mUnit.Untested do
    begin
      mItem := TJSONObject.Create;
      mMethods.AddElement(mItem);
      mItem.AddPair('name', mMethod.Name);
      mItem.AddPair('line', TJSONNumber.Create(mMethod.Line));
      mItem.AddPair('character', TJSONNumber.Create(mMethod.Character));
    end;
  end;
  Result.AddPair('skipped', TJSONNumber.Create(AResult.Skipped));
  Result.AddPair('limits', LimitsJson(AResult.Limits));
end;

class function TCoveredBy.VisibilityName(AVisibility: TIndexVisibility): string;
begin
  case AVisibility of
    TIndexVisibility.Public:
      Result := 'public';
    TIndexVisibility.Published:
      Result := 'published';
    TIndexVisibility.Protected, TIndexVisibility.StrictProtected:
      Result := 'protected';
  else
    Result := 'private';
  end;
end;

/// <summary>Zeitlimit einer Unit: der Rest ALeft der Gesamtzeit, höchstens das Limit AOwnMs der Anfrage.</summary>
function UnitTimeout(AOwnMs: Integer; ALeft: Int64): Integer;
begin
  Result := Integer(ALeft);
  if AOwnMs > 0 then
  begin
    Result := Integer(Min(Int64(AOwnMs), ALeft));
  end;
end;

class function TCoveredBy.Project(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  const ARequest: TCoveredRequest; const ACancellation: IJsonRpcCancellationToken;
  ABudgetMs: Integer): TUntestedResult;
var
  mClock: TStopwatch;
  mFileName, mText: string;
  mRequest: TCoveredRequest;
  mFound: TCoveredResult;
  mLeft: Int64;
begin
  Result := Default(TUntestedResult);
  mClock := TStopwatch.StartNew;
  mRequest := ARequest;
  mRequest.OnlyWithTestUnit := True;
  for mFileName in ARequest.Files do
  begin
    if not SameText(ExtractFileExt(mFileName), '.pas') then
    begin
      Continue;
    end;
    if Assigned(ACancellation) and ACancellation.IsCancellationRequested then
    begin
      Break;
    end;
    // Gesamtzeit verbraucht: übrige Units nur zählen.
    mLeft := ABudgetMs - mClock.ElapsedMilliseconds;
    if mLeft <= 0 then
    begin
      Include(Result.Limits, TImpactLimit.Time);
      Inc(Result.Skipped);
      Continue;
    end;
    if not (Assigned(ARequest.ReadText) and ARequest.ReadText(mFileName, mText)) then
    begin
      Continue;
    end;
    mRequest.Options.TimeoutMs := UnitTimeout(ARequest.Options.TimeoutMs, mLeft);
    mFound := Determine(AResolver, AIndex, mFileName, mText, mRequest, ACancellation);
    Result.Limits := Result.Limits + mFound.Limits;
    if not mFound.IsTestUnit and (Length(mFound.Methods) > 0) then
    begin
      Result.Units := Result.Units + [UntestedOf(mFound, mFileName)];
    end;
  end;
end;

class function TCoveredBy.ToJson(const AResult: TCoveredResult): TJSONObject;
var
  mMethods: TJSONArray;
  mMethod: TCoveredMethod;
begin
  Result := TJSONObject.Create;
  Result.AddPair('unit', AResult.UnitName);
  Result.AddPair('depth', TJSONNumber.Create(AResult.Depth));
  Result.AddPair('testUnit', TJSONBool.Create(AResult.IsTestUnit));
  Result.AddPair('hasTestUnit', TJSONBool.Create(AResult.HasTestUnit));
  Result.AddPair('tested', TJSONNumber.Create(AResult.Tested));
  Result.AddPair('total', TJSONNumber.Create(Length(AResult.Methods)));
  mMethods := TJSONArray.Create;
  Result.AddPair('methods', mMethods);
  for mMethod in AResult.Methods do
  begin
    mMethods.AddElement(MethodJson(mMethod));
  end;
  Result.AddPair('limits', LimitsJson(AResult.Limits));
end;

end.
