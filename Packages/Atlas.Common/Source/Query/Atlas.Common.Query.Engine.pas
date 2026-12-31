/// <summary>Auswertung der Code-Abfragen (#1351) über Symbolindex, Metriken und Aufrufgraph.</summary>
/// <remarks>
/// Auswertung der Code-Abfragen (#1351) über vorhandene Dienste:
///
/// - Elemente und einfache Felder aus dem Symbolindex (Units im Umfang ohne
///   Bibliothek und ohne Packages; Vorwärtsdeklarationen zählen einmal).
/// - Metriken je Routine aus TMetricsCollector (dieselben Zahlen wie
///   get_metrics); Überladungen ordnet die Parameterzahl zu.
/// - uses und usedBy aus dem Uses-Graphen (#268) über die Units im Umfang.
/// - inherits über TAncestry wie die Prüfregeln, implements über die
///   Interfaces der Vorfahrenkette samt abgeleiteter Interfaces.
/// - callers, callees und calls über die Aufrufhierarchie (TQuerySource.Calls,
///   #1119/#1122); erschlossene Aufrufe zählen mit, die Zeile ist dann als
///   erschlossen markiert.
///
/// Felder werden erst berechnet, wenn eine Bedingung sie braucht; in einer
/// and-Kette laufen billige Glieder zuerst (das Ergebnis bleibt gleich).
/// Sortiert wird nach dem Feld aus order by, bei Gleichstand eindeutig nach
/// Unit, Zeile, Name und Pfad; ohne order by nach Unit und Zeile.
///
/// usages (#3924): die Stellen des Symbols aus der Bedingung symbol = Name je Unit
/// im Umfang über die Token (Query.Engine.Usages). group by fasst die Zeilen nach
/// der Sortierung nach Unit und Zeile zusammen (Query.Engine.Grouping); das
/// Beispiel jeder Gruppe ist so die erste Stelle, bei usages die erste in einer
/// getesteten Routine ohne Befunde. tested: ein Aufrufer der umgebenden Routine
/// steht in einer Unit, die ein Testframework einbindet (Aufrufhierarchie wie
/// callers). findings: Befunde in der Zeile der Stelle aus TQuerySource.Findings.</remarks>
unit Atlas.Common.Query.Engine;

interface

uses
  System.SysUtils,
  Atlas.Common.Metrics.Collector,
  Atlas.Common.Query.Contract;

type
  TCodeQueryEngine = class
  public
    /// <summary>Wertet ARequest über ASource aus; Fehler (Syntax, Abbruch) stehen im Ergebnis. ACollector hält die
    /// Metriken unveränderter Dateien zwischen Abfragen; nil = eigener für diese Abfrage.</summary>
    class function Run(const ASource: TQuerySource; const ARequest: TQueryRequest;
      ACollector: TMetricsCollector): TQueryResult; static;
    /// <summary>Text ohne Typargumente und ohne Unit: Vcl.Forms.TForm → TForm, TList&lt;T&gt; → TList.</summary>
    class function ShortName(const AName: string): string; static;
    /// <summary>Nennt eine uses-Liste AUses die Unit AUnit (auch mit bzw. ohne Namensraum aus ANamespaces)?
    /// </summary>
    class function UsesUnit(const AUses: TArray<string>; const AUnit: string;
      const ANamespaces: TArray<string>): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Text.PathKeys,
  Atlas.Common.Index.Contract,
  Atlas.Common.Metrics.Contract,
  Atlas.Common.Architecture.UsesGraph,
  Atlas.Common.Pascal.RoutineSignatures,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Semantics.ConsideredUsed,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Semantics.SignatureSearch,
  Atlas.Common.Query.Catalog,
  Atlas.Common.Query.Language,
  Atlas.Common.Query.Internals.Engine.Units,
  Atlas.Common.Query.Engine.Plan,
  Atlas.Common.Query.Internals.Engine.Sorting,
  Atlas.Common.Query.Internals.Engine.Usages,
  Atlas.Common.Query.Internals.Engine.Grouping,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Architecture.Contract,
  Atlas.Common.Index.Visibility;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TQueryEngineText = (QueryCancelled, Inferred, Yes, No);

const
  cTexts: array[TQueryEngineText] of TAtlasText = (
    (De: 'Abfrage abgebrochen'; En: 'Query cancelled'),
    (De: 'erschlossen: %s (%s)'; En: 'inferred: %s (%s)'),
    (De: 'ja'; En: 'yes'),
    (De: 'nein'; En: 'no'));

{$SCOPEDENUMS OFF}

type
  EQueryCancelled = class(Exception);

  TQueryFacts = class
  private
    FSource: TQuerySource;
    FCollector: TMetricsCollector;
    FUnits: TObjectList<TQueryUnit>;
    FGraph: TUsesGraph;
    FInterfaceNames: TDictionary<string, TArray<string>>;
    /// <summary>Abgleich je Muster von signature matches (#2610), über alle Elemente gemerkt.</summary>
    FSignatures: TObjectDictionary<string, TSignatureMatcher>;
    /// <summary>Gesuchtes Symbol der Menge usages wie in der Bedingung.</summary>
    FUsageSymbol: string;
    /// <summary>Unit|Routine (klein) → getestet; Unit-Name (klein) → Testunit; Datei (klein) → Zeilen mit Befunden.
    /// </summary>
    FTested: TDictionary<string, Boolean>;
    /// <summary>Unit|Routine (klein) → Aufrufer in einer Testunit, die diese Unit direkt einbindet.</summary>
    FTestedNearby: TDictionary<string, Boolean>;
    FTestUnits: TDictionary<string, Boolean>;
    /// <summary>Dateien aller Testunits im Umfang; gilt, sobald FTested einen Eintrag hat.</summary>
    FTestFiles: TArray<string>;
    FFindings: TDictionary<string, TArray<Integer>>;
    /// <summary>Dateien, die HasNoFindings geprüft hat.</summary>
    FExampleFiles: Integer;
    function IsTestUnit(const AUnitName: string): Boolean;
    /// <summary>Dateien der Testunits im Umfang, die die Unit AUnitName direkt einbinden.</summary>
    function TestFilesUsing(const AUnitName: string): TArray<string>;
    /// <summary>Dateien aller Testunits im Umfang.</summary>
    function AllTestFiles: TArray<string>;
    /// <summary>Ruft eine der Testunits AFiles die Routine ARoutine (Typ.Name) der Unit AUnitName auf? Ohne Dateien
    /// False.</summary>
    function HasTestCaller(const AUnitName, ARoutine: string; const AFiles: TArray<string>): Boolean;
    function Ancestry(AUnit: TQueryUnit): TAncestry;
    function Graph: TUsesGraph;
    function CountsOf(AElement: TQueryElement): TTypeCounts;
    function MetricValue(AElement: TQueryElement; AKind: TMetricKind): TQueryValue;
    function CallsOf(AElement: TQueryElement; AIncoming: Boolean): TArray<TQueryCall>;
    /// <summary>Typ, um den es geht: das Element selbst oder der Typ, der das Mitglied deklariert.</summary>
    function TypeOf(AElement: TQueryElement; out ALocation: TSymbolLocation): Boolean;
    /// <summary>Kurznamen der Typ-Kette ab ALocation: der Typ selbst, die Vorfahren aus dem Index und die
    /// Vorfahren, wie sie geschrieben sind (auch wenn sie nicht im Index stehen).</summary>
    function Chain(AUnit: TQueryUnit; const ALocation: TSymbolLocation): TArray<TSymbolLocation>;
    function InterfaceClosure(const AName: string): TArray<string>;
    function Inherits(AElement: TQueryElement; const AName: string): Boolean;
    function Implements(AElement: TQueryElement; const AName: string): Boolean;
    function UsesTarget(AElement: TQueryElement; const AName: string): Boolean;
    function CallsTarget(AElement: TQueryElement; const AName: string): Boolean;
    function HasAttribute(AElement: TQueryElement; const AName: string): Boolean;
    function SignatureMatches(AElement: TQueryElement; const APattern: string): Boolean;
    procedure CheckCancelled;
    procedure AddUnitElements(AUnit: TQueryUnit; AEntity: TQueryEntity; AList: TObjectList<TQueryElement>;
      ASeen: TDictionary<string, Integer>);
    procedure AddUnitUsages(AUnit: TQueryUnit; AList: TObjectList<TQueryElement>);
    function TryUsageValue(AElement: TQueryElement; const AField: string; out AValue: TQueryValue): Boolean;
    function TryPlainValue(AElement: TQueryElement; const AField: string; out AValue: TQueryValue): Boolean;
    function TryCountValue(AElement: TQueryElement; const AField: string; out AValue: TQueryValue): Boolean;
    function LinesValue(AElement: TQueryElement): TQueryValue;
    function TryMetricValue(AElement: TQueryElement; const AField: string; out AValue: TQueryValue): Boolean;
    function UsedByValue(AElement: TQueryElement): TQueryValue;
    function TryRelationValue(AElement: TQueryElement; const AField: string; out AValue: TQueryValue): Boolean;
    function LogicHolds(AElement: TQueryElement; ANode: TQueryLogicNode): Boolean;
    function PredicateHolds(AElement: TQueryElement; ANode: TQueryPredicateNode): Boolean;
  public
    constructor Create(const ASource: TQuerySource; ACollector: TMetricsCollector);
    destructor Destroy; override;
    /// <summary>tested: Hat die Routine ARoutine (Typ.Name) der Unit AUnitName einen Aufrufer in einer Testunit?
    /// Ohne Aufrufhierarchie Empty, ohne Routine False.</summary>
    function TestedValue(const AUnitName, ARoutine: string): TQueryValue;
    /// <summary>Für die Wahl eines Beispiels: Ruft eine Testunit, die AUnitName direkt einbindet, die Routine ARoutine
    /// auf? Liest nur diese Testunits; die Suche in allen (TestedValue) dauerte je Beispiel Sekunden. Nach
    /// TQueryGroups.cExampleRoutines Suchen False.</summary>
    function TestedNearby(const AUnitName, ARoutine: string): Boolean;
    /// <summary>Für die Wahl eines Beispiels: Hat die Zeile ALine (ab 0) der Datei AFileName keinen Befund? Ohne
    /// Befundquelle True; nach TQueryGroups.cExampleFiles geprüften Dateien False für jede weitere.</summary>
    function HasNoFindings(const AFileName: string; ALine: Integer): Boolean;
    /// <summary>findings: Befunde in Zeile ALine (ab 0) der Datei AFileName; ohne Befundquelle Empty.</summary>
    function FindingsValue(const AFileName: string; ALine: Integer): TQueryValue;
    /// <summary>Elemente der Menge; bei usages die Stellen von ASymbol. Der Aufrufer gibt sie frei.</summary>
    function Elements(AEntity: TQueryEntity; const ASymbol: string): TObjectList<TQueryElement>;
    function Value(AElement: TQueryElement; const AField: string): TQueryValue;
    function Holds(AElement: TQueryElement; ANode: TQueryNode): Boolean;
  end;

const
  /// <summary>Elemente zwischen zwei Blicken auf den Abbruch.</summary>
  cCancelStride = 256;

{ TCodeQueryEngine }

class function TCodeQueryEngine.ShortName(const AName: string): string;
var
  mDot: Integer;
begin
  Result := Trim(TRoutineSignatures.WithoutTypeParams(AName));
  mDot := LastDelimiter('.', Result);
  if mDot > 0 then
  begin
    Result := Copy(Result, mDot + 1, MaxInt);
  end;
  if StartsStr('&', Result) then
  begin
    Delete(Result, 1, 1);
  end;
end;

class function TCodeQueryEngine.UsesUnit(const AUses: TArray<string>; const AUnit: string;
  const ANamespaces: TArray<string>): Boolean;
var
  mName, mNamespace: string;
begin
  for mName in AUses do
  begin
    if SameText(mName, AUnit) then
    begin
      Exit(True);
    end;
    for mNamespace in ANamespaces do
    begin
      if SameText(mNamespace + '.' + mName, AUnit) or SameText(mName, mNamespace + '.' + AUnit) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

{ TQueryFacts }

constructor TQueryFacts.Create(const ASource: TQuerySource; ACollector: TMetricsCollector);
var
  mInScope: TDictionary<string, Boolean>;
  mFileName: string;
  mData: TUnitIndex;
begin
  inherited Create;
  FSource := ASource;
  FCollector := ACollector;
  FUnits := TObjectList<TQueryUnit>.Create(True);
  FInterfaceNames := TDictionary<string, TArray<string>>.Create;
  FSignatures := TObjectDictionary<string, TSignatureMatcher>.Create([doOwnsValues]);
  FTested := TDictionary<string, Boolean>.Create;
  FTestedNearby := TDictionary<string, Boolean>.Create;
  FTestUnits := TDictionary<string, Boolean>.Create;
  FFindings := TDictionary<string, TArray<Integer>>.Create;
  if FSource.Index = nil then
  begin
    Exit;
  end;
  mInScope := TDictionary<string, Boolean>.Create;
  try
    for mFileName in FSource.Files do
    begin
      mInScope.AddOrSetValue(TPathKeys.KeyOf(mFileName), True);
    end;
    for mData in FSource.Index.Units do
    begin
      // Packages kennen nur requires und contains; Bibliotheks-Units gehören nicht zum Projekt.
      if mData.Library_ or SameText(ExtractFileExt(mData.FileName), '.dpk') then
      begin
        Continue;
      end;
      if (mInScope.Count > 0) and not mInScope.ContainsKey(TPathKeys.KeyOf(mData.FileName)) then
      begin
        Continue;
      end;
      FUnits.Add(TQueryUnit.Create(mData, TMetricsCollector.RelativePath(FSource.Root, mData.FileName)));
    end;
  finally
    mInScope.Free;
  end;
end;

destructor TQueryFacts.Destroy;
begin
  FFindings.Free;
  FTestUnits.Free;
  FTestedNearby.Free;
  FTested.Free;
  FGraph.Free;
  FSignatures.Free;
  FInterfaceNames.Free;
  FUnits.Free;
  inherited;
end;

function TQueryFacts.Ancestry(AUnit: TQueryUnit): TAncestry;
begin
  if AUnit.Ancestry = nil then
  begin
    AUnit.Ancestry := TAncestry.Create(FSource.Index, AUnit.Data);
  end;
  Result := AUnit.Ancestry;
end;

function TQueryFacts.Graph: TUsesGraph;
var
  mUnits: TArray<TUnitIndex>;
  mUnit: TQueryUnit;
  mOptions: TUsesGraphOptions;
begin
  if FGraph = nil then
  begin
    mUnits := nil;
    for mUnit in FUnits do
    begin
      mUnits := mUnits + [mUnit.Data];
    end;
    mOptions := TUsesGraphOptions.Default;
    mOptions.Root := FSource.Root;
    mOptions.Namespaces := FSource.Namespaces;
    FGraph := TUsesGraph.Create(mUnits, mOptions);
  end;
  Result := FGraph;
end;

function TQueryFacts.CountsOf(AElement: TQueryElement): TTypeCounts;
begin
  AElement.Owner.LoadCounts;
  if not AElement.Owner.Counts.TryGetValue(UpperCase(AElement.Symbol.QualifiedName), Result) then
  begin
    Result := Default(TTypeCounts);
  end;
end;

function TQueryFacts.MetricValue(AElement: TQueryElement; AKind: TMetricKind): TQueryValue;
var
  mPosition: Integer;
begin
  AElement.Owner.LoadMetrics(FSource, FCollector);
  if AElement.Owner.MetricOf.TryGetValue(AElement.SymbolIndex, mPosition) then
  begin
    Result := TQueryValue.OfNumber(AElement.Owner.Metrics[mPosition].Values[AKind]);
  end
  else
  begin
    // Ohne Rumpf (abstract, external, Interface-Methode) gibt es keine Kennzahl.
    Result := TQueryValue.Empty;
  end;
end;

function TQueryFacts.CallsOf(AElement: TQueryElement; AIncoming: Boolean): TArray<TQueryCall>;
var
  mCall: TQueryCall;
begin
  if not Assigned(FSource.Calls) or AElement.IsUnit then
  begin
    Exit(nil);
  end;
  if AIncoming and not AElement.HasCallers then
  begin
    CheckCancelled;
    AElement.Callers := FSource.Calls(AElement.Location, True, nil);
    AElement.HasCallers := True;
  end
  else if not AIncoming and not AElement.HasCallees then
  begin
    CheckCancelled;
    AElement.Callees := FSource.Calls(AElement.Location, False, nil);
    AElement.HasCallees := True;
  end;
  if AIncoming then
  begin
    Result := AElement.Callers;
  end
  else
  begin
    Result := AElement.Callees;
  end;
  for mCall in Result do
  begin
    if mCall.Inferred and not AElement.Inferred then
    begin
      AElement.Inferred := True;
      AElement.InferredDetail := cTexts[TQueryEngineText.Inferred].Fmt([mCall.Name, mCall.Reason]);
    end;
  end;
end;

function TQueryFacts.TypeOf(AElement: TQueryElement; out ALocation: TSymbolLocation): Boolean;
var
  mSymbol: TIndexSymbol;
  mPosition: Integer;
begin
  ALocation := Default(TSymbolLocation);
  if AElement.IsUnit then
  begin
    Exit(False);
  end;
  mSymbol := AElement.Symbol;
  if mSymbol.Kind in cTypeKinds then
  begin
    ALocation := AElement.Location;
    Exit(True);
  end;
  if mSymbol.Container = '' then
  begin
    Exit(False);
  end;
  AElement.Owner.LoadCounts;
  Result := AElement.Owner.Types.TryGetValue(UpperCase(mSymbol.Container), mPosition);
  if Result then
  begin
    ALocation.UnitName := AElement.Owner.Data.UnitName;
    ALocation.FileName := AElement.Owner.Data.FileName;
    ALocation.Symbol := AElement.Owner.Data.Symbols[mPosition];
  end;
end;

function TQueryFacts.Chain(AUnit: TQueryUnit; const ALocation: TSymbolLocation): TArray<TSymbolLocation>;
var
  mComplete, mObjectMissing: Boolean;
begin
  Result := [ALocation];
  if ALocation.Symbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType] then
  begin
    Result := Result + Ancestry(AUnit).Ancestors(ALocation, mComplete, mObjectMissing);
  end;
end;

function TQueryFacts.Implements(AElement: TQueryElement; const AName: string): Boolean;
var
  mType, mLink: TSymbolLocation;
  mTarget, mName: string;
  mIndex, mFirst: Integer;
begin
  if not TypeOf(AElement, mType) then
  begin
    Exit(False);
  end;
  mTarget := TCodeQueryEngine.ShortName(AName);
  // Ein Interface „setzt um“, wovon es abgeleitet ist.
  if mType.Symbol.Kind = TIndexSymbolKind.InterfaceType then
  begin
    Exit(Inherits(AElement, AName));
  end;
  for mLink in Chain(AElement.Owner, mType) do
  begin
    // Bei Klassen ist der erste Eintrag der Vorfahr, die übrigen sind Interfaces.
    mFirst := 0;
    if mLink.Symbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType] then
    begin
      mFirst := 1;
    end;
    for mIndex := mFirst to High(mLink.Symbol.Ancestors) do
    begin
      for mName in InterfaceClosure(mLink.Symbol.Ancestors[mIndex]) do
      begin
        if SameText(mName, mTarget) then
        begin
          Exit(True);
        end;
      end;
    end;
  end;
  Result := False;
end;

/// <summary>Vorfahren aller Interfaces namens AName im Index, als Kurznamen.</summary>
function InterfaceAncestors(const AIndex: ISymbolIndex; const AName: string): TArray<string>;
var
  mLocation: TSymbolLocation;
  mAncestor: string;
begin
  Result := nil;
  for mLocation in AIndex.FindSymbols(AName) do
  begin
    if mLocation.Symbol.Kind <> TIndexSymbolKind.InterfaceType then
    begin
      Continue;
    end;
    for mAncestor in mLocation.Symbol.Ancestors do
    begin
      Result := Result + [TCodeQueryEngine.ShortName(mAncestor)];
    end;
  end;
end;

function TQueryFacts.InterfaceClosure(const AName: string): TArray<string>;
var
  mKey, mName, mAncestor: string;
  mQueue: TQueue<string>;
  mSeen: TDictionary<string, Boolean>;
begin
  mKey := UpperCase(TCodeQueryEngine.ShortName(AName));
  if FInterfaceNames.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  Result := nil;
  mQueue := TQueue<string>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    mQueue.Enqueue(TCodeQueryEngine.ShortName(AName));
    while mQueue.Count > 0 do
    begin
      mName := mQueue.Dequeue;
      if (mName = '') or mSeen.ContainsKey(UpperCase(mName)) then
      begin
        Continue;
      end;
      mSeen.Add(UpperCase(mName), True);
      Result := Result + [mName];
      for mAncestor in InterfaceAncestors(FSource.Index, mName) do
      begin
        mQueue.Enqueue(mAncestor);
      end;
    end;
  finally
    mSeen.Free;
    mQueue.Free;
  end;
  FInterfaceNames.Add(mKey, Result);
end;

/// <summary>Nennt die Typ-Kette AChain den Vorfahren ATarget (Kurzname)? Der erste Eintrag ist der Typ selbst.
/// </summary>
function ChainNames(const AChain: TArray<TSymbolLocation>; const ATarget: string): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to High(AChain) do
  begin
    // Der erste Eintrag ist der Typ selbst; er erbt nicht von sich. Der Vorfahr, wie er geschrieben ist, zählt
    // auch, wenn er selbst nicht im Index steht (VCL nicht indiziert).
    if ((mIndex > 0) and SameText(TCodeQueryEngine.ShortName(AChain[mIndex].Symbol.Name), ATarget)) or
      ((Length(AChain[mIndex].Symbol.Ancestors) > 0) and
      SameText(TCodeQueryEngine.ShortName(AChain[mIndex].Symbol.Ancestors[0]), ATarget)) then
    begin
      Exit(True);
    end;
  end;
end;

function TQueryFacts.Inherits(AElement: TQueryElement; const AName: string): Boolean;
var
  mType: TSymbolLocation;
  mTarget, mAncestor: string;
begin
  Result := False;
  if not TypeOf(AElement, mType) then
  begin
    Exit;
  end;
  mTarget := TCodeQueryEngine.ShortName(AName);
  if mType.Symbol.Kind <> TIndexSymbolKind.InterfaceType then
  begin
    Exit(ChainNames(Chain(AElement.Owner, mType), mTarget));
  end;
  for mAncestor in mType.Symbol.Ancestors do
  begin
    if MatchText(mTarget, InterfaceClosure(mAncestor)) then
    begin
      Exit(True);
    end;
  end;
end;

function TQueryFacts.UsesTarget(AElement: TQueryElement; const AName: string): Boolean;
begin
  Result := TCodeQueryEngine.UsesUnit(AElement.Owner.Data.InterfaceUses, AName, FSource.Namespaces) or
    TCodeQueryEngine.UsesUnit(AElement.Owner.Data.ImplementationUses, AName, FSource.Namespaces);
end;

function TQueryFacts.CallsTarget(AElement: TQueryElement; const AName: string): Boolean;
var
  mCall: TQueryCall;
  mTarget: string;
begin
  mTarget := TRoutineSignatures.WithoutTypeParams(Trim(AName));
  for mCall in CallsOf(AElement, False) do
  begin
    if SameText(TRoutineSignatures.WithoutTypeParams(mCall.Name), mTarget) or
      ((Pos('.', mTarget) = 0) and SameText(TCodeQueryEngine.ShortName(mCall.Name), mTarget)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TQueryFacts.SignatureMatches(AElement: TQueryElement; const APattern: string): Boolean;
var
  mMatcher: TSignatureMatcher;
  mPattern: TSignaturePattern;
  mError: TSignatureError;
  mHit: TSignatureHit;
begin
  if AElement.IsUnit or (FSource.Index = nil) then
  begin
    Exit(False);
  end;
  if not FSignatures.TryGetValue(APattern, mMatcher) then
  begin
    // Der Parser hat das Muster schon geprüft.
    TSignaturePattern.TryParse(APattern, mPattern, mError);
    mMatcher := TSignatureMatcher.Create(FSource.Index, mPattern);
    FSignatures.Add(APattern, mMatcher);
  end;
  Result := mMatcher.Matches(AElement.Owner.Data, AElement.Symbol, mHit);
end;

function TQueryFacts.HasAttribute(AElement: TQueryElement; const AName: string): Boolean;
var
  mTarget, mName: string;
  mSymbol: TIndexSymbol;
begin
  if AElement.IsUnit then
  begin
    Exit(False);
  end;
  mSymbol := AElement.Symbol;
  // Deklarationen aus $I-Dateien: Attribute stehen in einer anderen Datei.
  if mSymbol.FileName <> '' then
  begin
    Exit(False);
  end;
  AElement.Owner.LoadTokens(FSource);
  mTarget := TCodeQueryEngine.ShortName(AName);
  if EndsText('Attribute', mTarget) and (Length(mTarget) > Length('Attribute')) then
  begin
    mTarget := Copy(mTarget, 1, Length(mTarget) - Length('Attribute'));
  end;
  for mName in TConsideredUsed.AttributesAt(AElement.Owner.Tokens, mSymbol.Range.StartPos) do
  begin
    if SameText(mName, mTarget) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TQueryFacts.CheckCancelled;
begin
  if Assigned(FSource.Cancelled) and FSource.Cancelled() then
  begin
    raise EQueryCancelled.Create(cTexts[TQueryEngineText.QueryCancelled].Text);
  end;
end;

/// <summary>Gehört ASymbol aus AUnit zur Menge AEntity (ohne Prüfung, ob es ein deklariertes Mitglied ist)?
/// </summary>
function TakesSymbol(AEntity: TQueryEntity; AUnit: TQueryUnit; const ASymbol: TIndexSymbol): Boolean;
begin
  case AEntity of
    TQueryEntity.Classes:
      Result := ASymbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType];
    TQueryEntity.Records:
      Result := ASymbol.Kind = TIndexSymbolKind.RecordType;
    TQueryEntity.Interfaces:
      Result := ASymbol.Kind = TIndexSymbolKind.InterfaceType;
    TQueryEntity.Forms:
      Result := (ASymbol.Kind = TIndexSymbolKind.ClassType) and (AUnit.FormClass <> '') and
        SameText(ASymbol.QualifiedName, AUnit.FormClass);
    TQueryEntity.Methods:
      Result := (ASymbol.Kind in cMethodKinds) and (ASymbol.Container <> '');
    TQueryEntity.Routines:
      Result := (ASymbol.Kind = TIndexSymbolKind.Routine) and (ASymbol.Container = '');
    TQueryEntity.Fields:
      Result := (ASymbol.Kind = TIndexSymbolKind.Field) and (ASymbol.Container <> '');
    TQueryEntity.Properties:
      Result := (ASymbol.Kind = TIndexSymbolKind.Property_) and (ASymbol.Container <> '');
  else
    Result := False;
  end;
end;

/// <summary>Schlüssel, unter dem ein Element nur einmal zählt: Typen mit Vorwärtsdeklaration und Deklaration,
/// Routinen mit Deklaration im interface und Rumpf im implementation; '' = jedes Symbol zählt.</summary>
function ElementKey(AEntity: TQueryEntity; const ASymbol: TIndexSymbol): string;
begin
  if AEntity in TQueryCatalog.cTypeEntities then
  begin
    Result := UpperCase(ASymbol.QualifiedName);
  end
  else if AEntity = TQueryEntity.Routines then
  begin
    Result := UpperCase(ASymbol.Name) + '(' + UpperCase(string.Join(',', ASymbol.ParamTypes)) + ')';
  end
  else
  begin
    Result := '';
  end;
end;

function NewElement(AUnit: TQueryUnit; ASymbolIndex: Integer): TQueryElement;
begin
  Result := TQueryElement.Create;
  Result.Owner := AUnit;
  Result.SymbolIndex := ASymbolIndex;
end;

/// <summary>Steht unter AKey schon ein Element in AList? Bei Typen gilt dann die spätere Deklaration AIndex,
/// bei Routinen bleibt die erste. Sonst wird AKey für das nächste Element vorgemerkt.</summary>
function IsSeenElement(AEntity: TQueryEntity; const AKey: string; AIndex: Integer; AList: TObjectList<TQueryElement>;
  ASeen: TDictionary<string, Integer>): Boolean;
var
  mSlot: Integer;
begin
  Result := (AKey <> '') and ASeen.TryGetValue(AKey, mSlot);
  if Result and (AEntity in TQueryCatalog.cTypeEntities) then
  begin
    AList[mSlot].SymbolIndex := AIndex;
  end
  else if not Result and (AKey <> '') then
  begin
    ASeen.Add(AKey, AList.Count);
  end;
end;

procedure TQueryFacts.AddUnitElements(AUnit: TQueryUnit; AEntity: TQueryEntity; AList: TObjectList<TQueryElement>;
  ASeen: TDictionary<string, Integer>);
var
  mIndex: Integer;
  mSymbol: TIndexSymbol;
begin
  if AEntity in TQueryCatalog.cMemberEntities then
  begin
    AUnit.LoadCounts;
  end;
  for mIndex := 0 to High(AUnit.Data.Symbols) do
  begin
    mSymbol := AUnit.Data.Symbols[mIndex];
    if TakesSymbol(AEntity, AUnit, mSymbol) and
      (not (AEntity in TQueryCatalog.cMemberEntities) or AUnit.Declared[mIndex]) and
      not IsSeenElement(AEntity, ElementKey(AEntity, mSymbol), mIndex, AList, ASeen) then
    begin
      AList.Add(NewElement(AUnit, mIndex));
    end;
  end;
end;

function TQueryFacts.TryCountValue(AElement: TQueryElement; const AField: string; out AValue: TQueryValue): Boolean;
begin
  Result := True;
  case IndexText(AField, ['classes', 'methods', 'fields', 'properties', 'overrides', 'uses']) of
    0:
      begin
        AElement.Owner.LoadCounts;
        AValue := TQueryValue.OfNumber(AElement.Owner.ClassCount);
      end;
    1:
      if AElement.IsUnit then
      begin
        AElement.Owner.LoadCounts;
        AValue := TQueryValue.OfNumber(AElement.Owner.RoutineCount);
      end
      else
      begin
        AValue := TQueryValue.OfNumber(CountsOf(AElement).Methods);
      end;
    2:
      AValue := TQueryValue.OfNumber(CountsOf(AElement).Fields);
    3:
      AValue := TQueryValue.OfNumber(CountsOf(AElement).Properties);
    4:
      if AElement.Symbol.Kind in cMethodKinds then
      begin
        AValue := TQueryValue.OfNumber(Ord(AElement.Symbol.HasDirective('override')));
      end
      else
      begin
        AValue := TQueryValue.OfNumber(CountsOf(AElement).Overrides);
      end;
    5:
      AValue := TQueryValue.OfNumber(Length(AElement.Owner.Data.InterfaceUses) +
        Length(AElement.Owner.Data.ImplementationUses));
  else
    Result := False;
  end;
end;

function LineValue(AElement: TQueryElement): TQueryValue;
begin
  if AElement.IsUnit then
  begin
    Result := TQueryValue.OfNumber(1);
  end
  else
  begin
    Result := TQueryValue.OfNumber(AElement.Symbol.SelectionRange.StartPos.Line + 1);
  end;
end;

function TypeValue(const ASymbol: TIndexSymbol): TQueryValue;
var
  mText: string;
begin
  mText := ASymbol.TypeName;
  if ASymbol.TypeArgs <> '' then
  begin
    mText := mText + '<' + ASymbol.TypeArgs + '>';
  end;
  Result := TQueryValue.OfText(mText);
end;

function AncestorValue(const ASymbol: TIndexSymbol): TQueryValue;
begin
  if Length(ASymbol.Ancestors) > 0 then
  begin
    Result := TQueryValue.OfText(ASymbol.Ancestors[0]);
  end
  else if ASymbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType] then
  begin
    Result := TQueryValue.OfText('TObject');
  end
  else
  begin
    Result := TQueryValue.OfText('');
  end;
end;

/// <summary>Wahrheitswert mit "ja"/"nein" in der Sprache der Ausgabe.</summary>
function FlagValue(AValue: Boolean): TQueryValue;
var
  mCaption: TQueryEngineText;
begin
  mCaption := TQueryEngineText.No;
  if AValue then
  begin
    mCaption := TQueryEngineText.Yes;
  end;
  Result := TQueryValue.OfFlag(AValue, cTexts[mCaption].Text);
end;

function TQueryFacts.TryPlainValue(AElement: TQueryElement; const AField: string; out AValue: TQueryValue): Boolean;
begin
  Result := True;
  case IndexText(AField, ['name', 'unit', 'path', 'line', 'class', 'visibility', 'type', 'params', 'virtual',
    'ancestor']) of
    0:
      AValue := TQueryValue.OfText(AElement.Name);
    1:
      AValue := TQueryValue.OfText(AElement.Owner.Data.UnitName);
    2:
      AValue := TQueryValue.OfText(TMetricsCollector.RelativePath(FSource.Root, AElement.Location.FileName));
    3:
      AValue := LineValue(AElement);
    4:
      AValue := TQueryValue.OfText(AElement.Symbol.Container);
    5:
      AValue := TQueryValue.OfText(VisibilityKeyword(AElement.Symbol.Visibility));
    6:
      AValue := TypeValue(AElement.Symbol);
    7:
      AValue := TQueryValue.OfNumber(AElement.Symbol.MaxArgs);
    8:
      AValue := FlagValue(AElement.Symbol.IsVirtual);
    9:
      AValue := AncestorValue(AElement.Symbol);
  else
    Result := False;
  end;
end;

function TQueryFacts.LinesValue(AElement: TQueryElement): TQueryValue;
var
  mSymbol: TIndexSymbol;
begin
  if AElement.IsUnit then
  begin
    AElement.Owner.LoadLength(FSource);
    if AElement.Owner.UnitLength < 0 then
    begin
      Exit(TQueryValue.Empty);
    end;
    Exit(TQueryValue.OfNumber(AElement.Owner.UnitLength));
  end;
  mSymbol := AElement.Symbol;
  if mSymbol.Kind in cRoutineKinds then
  begin
    Result := MetricValue(AElement, TMetricKind.MethodLength);
  end
  else
  begin
    Result := TQueryValue.OfNumber(mSymbol.Range.EndPos.Line - mSymbol.Range.StartPos.Line + 1);
  end;
end;

function TQueryFacts.TryMetricValue(AElement: TQueryElement; const AField: string; out AValue: TQueryValue): Boolean;
begin
  Result := True;
  case IndexText(AField, ['lines', 'complexity', 'cognitive', 'nesting', 'locals', 'exits']) of
    0:
      AValue := LinesValue(AElement);
    1:
      AValue := MetricValue(AElement, TMetricKind.Cyclomatic);
    2:
      AValue := MetricValue(AElement, TMetricKind.Cognitive);
    3:
      AValue := MetricValue(AElement, TMetricKind.NestingDepth);
    4:
      AValue := MetricValue(AElement, TMetricKind.LocalCount);
    5:
      AValue := MetricValue(AElement, TMetricKind.ExitPoints);
  else
    Result := False;
  end;
end;

function TQueryFacts.UsedByValue(AElement: TQueryElement): TQueryValue;
var
  mNode: Integer;
begin
  mNode := Graph.IndexOfFile(AElement.Owner.Data.FileName);
  if mNode < 0 then
  begin
    Result := TQueryValue.OfNumber(0);
  end
  else
  begin
    Result := TQueryValue.OfNumber(Length(Graph.DirectDependents(mNode, [TUsesSection.Interface_,
      TUsesSection.Implementation_])));
  end;
end;

function TQueryFacts.TryRelationValue(AElement: TQueryElement; const AField: string;
  out AValue: TQueryValue): Boolean;
var
  mField: Integer;
begin
  Result := True;
  mField := IndexText(AField, ['callers', 'callees', 'usedBy', 'components']);
  case mField of
    0, 1:
      if Assigned(FSource.Calls) then
      begin
        AValue := TQueryValue.OfNumber(Length(CallsOf(AElement, mField = 0)));
      end
      else
      begin
        AValue := TQueryValue.Empty;
      end;
    2:
      AValue := UsedByValue(AElement);
    3:
      begin
        AElement.Owner.LoadForm(FSource);
        AValue := TQueryValue.OfNumber(AElement.Owner.FormComponents);
      end;
  else
    Result := False;
  end;
end;

function TQueryFacts.LogicHolds(AElement: TQueryElement; ANode: TQueryLogicNode): Boolean;
var
  mItem: TQueryNode;
  mAll: Boolean;
begin
  // and: gilt, bis ein Glied nicht gilt; or: gilt nicht, bis ein Glied gilt.
  mAll := ANode.Logic = TQueryLogic.And_;
  for mItem in ANode.Items do
  begin
    if Holds(AElement, mItem) <> mAll then
    begin
      Exit(not mAll);
    end;
  end;
  Result := mAll;
end;

function TQueryFacts.PredicateHolds(AElement: TQueryElement; ANode: TQueryPredicateNode): Boolean;
begin
  case ANode.Kind of
    TQueryPredicateKind.Inherits:
      Result := Inherits(AElement, ANode.Argument);
    TQueryPredicateKind.Implements:
      Result := Implements(AElement, ANode.Argument);
    TQueryPredicateKind.Uses_:
      Result := UsesTarget(AElement, ANode.Argument);
    TQueryPredicateKind.Calls:
      Result := CallsTarget(AElement, ANode.Argument);
    TQueryPredicateKind.Signature:
      Result := SignatureMatches(AElement, ANode.Argument);
  else
    Result := HasAttribute(AElement, ANode.Argument);
  end;
end;

function ValueHolds(const AValue: TQueryValue; AOperator: TQueryOperator; const AExpected: TQueryValue): Boolean;
var
  mOrder: Integer;
begin
  if AValue.Kind = TQueryValueKind.None then
  begin
    Exit(False);
  end;
  if AOperator in [TQueryOperator.Like, TQueryOperator.NotLike] then
  begin
    Result := TConsideredUsed.Matches(AExpected.Text, AValue.Text);
    if AOperator = TQueryOperator.NotLike then
    begin
      Result := not Result;
    end;
    Exit;
  end;
  if AValue.Kind = TQueryValueKind.Text then
  begin
    mOrder := CompareText(AValue.Text, AExpected.Text);
  end
  else if AValue.Number < AExpected.Number then
  begin
    mOrder := -1;
  end
  else if AValue.Number > AExpected.Number then
  begin
    mOrder := 1;
  end
  else
  begin
    mOrder := 0;
  end;
  case AOperator of
    TQueryOperator.Equal:
      Result := mOrder = 0;
    TQueryOperator.NotEqual:
      Result := mOrder <> 0;
    TQueryOperator.Less:
      Result := mOrder < 0;
    TQueryOperator.Greater:
      Result := mOrder > 0;
    TQueryOperator.LessEqual:
      Result := mOrder <= 0;
  else
    Result := mOrder >= 0;
  end;
end;

procedure TQueryFacts.AddUnitUsages(AUnit: TQueryUnit; AList: TObjectList<TQueryElement>);
var
  mUsage: TQueryUsage;
  mElement: TQueryElement;
begin
  for mUsage in AUnit.UsagesOf(FSource, TCodeQueryEngine.ShortName(FUsageSymbol)) do
  begin
    mElement := NewElement(AUnit, -1);
    mElement.IsUsage := True;
    mElement.Usage := mUsage;
    AList.Add(mElement);
  end;
end;

function TQueryFacts.IsTestUnit(const AUnitName: string): Boolean;
var
  mData: TUnitIndex;
begin
  if not FTestUnits.TryGetValue(LowerCase(AUnitName), Result) then
  begin
    Result := FSource.Index.FindUnit(AUnitName, mData) and
      TPascalUses.UsesTestFramework(mData.InterfaceUses + mData.ImplementationUses);
    FTestUnits.Add(LowerCase(AUnitName), Result);
  end;
end;

/// <summary>Ort der Deklaration der Routine ARoutine (Typ.Name) in AData: das erste Symbol der Routine (Deklaration
/// vor Rumpf); False ohne.</summary>
function RoutineLocation(const AData: TUnitIndex; const ARoutine: string; out ALocation: TSymbolLocation): Boolean;
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in AData.Symbols do
  begin
    if (mSymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine]) and
      SameText(mSymbol.QualifiedName, ARoutine) then
    begin
      ALocation.UnitName := AData.UnitName;
      ALocation.FileName := AData.SymbolFile(mSymbol);
      ALocation.Symbol := mSymbol;
      Exit(True);
    end;
  end;
  Result := False;
end;

function TQueryFacts.TestFilesUsing(const AUnitName: string): TArray<string>;
var
  mNode, mUser: Integer;
begin
  Result := nil;
  mNode := Graph.IndexOf(AUnitName);
  if mNode < 0 then
  begin
    Exit;
  end;
  for mUser in Graph.DirectDependents(mNode, cAllUsesSections) do
  begin
    if IsTestUnit(Graph.Node(mUser).UnitName) then
    begin
      Result := Result + [Graph.Node(mUser).FileName];
    end;
  end;
end;

function TQueryFacts.AllTestFiles: TArray<string>;
var
  mUnit: TQueryUnit;
begin
  Result := nil;
  for mUnit in FUnits do
  begin
    if IsTestUnit(mUnit.Data.UnitName) then
    begin
      Result := Result + [mUnit.Data.FileName];
    end;
  end;
end;

function TQueryFacts.HasTestCaller(const AUnitName, ARoutine: string; const AFiles: TArray<string>): Boolean;
var
  mData: TUnitIndex;
  mLocation: TSymbolLocation;
  mCall: TQueryCall;
begin
  Result := False;
  // Die Aufrufersuche liest eine leere Dateiliste als „überall“.
  if (AFiles = nil) or (ARoutine = '') or not FSource.Index.FindUnit(AUnitName, mData) or
    not RoutineLocation(mData, ARoutine, mLocation) then
  begin
    Exit;
  end;
  CheckCancelled;
  for mCall in FSource.Calls(mLocation, True, AFiles) do
  begin
    Result := Result or IsTestUnit(mCall.UnitName);
  end;
end;

function TQueryFacts.TestedNearby(const AUnitName, ARoutine: string): Boolean;
var
  mKey: string;
begin
  mKey := LowerCase(AUnitName + '|' + ARoutine);
  if FTested.TryGetValue(mKey, Result) or FTestedNearby.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  Result := False;
  if (ARoutine = '') or (FTestedNearby.Count >= TQueryGroups.cExampleRoutines) then
  begin
    Exit;
  end;
  if Assigned(FSource.Calls) and (FSource.Index <> nil) then
  begin
    Result := HasTestCaller(AUnitName, ARoutine, TestFilesUsing(AUnitName));
  end;
  FTestedNearby.Add(mKey, Result);
end;

function TQueryFacts.TestedValue(const AUnitName, ARoutine: string): TQueryValue;
var
  mKey: string;
  mTested: Boolean;
begin
  if not Assigned(FSource.Calls) or (FSource.Index = nil) then
  begin
    Exit(TQueryValue.Empty);
  end;
  mKey := LowerCase(AUnitName + '|' + ARoutine);
  if not FTested.TryGetValue(mKey, mTested) then
  begin
    if FTested.Count = 0 then
    begin
      FTestFiles := AllTestFiles;
    end;
    mTested := HasTestCaller(AUnitName, ARoutine, FTestFiles);
    FTested.Add(mKey, mTested);
  end;
  Result := FlagValue(mTested);
end;

function TQueryFacts.FindingsValue(const AFileName: string; ALine: Integer): TQueryValue;
var
  mLines: TArray<Integer>;
  mLine, mCount: Integer;
begin
  if not Assigned(FSource.Findings) then
  begin
    Exit(TQueryValue.Empty);
  end;
  if not FFindings.TryGetValue(TPathKeys.KeyOf(AFileName), mLines) then
  begin
    CheckCancelled;
    mLines := FSource.Findings(AFileName);
    FFindings.Add(TPathKeys.KeyOf(AFileName), mLines);
  end;
  mCount := 0;
  for mLine in mLines do
  begin
    Inc(mCount, Ord(mLine = ALine));
  end;
  Result := TQueryValue.OfNumber(mCount);
end;

function TQueryFacts.HasNoFindings(const AFileName: string; ALine: Integer): Boolean;
begin
  if Assigned(FSource.Findings) and not FFindings.ContainsKey(TPathKeys.KeyOf(AFileName)) then
  begin
    if FExampleFiles >= TQueryGroups.cExampleFiles then
    begin
      Exit(False);
    end;
    Inc(FExampleFiles);
  end;
  Result := FindingsValue(AFileName, ALine).Number = 0;
end;

function TQueryFacts.TryUsageValue(AElement: TQueryElement; const AField: string; out AValue: TQueryValue): Boolean;
begin
  Result := True;
  case IndexText(AField, ['symbol', 'kind', 'routine', 'pattern', 'example', 'line', 'tested', 'findings']) of
    0:
      AValue := TQueryValue.OfText(FUsageSymbol);
    1:
      AValue := TQueryValue.OfText(AElement.Usage.KindName);
    2:
      AValue := TQueryValue.OfText(AElement.Usage.Routine);
    3:
      AValue := TQueryValue.OfText(AElement.Usage.Pattern);
    4:
      AValue := TQueryValue.OfText(AElement.Usage.Example);
    5:
      AValue := TQueryValue.OfNumber(AElement.Usage.Range.StartPos.Line + 1);
    6:
      AValue := TestedValue(AElement.Owner.Data.UnitName, AElement.Usage.Routine);
    7:
      AValue := FindingsValue(AElement.Location.FileName, AElement.Usage.Range.StartPos.Line);
  else
    Result := False;
  end;
end;

function TQueryFacts.Elements(AEntity: TQueryEntity; const ASymbol: string): TObjectList<TQueryElement>;
var
  mUnit: TQueryUnit;
  mSeen: TDictionary<string, Integer>;
begin
  FUsageSymbol := ASymbol;
  Result := TObjectList<TQueryElement>.Create(True);
  mSeen := TDictionary<string, Integer>.Create;
  try
    try
      for mUnit in FUnits do
      begin
        CheckCancelled;
        if AEntity = TQueryEntity.Units then
        begin
          Result.Add(NewElement(mUnit, -1));
          Continue;
        end;
        if AEntity = TQueryEntity.Usages then
        begin
          AddUnitUsages(mUnit, Result);
          Continue;
        end;
        if AEntity = TQueryEntity.Forms then
        begin
          mUnit.LoadForm(FSource);
        end;
        mSeen.Clear;
        AddUnitElements(mUnit, AEntity, Result, mSeen);
      end;
    except
      // Abbruch (EQueryCancelled) mitten im Sammeln: die Liste gehört noch niemandem.
      Result.Free;
      raise;
    end;
  finally
    mSeen.Free;
  end;
end;

function TQueryFacts.Value(AElement: TQueryElement; const AField: string): TQueryValue;
begin
  if AElement.IsUsage and TryUsageValue(AElement, AField, Result) then
  begin
    Exit;
  end;
  if not TryPlainValue(AElement, AField, Result) and not TryCountValue(AElement, AField, Result) and
    not TryMetricValue(AElement, AField, Result) and not TryRelationValue(AElement, AField, Result) then
  begin
    Result := TQueryValue.Empty;
  end;
end;

function TQueryFacts.Holds(AElement: TQueryElement; ANode: TQueryNode): Boolean;
var
  mCompare: TQueryCompareNode;
begin
  if ANode = nil then
  begin
    Result := True;
  end
  else if ANode is TQueryLogicNode then
  begin
    Result := LogicHolds(AElement, TQueryLogicNode(ANode));
  end
  else if ANode is TQueryNotNode then
  begin
    Result := not Holds(AElement, TQueryNotNode(ANode).Inner);
  end
  else if ANode is TQueryPredicateNode then
  begin
    Result := PredicateHolds(AElement, TQueryPredicateNode(ANode));
  end
  else
  begin
    mCompare := ANode as TQueryCompareNode;
    Result := ValueHolds(Value(AElement, mCompare.Field.Name), mCompare.Comparison, mCompare.Value);
  end;
end;

function RowOf(AElement: TQueryElement; const ARoot: string): TQueryRow;
var
  mSymbol: TIndexSymbol;
begin
  Result := Default(TQueryRow);
  Result.Name := AElement.Name;
  Result.UnitName := AElement.Owner.Data.UnitName;
  Result.FileName := AElement.Location.FileName;
  Result.Path := TMetricsCollector.RelativePath(ARoot, Result.FileName);
  if AElement.IsUsage then
  begin
    Result.Range := AElement.Usage.Range;
  end
  else if not AElement.IsUnit then
  begin
    mSymbol := AElement.Symbol;
    Result.Container := mSymbol.Container;
    Result.Range := mSymbol.SelectionRange;
  end;
  Result.Values := AElement.Values;
  Result.Inferred := AElement.Inferred;
  Result.InferredDetail := AElement.InferredDetail;
end;

/// <summary>Spalten: Name, bei Mitgliedern der Typ, Unit und Zeile, dann die Felder der Abfrage und weitere
/// gewünschte (AFields); bei usages dazu Symbol, Art, Routine und Muster, mit group by das Beispiel.</summary>
function QueryColumns(AAst: TQueryAst; const AFields: TArray<string>): TArray<string>;
var
  mName: string;
  mField: TQueryFieldInfo;
  mExtra: TArray<string>;
begin
  mExtra := nil;
  if AAst.Entity = TQueryEntity.Usages then
  begin
    mExtra := ['symbol', 'kind', 'routine', 'pattern'];
    if AAst.HasGroup then
    begin
      mExtra := mExtra + [TQueryGroups.cExampleColumn];
    end;
  end;
  Result := ['name'];
  if AAst.Entity in TQueryCatalog.cMemberEntities then
  begin
    Result := Result + ['class'];
  end;
  if AAst.Entity <> TQueryEntity.Units then
  begin
    Result := Result + ['unit', 'line'];
  end;
  for mName in AAst.UsedFields + AFields + mExtra do
  begin
    if (IndexText(mName, Result) < 0) and TQueryCatalog.TryField(mName, mField) and
      (AAst.Entity in mField.Entities) then
    begin
      Result := Result + [mField.Name];
    end;
  end;
end;

/// <summary>Zeilen der Elemente, für die die Bedingung von AAst gilt, mit den Werten der Spalten von AResult.
/// </summary>
procedure CollectRows(AFacts: TQueryFacts; AAst: TQueryAst; const ARoot: string; var AResult: TQueryResult;
  ARows: TList<TQueryRow>);
var
  mElements: TObjectList<TQueryElement>;
  mElement: TQueryElement;
  mIndex, mCount: Integer;
  mRow: TQueryRow;
begin
  mElements := AFacts.Elements(AAst.Entity, AAst.SymbolFilter);
  try
    mCount := 0;
    for mElement in mElements do
    begin
      Inc(mCount);
      if mCount mod cCancelStride = 0 then
      begin
        AFacts.CheckCancelled;
      end;
      if not AFacts.Holds(mElement, AAst.Condition) then
      begin
        Continue;
      end;
      SetLength(mElement.Values, Length(AResult.Columns));
      for mIndex := 0 to High(AResult.Columns) do
      begin
        mElement.Values[mIndex] := AFacts.Value(mElement, AResult.Columns[mIndex]);
      end;
      mRow := RowOf(mElement, ARoot);
      ARows.Add(mRow);
      Inc(AResult.InferredCount, Ord(mRow.Inferred));
    end;
  finally
    mElements.Free;
  end;
end;

/// <summary>Höchstzahl der Zeilen aus limit der Abfrage und der Anfrage (0 bzw. -1 = keine Grenze).</summary>
function RowLimit(AAst: TQueryAst; const ARequest: TQueryRequest; ACount: Integer): Integer;
begin
  Result := ACount;
  if (AAst.Limit >= 0) and (AAst.Limit < Result) then
  begin
    Result := AAst.Limit;
  end;
  if (ARequest.Limit > 0) and (ARequest.Limit < Result) then
  begin
    Result := ARequest.Limit;
  end;
end;

/// <summary>Sortiert ARows nach order by und legt die ersten bis zur Grenze in AResult ab.</summary>
procedure TakeRows(AAst: TQueryAst; const ARequest: TQueryRequest; ARows: TList<TQueryRow>;
  var AResult: TQueryResult);
var
  mOrderColumn, mIndex: Integer;
begin
  mOrderColumn := -1;
  if AAst.HasOrder then
  begin
    mOrderColumn := AResult.ColumnOf(AAst.OrderField.Name);
  end;
  ARows.Sort(TQueryRowSorting.RowComparer(mOrderColumn, AAst.Descending));
  AResult.Total := ARows.Count;
  SetLength(AResult.Rows, RowLimit(AAst, ARequest, ARows.Count));
  for mIndex := 0 to High(AResult.Rows) do
  begin
    AResult.Rows[mIndex] := ARows[mIndex];
  end;
end;

/// <summary>Wahl des Beispiels je Gruppe: bei usages bevorzugt eine getestete Routine ohne Befunde (#3924), sonst die
/// erste Zeile. ARoutineColumn ist die Spalte routine der ungruppierten Zeilen.</summary>
function GroupOptions(AFacts: TQueryFacts; AAst: TQueryAst; ARoutineColumn: Integer): TQueryGroupOptions;
begin
  Result := Default(TQueryGroupOptions);
  if AAst.Entity = TQueryEntity.Usages then
  begin
    Result.Preferred :=
      function(const ARow: TQueryRow): Boolean
      begin
        Result := AFacts.TestedNearby(ARow.UnitName, TQueryResult.CellText(ARow, ARoutineColumn));
      end;
    Result.Clean :=
      function(const ARow: TQueryRow): Boolean
      begin
        Result := AFacts.HasNoFindings(ARow.FileName, ARow.Range.StartPos.Line);
      end;
  end;
end;

/// <summary>group by: fasst ARows nach Unit und Zeile sortiert zusammen und legt die ersten Gruppen bis zur Grenze in
/// AResult ab; dessen Spalten werden Feld, count und example. Beispiele und Stellen nur für diese Gruppen.</summary>
procedure TakeGroups(AFacts: TQueryFacts; AAst: TQueryAst; const ARequest: TQueryRequest; ARows: TList<TQueryRow>;
  var AResult: TQueryResult);
var
  mGroups: TQueryGroups;
  mOptions: TQueryGroupOptions;
  mIndex: Integer;
begin
  ARows.Sort(TQueryRowSorting.RowComparer(-1, False));
  mOptions := GroupOptions(AFacts, AAst, AResult.ColumnOf('routine'));
  mGroups := TQueryGroups.Create(AResult.Columns, ARows.ToArray, AAst.GroupField.Name);
  try
    AResult.Columns := mGroups.Columns;
    ARows.Clear;
    ARows.AddRange(mGroups.Rows);
    TakeRows(AAst, ARequest, ARows, AResult);
    mOptions.Members := TQueryGroups.MembersPerGroup(AResult.Rows, ARequest.Members);
    for mIndex := 0 to High(AResult.Rows) do
    begin
      mGroups.Complete(AResult.Rows[mIndex], mOptions);
    end;
  finally
    mGroups.Free;
  end;
end;

class function TCodeQueryEngine.Run(const ASource: TQuerySource; const ARequest: TQueryRequest;
  ACollector: TMetricsCollector): TQueryResult;
var
  mAst: TQueryAst;
  mError, mSuggestion: string;
  mColumn: Integer;
  mFacts: TQueryFacts;
  mRows: TList<TQueryRow>;
  mOwnCollector: TMetricsCollector;
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  Result := Default(TQueryResult);
  Result.Query := ARequest.Query;
  if not TQueryParser.TryParse(ARequest.Query, mAst, mError, mColumn, mSuggestion) then
  begin
    Result.Error := mError;
    Result.ErrorColumn := mColumn;
    Result.Suggestion := mSuggestion;
    Exit;
  end;
  mOwnCollector := nil;
  if ACollector = nil then
  begin
    mOwnCollector := TMetricsCollector.Create;
    ACollector := mOwnCollector;
  end;
  mFacts := nil;
  mRows := TList<TQueryRow>.Create;
  try
    Result.Entity := TQueryCatalog.EntityName(mAst.Entity);
    Result.Columns := QueryColumns(mAst, ARequest.Fields);
    TQueryPlan.OrderByCost(mAst.Condition);
    mFacts := TQueryFacts.Create(ASource, ACollector);
    try
      CollectRows(mFacts, mAst, ASource.Root, Result, mRows);
      if mAst.HasGroup then
      begin
        TakeGroups(mFacts, mAst, ARequest, mRows, Result);
      end
      else
      begin
        TakeRows(mAst, ARequest, mRows, Result);
      end;
    except
      on E: EQueryCancelled do
      begin
        Result.Error := E.Message;
        Result.Rows := nil;
      end;
    end;
  finally
    mRows.Free;
    mFacts.Free;
    mOwnCollector.Free;
    mAst.Free;
    Result.ElapsedMs := mWatch.ElapsedMilliseconds;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Query.Engine', cTexts);

end.
