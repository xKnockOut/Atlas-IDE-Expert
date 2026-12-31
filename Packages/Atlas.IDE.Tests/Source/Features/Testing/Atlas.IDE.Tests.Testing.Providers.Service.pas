/// <summary>Das Feature Testing für Shell und Host-Adapter: Lebensdauer, Befehle, Testlisten, Läufe, Vergleich und
/// Marken über den Units aus Internals.</summary>
/// <remarks>
/// Setzt die Interfaces aus Testing.Contract.Service um; die Shell erzeugt genau einen Provider je Anmeldung. Den
/// Zustand hält Testing.Internals.Session, was mit dem Testläufer lebt, legt sie an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Providers.Service;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Contract.Marks,
  Atlas.IDE.Tests.Testing.Contract.Service,
  Atlas.IDE.Tests.Testing.Internals.Actions;

type
  TAtlasTestsService = class(TInterfacedObject, IAtlasTestsLifetime, IAtlasTestsCommands, IAtlasTestsLists,
    IAtlasTestsRuns, IAtlasTestsComparison, IAtlasTestsMarksSource)
  private
    FActions: TAtlasTestsActions;
  public
    /// <summary>Befehlstabelle füllen; die Dienste kommen mit Attach.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Attach(const AServices: TAtlasTestsHostServices);
    /// <inheritdoc/>
    procedure Detach;
    /// <inheritdoc/>
    procedure StartRuns;
    /// <inheritdoc/>
    procedure StopRuns;
    /// <inheritdoc/>
    function RunsStarted: Boolean;
    /// <inheritdoc/>
    procedure StartCoverage;
    /// <inheritdoc/>
    procedure StopCoverage;
    /// <inheritdoc/>
    function CoverageStarted: Boolean;
    /// <inheritdoc/>
    function AddSettingsRule: IAtlasRegistration;
    /// <inheritdoc/>
    procedure ApplySettings;
    /// <inheritdoc/>
    procedure ThemeChanged;
    /// <inheritdoc/>
    function Visible(AAction: TAtlasTestsAction): Boolean;
    /// <inheritdoc/>
    procedure Execute(AAction: TAtlasTestsAction);
    /// <inheritdoc/>
    function Names: TArray<string>;
    /// <inheritdoc/>
    procedure Run(const AName: string);
    /// <inheritdoc/>
    function RunLast: Boolean;
    /// <inheritdoc/>
    function Wanted: Boolean;
    /// <inheritdoc/>
    procedure BuildFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean);
    /// <inheritdoc/>
    procedure RunTests(const AFileName: string; const ATests: TArray<string>);
    /// <inheritdoc/>
    function RunProject(const ATestProject: string; out AReason: string): Boolean;
    /// <inheritdoc/>
    function DebugByName(const AProject, AFullName: string; out AReason: string): Boolean;
    /// <inheritdoc/>
    function LocateByName(const AProject, AFullName: string; out AFileName: string; out ALine: Integer): Boolean;
    /// <inheritdoc/>
    function Busy: Boolean;
    /// <inheritdoc/>
    procedure FileSaved(const AFileName: string);
    /// <inheritdoc/>
    function HasValuesAt(ALine: Integer): Boolean;
    /// <inheritdoc/>
    procedure CompareAt(ALine: Integer);
    /// <inheritdoc/>
    function HasValues(const AFullName: string): Boolean;
    /// <inheritdoc/>
    procedure Compare(const AFullName: string);
    /// <inheritdoc/>
    function NewMarks(AKind: TAtlasTestsMarkKind): IAtlasTestsMarks;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.Internals.Affected,
  Atlas.IDE.Tests.Testing.Internals.CasesPart,
  Atlas.IDE.Tests.Testing.Internals.CoverageMarks,
  Atlas.IDE.Tests.Testing.Internals.Debugger,
  Atlas.IDE.Tests.Testing.Internals.ExplorerPart,
  Atlas.IDE.Tests.Testing.Internals.ListCommands,
  Atlas.IDE.Tests.Testing.Internals.MeasuringPart,
  Atlas.IDE.Tests.Testing.Internals.BreakingPart,
  Atlas.IDE.Tests.Testing.Internals.MutationPart,
  Atlas.IDE.Tests.Testing.Internals.OnSaveRuns,
  Atlas.IDE.Tests.Testing.Internals.ResultsPart,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.RunHooks,
  Atlas.IDE.Tests.Testing.Internals.Session,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts;

{ Befehle }

/// <summary>Läufer da und tests.run an?</summary>
function TestsVisible: Boolean;
begin
  Result := TAtlasSettings.Current.TestRun and (CurrentTests <> nil);
end;

/// <summary>Betroffene Tests (#1353): tests.affected, tests.run und Läufer da?</summary>
function AffectedVisible: Boolean;
begin
  Result := TAtlasIdeAffectedTests.Enabled and (CurrentTests <> nil);
end;

/// <summary>„Test debuggen“ nach den Einstellungen gewünscht und Debugger-Teil da?</summary>
function DebugVisible: Boolean;
begin
  Result := DebugWanted and (CurrentDebugger <> nil);
end;

/// <summary>TestCase-Tabelle (#1879) sichtbar?</summary>
function CaseTableVisible: Boolean;
begin
  Result := TestsVisible and CaseTableWanted;
end;

/// <summary>Grenzfälle (#2173) sichtbar?</summary>
function BoundaryCasesVisible: Boolean;
begin
  Result := TestsVisible and BoundaryCasesWanted;
end;

/// <summary>Units der Projektverwaltung (#1817) gewählt und Läufer da?</summary>
function ProjectUnitsVisible: Boolean;
begin
  Result := TestsVisible and ProjectUnitsSelected;
end;

/// <summary>Alle Tests ausführen.</summary>
procedure RunAllTests;
var
  mTests: TAtlasIdeTests;
begin
  mTests := CurrentTests;
  if mTests <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, mTests.RunAll);
  end;
end;

/// <summary>Zuletzt fehlgeschlagene Tests ausführen.</summary>
procedure RunFailedTests;
var
  mTests: TAtlasIdeTests;
begin
  mTests := CurrentTests;
  if mTests <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, mTests.RunFailed);
  end;
end;

/// <summary>Betroffene Tests (#1353) ermitteln und ausführen.</summary>
procedure RunAffectedTests;
begin
  TAtlasIdeAffectedTests.Run;
end;

/// <summary>Test am Cursor ausführen (#585).</summary>
procedure RunAtCursor;
var
  mDebugger: TAtlasIdeTestDebugger;
begin
  mDebugger := CurrentDebugger;
  if mDebugger <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, mDebugger.RunAtCursor);
  end;
end;

/// <summary>Test am Cursor im Debugger starten (#585).</summary>
procedure DebugAtCursor;
var
  mDebugger: TAtlasIdeTestDebugger;
begin
  mDebugger := CurrentDebugger;
  if mDebugger <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, mDebugger.DebugAtCursor);
  end;
end;

/// <summary>Tests der in der Projektverwaltung gewählten Units ausführen (#1817).</summary>
procedure RunProjectUnitTests;
begin
  RunSelectedUnitTests(CurrentTests);
end;

/// <summary>Test aus dem Debug-Halt anlegen (#1873).</summary>
procedure CreateTestFromDebugStop;
begin
  RunTestFromDebug(ModuleScope);
end;

/// <summary>Leckprüfung einrichten (#1880).</summary>
procedure SetUpLeaks;
begin
  SetUpLeakCheck(ModuleScope);
end;

/// <summary>Läufe: alle, fehlgeschlagene, betroffene, veraltete, Test am Cursor, Units der Projektverwaltung.</summary>
procedure PutRuns(AActions: TAtlasTestsActions);
begin
  AActions.Put(TAtlasTestsAction.RunAll, RunAllTests, TestsVisible);
  AActions.Put(TAtlasTestsAction.RunFailed, RunFailedTests, TestsVisible);
  AActions.Put(TAtlasTestsAction.RunAffected, RunAffectedTests, AffectedVisible);
  AActions.Put(TAtlasTestsAction.RunStale, RunStale, StaleTestsVisible);
  AActions.Put(TAtlasTestsAction.RunAtCursor, RunAtCursor, TestsVisible);
  AActions.Put(TAtlasTestsAction.DebugAtCursor, DebugAtCursor, DebugVisible);
  AActions.Put(TAtlasTestsAction.RunProjectUnits, RunProjectUnitTests, ProjectUnitsVisible);
end;

/// <summary>Fenster „Atlas-Tests“ und Auswertungen des letzten Laufs.</summary>
procedure PutViews(AActions: TAtlasTestsActions);
begin
  AActions.Put(TAtlasTestsAction.ShowExplorer, ShowExplorer, ExplorerVisible);
  AActions.Put(TAtlasTestsAction.ShowFlaky, ShowFlaky, FlakyVisible);
  AActions.Put(TAtlasTestsAction.CompareValues, CompareValues, CompareVisible);
  AActions.Put(TAtlasTestsAction.ShowSlowest, ShowSlowest, SlowestVisible);
  AActions.Put(TAtlasTestsAction.CleanApprovalFiles, CleanApprovalFiles, ApprovalFilesVisible);
  AActions.Put(TAtlasTestsAction.ListUntested, ListUntested, TestsVisible);
  AActions.Put(TAtlasTestsAction.ShowTestProfile, ShowTestProfile, TestProfileWanted);
end;

/// <summary>Testfälle und Testunits bearbeiten und anlegen.</summary>
procedure PutCases(AActions: TAtlasTestsActions);
begin
  AActions.Put(TAtlasTestsAction.EditCaseTable, EditCaseTable, CaseTableVisible);
  AActions.Put(TAtlasTestsAction.SuggestBoundaryCases, SuggestBoundaryCases, BoundaryCasesVisible);
  AActions.Put(TAtlasTestsAction.NewTestUnitFor, NewTestUnitFor, nil);
  AActions.Put(TAtlasTestsAction.TestFromDebugStop, CreateTestFromDebugStop, TestFromDebugVisible);
  AActions.Put(TAtlasTestsAction.SetUpLeakCheck, SetUpLeaks, nil);
end;

/// <summary>Serien, Benchmarks, Spuren und Suchen nach dem Verursacher.</summary>
procedure PutMeasuring(AActions: TAtlasTestsActions);
begin
  AActions.Put(TAtlasTestsAction.RepeatTest, RepeatTest, SeriesVisible);
  AActions.Put(TAtlasTestsAction.ShuffleTests, ShuffleTests, SeriesVisible);
  AActions.Put(TAtlasTestsAction.ShuffleAgain, ShuffleTestsAgain, ShuffleAgainVisible);
  AActions.Put(TAtlasTestsAction.MeasureBenchmark, MeasureBenchmark, BenchmarkVisible);
  AActions.Put(TAtlasTestsAction.TraceTests, TraceTests, TracesVisible);
  AActions.Put(TAtlasTestsAction.CancelSeries, CancelSeries, CancelSeriesVisible);
  AActions.Put(TAtlasTestsAction.FindCulprit, FindCulprit, FindCulpritVisible);
  AActions.Put(TAtlasTestsAction.FindBreakingCommit, FindBreakingCommit, BreakingCommitVisible);
  AActions.Put(TAtlasTestsAction.FindBreakingChange, FindBreakingChange, BreakingChangeVisible);
end;

/// <summary>Testabdeckung und Mutationslauf.</summary>
procedure PutCoverage(AActions: TAtlasTestsActions);
begin
  AActions.Put(TAtlasTestsAction.LoadCoverage, LoadCoverage, CoverageVisible);
  AActions.Put(TAtlasTestsAction.ClearCoverage, ClearCoverage, CoverageClearVisible);
  AActions.Put(TAtlasTestsAction.ShowPatchCoverage, ShowPatchCoverage, PatchWanted);
  AActions.Put(TAtlasTestsAction.MutateMethod, MutateMethod, MutationIdle);
  AActions.Put(TAtlasTestsAction.MutateUnit, MutateUnit, MutationIdle);
  AActions.Put(TAtlasTestsAction.MutateChanged, MutateChanged, MutationIdle);
  AActions.Put(TAtlasTestsAction.CancelMutation, CancelMutation, MutationRunning);
  AActions.Put(TAtlasTestsAction.SuggestMutantTest, SuggestMutantTest, MutantSuggestWanted);
end;

{ TAtlasTestsService }

constructor TAtlasTestsService.Create;
begin
  inherited Create;
  FActions := TAtlasTestsActions.Create;
  PutRuns(FActions);
  PutViews(FActions);
  PutCases(FActions);
  PutMeasuring(FActions);
  PutCoverage(FActions);
end;

destructor TAtlasTestsService.Destroy;
begin
  FActions.Free;
  inherited Destroy;
end;

procedure TAtlasTestsService.Attach(const AServices: TAtlasTestsHostServices);
begin
  AttachHost(AServices);
end;

procedure TAtlasTestsService.Detach;
begin
  DetachHost;
end;

procedure TAtlasTestsService.StartRuns;
begin
  StartTests;
end;

procedure TAtlasTestsService.StopRuns;
begin
  StopTests;
end;

function TAtlasTestsService.RunsStarted: Boolean;
begin
  Result := CurrentTests <> nil;
end;

procedure TAtlasTestsService.StartCoverage;
begin
  TAtlasTestsCoverageMarks.Start;
end;

procedure TAtlasTestsService.StopCoverage;
begin
  TAtlasTestsCoverageMarks.Stop;
end;

function TAtlasTestsService.CoverageStarted: Boolean;
begin
  Result := TAtlasTestsCoverageMarks.Started;
end;

function TAtlasTestsService.AddSettingsRule: IAtlasRegistration;
begin
  Result := TAtlasTestingSettings.AddRule;
end;

procedure TAtlasTestsService.ApplySettings;
begin
  ApplySessionSettings;
end;

procedure TAtlasTestsService.ThemeChanged;
begin
  ExplorerThemeChanged;
end;

function TAtlasTestsService.Visible(AAction: TAtlasTestsAction): Boolean;
begin
  Result := FActions.Visible(AAction);
end;

procedure TAtlasTestsService.Execute(AAction: TAtlasTestsAction);
begin
  FActions.Execute(AAction);
end;

function TAtlasTestsService.Names: TArray<string>;
begin
  Result := ListNames;
end;

procedure TAtlasTestsService.Run(const AName: string);
begin
  RunList(AName);
end;

function TAtlasTestsService.RunLast: Boolean;
begin
  Result := RunLastList;
end;

function TAtlasTestsService.Wanted: Boolean;
begin
  Result := TAtlasIdeTestLists.Wanted;
end;

procedure TAtlasTestsService.BuildFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean);
begin
  if CurrentTests <> nil then
  begin
    CurrentTests.BuildFinished(AProject, ASucceeded);
  end;
end;

procedure TAtlasTestsService.RunTests(const AFileName: string; const ATests: TArray<string>);
begin
  if CurrentTests <> nil then
  begin
    CurrentTests.RunTests(AFileName, ATests, False);
  end
  else
  begin
    WarnTestsOff;
  end;
end;

function TAtlasTestsService.RunProject(const ATestProject: string; out AReason: string): Boolean;
begin
  if CurrentTests = nil then
  begin
    AReason := TAtlasTestsStrings.Text(TAtlasTestsTextId.WelcomeQuickReasonTestsOff);
    Exit(False);
  end;
  Result := CurrentTests.RunProject(ATestProject, AReason);
end;

function TAtlasTestsService.DebugByName(const AProject, AFullName: string; out AReason: string): Boolean;
begin
  AReason := '';
  Result := (CurrentDebugger <> nil) and CurrentDebugger.DebugByName(AProject, AFullName, AReason);
end;

function TAtlasTestsService.LocateByName(const AProject, AFullName: string; out AFileName: string;
  out ALine: Integer): Boolean;
begin
  Result := TAtlasIdeTestDebugger.LocateByName(AProject, AFullName, AFileName, ALine);
end;

function TAtlasTestsService.Busy: Boolean;
begin
  Result := ((CurrentTests <> nil) and CurrentTests.Busy) or MutationBusy;
end;

procedure TAtlasTestsService.FileSaved(const AFileName: string);
var
  mOnSave: TAtlasIdeTestsOnSave;
begin
  // Gespeicherte Unit beim nächsten Mal neu lesen; das Fenster „Atlas-Tests“ (#1776) füllt sich danach neu.
  if CurrentScans <> nil then
  begin
    CurrentScans.Forget(AFileName);
  end;
  ExplorerFileSaved(AFileName);
  // Betroffene Tests beim Speichern (#1775).
  mOnSave := CurrentOnSave;
  if mOnSave <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build,
      procedure
      begin
        mOnSave.FileSaved(AFileName);
      end);
  end;
end;

function TAtlasTestsService.HasValuesAt(ALine: Integer): Boolean;
begin
  Result := (ComparisonOfRun <> nil) and ComparisonOfRun.HasValuesAt(ALine);
end;

procedure TAtlasTestsService.CompareAt(ALine: Integer);
begin
  if ComparisonOfRun <> nil then
  begin
    ComparisonOfRun.CompareAt(ALine);
  end;
end;

function TAtlasTestsService.HasValues(const AFullName: string): Boolean;
begin
  Result := (ComparisonOfRun <> nil) and ComparisonOfRun.HasValues(AFullName);
end;

procedure TAtlasTestsService.Compare(const AFullName: string);
begin
  if ComparisonOfRun <> nil then
  begin
    ComparisonOfRun.CompareTest(AFullName);
  end;
end;

function TAtlasTestsService.NewMarks(AKind: TAtlasTestsMarkKind): IAtlasTestsMarks;
begin
  Result := NewGutterMarks(AKind, ModuleScope);
end;

end.
