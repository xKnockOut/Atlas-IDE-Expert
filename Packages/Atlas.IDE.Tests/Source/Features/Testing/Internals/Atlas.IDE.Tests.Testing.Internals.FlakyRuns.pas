/// <summary>Wackelnde Tests in der IDE: Verlauf je Testprojekt nach jedem Lauf ergänzen und speichern.</summary>
/// <remarks>
/// Wackelnde Tests in der IDE (#1773, tests.flaky, tests.flaky.runs):
/// - Nach jedem gemeldeten Lauf (Haken OnReported des Läufers) hängt das Modul
///   je Test das Ergebnis mit der Prüfsumme des Rumpfs aus dem Text der
///   Testunit (Puffer der IDE, sonst Platte) an den Verlauf des Testprojekts
///   (Atlas.IDE.Tests.Testing.Internals.Flaky) und schreibt ihn in
///   %LOCALAPPDATA%\Atlas\projects\tests-history\&lt;Schlüssel&gt;.json (Schlüssel
///   wie die Projekt-Zusammenfassung, TAtlasTestsHost.ProjectKey). Den Lauf
///   reicht es danach an ANext weiter.
/// - Ist ein Test, der beim Lauf davor rot war, jetzt grün, wackelt aber
///   (etwa nach „Fehlgeschlagene erneut ausführen“), steht in der
///   Meldungsansicht „bestanden, wackelt aber“.
/// - Testlinse und Fenster „Atlas-Tests“ fragen über FlakyIn, welche Tests
///   einer Unit wackeln. Die Verläufe der Testprojekte der Projektgruppe lädt
///   das Modul beim ersten Bedarf, damit sie einen Neustart überstehen.
/// - Vergleich zum letzten Lauf (#2404, tests.runChanges): Vor dem Merken teilt das Modul die Tests des Laufs ein (neu
///   rot, wieder grün … , Atlas.IDE.Tests.Testing.Internals.RunChanges) und behält die Einteilung je Testprojekt für
/// Fenster,
///   Testlinse und Statusleiste (ChangesIn). Das gilt auch mit tests.flaky aus; der Verlauf wird mit einer der beiden
///   Einstellungen geschrieben.
/// - Langsamer gewordene Tests (#2398, tests.slowdown): Der Verlauf hält auch die Dauer und die Konfiguration je Lauf;
///   Testlinse, Fenster und die Liste „Langsamste Tests“ fragen den Vergleich mit den Läufen davor (SlowdownsIn,
///   TrendOf, Atlas.IDE.Tests.Testing.Internals.Slowdown). Das gilt auch mit tests.flaky und tests.runChanges aus.
/// Mit tests.flaky, tests.runChanges und tests.slowdown aus wird nichts geschrieben und nichts gemeldet.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.FlakyRuns;

interface

uses
  System.Generics.Collections,
  Atlas.Text.DUnitX,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.Flaky,
  Atlas.IDE.Tests.Testing.Contract.Changes,
  Atlas.IDE.Tests.Testing.Contract.Slowdown,
  Atlas.IDE.Tests.Testing.Internals.RunChanges,
  Atlas.IDE.Tests.Testing.Internals.Runner;

type
  TAtlasIdeFlakyTests = class
  private const
    /// <summary>So lange gilt die ermittelte Liste der Testprojekte für FlakyIn.</summary>
    cProjectsMs = 5000;
    cFolderName = 'tests-history';
    cKind = 'Testverlauf';
  private
    FTests: TAtlasIdeTests;
    FNext: TAtlasTestsReportedProc;
    /// <summary>Verlauf je Testprojekt (Schlüssel klein).</summary>
    FHistories: TObjectDictionary<string, TAtlasTestHistory>;
    /// <summary>Einteilung nach dem letzten Lauf je Testprojekt (Schlüssel klein, #2404).</summary>
    FBooks: TObjectDictionary<string, TAtlasTestChangeBook>;
    /// <summary>Testprojekte (Schlüssel klein), deren Datei vorhanden, aber nicht lesbar war: nicht überschreiben.
    /// </summary>
    FKept: TArray<string>;
    /// <summary>Zeitpunkt (GetTickCount64), zu dem die Verläufe der Testprojekte zuletzt geladen wurden: FlakyIn
    /// läuft beim Neuladen des Test-Explorers je Testunit; jedes Mal alle Projektquellen nach DUnitX zu lesen,
    /// hielt die IDE bei großen Gruppen minutenlang an.</summary>
    FProjectsReadAt: UInt64;
    /// <summary>Verlauf von AProject; beim ersten Mal aus der Datei.</summary>
    function HistoryOf(const AProject: string): TAtlasTestHistory;
    /// <summary>Verlauf AHistory des Projekts AProject in seine Datei schreiben, außer er ist als nicht lesbar
    /// gesperrt.</summary>
    procedure Save(const AProject: string; AHistory: TAtlasTestHistory);
    /// <summary>Einteilung der Tests von AProject.</summary>
    function BookOf(const AProject: string): TAtlasTestChangeBook;
    /// <summary>Lauf ARun des Ziels ATarget einteilen und in den Verlauf schreiben.</summary>
    procedure Keep(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);
    /// <summary>Verläufe der Testprojekte der Projektgruppe laden: nach einem Neustart beim ersten Bedarf aus der
    /// Datei, danach höchstens alle cProjectsMs neu ermitteln (die Liste der Testprojekte liest jede Projektquelle).
    /// </summary>
    procedure LoadHistories;
    /// <summary>„bestanden, wackelt aber“ für die Tests AKeys, die jetzt grün sind und davor rot waren.</summary>
    procedure TellPassedButFlaky(AHistory: TAtlasTestHistory; const AKeys: TArray<string>;
      const ACases: TArray<TTestCaseResult>);
  public
    /// <summary>ATests gehört dem Aufrufer und lebt länger; ANext bekommt jeden Lauf danach (nil = keiner).
    /// </summary>
    constructor Create(ATests: TAtlasIdeTests; const ANext: TAtlasTestsReportedProc);
    destructor Destroy; override;
    /// <summary>Datei des Verlaufs von AProject.</summary>
    class function FileOf(const AProject: string): string; static;
    /// <summary>Ergebnisse aus ARun an den Verlauf hängen (Haken OnReported).</summary>
    procedure Remember(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);
    /// <summary>Wackelnde Tests von AUnit (Text ALines); leer mit tests.flaky aus.</summary>
    function FlakyIn(const AUnit: TDUnitXUnit; const ALines: TArray<string>): TArray<TAtlasFlakyTest>;
    /// <summary>Wackelt ACase im Testprojekt AProject nach dem gerade gemerkten Lauf? Dann rote und alle Läufe mit
    /// dem Rumpf von jetzt (für den letzten Testlauf, #2409). False mit tests.flaky aus.</summary>
    function CountOf(const AProject: string; const ACase: TTestCaseResult; out AFailed, ARuns: Integer): Boolean;
    /// <summary>Einteilung der Tests von AUnit nach dem letzten Lauf (#2404); leer mit tests.runChanges aus.</summary>
    function ChangesIn(const AUnit: TDUnitXUnit): TArray<TAtlasTestChangeEntry>;
    /// <summary>Langsamer gewordene Tests von AUnit (Text ALines, #2398); leer mit tests.slowdown aus.</summary>
    function SlowdownsIn(const AUnit: TDUnitXUnit; const ALines: TArray<string>): TArray<TAtlasTestTrend>;
    /// <summary>Vergleich der Dauer von ACase im Testprojekt AProject mit den Läufen davor (nach dem gerade gemerkten
    /// Lauf, #2398); False mit tests.slowdown aus oder ohne Vergleich.</summary>
    function TrendOf(const AProject: string; const ACase: TTestCaseResult; out ATrend: TAtlasTestTrend): Boolean;
    /// <summary>Abfragen für Testlinse und Fenster: veraltete Tests über AStaleKeys, wackelnde über FlakyIn, die
    /// Einteilung über ChangesIn.</summary>
    function QueriesWith(const AStaleKeys: TAtlasTestStaleKeys): TAtlasTestStateQueries;
  end;

implementation

uses
  System.Classes, // TThread.GetTickCount64
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.DateUtils,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Stale,
  Atlas.IDE.Tests.Testing.Internals.Slowdown,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Tests.Testing.Internals.Projects,
  Atlas.IDE.Tests.Testing.Internals.Texts;

{ TAtlasIdeFlakyTests }

constructor TAtlasIdeFlakyTests.Create(ATests: TAtlasIdeTests; const ANext: TAtlasTestsReportedProc);
begin
  inherited Create;
  FTests := ATests;
  FNext := ANext;
  FHistories := TObjectDictionary<string, TAtlasTestHistory>.Create([doOwnsValues]);
  FBooks := TObjectDictionary<string, TAtlasTestChangeBook>.Create([doOwnsValues]);
end;

destructor TAtlasIdeFlakyTests.Destroy;
begin
  FHistories.Free;
  FBooks.Free;
  FNext := nil;
  FKept := nil;
  inherited Destroy;
end;

function TAtlasIdeFlakyTests.HistoryOf(const AProject: string): TAtlasTestHistory;
var
  mKey: string;
  mHistory: TAtlasTestHistory;
begin
  mKey := TPathKeys.KeyOf(AProject);
  if FHistories.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  mHistory := TAtlasTestHistory.Create;
  FHistories.Add(mKey, mHistory);
  mHistory.MaxRuns := TAtlasTestingSettings.Current.TestsFlakyRuns;
  // Fehlt die Datei oder ist sie unbrauchbar, beginnt der Verlauf leer; eine gesperrte bleibt unangetastet.
  if not TAtlasDataFile.Writable(TAtlasDataFile.Load(FileOf(AProject), cKind,
    function(const AText: string): Boolean
    begin
      Result := mHistory.LoadJson(AText);
    end)) then
  begin
    FKept := FKept + [mKey];
  end;
  Result := mHistory;
end;

procedure TAtlasIdeFlakyTests.Save(const AProject: string; AHistory: TAtlasTestHistory);
begin
  if IndexStr(TPathKeys.KeyOf(AProject), FKept) >= 0 then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(FileOf(AProject), AHistory.ToJson(AProject));
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cKind, E);
  end;
end;

class function TAtlasIdeFlakyTests.FileOf(const AProject: string): string;
begin
  Result := TPath.Combine(TPath.Combine(TAtlasTestsHost.SummaryFolder, cFolderName),
    TAtlasTestsHost.ProjectKey(AProject) + '.json');
end;

/// <summary>Tests der Testunit AFileName im Lauf ARun einteilen (AChanges) und mit der Konfiguration AConfig an den
/// Verlauf hängen; liefert die Schlüssel der gemerkten Tests.</summary>
function RememberUnit(AHistory: TAtlasTestHistory; const AFileName, AConfig: string;
  const ARun: TTestRunResult; ANow: TDateTime; var AChanges: TArray<TAtlasTestChangeEntry>): TArray<string>;
var
  mLines: TArray<string>;
  mFound: TDUnitXUnit;
begin
  Result := nil;
  if not TAtlasIdeFiles.ReadLines(AFileName, mLines) then
  begin
    Exit;
  end;
  mFound := TDUnitXSource.Scan(mLines);
  // Zuerst einteilen: Der Lauf darf noch nicht im Verlauf stehen.
  AChanges := AChanges + TAtlasTestRunChanges.Compare(AHistory, mFound, mLines, ARun.Cases);
  Result := AHistory.Remember(mFound, mLines, ARun.Cases, ANow, AConfig);
end;

/// <summary>Konfiguration und Plattform des Laufs („Debug|Win32“) für den Verlauf (#2398).</summary>
function ConfigOf(const ATarget: TAtlasTestTarget): string;
begin
  Result := ATarget.Configuration + '|' + ATarget.Platform;
end;

/// <summary>Kurzer Name eines Tests (Fixture.Methode) aus ACases zum Schlüssel AKey; sonst der Schlüssel.</summary>
function ShortNameOf(const ACases: TArray<TTestCaseResult>; const AKey: string): string;
var
  mCase: TTestCaseResult;
begin
  for mCase in ACases do
  begin
    if TAtlasTestStamps.KeyOf(mCase.UnitName, mCase.Fixture, mCase.Method) = AKey then
    begin
      Exit(mCase.Fixture + '.' + mCase.Method);
    end;
  end;
  Result := AKey;
end;

procedure TAtlasIdeFlakyTests.TellPassedButFlaky(AHistory: TAtlasTestHistory; const AKeys: TArray<string>;
  const ACases: TArray<TTestCaseResult>);
var
  mKey: string;
  mFlaky: TAtlasFlakyTest;
begin
  for mKey in AKeys do
  begin
    if AHistory.PassedButFlaky(mKey, mFlaky) then
    begin
      FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsFlakyPassed, [ShortNameOf(ACases, mKey),
        mFlaky.Failed, mFlaky.Runs]));
    end;
  end;
end;

function TAtlasIdeFlakyTests.BookOf(const AProject: string): TAtlasTestChangeBook;
var
  mKey: string;
begin
  mKey := TPathKeys.KeyOf(AProject);
  if not FBooks.TryGetValue(mKey, Result) then
  begin
    Result := TAtlasTestChangeBook.Create;
    FBooks.Add(mKey, Result);
  end;
end;

procedure TAtlasIdeFlakyTests.Keep(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);
var
  mHistory: TAtlasTestHistory;
  mDone, mKeys: TArray<string>;
  mChanges: TArray<TAtlasTestChangeEntry>;
  mItem: TTestCaseResult;
  mFileName: string;
  mNow: TDateTime;
begin
  mHistory := HistoryOf(ATarget.Project);
  mHistory.MaxRuns := TAtlasTestingSettings.Current.TestsFlakyRuns;
  mNow := TTimeZone.Local.ToUniversalTime(Now);
  mDone := nil;
  mKeys := nil;
  mChanges := nil;
  // Jede Testunit des Laufs einmal, mit dem Text von jetzt.
  for mItem in ARun.Cases do
  begin
    if (mItem.UnitName = '') or (IndexText(mItem.UnitName, mDone) >= 0) then
    begin
      Continue;
    end;
    mDone := mDone + [mItem.UnitName];
    mFileName := TAtlasIdeTestProjects.UnitFileOf(ATarget.Project, mItem.UnitName);
    if mFileName <> '' then
    begin
      mKeys := mKeys + RememberUnit(mHistory, mFileName, ConfigOf(ATarget), ARun, mNow, mChanges);
    end;
  end;
  if TAtlasTestingSettings.Current.TestsRunChanges then
  begin
    BookOf(ATarget.Project).Apply(mChanges);
  end;
  if Length(mKeys) > 0 then
  begin
    Save(ATarget.Project, mHistory);
    if TAtlasTestingSettings.Current.TestsFlaky then
    begin
      TellPassedButFlaky(mHistory, mKeys, ARun.Cases);
    end;
  end;
end;

procedure TAtlasIdeFlakyTests.Remember(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);
begin
  if (TAtlasTestingSettings.Current.TestsFlaky or TAtlasTestingSettings.Current.TestsRunChanges or
    TAtlasTestingSettings.Current.TestsSlowdown) and (ATarget.Project <> '') and (Length(ARun.Cases) > 0) then
  begin
    Keep(ATarget, ARun);
  end;
  if Assigned(FNext) then
  begin
    FNext(ATarget, ARun);
  end;
end;

function TAtlasIdeFlakyTests.FlakyIn(const AUnit: TDUnitXUnit; const ALines: TArray<string>): TArray<TAtlasFlakyTest>;
var
  mHistory: TAtlasTestHistory;
  mFlaky: TAtlasFlakyTest;
  mKeys: TArray<string>;
begin
  Result := nil;
  if not TAtlasTestingSettings.Current.TestsFlaky or (Length(AUnit.Fixtures) = 0) then
  begin
    Exit;
  end;
  LoadHistories;
  mKeys := nil;
  for mHistory in FHistories.Values do
  begin
    for mFlaky in mHistory.FlakyIn(AUnit, ALines) do
    begin
      // Liegt eine Unit in mehreren Testprojekten, zählt der erste Verlauf, der wackelt.
      if IndexStr(mFlaky.Key, mKeys) < 0 then
      begin
        mKeys := mKeys + [mFlaky.Key];
        Result := Result + [mFlaky];
      end;
    end;
  end;
end;

function TAtlasIdeFlakyTests.CountOf(const AProject: string; const ACase: TTestCaseResult; out AFailed,
  ARuns: Integer): Boolean;
var
  mHistory: TAtlasTestHistory;
  mKey: string;
  mMarks: TArray<TAtlasTestRunMark>;
  mFlaky: TAtlasFlakyTest;
begin
  AFailed := 0;
  ARuns := 0;
  if not TAtlasTestingSettings.Current.TestsFlaky or (AProject = '') then
  begin
    Exit(False);
  end;
  mHistory := HistoryOf(AProject);
  mKey := TAtlasTestStamps.KeyOf(ACase.UnitName, ACase.Fixture, ACase.Method);
  mMarks := mHistory.MarksOf(mKey);
  // Der letzte gemerkte Lauf ist der gerade gemeldete: Es zählt sein Rumpf.
  Result := (Length(mMarks) > 0) and mHistory.IsFlaky(mKey, mMarks[High(mMarks)].Body, mFlaky);
  if Result then
  begin
    AFailed := mFlaky.Failed;
    ARuns := mFlaky.Runs;
  end;
end;

function TAtlasIdeFlakyTests.ChangesIn(const AUnit: TDUnitXUnit): TArray<TAtlasTestChangeEntry>;
var
  mBook: TAtlasTestChangeBook;
  mEntry: TAtlasTestChangeEntry;
  mKeys: TArray<string>;
begin
  Result := nil;
  if not TAtlasTestingSettings.Current.TestsRunChanges or (Length(AUnit.Fixtures) = 0) then
  begin
    Exit;
  end;
  mKeys := nil;
  for mBook in FBooks.Values do
  begin
    for mEntry in mBook.ForUnit(AUnit) do
    begin
      // Liegt eine Unit in mehreren Testprojekten, zählt die erste Einteilung.
      if IndexStr(mEntry.Key, mKeys) < 0 then
      begin
        mKeys := mKeys + [mEntry.Key];
        Result := Result + [mEntry];
      end;
    end;
  end;
end;

procedure TAtlasIdeFlakyTests.LoadHistories;
var
  mProject: string;
begin
  if (FProjectsReadAt <> 0) and (TThread.GetTickCount64 - FProjectsReadAt < cProjectsMs) then
  begin
    Exit;
  end;
  for mProject in TAtlasIdeTestProjects.TestProjects('') do
  begin
    HistoryOf(mProject);
  end;
  FProjectsReadAt := TThread.GetTickCount64;
end;

/// <summary>Schwellen aus tests.slowdown.factor und tests.slowdown.minMs.</summary>
function SlowdownOptions: TAtlasSlowdownOptions;
begin
  Result := Default(TAtlasSlowdownOptions);
  Result.Factor := TAtlasTestingSettings.Current.TestsSlowdownFactor;
  Result.MinMs := TAtlasTestingSettings.Current.TestsSlowdownMinMs;
end;

function TAtlasIdeFlakyTests.SlowdownsIn(const AUnit: TDUnitXUnit;
  const ALines: TArray<string>): TArray<TAtlasTestTrend>;
var
  mHistory: TAtlasTestHistory;
  mTrend: TAtlasTestTrend;
  mKeys: TArray<string>;
begin
  Result := nil;
  if not TAtlasTestingSettings.Current.TestsSlowdown or (Length(AUnit.Fixtures) = 0) then
  begin
    Exit;
  end;
  LoadHistories;
  mKeys := nil;
  for mHistory in FHistories.Values do
  begin
    for mTrend in TAtlasTestSlowdowns.SlowerIn(mHistory, AUnit, ALines, SlowdownOptions) do
    begin
      // Liegt eine Unit in mehreren Testprojekten, zählt der erste Verlauf, der langsamer wurde.
      if IndexStr(mTrend.Key, mKeys) < 0 then
      begin
        mKeys := mKeys + [mTrend.Key];
        Result := Result + [mTrend];
      end;
    end;
  end;
end;

function TAtlasIdeFlakyTests.TrendOf(const AProject: string; const ACase: TTestCaseResult;
  out ATrend: TAtlasTestTrend): Boolean;
var
  mKey: string;
begin
  ATrend := Default(TAtlasTestTrend);
  if not TAtlasTestingSettings.Current.TestsSlowdown or (AProject = '') then
  begin
    Exit(False);
  end;
  mKey := TAtlasTestStamps.KeyOf(ACase.UnitName, ACase.Fixture, ACase.Method);
  Result := TAtlasTestSlowdowns.Compare(HistoryOf(AProject).MarksOf(mKey), SlowdownOptions, ATrend);
  ATrend.Key := mKey;
end;

function TAtlasIdeFlakyTests.QueriesWith(const AStaleKeys: TAtlasTestStaleKeys): TAtlasTestStateQueries;
begin
  Result := Default(TAtlasTestStateQueries);
  Result.StaleKeys := AStaleKeys;
  Result.Flaky := FlakyIn;
  Result.Changes := ChangesIn;
  Result.Slowdowns := SlowdownsIn;
end;

end.
