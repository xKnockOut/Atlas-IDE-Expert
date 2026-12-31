/// <summary>Das Ende eines Testlaufs: Probleme, Zusammenfassung, Meldungen und Haken nach dem Lauf.</summary>
/// <remarks>
/// Das Ende eines Testlaufs (#69), aus Testing.Internals.Runner gelöst: Was nach dem Lauf der Test-EXE geschieht.
/// - Ergebnis: fehlgeschlagene Tests als Probleme an der Testmethode bzw. an der fehlgeschlagenen Anweisung
///   (tests.failureAtAssert, #1771; Haken OnProblems → Problem-Speicher, Quelle DUnitX), Zusammenfassung und je
///   Fehlschlag eine anklickbare Zeile in der Meldungsansicht (Gruppe Atlas), Abschnitt "tests" der Projekt-
///   Zusammenfassung (Haken OnFinished, #592, #763, mit den langsamsten Tests #1772) und der Stand je Test für die Code
///   Lens (Atlas.IDE.Tests.Testing.Internals.ResultBook).
/// - Der Standard-Logger von DUnitX nennt keine Unit: RunOf ergänzt sie gleich nach dem Lesen aus den Testunits des
///   Testprojekts (Atlas.IDE.Tests.Testing.Internals.CaseMatch); alles Weitere rechnet mit vollen Namen.
/// - Nach jedem gemeldeten Lauf ruft der Bericht den Haken OnReported (Stand der Tests für veraltete Ergebnisse, #1770,
///   Atlas.IDE.Tests.Testing.Internals.StaleTracker).
/// - Das Ende jedes Laufs mit Bericht, ohne Bericht oder nach der Zeitgrenze geht an die Ausgabe (Ended, #2467: Fenster
///   „Atlas-Tests“ bei Fehlschlägen).
/// - Lecks je Test (tests.leaks, #1774): Ein Test, den der Bericht nur wegen eines Lecks als fehlgeschlagen nennt, gilt
///   als bestanden mit Leck (Atlas.IDE.Tests.Testing.Internals.Leaks); Warnung am Methodenkopf und eine Zeile mit
/// Anzahl und
///   Bytes in der Meldungsansicht. Lecks am Programmende aus dem Bericht von FastMM bzw. der Ausgabe des Programms:
///   eine Zeile mit Namen und Anzahl.
/// - Zeitgrenze je Test (#2397): Ein Lauf, in dem ein Test die Grenze überschritt, meldet die Ergebnisse vor dem Hänger
///   wie einen Bericht (Teilbericht aus der Seitendatei des Atlas-Loggers) und merkt den Hänger je Testprojekt.
/// - Zuletzt rote Tests zuerst (tests.failedFirst, #2401): Bei „Alle Tests“ plant BeginAll einen kurzen ersten Lauf nur
///   mit den zuletzt roten Tests (--run wie „Fehlgeschlagene erneut ausführen“); sein Ergebnis erscheint sofort, danach
///   läuft der Rest ohne sie (Finish meldet, dass der Rest zu starten ist). Beide Teile ergeben einen Stand
///   (Testing.Internals.FailedFirst): Marken, Statusleiste, Zusammenfassung und Verlauf der wackelnden Tests
///   zählen jeden Test einmal. Der Umweg lohnt sich erst, wenn der letzte Lauf aller Tests (in dieser Sitzung
///   gemessen) lange genug dauerte. CancelRest beendet den Rest; die Ergebnisse des ersten Teils bleiben.
/// Haken statt Imports: Probleme, Zusammenfassung und Teststand sind andere Features; die Composition verbindet
/// sie.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Report;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Text.DUnitX,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.Hang,
  Atlas.IDE.Tests.Testing.Internals.FailedFirst,
  Atlas.IDE.Tests.Testing.Internals.ExeRun,
  Atlas.IDE.Tests.Testing.Internals.Output,
  Atlas.IDE.Tests.Testing.Internals.ResultBook,
  Atlas.IDE.Tests.Testing.Internals.UnitScans;

type
  TAtlasTestsProblemsProc = reference to procedure(const AProblems: TArray<TPair<string, TAtlasProblem>>);
  TAtlasTestsFinishedProc = reference to procedure(const AProject: string; const ATests: TAtlasProjectTests);
  /// <summary>Ein Lauf von ATarget mit gültigem Bericht ARun ist gemeldet (#1770).</summary>
  TAtlasTestsReportedProc = reference to procedure(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);

  TAtlasIdeTestReport = class
  private
    FOutput: TAtlasIdeTestsOutput;
    FBook: TAtlasTestResultBook;
    /// <summary>Stand eines geteilten Laufs aller Tests (#2401).</summary>
    FSplit: TAtlasTestSplit;
    /// <summary>Gelesene Testunits, nur bei Änderung neu gelesen.</summary>
    FScans: IAtlasTestUnitScans;
    /// <summary>Ergebnisse des letzten beendeten Laufs.</summary>
    FLastRun: TArray<TTestCaseResult>;
    FOnProblems: TAtlasTestsProblemsProc;
    FOnFinished: TAtlasTestsFinishedProc;
    FOnLastFailed: TFunc<string, TArray<string>>;
    FOnReported: TAtlasTestsReportedProc;
    /// <summary>Die Testunits (DUnitX) unter den Dateien AFiles.</summary>
    function UnitsOf(const AFiles: TArray<string>): TArray<TDUnitXUnit>;
    /// <summary>Der Bericht AXml eines Laufs im Testprojekt AProject, jeder Test mit seiner Unit.</summary>
    function RunOf(const AProject, AXml: string): TTestRunResult;
    /// <summary>Die Methoden aus ARun, die der Lauf ATarget mit allen Fällen ausgeführt hat; nicht für den
    /// unvollständigen Teilbericht nach einem Hänger.</summary>
    function WholeMethods(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult): TArray<string>;
    /// <summary>Ende eines Laufs, in dem ein Test die Zeitgrenze je Test überschritt (#2397): Hänger merken und
    /// melden, die Ergebnisse vor dem Hänger wie einen Bericht übernehmen.</summary>
    procedure ReportHung(const ATarget: TAtlasTestTarget; const AExe: TAtlasTestsExeOutput);
    /// <summary>Ende eines Laufs ohne Spuren (ATarget.Silent, #2400): Der gelesene Bericht geht nur an das Ende im
    /// Hintergrund; Ergebnisse, Verlauf, Probleme, Zusammenfassung und Fenster bleiben unberührt. Ohne Bericht
    /// (Abbruch, Zeitgrenze, Hänger, keiner gelesen) endet der Lauf mit dem Grund als letzter Zeile.</summary>
    procedure FinishSilent(const ATarget: TAtlasTestTarget; AOutcome: TAtlasVcsOutcome; AExitCode: Integer;
      const AExe: TAtlasTestsExeOutput);
    /// <summary>Meldet ATarget (gültiger Bericht ARun, bei AFinish Hung der Teilbericht): Probleme, Meldungsansicht,
    /// Zusammenfassung; ALeakText wie bei Finish. True, wenn der erste Teil einer Aufteilung (#2401) gemeldet ist und
    /// der Rest zu starten ist.</summary>
    function Reported(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult; const ALeakText: string;
      AFinish: TAtlasTestFinish): Boolean;
    /// <summary>Probleme aus allen Ergebnissen dieser Sitzung an den Problem-Speicher: Ein Lauf einzelner Tests lässt
    /// die übrigen Fehlschläge stehen.</summary>
    procedure PublishProblems(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);
    /// <summary>Zeilen der Meldungsansicht zu ARun; AWhole ist der Stand des ganzen Laufs. Merkt auch die
    /// fehlgeschlagenen Tests für „Fehlgeschlagene erneut ausführen“.</summary>
    procedure Summarize(const ATarget: TAtlasTestTarget; const ARun, AWhole: TTestRunResult;
      const AFailures, AWholeFailures: TArray<TAtlasTestFailure>; const ALeakText: string);
    /// <summary>Abschnitt "tests" der Projekt-Zusammenfassung für den Stand AWhole (Haken OnFinished).</summary>
    procedure Announce(const ATarget: TAtlasTestTarget; const AWhole: TTestRunResult;
      const AWholeFailures: TArray<TAtlasTestFailure>);
    /// <summary>Der erste Teil ARun ist gemeldet (Fehlschläge AFailures, Ende AFinish): True, wenn jetzt der Rest zu
    /// starten ist; sonst endet die Aufteilung.</summary>
    function AdvanceSplit(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult;
      const AFailures: TArray<TAtlasTestFailure>; AFinish: TAtlasTestFinish): Boolean;
  public
    /// <summary>AOutput gehört dem Aufrufer und lebt länger; AScans: gelesene Units, mit dem Fenster „Atlas-Tests“ und
    /// der Testliste geteilt.</summary>
    constructor Create(AOutput: TAtlasIdeTestsOutput; const AScans: IAtlasTestUnitScans);
    destructor Destroy; override;
    /// <summary>Ein Lauf von ATarget endete mit AOutcome des Prozessläufers und dem, was die EXE hinterließ (AExe;
    /// AExitCode für „kein Bericht“): melden. True, wenn der erste Teil einer Aufteilung (#2401) gemeldet ist: Der
    /// Aufrufer startet jetzt den Rest (RestNames).</summary>
    function Finish(const ATarget: TAtlasTestTarget; AOutcome: TAtlasVcsOutcome; AExitCode: Integer;
      const AExe: TAtlasTestsExeOutput): Boolean;
    /// <summary>Ein Lauf startet nicht bzw. endet ohne Bericht: Grund AText melden, Lauf im Hintergrund beenden und
    /// eine Aufteilung (#2401) aufgeben. Nicht, wenn nur ein weiterer Start an einem laufenden Lauf
    /// scheitert.</summary>
    procedure Refuse(const AText: string);
    /// <summary>Alle Tests des Testprojekts AProject (#2401): Mit tests.failedFirst und dem Plan, den
    /// Atlas.IDE.Tests.Testing.Internals.FailedFirst bildet, beginnt eine Aufteilung; die Namen des ersten Laufs werden
    /// geliefert, sonst nil (ein Lauf aller Tests). Nicht aufrufen, solange ein Lauf läuft.</summary>
    function BeginAll(const AProject: string): TArray<string>;
    /// <summary>Namen für --run des Rests einer Aufteilung (#2401).</summary>
    function RestNames: TArray<string>;
    /// <summary>Läuft der Rest einer Aufteilung (#2401)?</summary>
    function RestPending: Boolean;
    /// <summary>Den Rest abbrechen (#2401); die Ergebnisse des ersten Teils bleiben.</summary>
    procedure CancelRest;
    /// <summary>Soll der Rest abgebrochen werden? Der Prozessläufer fragt es im Takt (im Thread des Laufs).</summary>
    function RestCancelled: Boolean;
    /// <summary>Die hängenden Tests des Testprojekts AProject (#2397), die noch kein Ergebnis haben; leer ohne.
    /// </summary>
    function HungOf(const AProject: string): TArray<TAtlasTestHung>;
    /// <summary>Die fehlgeschlagenen Tests des letzten Laufs in AProject (auch nach einem Neustart über
    /// OnLastFailed).</summary>
    function FailedOf(const AProject: string): TArray<string>;
    /// <summary>Stand der Tests AKeys (Marke der Code Lens: Fixture, Test oder Fall, #585) nach den Läufen dieser
    /// Sitzung; AStale nennt Tests mit veraltetem Ergebnis (#1770), nil = keine.</summary>
    function TallyOf(const AUnitName, AFixture: string; const AKeys: TArray<TAtlasTestKey>;
      const AStale: TAtlasTestStaleFunc): TAtlasTestTally;
    /// <summary>Ergebnisse je Test aller Läufe dieser Sitzung (#2403: Ziel von „Debuggen bis zum Fehlschlag“).
    /// </summary>
    function Cases: TArray<TTestCaseResult>;
    /// <summary>Stand des Codes (UTC), aus dem das Ergebnis des Tests von ACase stammt (#2053); 0 ohne Ergebnis.
    /// </summary>
    function BuiltUtc(const ACase: TTestCaseResult): TDateTime;
    /// <summary>Gelesene Units der Testprojekte.</summary>
    property Scans: IAtlasTestUnitScans read FScans;
    /// <summary>Ergebnisse nur des letzten beendeten Laufs (#2644); leer vor dem ersten.</summary>
    property LastRun: TArray<TTestCaseResult> read FLastRun;
    /// <summary>Fehlschläge als Probleme übergeben.</summary>
    property OnProblems: TAtlasTestsProblemsProc read FOnProblems write FOnProblems;
    /// <summary>Lauf ist beendet (Zusammenfassung).</summary>
    property OnFinished: TAtlasTestsFinishedProc read FOnFinished write FOnFinished;
    /// <summary>Namen der im letzten Lauf des Projekts fehlgeschlagenen Tests.</summary>
    property OnLastFailed: TFunc<string, TArray<string>> read FOnLastFailed write FOnLastFailed;
    /// <summary>Lauf mit Bericht ist gemeldet.</summary>
    property OnReported: TAtlasTestsReportedProc read FOnReported write FOnReported;
  end;

implementation

uses
  System.DateUtils,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Tests.Testing.Internals.CaseMatch,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts,
  Atlas.IDE.Tests.Testing.Internals.Leaks,
  Atlas.IDE.Tests.Testing.Internals.Projects,
  Atlas.IDE.Tests.Testing.Internals.TestCatalog,
  Atlas.IDE.Tests.Testing.Internals.Host;

const
  /// <summary>Höchstens so viele Namen in der Zeile der Lecks am Programmende (#1774).</summary>
  cShutdownLeakNames = 5;

function ProjectName(const AFileName: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(AFileName), '');
end;

function SecondsText(AMs: Int64): string;
begin
  Result := FormatFloat('0.00', AMs / 1000, FormatSettings);
end;

/// <summary>Meldung zum Hänger AHung im Testprojekt AProject (#2397): Test, Setup oder Fixture.</summary>
function HungText(const AProject: string; const AHung: TAtlasTestHung): string;
var
  mName: string;
begin
  mName := AHung.Running.Name;
  case AHung.Running.Kind of
    TAtlasTestRunningKind.FixtureSetup:
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.HangSetup, [ProjectName(AProject), mName, AHung.Seconds]);
    TAtlasTestRunningKind.Fixture:
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.HangFixture, [ProjectName(AProject), mName, AHung.Seconds]);
  else
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.HangTest, [ProjectName(AProject), mName, AHung.Seconds]);
  end;
end;

/// <summary>Warnungen am Methodenkopf für die bestandenen Tests mit Leck in ACases (#1774).</summary>
function LeakWarnings(const ACases: TArray<TTestCaseResult>;
  const AUnitFile: TAtlasTestUnitFile): TArray<TPair<string, TAtlasProblem>>;
begin
  Result := TAtlasTestRun.LeakProblems(TAtlasTestRun.Locate(TAtlasTestLeaks.Leaked(ACases), AUnitFile,
    TAtlasIdeFiles.LineReader()), TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsLeakProblem));
end;

/// <summary>Zeile mit Anzahl und Bytes der bestandenen Tests mit Leck in ACases; nichts ohne (#1774).</summary>
procedure TellLeaks(AOutput: TAtlasIdeTestsOutput; const ACases: TArray<TTestCaseResult>;
  const ALeakText: string);
var
  mLeaked: TArray<TTestCaseResult>;
  mSummary: string;
  mBlocks: Integer;
begin
  mLeaked := TAtlasTestLeaks.Leaked(ACases);
  if Length(mLeaked) > 0 then
  begin
    AOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsLeaksFinished, [Length(mLeaked),
      TAtlasTestLeaks.TotalBytes(mLeaked)]));
  end;
  // Lecks am Programmende (#1774): keinem Test zuzuordnen, nur mit tests.leaks.
  if (ALeakText = '') or not TAtlasTestingSettings.Current.TestsLeaks then
  begin
    Exit;
  end;
  mSummary := TAtlasTestLeaks.ShutdownSummary(ALeakText, cShutdownLeakNames, mBlocks);
  if mSummary <> '' then
  begin
    AOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsShutdownLeaks, [mBlocks, mSummary]));
  end;
end;

/// <summary>Fehlgeschlagene Tests von ARun mit Fundstelle (tests.failureAtAssert, #1771).</summary>
function FailuresOf(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult): TArray<TAtlasTestFailure>;
begin
  // Fehlschlag an der Assert-Zeile, dahinter „erwartet …, erhalten …“ (#1771).
  Result := TAtlasTestRun.Failures(ARun, TAtlasIdeTestProjects.UnitFiles(ATarget.Project),
    TAtlasIdeFiles.LineReader(), TAtlasTestingSettings.Current.TestsFailureAtAssert);
end;

/// <summary>Dateien des Testprojekts AProject; leer, wenn es nicht offen ist.</summary>
function FilesOf(const AProject: string): TArray<string>;
var
  mProject: string;
begin
  Result := nil;
  mProject := TAtlasIdeTestProjects.ProjectByFile(AProject);
  if mProject <> '' then
  begin
    Result := TAtlasTestsHost.Ide.ModuleFiles(mProject);
  end;
end;

{ TAtlasIdeTestReport }

constructor TAtlasIdeTestReport.Create(AOutput: TAtlasIdeTestsOutput; const AScans: IAtlasTestUnitScans);
begin
  inherited Create;
  FOutput := AOutput;
  FBook := TAtlasTestResultBook.Create;
  FSplit := TAtlasTestSplit.Create;
  FScans := AScans;
end;

destructor TAtlasIdeTestReport.Destroy;
begin
  FSplit.Free;
  FBook.Free;
  inherited Destroy;
end;

function TAtlasIdeTestReport.UnitsOf(const AFiles: TArray<string>): TArray<TDUnitXUnit>;
var
  mFileName: string;
  mScanned: TAtlasTestUnitScan;
begin
  Result := nil;
  FScans.NoteUnsaved(TAtlasTestsHost.Ide.UnsavedFiles);
  for mFileName in AFiles do
  begin
    if SameText(ExtractFileExt(mFileName), '.pas') then
    begin
      mScanned := FScans.Scan(mFileName);
      if mScanned.IsTest then
      begin
        Result := Result + [mScanned.Found];
      end;
    end;
  end;
end;

function TAtlasIdeTestReport.RunOf(const AProject, AXml: string): TTestRunResult;
begin
  Result := TTestResults.Parse(AXml);
  if TAtlasTestCaseMatch.LackUnits(Result.Cases) then
  begin
    Result.Cases := TAtlasTestCaseMatch.WithUnits(Result.Cases,
      UnitsOf(TAtlasTestCaseMatch.UnitFiles(Result.Cases, FilesOf(AProject))));
  end;
end;

function TAtlasIdeTestReport.WholeMethods(const ATarget: TAtlasTestTarget;
  const ARun: TTestRunResult): TArray<string>;
var
  mNames: TArray<string>;
  mUnits: TArray<TDUnitXUnit>;
begin
  mNames := ATarget.Tests;
  if FSplit.IsWholeRun(ATarget.Tests, True) then
  begin
    // Auch der Rest einer Aufteilung: Er nennt Namen, beide Teile zusammen sind aber alle Tests.
    mNames := nil;
  end;
  mUnits := nil;
  if Length(mNames) > 0 then
  begin
    mUnits := UnitsOf(TAtlasTestCatalogNames.UnitFiles(FilesOf(ATarget.Project), mNames));
  end;
  Result := TAtlasTestCaseMatch.WholeMethods(ARun.Cases, mNames, mUnits);
end;

function TAtlasIdeTestReport.HungOf(const AProject: string): TArray<TAtlasTestHung>;
begin
  Result := FBook.HungOf(AProject);
end;

function TAtlasIdeTestReport.FailedOf(const AProject: string): TArray<string>;
begin
  if not FBook.FailedOf(AProject, Result) and Assigned(FOnLastFailed) then
  begin
    Result := FOnLastFailed(AProject);
  end;
end;

function TAtlasIdeTestReport.TallyOf(const AUnitName, AFixture: string; const AKeys: TArray<TAtlasTestKey>;
  const AStale: TAtlasTestStaleFunc): TAtlasTestTally;
begin
  Result := FBook.TallyOf(AUnitName, AFixture, AKeys, AStale);
end;

function TAtlasIdeTestReport.Cases: TArray<TTestCaseResult>;
begin
  Result := FBook.Cases;
end;

function TAtlasIdeTestReport.BuiltUtc(const ACase: TTestCaseResult): TDateTime;
begin
  Result := FBook.BuiltUtc(ACase);
end;

function TAtlasIdeTestReport.Finish(const ATarget: TAtlasTestTarget; AOutcome: TAtlasVcsOutcome;
  AExitCode: Integer; const AExe: TAtlasTestsExeOutput): Boolean;
var
  mRun: TTestRunResult;
  mLine: string;
begin
  Result := False;
  if ATarget.Silent then
  begin
    FinishSilent(ATarget, AOutcome, AExitCode, AExe);
    Exit;
  end;
  if AExe.Hung then
  begin
    ReportHung(ATarget, AExe);
    Exit;
  end;
  mRun := Default(TTestRunResult);
  // Abgebrochen oder Zeitgrenze: kein Bericht zu lesen.
  if (AOutcome <> TAtlasVcsOutcome.Cancelled) and (AOutcome <> TAtlasVcsOutcome.TimedOut) then
  begin
    mRun := TAtlasTestLeaks.Shown(RunOf(ATarget.Project, AExe.Xml), TAtlasTestingSettings.Current.TestsLeaks);
  end;
  case TAtlasTestRun.FinishOf(AOutcome, mRun.Valid) of
    TAtlasTestFinish.Cancelled:
      begin
        // Abgebrochen (Serie, #1782): Ein Lauf im Hintergrund endet ohne Bericht.
        FOutput.EndQuiet(False, Default(TTestRunResult));
        if FSplit.Stage = TAtlasTestSplitStage.Rest then
        begin
          FOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.FailedFirstRestCancelled,
            [ProjectName(ATarget.Project)]));
        end;
        FSplit.Finish;
      end;
    TAtlasTestFinish.TimedOut:
      begin
        Refuse(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsTimedOut, [ProjectName(ATarget.Project),
          TAtlasTestRun.cTimeoutMs div 1000]));
        FOutput.Ended(ATarget.Project, TAtlasTestFinish.TimedOut, mRun);
      end;
    TAtlasTestFinish.NoReport:
      begin
        FOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsNoReport, [ProjectName(ATarget.Project),
          AExitCode]));
        for mLine in AExe.Lines do
        begin
          FOutput.Tell('  ' + mLine);
        end;
        FOutput.EndQuiet(False, mRun);
        FOutput.Ended(ATarget.Project, TAtlasTestFinish.NoReport, mRun);
        FSplit.Finish;
      end;
  else
    mRun.Output := AExe.Output;
    mRun.LogFile := AExe.LogFile;
    Result := Reported(ATarget, mRun, AExe.LeakText, TAtlasTestFinish.Report);
  end;
end;

procedure TAtlasIdeTestReport.FinishSilent(const ATarget: TAtlasTestTarget; AOutcome: TAtlasVcsOutcome;
  AExitCode: Integer; const AExe: TAtlasTestsExeOutput);
var
  mRun: TTestRunResult;
begin
  mRun := Default(TTestRunResult);
  if not AExe.Hung and (AOutcome <> TAtlasVcsOutcome.Cancelled) and (AOutcome <> TAtlasVcsOutcome.TimedOut) then
  begin
    mRun := RunOf(ATarget.Project, AExe.Xml);
  end;
  if AExe.Hung then
  begin
    FOutput.Tell(HungText(ATarget.Project, AExe.HungTest));
  end
  else if AOutcome = TAtlasVcsOutcome.TimedOut then
  begin
    FOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsTimedOut, [ProjectName(ATarget.Project),
      TAtlasTestRun.cTimeoutMs div 1000]));
  end
  else if (AOutcome <> TAtlasVcsOutcome.Cancelled) and not mRun.Valid then
  begin
    FOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsNoReport, [ProjectName(ATarget.Project), AExitCode]));
  end;
  // Nur ein gültiger Bericht zählt; Abbruch, Zeitgrenze und Hänger geben keinen weiter (der Lauf ist unvollständig).
  FOutput.EndQuiet(mRun.Valid and not AExe.Hung, mRun);
end;

procedure TAtlasIdeTestReport.Refuse(const AText: string);
begin
  FOutput.Refuse(AText);
  FSplit.Finish;
end;

function TAtlasIdeTestReport.BeginAll(const AProject: string): TArray<string>;
var
  mFailed: TArray<string>;
  mTotal: Int64;
  mPlan: TAtlasTestFailedFirstPlan;
begin
  Result := nil;
  mFailed := FailedOf(AProject);
  mTotal := FBook.TotalOf(AProject);
  // Erst die billigen Fragen, dann die Testunits lesen.
  if not TAtlasTestFailedFirst.Wanted(TAtlasTestingSettings.Current.TestsFailedFirst, mFailed, mTotal) then
  begin
    Exit;
  end;
  mPlan := TAtlasTestFailedFirst.Plan(True, mFailed, mTotal, UnitsOf(FilesOf(AProject)));
  if not mPlan.Split then
  begin
    Exit;
  end;
  FSplit.Start(mPlan.Rest);
  FOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.FailedFirstStarted, [ProjectName(AProject),
    Length(mPlan.First)]));
  Result := mPlan.First;
end;

function TAtlasIdeTestReport.RestNames: TArray<string>;
begin
  Result := FSplit.RestNames;
end;

function TAtlasIdeTestReport.RestPending: Boolean;
begin
  Result := FSplit.Stage = TAtlasTestSplitStage.Rest;
end;

procedure TAtlasIdeTestReport.CancelRest;
begin
  FSplit.Cancel;
end;

function TAtlasIdeTestReport.RestCancelled: Boolean;
begin
  Result := FSplit.Cancelled;
end;

procedure TAtlasIdeTestReport.ReportHung(const ATarget: TAtlasTestTarget; const AExe: TAtlasTestsExeOutput);
var
  mPartial: TAtlasTestPartial;
  mRun: TTestRunResult;
  mHung: TAtlasTestHung;
begin
  mPartial := TAtlasTestHangs.Partial(AExe.LogFile);
  mRun := Default(TTestRunResult);
  if mPartial.HasResults then
  begin
    mRun := TAtlasTestLeaks.Shown(mPartial.Run, TAtlasTestingSettings.Current.TestsLeaks);
  end;
  // Hänger der Läufe davor, die jetzt ein Ergebnis haben, fallen weg; der neue kommt dazu.
  mHung := AExe.HungTest;
  mHung.BuiltUtc := ATarget.BuiltUtc;
  FBook.NoteHung(ATarget.Project, mRun.Cases, mHung);
  FOutput.Tell(HungText(ATarget.Project, AExe.HungTest));
  if mPartial.HasResults then
  begin
    FOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.HangKept, [mRun.Total]));
  end
  else if mPartial.Finished > 0 then
  begin
    FOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.HangOldLogger, [mPartial.Finished]));
  end;
  if mRun.Total = 0 then
  begin
    // Keine Ergebnisse vor dem Hänger (er war der erste Test, oder der Logger ist alt): nichts zu melden außer dem
    // Ende des Laufs.
    FOutput.EndQuiet(False, Default(TTestRunResult));
    FOutput.Ended(ATarget.Project, TAtlasTestFinish.Hung, mRun);
    FSplit.Finish;
    Exit;
  end;
  mRun.Output := AExe.Output;
  mRun.LogFile := AExe.LogFile;
  // Mit Hänger geht es nie mit dem Rest weiter: Der Lauf der Aufteilung endet hier.
  Reported(ATarget, mRun, '', TAtlasTestFinish.Hung);
end;

function TAtlasIdeTestReport.Reported(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult;
  const ALeakText: string; AFinish: TAtlasTestFinish): Boolean;
var
  mWhole, mReported: TTestRunResult;
  mFailures, mWholeFailures: TArray<TAtlasTestFailure>;
begin
  mWhole := FSplit.Whole(ARun);
  // Nach dem Rest einer Aufteilung zeigt die Statusleiste die Dauer beider Teile; die Ergebnisse bleiben die des
  // Teils, damit der Verlauf der wackelnden Tests (#1773) jeden Test einmal zählt.
  mReported := ARun;
  mReported.DurationMs := mWhole.DurationMs;
  // Die Ergebnisse vor einem Hänger hat NoteHung schon übernommen.
  if AFinish <> TAtlasTestFinish.Hung then
  begin
    // Im Rest einer Aufteilung beide Teile: Die Fälle einer Methode können in verschiedenen stehen.
    FBook.Merge(ATarget.Project, mWhole.Cases, ATarget.BuiltUtc, WholeMethods(ATarget, mWhole));
  end;
  if Assigned(FOnReported) then
  begin
    FOnReported(ATarget, mReported);
  end;
  PublishProblems(ATarget, ARun);
  mFailures := FailuresOf(ATarget, ARun);
  mWholeFailures := FSplit.WholeFailures(mFailures);
  Summarize(ATarget, ARun, mWhole, mFailures, mWholeFailures, ALeakText);
  if FSplit.IsWholeRun(ATarget.Tests, AFinish = TAtlasTestFinish.Report) then
  begin
    FBook.NoteTotal(ATarget.Project, mWhole.DurationMs);
  end;
  Result := FSplit.Stage = TAtlasTestSplitStage.First;
  if Result then
  begin
    // Das Ende des ersten Teils ist noch nicht das des Laufs: Der Rest folgt.
    Result := AdvanceSplit(ATarget, ARun, mFailures, AFinish);
    Exit;
  end;
  Announce(ATarget, mWhole, mWholeFailures);
  // Ein Lauf mit Hänger ist für Serie und Tests beim Speichern kein vollständiger Bericht (#2397).
  FOutput.EndQuiet(AFinish = TAtlasTestFinish.Report, mWhole);
  FOutput.Ended(ATarget.Project, AFinish, mWhole);
  FSplit.Finish;
end;

procedure TAtlasIdeTestReport.PublishProblems(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);
var
  mAll: TTestRunResult;
  mAtAssert: Boolean;
  mInline: string;
  mUnitFiles: TAtlasTestUnitFile;
begin
  if not Assigned(FOnProblems) then
  begin
    Exit;
  end;
  mAtAssert := TAtlasTestingSettings.Current.TestsFailureAtAssert;
  mInline := '';
  if mAtAssert and TAtlasTestingSettings.Current.TestsFailureInline then
  begin
    mInline := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsInlineValues);
  end;
  mAll := ARun;
  mAll.Cases := FBook.Cases;
  mUnitFiles := TAtlasIdeTestProjects.UnitFiles(ATarget.Project);
  FOnProblems(TAtlasTestRun.Problems(TAtlasTestRun.Failures(mAll, mUnitFiles, TAtlasIdeFiles.LineReader(), mAtAssert),
    TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsProblem),
    TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsProblemValues), mInline) + LeakWarnings(mAll.Cases, mUnitFiles));
end;

procedure TAtlasIdeTestReport.Summarize(const ATarget: TAtlasTestTarget; const ARun, AWhole: TTestRunResult;
  const AFailures, AWholeFailures: TArray<TAtlasTestFailure>; const ALeakText: string);
begin
  FBook.NoteFailed(ATarget.Project, TAtlasTestRun.SummaryOf(ATarget, AWhole, AWholeFailures, 0).FailedTests);
  // Meldungsansicht: Zusammenfassung, dann je Fehlschlag eine Zeile, die zur Testmethode springt.
  if FSplit.Stage = TAtlasTestSplitStage.First then
  begin
    FOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.FailedFirstFirstDone,
      [ARun.Count(TTestOutcome.Passed), ARun.Count(TTestOutcome.Failed) + ARun.Count(TTestOutcome.Error)]));
  end
  else if AWhole.Total = 0 then
  begin
    FOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsNoTests, [ProjectName(ATarget.Project)]));
  end
  else
  begin
    FOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsFinished, [ProjectName(ATarget.Project),
      AWhole.Count(TTestOutcome.Passed), AWhole.Count(TTestOutcome.Failed), AWhole.Count(TTestOutcome.Error),
      AWhole.Count(TTestOutcome.Skipped), SecondsText(AWhole.DurationMs)]));
  end;
  TellLeaks(FOutput, ARun.Cases, ALeakText);
  FOutput.Failures(AFailures);
end;

procedure TAtlasIdeTestReport.Announce(const ATarget: TAtlasTestTarget; const AWhole: TTestRunResult;
  const AWholeFailures: TArray<TAtlasTestFailure>);
begin
  FLastRun := AWhole.Cases;
  if not Assigned(FOnFinished) then
  begin
    Exit;
  end;
  // Die langsamsten Tests des Laufs für die Karte Testergebnisse (#1772).
  FOnFinished(ATarget.Project, TAtlasTestRun.SummaryOf(ATarget, AWhole, AWholeFailures,
    TAtlasTestRun.Locate(TTestResults.Slowest(AWhole.Cases, TAtlasProjectTests.cMaxSlowest),
    TAtlasIdeTestProjects.UnitFiles(ATarget.Project), TAtlasIdeFiles.LineReader()),
    TTimeZone.Local.ToUniversalTime(Now)));
end;

function TAtlasIdeTestReport.AdvanceSplit(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult;
  const AFailures: TArray<TAtlasTestFailure>; AFinish: TAtlasTestFinish): Boolean;
begin
  FOutput.Ended(ATarget.Project, AFinish, ARun);
  Result := AFinish = TAtlasTestFinish.Report;
  if not Result then
  begin
    // Ein Hänger im ersten Teil: Der Rest liefe ohne den Stand, auf den sich der Plan stützt.
    FOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.FailedFirstRestSkipped, [ProjectName(ATarget.Project)]));
    FSplit.Finish;
    Exit;
  end;
  FSplit.FirstDone(ARun, AFailures);
  FOutput.Tell(TAtlasTestsStrings.Text(TAtlasTestsTextId.FailedFirstRestRunning));
end;

end.
