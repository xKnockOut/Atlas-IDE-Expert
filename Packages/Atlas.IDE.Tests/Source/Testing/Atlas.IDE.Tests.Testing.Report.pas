unit Atlas.IDE.Tests.Testing.Report;

// Das Ende eines Testlaufs (#69), aus Atlas.IDE.Tests.Testing.Runner gelöst: Was nach dem Lauf der Test-EXE geschieht.
// - Ergebnis: fehlgeschlagene Tests als Probleme an der Testmethode bzw. an der fehlgeschlagenen Anweisung
//   (tests.failureAtAssert, #1771; Haken OnProblems → Problem-Speicher, Quelle DUnitX), Zusammenfassung und je
//   Fehlschlag eine anklickbare Zeile in der Meldungsansicht (Gruppe Atlas), Abschnitt "tests" der Projekt-
//   Zusammenfassung (Haken OnFinished, #592, #763, mit den langsamsten Tests #1772) und der Stand je Test für die Code
//   Lens (Atlas.IDE.Tests.Testing.ResultBook).
// - Nach jedem gemeldeten Lauf ruft der Bericht den Haken OnReported (Stand der Tests für veraltete Ergebnisse, #1770,
//   Atlas.IDE.Tests.Testing.StaleTracker).
// - Das Ende jedes Laufs mit Bericht, ohne Bericht oder nach der Zeitgrenze geht an die Ausgabe (Ended, #2467: Fenster
//   „Atlas-Tests“ bei Fehlschlägen).
// - Lecks je Test (tests.leaks, #1774): Ein Test, den der Bericht nur wegen eines Lecks als fehlgeschlagen nennt, gilt
//   als bestanden mit Leck (Atlas.IDE.Tests.Testing.Leaks); Warnung am Methodenkopf und eine Zeile mit Anzahl und
//   Bytes in der Meldungsansicht. Lecks am Programmende aus dem Bericht von FastMM bzw. der Ausgabe des Programms:
//   eine Zeile mit Namen und Anzahl.
// - Zeitgrenze je Test (#2397): Ein Lauf, in dem ein Test die Grenze überschritt, meldet die Ergebnisse vor dem Hänger
//   wie einen Bericht (Teilbericht aus der Seitendatei des Atlas-Loggers) und merkt den Hänger je Testprojekt.
// Haken statt Imports: Probleme, Zusammenfassung und Teststand sind andere Features; die Composition verbindet sie.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Run,
  Atlas.IDE.Tests.Testing.Hang,
  Atlas.IDE.Tests.Testing.ExeRun,
  Atlas.IDE.Tests.Testing.Output,
  Atlas.IDE.Tests.Testing.ResultBook;

type
  TAtlasTestsProblemsProc = reference to procedure(const AProblems: TArray<TPair<string, TAtlasProblem>>);
  TAtlasTestsFinishedProc = reference to procedure(const AProject: string; const ATests: TAtlasProjectTests);
  /// <summary>Ein Lauf von ATarget mit gültigem Bericht ARun ist gemeldet (#1770).</summary>
  TAtlasTestsReportedProc = reference to procedure(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);

  TAtlasIdeTestReport = class
  private
    FOutput: TAtlasIdeTestsOutput;
    FBook: TAtlasTestResultBook;
    FOnProblems: TAtlasTestsProblemsProc;
    FOnFinished: TAtlasTestsFinishedProc;
    FOnLastFailed: TFunc<string, TArray<string>>;
    FOnReported: TAtlasTestsReportedProc;
    /// <summary>Ende eines Laufs, in dem ein Test die Zeitgrenze je Test überschritt (#2397): Hänger merken und
    /// melden, die Ergebnisse vor dem Hänger wie einen Bericht übernehmen.</summary>
    procedure ReportHung(const ATarget: TAtlasTestTarget; const AExe: TAtlasTestsExeOutput);
    /// <summary>Meldet ATarget (gültiger Bericht ARun, bei AFinish Hung der Teilbericht): Probleme, Meldungsansicht,
    /// Zusammenfassung; ALeakText wie bei Finish.</summary>
    procedure Reported(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult; const ALeakText: string;
      AFinish: TAtlasTestFinish);
  public
    /// <summary>AOutput gehört dem Aufrufer und lebt länger.</summary>
    constructor Create(AOutput: TAtlasIdeTestsOutput);
    destructor Destroy; override;
    /// <summary>Ein Lauf von ATarget endete mit AOutcome des Prozessläufers und dem, was die EXE hinterließ (AExe;
    /// AExitCode für „kein Bericht“): melden.</summary>
    procedure Finish(const ATarget: TAtlasTestTarget; AOutcome: TAtlasVcsOutcome; AExitCode: Integer;
      const AExe: TAtlasTestsExeOutput);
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
    property OnProblems: TAtlasTestsProblemsProc read FOnProblems write FOnProblems;
    property OnFinished: TAtlasTestsFinishedProc read FOnFinished write FOnFinished;
    property OnLastFailed: TFunc<string, TArray<string>> read FOnLastFailed write FOnLastFailed;
    property OnReported: TAtlasTestsReportedProc read FOnReported write FOnReported;
  end;

implementation

uses
  System.DateUtils,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Tests.Testing.Texts,
  Atlas.IDE.Tests.Testing.Leaks,
  Atlas.IDE.Tests.Testing.Projects;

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
  if (ALeakText = '') or not TAtlasSettings.Current.TestsLeaks then
  begin
    Exit;
  end;
  mSummary := TAtlasTestLeaks.ShutdownSummary(ALeakText, cShutdownLeakNames, mBlocks);
  if mSummary <> '' then
  begin
    AOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsShutdownLeaks, [mBlocks, mSummary]));
  end;
end;

{ TAtlasIdeTestReport }

constructor TAtlasIdeTestReport.Create(AOutput: TAtlasIdeTestsOutput);
begin
  inherited Create;
  FOutput := AOutput;
  FBook := TAtlasTestResultBook.Create;
end;

destructor TAtlasIdeTestReport.Destroy;
begin
  FBook.Free;
  inherited Destroy;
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

procedure TAtlasIdeTestReport.Finish(const ATarget: TAtlasTestTarget; AOutcome: TAtlasVcsOutcome; AExitCode: Integer;
  const AExe: TAtlasTestsExeOutput);
var
  mRun: TTestRunResult;
  mLine: string;
begin
  if AExe.Hung then
  begin
    ReportHung(ATarget, AExe);
    Exit;
  end;
  mRun := Default(TTestRunResult);
  // Abgebrochen oder Zeitgrenze: kein Bericht zu lesen.
  if (AOutcome <> TAtlasVcsOutcome.Cancelled) and (AOutcome <> TAtlasVcsOutcome.TimedOut) then
  begin
    mRun := TAtlasTestLeaks.Shown(TTestResults.Parse(AExe.Xml), TAtlasSettings.Current.TestsLeaks);
  end;
  case TAtlasTestRun.FinishOf(AOutcome, mRun.Valid) of
    TAtlasTestFinish.Cancelled:
      // Abgebrochen (Serie, #1782): Ein Lauf im Hintergrund endet ohne Bericht.
      FOutput.EndQuiet(False, Default(TTestRunResult));
    TAtlasTestFinish.TimedOut:
      begin
        FOutput.Refuse(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsTimedOut, [ProjectName(ATarget.Project),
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
      end;
  else
    mRun.Output := AExe.Output;
    mRun.LogFile := AExe.LogFile;
    Reported(ATarget, mRun, AExe.LeakText, TAtlasTestFinish.Report);
  end;
end;

procedure TAtlasIdeTestReport.ReportHung(const ATarget: TAtlasTestTarget; const AExe: TAtlasTestsExeOutput);
var
  mPartial: TAtlasTestPartial;
  mRun: TTestRunResult;
begin
  mPartial := TAtlasTestHangs.Partial(AExe.LogFile);
  mRun := Default(TTestRunResult);
  if mPartial.HasResults then
  begin
    mRun := TAtlasTestLeaks.Shown(mPartial.Run, TAtlasSettings.Current.TestsLeaks);
  end;
  // Ergebnisse der Läufe davor, die Hänger waren und jetzt ein Ergebnis haben, fallen weg; der neue kommt dazu.
  FBook.NoteHung(ATarget.Project, mRun.Cases, AExe.HungTest);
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
    Exit;
  end;
  mRun.Output := AExe.Output;
  mRun.LogFile := AExe.LogFile;
  Reported(ATarget, mRun, '', TAtlasTestFinish.Hung);
end;

procedure TAtlasIdeTestReport.Reported(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult;
  const ALeakText: string; AFinish: TAtlasTestFinish);
var
  mAll: TTestRunResult;
  mFailures: TArray<TAtlasTestFailure>;
  mAtAssert: Boolean;
  mInline: string;
  mUnitFiles: TAtlasTestUnitFile;
begin
  // Fehlschlag an der Assert-Zeile, dahinter „erwartet …, erhalten …“ (#1771).
  mAtAssert := TAtlasSettings.Current.TestsFailureAtAssert;
  mInline := '';
  if mAtAssert and TAtlasSettings.Current.TestsFailureInline then
  begin
    mInline := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsInlineValues);
  end;
  FBook.Merge(ATarget.Project, ARun.Cases);
  if Assigned(FOnReported) then
  begin
    FOnReported(ATarget, ARun);
  end;
  // Probleme aus allen Ergebnissen dieser Sitzung: Ein Lauf einzelner Tests lässt die übrigen Fehlschläge stehen.
  mAll := ARun;
  mAll.Cases := FBook.Cases;
  mUnitFiles := TAtlasIdeTestProjects.UnitFiles(ATarget.Project);
  mFailures := TAtlasTestRun.Failures(ARun, mUnitFiles, TAtlasIdeFiles.LineReader(), mAtAssert);
  if Assigned(FOnProblems) then
  begin
    FOnProblems(TAtlasTestRun.Problems(TAtlasTestRun.Failures(mAll, mUnitFiles, TAtlasIdeFiles.LineReader(),
      mAtAssert), TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsProblem),
      TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsProblemValues), mInline) +
      LeakWarnings(mAll.Cases, mUnitFiles));
  end;
  FBook.NoteFailed(ATarget.Project, TAtlasTestRun.SummaryOf(ATarget, ARun, mFailures, 0).FailedTests);
  // Meldungsansicht: Zusammenfassung, dann je Fehlschlag eine Zeile, die zur Testmethode springt.
  if ARun.Total = 0 then
  begin
    FOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsNoTests, [ProjectName(ATarget.Project)]));
  end
  else
  begin
    FOutput.Tell(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsFinished, [ProjectName(ATarget.Project),
      ARun.Count(TTestOutcome.Passed), ARun.Count(TTestOutcome.Failed), ARun.Count(TTestOutcome.Error),
      ARun.Count(TTestOutcome.Skipped), SecondsText(ARun.DurationMs)]));
  end;
  TellLeaks(FOutput, ARun.Cases, ALeakText);
  FOutput.Failures(mFailures);
  if Assigned(FOnFinished) then
  begin
    // Die langsamsten Tests des Laufs für die Karte Testergebnisse (#1772).
    FOnFinished(ATarget.Project, TAtlasTestRun.SummaryOf(ATarget, ARun, mFailures,
      TAtlasTestRun.Locate(TTestResults.Slowest(ARun.Cases, TAtlasProjectTests.cMaxSlowest),
      mUnitFiles, TAtlasIdeFiles.LineReader()), TTimeZone.Local.ToUniversalTime(Now)));
  end;
  // Ein Lauf mit Hänger ist für Serie und Tests beim Speichern kein vollständiger Bericht (#2397).
  FOutput.EndQuiet(AFinish = TAtlasTestFinish.Report, ARun);
  FOutput.Ended(ATarget.Project, AFinish, ARun);
end;

end.
