unit Atlas.IDE.Tests.Testing.Benchmark;

// Benchmarks mit Wiederholungen, Median und Streuung (#2622, tests.benchmark.runs), ohne VCL, Windows und Open Tools
// API, auch unter FPC prüfbar:
// - Messung: Je Test die Dauern (Millisekunden aus dem Bericht, nicht die Prozesszeit) der Läufe nach dem
//   Aufwärmlauf. Median ist die Mitte der sortierten Werte (bei gerader Zahl der Mittelwert der beiden mittleren).
// - Ausreißer: ab vier Läufen gilt ein Wert als Ausreißer, wenn er außerhalb von Q1 − B bis Q3 + B liegt. Die
//   Quartile sind die Mediane der unteren und der oberen Hälfte (bei ungerader Zahl ohne den mittleren Wert), der
//   Rand B ist das 1,5-Fache des Quartilsabstands, mindestens 5 % des Medians (ms-genaue Berichte schwanken sonst
//   schon bei gleichen Werten). Median, Streuung, kleinster und größter Wert zählen ohne Ausreißer.
// - Streuung: mittlere absolute Abweichung der behaltenen Werte vom Median („±0,05“).
// - Vergleich zweier Messungen: Der Unterschied ist belastbar, wenn die Bereiche (kleinster bis größter Wert)
//   nicht überlappen, oder wenn der Rangtest von Mann und Whitney (zweiseitig, Normalnäherung mit Korrektur für
//   gleiche Werte und für Stetigkeit, je Messung mindestens vier Werte) unter 5 % liegt. Der Unterschied in Prozent
//   bezieht sich auf die Mediane.
// - Ablage: je Testprojekt eine JSON-Datei (Format 1, UTF-8 ohne BOM, Zeiten in UTC):
//     {"format": 1, "project": "C:\\Projekte\\Demo.Tests.dproj",
//      "tests": [{"test": "demo.tests.tbench.build",
//                 "entries": [{"at": "…", "commit": "3fa81c2…", "runs": [2310, 2412, …]}, …]}, …]}
//   Die Einträge stehen älteste zuerst; je Test bleiben die letzten cMaxEntries. „commit“ ist der Commit der
//   Arbeitskopie, mit „*“ dahinter bei ungespeicherten Änderungen; '' ohne Versionsverwaltung. Gespeichert wird nur
//   lokal: Ein Vergleich über Rechner hinweg sagt nichts.
// - Vergleichsstand: Mit bekanntem Commit der letzte Eintrag eines anderen Commits, sonst die letzte Messung.
// - Auswahl: Ein Benchmark ist ein Test, an dem oder an dessen Fixture die Kategorie aus tests.benchmark.category
//   steht (Vorgabe „Benchmark“); „Benchmark messen“ erscheint nur, wo die Auswahl mindestens einen enthält.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.DUnitX,
  Atlas.IDE.Tests.Testing.Contract.Benchmark;

type
{$SCOPEDENUMS ON}
  /// <summary>Womit eine Messung verglichen wurde.</summary>
  TAtlasBenchmarkBasis = (None, OtherCommit, LastMeasurement);
  /// <summary>Einheit der Anzeige: Millisekunden oder Sekunden.</summary>
  TAtlasBenchmarkUnit = (Milliseconds, Seconds);
{$SCOPEDENUMS OFF}

  /// <summary>Auswertung der Läufe eines Tests.</summary>
  TAtlasBenchmarkStats = record
    /// <summary>Dauern aller Läufe in Millisekunden in der Reihenfolge der Läufe (ohne Aufwärmlauf).</summary>
    Runs: TArray<Int64>;
    /// <summary>Behaltene Dauern (ohne Ausreißer), aufsteigend.</summary>
    Kept: TArray<Int64>;
    /// <summary>Nummern der Ausreißer unter den Läufen (ab 1).</summary>
    Outliers: TArray<Integer>;
    /// <summary>Median, Streuung (mittlere Abweichung vom Median), kleinster und größter Wert der behaltenen Dauern
    /// in Millisekunden.</summary>
    Median: Double;
    Spread: Double;
    Min: Int64;
    Max: Int64;
    /// <summary>Mindestens ein Lauf.</summary>
    function Valid: Boolean;
    /// <summary>Dauer des Ausreißers AIndex (ab 0 in Outliers).</summary>
    function OutlierMs(AIndex: Integer): Int64;
    /// <summary>Auswertung von ARuns.</summary>
    class function Measure(const ARuns: TArray<Int64>): TAtlasBenchmarkStats; static;
  end;

  /// <summary>Vergleich einer Messung mit einem früheren Stand.</summary>
  TAtlasBenchmarkComparison = record
    Basis: TAtlasBenchmarkBasis;
    /// <summary>Unterschied der Mediane in Prozent des früheren Medians; negativ = schneller.</summary>
    Percent: Double;
    /// <summary>Die Bereiche beider Messungen überlappen nicht.</summary>
    RangesApart: Boolean;
    /// <summary>Zweiseitiger Wert des Rangtests; 1, wenn nicht berechenbar (zu wenige Werte).</summary>
    PValue: Double;
    Reliable: Boolean;
    /// <summary>Vergleich von AAfter mit dem früheren Stand ABefore.</summary>
    class function Compare(const ABefore, AAfter: TAtlasBenchmarkStats;
      ABasis: TAtlasBenchmarkBasis): TAtlasBenchmarkComparison; static;
  end;

  TAtlasBenchmarkMath = class
  public const
    /// <summary>Mindestzahl der Läufe für die Suche nach Ausreißern.</summary>
    cMinForOutliers = 4;
    /// <summary>Mindestzahl je Messung für den Rangtest.</summary>
    cMinForRankTest = 4;
    /// <summary>Faktor des Quartilsabstands für den Rand der Ausreißer.</summary>
    cFenceFactor = 1.5;
    /// <summary>Kleinster Rand der Ausreißer als Anteil des Medians.</summary>
    cMinFenceShare = 0.05;
    /// <summary>Grenze des Rangtests (zweiseitig).</summary>
    cSignificance = 0.05;
    /// <summary>Unterschiede unter diesem Betrag (Prozent) gelten als „unverändert“.</summary>
    cUnchangedPercent = 0.5;
    /// <summary>Streuung bis zu diesem Anteil des Medians heißt „gering“, ab cHighSpread „hoch“.</summary>
    cLowSpread = 0.05;
    cHighSpread = 0.15;
  public
    /// <summary>Median der aufsteigend sortierten ASorted ab AFrom, ACount Werte.</summary>
    class function MedianOf(const ASorted: TArray<Int64>; AFrom, ACount: Integer): Double; static;
    /// <summary>Zweiseitiger Wert des Rangtests von Mann und Whitney; 1 bei weniger als cMinForRankTest Werten oder
    /// ohne Streuung.</summary>
    class function RankTest(const AFirst, ASecond: TArray<Int64>): Double; static;
    /// <summary>Anteil der Standardnormalverteilung jenseits von ±AZ (zweiseitig).</summary>
    class function TwoSidedNormal(AZ: Double): Double; static;
  end;

  /// <summary>Zahlen und Texte der Auswertung (Marke, Tabelle).</summary>
  TAtlasBenchmarkFormat = class
  public
    /// <summary>Einheit, in der Dauern mit dem Median AMedianMs stehen: ab einer Sekunde Sekunden.</summary>
    class function UnitOf(AMedianMs: Double): TAtlasBenchmarkUnit; static;
    /// <summary>AMs als Zahl in AUnit mit Nachkommastellen nach Größe („2,12“, „85,0“, „120“).</summary>
    class function Number(AMs: Double; AUnit: TAtlasBenchmarkUnit; ASeparator: Char): string; static;
    /// <summary>AMs mit Einheit („2,12 s“, „85,0 ms“).</summary>
    class function Duration(AMs: Double; AUnit: TAtlasBenchmarkUnit; ASeparator: Char): string; static;
    /// <summary>Zahl APercent mit höchstens einer Nachkommastelle, ohne Vorzeichen („12“, „0,4“).</summary>
    class function PercentNumber(APercent: Double; ASeparator: Char): string; static;
    /// <summary>Marke der Testlinse: „Median 2,12 s ±0,05“.</summary>
    class function Mark(const AStats: TAtlasBenchmarkStats; const ATexts: TAtlasBenchmarkTexts): string; static;
    /// <summary>Unterschied als Text: „12 % schneller · Streuung gering · belastbar (Bereiche überlappen nicht)“.
    /// </summary>
    class function ChangeText(const AAfter: TAtlasBenchmarkStats; const AComparison: TAtlasBenchmarkComparison;
      const ATexts: TAtlasBenchmarkTexts): string; static;
  end;

  /// <summary>Ein gemessener Test mit seinem Vergleichsstand.</summary>
  TAtlasBenchmarkItem = record
    /// <summary>Voller Name aus dem Bericht.</summary>
    Test: string;
    Stats: TAtlasBenchmarkStats;
    /// <summary>Läufe, in denen der Test fehlschlug.</summary>
    Failed: Integer;
    HasBefore: Boolean;
    Before: TAtlasBenchmarkStats;
    /// <summary>Commit des früheren Stands ('' unbekannt).</summary>
    BeforeCommit: string;
    Comparison: TAtlasBenchmarkComparison;
  end;

  TAtlasBenchmarkReports = class
  public const
    /// <summary>Hinter dem Commit: Die Arbeitskopie hatte ungespeicherte Änderungen.</summary>
    cDirtyMark = '*';
  public
    /// <summary>Inhalt des Fensters „Benchmark“ für die gemessenen Tests AItems von ASubject (Aufwärmläufe,
    /// Läufe).</summary>
    class function ViewOf(const ASubject: string; AWarmups, ARuns: Integer; const AItems: TArray<TAtlasBenchmarkItem>;
      const ATexts: TAtlasBenchmarkTexts): TAtlasBenchmarkView; static;
    /// <summary>Kurzform eines Commits für die Anzeige: Git-Hash auf sieben Zeichen, SVN-Revision unverändert, „*“
    /// bleibt dahinter.</summary>
    class function ShortCommit(const ACommit: string): string; static;
  end;

  /// <summary>Welche Tests einer Auswahl Benchmarks sind.</summary>
  TAtlasBenchmarkTargets = class
  public const
    /// <summary>Kategorie, wenn tests.benchmark.category leer ist.</summary>
    cDefaultCategory = 'Benchmark';
  public
    /// <summary>ACategory getrimmt, bei leerem Text die Vorgabe.</summary>
    class function CategoryOf(const AConfigured: string): string; static;
    /// <summary>Kategorie aus dem Text einer atlas.json (tests.benchmark.category); ohne Angabe oder bei leerem
    /// bzw. ungültigem Text die Vorgabe.</summary>
    class function CategoryOfSettings(const AJson: string): string; static;
    /// <summary>Kategorie der nächsten atlas.json von AFileName (Datei oder Ordner) aufwärts; ohne Datei die
    /// Vorgabe.</summary>
    class function CategoryOfFile(const AFileName: string): string; static;
    /// <summary>Ist ATest, der nicht mit [Ignore] steht, mit der Kategorie ACategory gekennzeichnet, am Test oder an
    /// seiner Fixture (ohne Rücksicht auf Groß- und Kleinschreibung)?</summary>
    class function IsBenchmark(const AFixture: TDUnitXFixture; const ATest: TDUnitXTest;
      const ACategory: string): Boolean; static;
    /// <summary>Enthält die Auswahl (Fixture, Methode; '' = die ganze Fixture) mindestens einen Benchmark?
    /// Für „Benchmark messen“ an der Testlinse.</summary>
    class function AppliesTo(const AUnit: TDUnitXUnit; const AFixture, AMethod, ACategory: string): Boolean; static;
    /// <summary>Namen für --run der Benchmarks in der Auswahl: der Test ATestIndex (alle Fälle, ACaseIndex = -1,
    /// sonst nur der Fall), die Fixture AFixtureIndex (ATestIndex = -1) bzw. alle Fixtures (AFixtureIndex = -1).
    /// Tests mit [Ignore] fehlen. Leer ohne Benchmark oder bei ungültigem Index.</summary>
    class function Names(const AUnit: TDUnitXUnit; AFixtureIndex, ATestIndex, ACaseIndex: Integer;
      const ACategory: string): TArray<string>; static;
    /// <summary>Wie Names, mit der Auswahl als Namen: Fixture AFixture, Methode AMethod ('' = die ganze Fixture) und
    /// Fall ACaseName ('' = alle Fälle); leer, wenn es sie in AUnit nicht gibt.</summary>
    class function NamesOf(const AUnit: TDUnitXUnit; const AFixture, AMethod, ACaseName,
      ACategory: string): TArray<string>; static;
  end;

  /// <summary>Eine gespeicherte Messung eines Tests.</summary>
  TAtlasBenchmarkEntry = record
    AtUtc: TDateTime;
    /// <summary>Commit der Arbeitskopie, „*“ bei ungespeicherten Änderungen; '' ohne Versionsverwaltung.</summary>
    Commit: string;
    Runs: TArray<Int64>;
  end;

  /// <summary>Gespeicherte Messungen je Test eines Testprojekts.</summary>
  TAtlasBenchmarkStore = class
  public const
    cFormat = 1;
    /// <summary>So viele Messungen bleiben je Test.</summary>
    cMaxEntries = 20;
  private
    FEntries: TDictionary<string, TArray<TAtlasBenchmarkEntry>>;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Messung anhängen; ältere über cMaxEntries fallen weg.</summary>
    procedure Add(const AKey: string; const AEntry: TAtlasBenchmarkEntry);
    /// <summary>Messungen von AKey, älteste zuerst.</summary>
    function EntriesOf(const AKey: string): TArray<TAtlasBenchmarkEntry>;
    /// <summary>Vergleichsstand für eine Messung am Commit ACommit: mit bekanntem Commit die letzte Messung eines
    /// anderen Commits (ABasis OtherCommit), ohne Commit die letzte Messung (LastMeasurement); False ohne.</summary>
    function BaselineOf(const AKey, ACommit: string; out AEntry: TAtlasBenchmarkEntry;
      out ABasis: TAtlasBenchmarkBasis): Boolean;
    function Count: Integer;
    procedure Clear;
    /// <summary>Messungen als JSON (Format oben) für das Testprojekt AProject, Tests nach Schlüssel sortiert.
    /// </summary>
    function ToJson(const AProject: string): string;
    /// <summary>Liest AJson und ersetzt die Messungen. False bei ungültigem Inhalt oder anderem Format; der Bestand
    /// bleibt dann leer. Unbrauchbare Einträge fallen weg.</summary>
    function LoadJson(const AJson: string): Boolean;
  end;

implementation

uses
  System.Math,
  System.JSON,
  System.IOUtils,
  Atlas.Text.DUnitX.CommandLine,
  Atlas.Text.Json,
  Atlas.Plugin.Projects.Summary.Json;

const
  cSettingsFile = 'atlas.json';
  cTestsKey = 'tests';
  cBenchmarkKey = 'benchmark';
  cCategoryKey = 'category';
  cMsPerSecond = 1000;
  cHalf = 2;
  cPercent = 100;
  cShortHash = 7;
  cTenth = 10;
  cHundredMs = 100;
  cDecimalsSecond = 2;
  cDecimalsTenth = 1;
  /// <summary>Nenner der Varianz von U: n1 · n2 / 12 · (…).</summary>
  cVarianceDivisor = 12;
  /// <summary>Stetigkeitskorrektur des Rangtests und halbes Gewicht beim Runden.</summary>
  cHalfUnit = 0.5;

{ TAtlasBenchmarkTargets }

class function TAtlasBenchmarkTargets.CategoryOf(const AConfigured: string): string;
begin
  Result := Trim(AConfigured);
  if Result = '' then
  begin
    Result := cDefaultCategory;
  end;
end;

class function TAtlasBenchmarkTargets.IsBenchmark(const AFixture: TDUnitXFixture; const ATest: TDUnitXTest;
  const ACategory: string): Boolean;
var
  mName: string;
begin
  Result := False;
  if ATest.Ignored then
  begin
    Exit;
  end;
  for mName in AFixture.Categories do
  begin
    Result := Result or SameText(mName, ACategory);
  end;
  for mName in ATest.Categories do
  begin
    Result := Result or SameText(mName, ACategory);
  end;
end;

class function TAtlasBenchmarkTargets.CategoryOfSettings(const AJson: string): string;
var
  mRoot: TJSONObject;
begin
  Result := '';
  mRoot := TJsonRead.ParseObject(AJson);
  if mRoot <> nil then
  begin
    try
      Result := TJsonRead.StrictText(TJsonRead.Obj(TJsonRead.Obj(mRoot, cTestsKey), cBenchmarkKey), cCategoryKey);
    finally
      mRoot.Free;
    end;
  end;
  Result := CategoryOf(Result);
end;

class function TAtlasBenchmarkTargets.CategoryOfFile(const AFileName: string): string;
var
  mFolder, mParent, mSettings: string;
begin
  mFolder := ExpandFileName(AFileName);
  if not DirectoryExists(mFolder) then
  begin
    mFolder := ExtractFileDir(mFolder);
  end;
  while mFolder <> '' do
  begin
    mSettings := IncludeTrailingPathDelimiter(mFolder) + cSettingsFile;
    if FileExists(mSettings) then
    begin
      Exit(CategoryOfSettings(TFile.ReadAllText(mSettings, TEncoding.UTF8)));
    end;
    mParent := ExcludeTrailingPathDelimiter(ExtractFileDir(mFolder));
    if (mParent = mFolder) or (mParent = '') then
    begin
      Break;
    end;
    mFolder := mParent;
  end;
  Result := cDefaultCategory;
end;

class function TAtlasBenchmarkTargets.AppliesTo(const AUnit: TDUnitXUnit; const AFixture, AMethod,
  ACategory: string): Boolean;
var
  mFixture, mTest: Integer;
begin
  Result := False;
  if not AUnit.Find(AFixture, AMethod, mFixture, mTest) then
  begin
    Exit;
  end;
  if mTest >= 0 then
  begin
    Exit(IsBenchmark(AUnit.Fixtures[mFixture], AUnit.Fixtures[mFixture].Tests[mTest], ACategory));
  end;
  for mTest := 0 to High(AUnit.Fixtures[mFixture].Tests) do
  begin
    Result := Result or IsBenchmark(AUnit.Fixtures[mFixture], AUnit.Fixtures[mFixture].Tests[mTest], ACategory);
  end;
end;

class function TAtlasBenchmarkTargets.Names(const AUnit: TDUnitXUnit; AFixtureIndex, ATestIndex,
  ACaseIndex: Integer; const ACategory: string): TArray<string>;
var
  mFixture, mTest: Integer;
begin
  Result := nil;
  if AFixtureIndex < 0 then
  begin
    for mFixture := 0 to High(AUnit.Fixtures) do
    begin
      Result := Result + Names(AUnit, mFixture, -1, -1, ACategory);
    end;
    Exit;
  end;
  if AFixtureIndex > High(AUnit.Fixtures) then
  begin
    Exit;
  end;
  if ATestIndex >= 0 then
  begin
    if (ATestIndex <= High(AUnit.Fixtures[AFixtureIndex].Tests)) and
      IsBenchmark(AUnit.Fixtures[AFixtureIndex], AUnit.Fixtures[AFixtureIndex].Tests[ATestIndex], ACategory) then
    begin
      Result := TDUnitXCommandLine.RunNames(AUnit, AFixtureIndex, ATestIndex, ACaseIndex);
    end;
    Exit;
  end;
  for mTest := 0 to High(AUnit.Fixtures[AFixtureIndex].Tests) do
  begin
    Result := Result + Names(AUnit, AFixtureIndex, mTest, -1, ACategory);
  end;
end;

class function TAtlasBenchmarkTargets.NamesOf(const AUnit: TDUnitXUnit; const AFixture, AMethod, ACaseName,
  ACategory: string): TArray<string>;
var
  mFixture, mTest, mCase, mIndex: Integer;
begin
  Result := nil;
  if not AUnit.Find(AFixture, AMethod, mFixture, mTest) then
  begin
    Exit;
  end;
  mCase := -1;
  if (ACaseName <> '') and (mTest >= 0) then
  begin
    for mIndex := 0 to High(AUnit.Fixtures[mFixture].Tests[mTest].Cases) do
    begin
      if SameText(AUnit.Fixtures[mFixture].Tests[mTest].Cases[mIndex], ACaseName) then
      begin
        mCase := mIndex;
        Break;
      end;
    end;
    if mCase < 0 then
    begin
      Exit;
    end;
  end;
  Result := Names(AUnit, mFixture, mTest, mCase, ACategory);
end;

{ TAtlasBenchmarkMath }

class function TAtlasBenchmarkMath.MedianOf(const ASorted: TArray<Int64>; AFrom, ACount: Integer): Double;
begin
  Result := 0;
  if (ACount <= 0) or (AFrom < 0) or (AFrom + ACount > Length(ASorted)) then
  begin
    Exit;
  end;
  if Odd(ACount) then
  begin
    Result := ASorted[AFrom + ACount div cHalf];
  end
  else
  begin
    Result := (ASorted[AFrom + ACount div cHalf - 1] + ASorted[AFrom + ACount div cHalf]) / cHalf;
  end;
end;

class function TAtlasBenchmarkMath.TwoSidedNormal(AZ: Double): Double;
const
  // Näherung von Abramowitz und Stegun 7.1.26 für erf (Fehler unter 1,5e-7).
  cP = 0.3275911;
  cA1 = 0.254829592;
  cA2 = -0.284496736;
  cA3 = 1.421413741;
  cA4 = -1.453152027;
  cA5 = 1.061405429;
var
  mX, mT: Double;
begin
  mX := Abs(AZ) / Sqrt(cHalf);
  mT := 1 / (1 + cP * mX);
  // erfc(x) = (a1 t + … + a5 t^5) e^(−x²); der Wert jenseits von ±z ist erfc(z / √2).
  Result := mT * (cA1 + mT * (cA2 + mT * (cA3 + mT * (cA4 + mT * cA5)))) * Exp(-mX * mX);
  Result := Min(1, Max(0, Result));
end;

/// <summary>Zahl der Werte in AValues, die gleich AValue sind.</summary>
function CountOf(const AValues: TArray<Int64>; AValue: Int64): Integer;
var
  mValue: Int64;
begin
  Result := 0;
  for mValue in AValues do
  begin
    if mValue = AValue then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Summe der Ränge von AFirst unter den gemeinsam sortierten Werten (gleiche Werte teilen sich den
/// mittleren Rang); ATies nimmt die Summe von t³ − t über die Gruppen gleicher Werte auf.</summary>
function RankSum(const AFirst, ASecond: TArray<Int64>; out ATies: Double): Double;
var
  mAll: TArray<Int64>;
  mIndex, mSize: Integer;
  mMidRank, mGroup: Double;
begin
  mAll := AFirst + ASecond;
  TArray.Sort<Int64>(mAll);
  Result := 0;
  ATies := 0;
  mIndex := 0;
  while mIndex < Length(mAll) do
  begin
    mSize := CountOf(mAll, mAll[mIndex]);
    // Die Gruppe belegt die Ränge mIndex + 1 bis mIndex + mSize: Ihr mittlerer Rang ist mIndex + (mSize + 1) / 2.
    mMidRank := mIndex + (mSize + 1) / cHalf;
    mGroup := mSize;
    ATies := ATies + mGroup * mGroup * mGroup - mGroup;
    Result := Result + CountOf(AFirst, mAll[mIndex]) * mMidRank;
    Inc(mIndex, mSize);
  end;
end;

class function TAtlasBenchmarkMath.RankTest(const AFirst, ASecond: TArray<Int64>): Double;
var
  mFirstCount, mSecondCount, mTotal: Double;
  mRanks, mTies, mU, mMean, mVariance, mZ: Double;
begin
  Result := 1;
  if (Length(AFirst) < cMinForRankTest) or (Length(ASecond) < cMinForRankTest) then
  begin
    Exit;
  end;
  mFirstCount := Length(AFirst);
  mSecondCount := Length(ASecond);
  mTotal := mFirstCount + mSecondCount;
  mRanks := RankSum(AFirst, ASecond, mTies);
  mU := mRanks - mFirstCount * (mFirstCount + 1) / cHalf;
  mMean := mFirstCount * mSecondCount / cHalf;
  // Varianz von U mit Korrektur für gleiche Werte; ohne Streuung (alle Werte gleich) gibt es keinen Unterschied.
  mVariance := mFirstCount * mSecondCount / cVarianceDivisor * ((mTotal + 1) - mTies / (mTotal * (mTotal - 1)));
  if mVariance <= 0 then
  begin
    Exit;
  end;
  // Stetigkeitskorrektur: Der Abstand zum Mittel schrumpft um 0,5, nie unter null.
  mZ := Max(0, Abs(mU - mMean) - cHalfUnit) / Sqrt(mVariance);
  Result := TwoSidedNormal(mZ);
end;

{ TAtlasBenchmarkStats }

function TAtlasBenchmarkStats.Valid: Boolean;
begin
  Result := Length(Kept) > 0;
end;

function TAtlasBenchmarkStats.OutlierMs(AIndex: Integer): Int64;
begin
  Result := 0;
  if (AIndex >= 0) and (AIndex < Length(Outliers)) then
  begin
    Result := Runs[Outliers[AIndex] - 1];
  end;
end;

/// <summary>Grenzen außerhalb derer ein Wert Ausreißer ist; False bei zu wenigen Läufen.</summary>
function Fences(const ASorted: TArray<Int64>; out ALow, AHigh: Double): Boolean;
var
  mHalf: Integer;
  mFirst, mThird, mMargin: Double;
begin
  ALow := 0;
  AHigh := 0;
  Result := Length(ASorted) >= TAtlasBenchmarkMath.cMinForOutliers;
  if not Result then
  begin
    Exit;
  end;
  mHalf := Length(ASorted) div cHalf;
  mFirst := TAtlasBenchmarkMath.MedianOf(ASorted, 0, mHalf);
  mThird := TAtlasBenchmarkMath.MedianOf(ASorted, Length(ASorted) - mHalf, mHalf);
  mMargin := Max(TAtlasBenchmarkMath.cFenceFactor * (mThird - mFirst),
    TAtlasBenchmarkMath.cMinFenceShare * TAtlasBenchmarkMath.MedianOf(ASorted, 0, Length(ASorted)));
  ALow := mFirst - mMargin;
  AHigh := mThird + mMargin;
end;

class function TAtlasBenchmarkStats.Measure(const ARuns: TArray<Int64>): TAtlasBenchmarkStats;
var
  mSorted: TArray<Int64>;
  mLow, mHigh, mSum: Double;
  mHasFences: Boolean;
  mIndex: Integer;
begin
  Result := Default(TAtlasBenchmarkStats);
  Result.Runs := Copy(ARuns);
  mSorted := Copy(ARuns);
  TArray.Sort<Int64>(mSorted);
  mHasFences := Fences(mSorted, mLow, mHigh);
  for mIndex := 0 to High(ARuns) do
  begin
    if mHasFences and ((ARuns[mIndex] < mLow) or (ARuns[mIndex] > mHigh)) then
    begin
      Result.Outliers := Result.Outliers + [mIndex + 1];
    end;
  end;
  for mIndex := 0 to High(mSorted) do
  begin
    if not mHasFences or ((mSorted[mIndex] >= mLow) and (mSorted[mIndex] <= mHigh)) then
    begin
      Result.Kept := Result.Kept + [mSorted[mIndex]];
    end;
  end;
  if Length(Result.Kept) = 0 then
  begin
    Exit;
  end;
  Result.Median := TAtlasBenchmarkMath.MedianOf(Result.Kept, 0, Length(Result.Kept));
  Result.Min := Result.Kept[0];
  Result.Max := Result.Kept[High(Result.Kept)];
  mSum := 0;
  for mIndex := 0 to High(Result.Kept) do
  begin
    mSum := mSum + Abs(Result.Kept[mIndex] - Result.Median);
  end;
  Result.Spread := mSum / Length(Result.Kept);
end;

{ TAtlasBenchmarkComparison }

class function TAtlasBenchmarkComparison.Compare(const ABefore, AAfter: TAtlasBenchmarkStats;
  ABasis: TAtlasBenchmarkBasis): TAtlasBenchmarkComparison;
begin
  Result := Default(TAtlasBenchmarkComparison);
  Result.Basis := ABasis;
  Result.PValue := 1;
  if not ABefore.Valid or not AAfter.Valid then
  begin
    Result.Basis := TAtlasBenchmarkBasis.None;
    Exit;
  end;
  if ABefore.Median > 0 then
  begin
    Result.Percent := (AAfter.Median - ABefore.Median) / ABefore.Median * cPercent;
  end;
  Result.RangesApart := (AAfter.Max < ABefore.Min) or (AAfter.Min > ABefore.Max);
  Result.PValue := TAtlasBenchmarkMath.RankTest(ABefore.Kept, AAfter.Kept);
  Result.Reliable := Result.RangesApart or (Result.PValue < TAtlasBenchmarkMath.cSignificance);
end;

{ TAtlasBenchmarkFormat }

/// <summary>AValue geteilt durch ADivisor, gerundet (halbe aufwärts, bei negativen Werten betragsmäßig) auf
/// ADecimals Stellen als Text mit ASeparator. Erst mit der Stellenzahl malnehmen, dann teilen: 2405 / 1000 ist als
/// Double 2,40499…, 2405 * 100 / 1000 genau 240,5.</summary>
function FixedText(AValue: Double; ADivisor, ADecimals: Integer; ASeparator: Char): string;
var
  mScale, mScaled: Int64;
  mIndex: Integer;
  mDigits: string;
begin
  mScale := 1;
  for mIndex := 1 to ADecimals do
  begin
    mScale := mScale * cTenth;
  end;
  mScaled := Floor(Abs(AValue) * mScale / ADivisor + cHalfUnit);
  mDigits := IntToStr(mScaled mod mScale);
  while Length(mDigits) < ADecimals do
  begin
    mDigits := '0' + mDigits;
  end;
  Result := IntToStr(mScaled div mScale);
  if ADecimals > 0 then
  begin
    Result := Result + ASeparator + mDigits;
  end;
  if (AValue < 0) and (mScaled > 0) then
  begin
    Result := '-' + Result;
  end;
end;

class function TAtlasBenchmarkFormat.UnitOf(AMedianMs: Double): TAtlasBenchmarkUnit;
begin
  Result := TAtlasBenchmarkUnit.Milliseconds;
  if AMedianMs >= cMsPerSecond then
  begin
    Result := TAtlasBenchmarkUnit.Seconds;
  end;
end;

class function TAtlasBenchmarkFormat.Number(AMs: Double; AUnit: TAtlasBenchmarkUnit; ASeparator: Char): string;
begin
  if AUnit = TAtlasBenchmarkUnit.Seconds then
  begin
    Exit(FixedText(AMs, cMsPerSecond, cDecimalsSecond, ASeparator));
  end;
  // Unter 100 ms eine Nachkommastelle, darüber ganze Millisekunden.
  if Abs(AMs) < cHundredMs then
  begin
    Result := FixedText(AMs, 1, cDecimalsTenth, ASeparator);
  end
  else
  begin
    Result := FixedText(AMs, 1, 0, ASeparator);
  end;
end;

class function TAtlasBenchmarkFormat.Duration(AMs: Double; AUnit: TAtlasBenchmarkUnit; ASeparator: Char): string;
begin
  Result := Number(AMs, AUnit, ASeparator);
  if AUnit = TAtlasBenchmarkUnit.Seconds then
  begin
    Result := Result + ' s';
  end
  else
  begin
    Result := Result + ' ms';
  end;
end;

class function TAtlasBenchmarkFormat.PercentNumber(APercent: Double; ASeparator: Char): string;
begin
  if Abs(APercent) >= cTenth then
  begin
    Result := FixedText(Abs(APercent), 1, 0, ASeparator);
  end
  else
  begin
    Result := FixedText(Abs(APercent), 1, cDecimalsTenth, ASeparator);
  end;
end;

class function TAtlasBenchmarkFormat.Mark(const AStats: TAtlasBenchmarkStats;
  const ATexts: TAtlasBenchmarkTexts): string;
var
  mUnit: TAtlasBenchmarkUnit;
begin
  mUnit := UnitOf(AStats.Median);
  Result := Format(ATexts.Mark, [Duration(AStats.Median, mUnit, ATexts.DecimalSeparator),
    Number(AStats.Spread, mUnit, ATexts.DecimalSeparator)]);
end;

/// <summary>Streuung als Text: „gering“ bis cLowSpread des Medians, „hoch“ ab cHighSpread; sonst ''.</summary>
function SpreadText(const AStats: TAtlasBenchmarkStats; const ATexts: TAtlasBenchmarkTexts): string;
begin
  Result := '';
  if AStats.Median <= 0 then
  begin
    Exit;
  end;
  if AStats.Spread <= AStats.Median * TAtlasBenchmarkMath.cLowSpread then
  begin
    Result := ATexts.SpreadLow;
  end
  else if AStats.Spread >= AStats.Median * TAtlasBenchmarkMath.cHighSpread then
  begin
    Result := ATexts.SpreadHigh;
  end;
end;

class function TAtlasBenchmarkFormat.ChangeText(const AAfter: TAtlasBenchmarkStats;
  const AComparison: TAtlasBenchmarkComparison; const ATexts: TAtlasBenchmarkTexts): string;
var
  mAmount, mSpread, mReliable: string;
begin
  if AComparison.Basis = TAtlasBenchmarkBasis.None then
  begin
    Exit(ATexts.BasisNone);
  end;
  mAmount := PercentNumber(AComparison.Percent, ATexts.DecimalSeparator) + ' %';
  if Abs(AComparison.Percent) < TAtlasBenchmarkMath.cUnchangedPercent then
  begin
    Result := ATexts.Unchanged;
  end
  else if AComparison.Percent < 0 then
  begin
    Result := Format(ATexts.Faster, [mAmount]);
  end
  else
  begin
    Result := Format(ATexts.Slower, [mAmount]);
  end;
  mSpread := SpreadText(AAfter, ATexts);
  if mSpread <> '' then
  begin
    Result := Result + ' · ' + mSpread;
  end;
  mReliable := ATexts.NotReliable;
  if AComparison.RangesApart then
  begin
    mReliable := ATexts.ReliableApart;
  end
  else if AComparison.Reliable then
  begin
    mReliable := ATexts.ReliableRank;
  end;
  Result := Result + ' · ' + mReliable;
end;

{ TAtlasBenchmarkReports }

class function TAtlasBenchmarkReports.ShortCommit(const ACommit: string): string;
var
  mDirty: Boolean;
  mHash: string;
  mIndex: Integer;
  mHex: Boolean;
begin
  mDirty := (ACommit <> '') and (ACommit[Length(ACommit)] = cDirtyMark);
  mHash := ACommit;
  if mDirty then
  begin
    SetLength(mHash, Length(mHash) - 1);
  end;
  // Git: Hash aus Hexziffern; SVN: Revisionsnummer bleibt ganz.
  mHex := Length(mHash) > cShortHash;
  for mIndex := 1 to Length(mHash) do
  begin
    mHex := mHex and CharInSet(mHash[mIndex], ['0'..'9', 'a'..'f', 'A'..'F']);
  end;
  if mHex then
  begin
    mHash := Copy(mHash, 1, cShortHash);
  end;
  Result := mHash;
  if mDirty then
  begin
    Result := Result + cDirtyMark;
  end;
end;

/// <summary>Zahl der Läufe als Text: „7“, bei Ausreißern „6 von 7“.</summary>
function RunsText(const AStats: TAtlasBenchmarkStats): string;
begin
  Result := IntToStr(Length(AStats.Kept));
  if Length(AStats.Outliers) > 0 then
  begin
    Result := Result + ' / ' + IntToStr(Length(AStats.Runs));
  end;
end;

/// <summary>Zeile der Tabelle für AStats mit der Beschriftung ACaption.</summary>
function RowOf(const ACaption: string; const AStats: TAtlasBenchmarkStats; const ATexts: TAtlasBenchmarkTexts;
  ABefore: Boolean): TAtlasBenchmarkRow;
var
  mUnit: TAtlasBenchmarkUnit;
begin
  Result := Default(TAtlasBenchmarkRow);
  mUnit := TAtlasBenchmarkFormat.UnitOf(AStats.Median);
  Result.Caption := ACaption;
  Result.Before := ABefore;
  Result.Median := TAtlasBenchmarkFormat.Duration(AStats.Median, mUnit, ATexts.DecimalSeparator);
  Result.Spread := '±' + TAtlasBenchmarkFormat.Number(AStats.Spread, mUnit, ATexts.DecimalSeparator);
  Result.Range := TAtlasBenchmarkFormat.Number(AStats.Min, mUnit, ATexts.DecimalSeparator) + ' … ' +
    TAtlasBenchmarkFormat.Number(AStats.Max, mUnit, ATexts.DecimalSeparator);
  Result.Runs := RunsText(AStats);
end;

/// <summary>Hinweise zu einem Test: verworfene Ausreißer und fehlgeschlagene Läufe.</summary>
function NotesOf(const AItem: TAtlasBenchmarkItem; const ATexts: TAtlasBenchmarkTexts): TArray<string>;
var
  mIndex: Integer;
  mUnit: TAtlasBenchmarkUnit;
begin
  Result := nil;
  mUnit := TAtlasBenchmarkFormat.UnitOf(AItem.Stats.Median);
  for mIndex := 0 to High(AItem.Stats.Outliers) do
  begin
    Result := Result + [Format(ATexts.NoteOutlier, [AItem.Stats.Outliers[mIndex],
      TAtlasBenchmarkFormat.Duration(AItem.Stats.OutlierMs(mIndex), mUnit, ATexts.DecimalSeparator)])];
  end;
  if AItem.Failed > 0 then
  begin
    Result := Result + [Format(ATexts.NoteFailed, [AItem.Test, AItem.Failed, Length(AItem.Stats.Runs)])];
  end;
end;

class function TAtlasBenchmarkReports.ViewOf(const ASubject: string; AWarmups, ARuns: Integer;
  const AItems: TArray<TAtlasBenchmarkItem>; const ATexts: TAtlasBenchmarkTexts): TAtlasBenchmarkView;
var
  mItem: TAtlasBenchmarkItem;
  mRow: TAtlasBenchmarkRow;
  mBeforeName: string;
  mNoVcs: Boolean;
begin
  Result := Default(TAtlasBenchmarkView);
  Result.Title := Format(ATexts.Title, [ASubject, AWarmups, ARuns]);
  mNoVcs := False;
  for mItem in AItems do
  begin
    mRow := RowOf(mItem.Test, mItem.Stats, ATexts, False);
    mRow.Change := TAtlasBenchmarkFormat.ChangeText(mItem.Stats, mItem.Comparison, ATexts);
    Result.Rows := Result.Rows + [mRow];
    if mItem.HasBefore then
    begin
      mBeforeName := ATexts.BasisLast;
      if mItem.Comparison.Basis = TAtlasBenchmarkBasis.OtherCommit then
      begin
        mBeforeName := Format(ATexts.BasisCommit, [ShortCommit(mItem.BeforeCommit)]);
      end
      else
      begin
        mNoVcs := True;
      end;
      Result.Rows := Result.Rows + [RowOf(mBeforeName, mItem.Before, ATexts, True)];
    end;
    Result.Notes := Result.Notes + NotesOf(mItem, ATexts);
  end;
  if mNoVcs then
  begin
    Result.Notes := Result.Notes + [ATexts.NoteNoVcs];
  end;
end;

{ TAtlasBenchmarkStore }

constructor TAtlasBenchmarkStore.Create;
begin
  inherited Create;
  FEntries := TDictionary<string, TArray<TAtlasBenchmarkEntry>>.Create;
end;

destructor TAtlasBenchmarkStore.Destroy;
begin
  FEntries.Free;
  inherited Destroy;
end;

procedure TAtlasBenchmarkStore.Add(const AKey: string; const AEntry: TAtlasBenchmarkEntry);
var
  mEntries: TArray<TAtlasBenchmarkEntry>;
begin
  mEntries := EntriesOf(AKey) + [AEntry];
  if Length(mEntries) > cMaxEntries then
  begin
    mEntries := Copy(mEntries, Length(mEntries) - cMaxEntries, cMaxEntries);
  end;
  FEntries.AddOrSetValue(AKey, mEntries);
end;

function TAtlasBenchmarkStore.EntriesOf(const AKey: string): TArray<TAtlasBenchmarkEntry>;
begin
  if not FEntries.TryGetValue(AKey, Result) then
  begin
    Result := nil;
  end;
end;

function TAtlasBenchmarkStore.BaselineOf(const AKey, ACommit: string; out AEntry: TAtlasBenchmarkEntry;
  out ABasis: TAtlasBenchmarkBasis): Boolean;
var
  mEntries: TArray<TAtlasBenchmarkEntry>;
  mIndex: Integer;
begin
  AEntry := Default(TAtlasBenchmarkEntry);
  ABasis := TAtlasBenchmarkBasis.None;
  Result := False;
  mEntries := EntriesOf(AKey);
  for mIndex := High(mEntries) downto 0 do
  begin
    if ACommit = '' then
    begin
      // Ohne Versionsverwaltung zählt die letzte Messung.
      AEntry := mEntries[mIndex];
      ABasis := TAtlasBenchmarkBasis.LastMeasurement;
      Exit(True);
    end;
    if (mEntries[mIndex].Commit <> '') and (mEntries[mIndex].Commit <> ACommit) then
    begin
      AEntry := mEntries[mIndex];
      ABasis := TAtlasBenchmarkBasis.OtherCommit;
      Exit(True);
    end;
  end;
end;

function TAtlasBenchmarkStore.Count: Integer;
begin
  Result := FEntries.Count;
end;

procedure TAtlasBenchmarkStore.Clear;
begin
  FEntries.Clear;
end;

/// <summary>Eine Messung als JSON-Objekt.</summary>
function EntryJson(const AEntry: TAtlasBenchmarkEntry): TJSONObject;
var
  mRuns: TJSONArray;
  mRun: Int64;
begin
  Result := TJSONObject.Create;
  AddTime(Result, 'at', AEntry.AtUtc);
  Result.AddPair('commit', AEntry.Commit);
  mRuns := TJSONArray.Create;
  Result.AddPair('runs', mRuns);
  for mRun in AEntry.Runs do
  begin
    mRuns.AddElement(TJSONNumber.Create(mRun));
  end;
end;

function TAtlasBenchmarkStore.ToJson(const AProject: string): string;
var
  mRoot, mTest: TJSONObject;
  mTests, mEntries: TJSONArray;
  mKeys: TArray<string>;
  mKey: string;
  mEntry: TAtlasBenchmarkEntry;
begin
  mKeys := FEntries.Keys.ToArray;
  // Schlüssel sind eindeutig: Die Reihenfolge ist auch ohne stabile Sortierung fest.
  TArray.Sort<string>(mKeys);
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('format', TJSONNumber.Create(cFormat));
    mRoot.AddPair('project', AProject);
    mTests := TJSONArray.Create;
    mRoot.AddPair('tests', mTests);
    for mKey in mKeys do
    begin
      mTest := TJSONObject.Create;
      mTests.AddElement(mTest);
      mTest.AddPair('test', mKey);
      mEntries := TJSONArray.Create;
      mTest.AddPair('entries', mEntries);
      for mEntry in FEntries[mKey] do
      begin
        mEntries.AddElement(EntryJson(mEntry));
      end;
    end;
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

/// <summary>Messung aus einem Objekt von "entries"; ohne Läufe nicht brauchbar.</summary>
function EntryOf(AObject: TJSONObject; out AEntry: TAtlasBenchmarkEntry): Boolean;
var
  mValue: Integer;
begin
  AEntry := Default(TAtlasBenchmarkEntry);
  for mValue in TJsonRead.Ints(AObject, 'runs') do
  begin
    if mValue >= 0 then
    begin
      AEntry.Runs := AEntry.Runs + [mValue];
    end;
  end;
  AEntry.AtUtc := SummaryTimeOf(TJsonRead.Text(AObject, 'at'));
  AEntry.Commit := TJsonRead.Text(AObject, 'commit');
  Result := Length(AEntry.Runs) > 0;
end;

/// <summary>Schlüssel und brauchbare Messungen eines Objekts aus "tests"; ohne Schlüssel oder "entries" keine.
/// </summary>
function EntriesOfTest(AItem: TJSONValue; out AKey: string): TArray<TAtlasBenchmarkEntry>;
var
  mTest: TJSONObject;
  mEntries: TJSONArray;
  mOne: TJSONValue;
  mEntry: TAtlasBenchmarkEntry;
begin
  Result := nil;
  mTest := TJsonRead.AsObject(AItem);
  AKey := AnsiLowerCase(TJsonRead.Text(mTest, 'test'));
  mEntries := TJsonRead.Items(mTest, 'entries');
  if (AKey = '') or (mEntries = nil) then
  begin
    Exit;
  end;
  for mOne in mEntries do
  begin
    if EntryOf(TJsonRead.AsObject(mOne), mEntry) then
    begin
      Result := Result + [mEntry];
    end;
  end;
end;

function TAtlasBenchmarkStore.LoadJson(const AJson: string): Boolean;
var
  mRoot: TJSONObject;
  mTests: TJSONArray;
  mItem: TJSONValue;
  mKey: string;
  mEntry: TAtlasBenchmarkEntry;
begin
  FEntries.Clear;
  Result := False;
  mRoot := TJsonRead.ParseObject(AJson);
  if mRoot = nil then
  begin
    Exit;
  end;
  try
    Result := TJsonRead.IntOr(mRoot, 'format', 0) = cFormat;
    mTests := TJsonRead.Items(mRoot, 'tests');
    if Result and (mTests <> nil) then
    begin
      for mItem in mTests do
      begin
        for mEntry in EntriesOfTest(mItem, mKey) do
        begin
          Add(mKey, mEntry);
        end;
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

end.
