/// <summary>Auswertungen nach einem Testlauf als Kette und die Befehle zu veralteten, langsamsten und verglichenen
/// Tests.</summary>
/// <remarks>
/// Auswertungen nach einem Testlauf, aus Atlas.IDE.Tests.Shell.Composition gelöst. Jeder Lauf geht durch eine Kette:
/// Reihenfolge für die Suche nach dem Verursacher (#2400) → langsamste Tests (#1772) → Erwartet und erhalten (#1779) →
/// letzter Testlauf für KI-Assistenten (#2409) → Stände der veralteten Ergebnisse (#1770). Dazu die Befehle „Veraltete
/// Tests ausführen“, „Erwartet und erhalten vergleichen“, „Langsamste Tests zeigen“ und „Liegengebliebene
/// .received-Dateien löschen“ (#1881), die Suche nach dem Verursacher selbst (#2400, über die gemerkte Reihenfolge)
/// sowie die Werte für „Vergleichen“ im Befund-Hover und an der Testmarke (ValuesHooks für
/// Atlas.IDE.Tests.Adapters.Values).</remarks>
unit Atlas.IDE.Tests.Shell.Results;

interface

uses
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.BisectRun,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Internals.Debugger,
  Atlas.IDE.Tests.Testing.Internals.Output,
  Atlas.IDE.Tests.Testing.Internals.SeriesRun,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Internals.Runner;

/// <summary>Kette der Auswertungen für ATests anlegen (ATests lebt länger); nach den wackelnden Tests, deren
/// Verlauf der letzte Testlauf abfragt.</summary>
procedure StartResults(ATests: TAtlasIdeTests);
/// <summary>Kette freigeben; nach Fenster und Lens, die sie abfragen, vor dem Läufer.</summary>
procedure StopResults;
/// <summary>Erstes Glied der Kette: nimmt jeden gemeldeten Lauf.</summary>
function ResultsReported: TAtlasTestsReportedProc;
/// <summary>Suche nach dem Verursacher eines reihenfolgeabhängigen Fehlschlags (#2400) anlegen: stille Läufe über den
/// Läufer ATests, Ausgabe AOutput, mit dem Abbruchwunsch AStop der Serien und dem Debugger ADebugger (alle leben
/// länger); nach StartResults (die Reihenfolge der letzten Läufe lebt mit der Kette).</summary>
procedure StartBisect(ATests: TAtlasIdeTests; AOutput: TAtlasIdeTestsOutput; AStop: TAtlasIdeTestStop;
  ADebugger: TAtlasIdeTestDebugger);
/// <summary>Suche freigeben; vor dem Läufer, dessen Ende sie erwartet.</summary>
procedure StopBisect;
/// <summary>Die Suche für das Fenster „Atlas-Tests“; nil ohne StartBisect.</summary>
function Bisect: TAtlasIdeTestBisect;
/// <summary>Läuft eine Suche?</summary>
function BisectRunning: Boolean;
/// <summary>Verursacher zum Test am Cursor suchen.</summary>
procedure FindCulprit;
/// <summary>Laufende Suche abbrechen.</summary>
procedure CancelBisect;
/// <summary>Der erste der Tests ANames, der in einem Lauf von AProject in dieser Sitzung rot war; '' ohne.</summary>
function FirstFailedTest(const AProject: string; const ANames: TArray<string>): string;
/// <summary>Veraltete Tests einer Unit (#1770).</summary>
function StaleKeys: TAtlasTestStaleKeys;
/// <summary>„Vergleichen“ an der Testmarke (#1779, #1881); ohne Serie.</summary>
function ResultCompareHooks: TAtlasTestCompareHooks;
/// <summary>Ist „Veraltete Tests ausführen“ sichtbar (tests.stale an)?</summary>
function StaleTestsVisible: Boolean;
/// <summary>Befehl „Veraltete Tests ausführen“.</summary>
procedure RunStale;
/// <summary>Ist „Erwartet und erhalten vergleichen“ sichtbar (tests.compare an)?</summary>
function CompareVisible: Boolean;
/// <summary>Befehl „Erwartet und erhalten vergleichen“ für den Fehlschlag an der Schreibmarke.</summary>
procedure CompareValues;
/// <summary>Ist „Langsamste Tests zeigen“ sichtbar (Dauer der Tests wird gezeigt)?</summary>
function SlowestVisible: Boolean;
/// <summary>Befehl „Langsamste Tests zeigen“: Liste des letzten Laufs zeigen.</summary>
procedure ShowSlowest;
/// <summary>Ist „Liegengebliebene .received-Dateien löschen“ sichtbar (tests.approvalFiles an)?</summary>
function ApprovalFilesVisible: Boolean;
/// <summary>Befehl „Liegengebliebene .received-Dateien löschen“ der Vergleichsdateien.</summary>
procedure CleanApprovalFiles;
/// <summary>Erwartet und erhalten der Fehlschläge (#1779) als IAtlasTestValues in AScope; ohne Kette keine Werte.
/// </summary>
procedure ProvideValues(const AScope: IAtlasModuleScope);

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.BisectRuns,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.StaleTracker,
  Atlas.IDE.Tests.Testing.Internals.LastRunStore,
  Atlas.IDE.Tests.Testing.Internals.Slowest,
  Atlas.IDE.Tests.Shell.Explorer,
  Atlas.IDE.Tests.Testing.Internals.CompareCommand,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tests.Adapters.Values;

var
  GStale: TAtlasIdeStaleTests;
  GCompare: TAtlasIdeTestCompare;
  GLastRun: TAtlasIdeTestLastRun;
  GSlowest: TAtlasIdeTestSlowest;
  GBisectRuns: TAtlasTestBisectRuns;
  GBisect: TAtlasIdeTestBisect;

procedure StartResults(ATests: TAtlasIdeTests);
begin
  // Reihenfolge der Läufe für die Suche nach dem Verursacher (#2400).
  GBisectRuns := TAtlasTestBisectRuns.Create;
  // Veraltete Ergebnisse (#1770): Stand je Test nach jedem Lauf.
  GStale := TAtlasIdeStaleTests.Create(ATests);
  // Letzter Testlauf für KI-Assistenten (#2409): fragt den Verlauf der wackelnden Tests (#1773) ab; reicht den
  // Lauf an die Stände weiter.
  GLastRun := TAtlasIdeTestLastRun.Create(GStale.Remember, FlakyCountFor);
  // Erwartet und erhalten vergleichen (#1779): Fehlschläge mit Werten; reicht den Lauf an den letzten Testlauf weiter.
  GCompare := TAtlasIdeTestCompare.Create(ATests, GLastRun.Remember);
  // Langsamste Tests (#1772): Ergebnisse des Testprojekts, mit dem Vergleich zu den Läufen davor (#2398); reicht den
  // Lauf an den Vergleich weiter.
  GSlowest := TAtlasIdeTestSlowest.Create(ATests, GCompare.Remember, SlowdownTrendOf());
end;

procedure StopResults;
begin
  FreeAndNil(GSlowest);
  FreeAndNil(GCompare);
  FreeAndNil(GLastRun);
  FreeAndNil(GStale);
  FreeAndNil(GBisectRuns);
end;

function ResultsReported: TAtlasTestsReportedProc;
var
  mRuns: TAtlasTestBisectRuns;
  mSlowest: TAtlasIdeTestSlowest;
begin
  mRuns := GBisectRuns;
  mSlowest := GSlowest;
  Result :=
    procedure(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult)
    begin
      // Erst die Läufe für die Suchen nach dem Verursacher (#2400), dem Commit (#3932) und dem Block (#4003), dann
      // die Kette der Auswertungen.
      if TAtlasTestingSettings.Current.TestsBisect or TAtlasTestingSettings.Current.TestsBreakingCommit or
        TAtlasTestingSettings.Current.TestsBreakingChange then
      begin
        mRuns.Remember(ATarget.Project, ARun);
      end;
      mSlowest.Remember(ATarget, ARun);
    end;
end;

procedure StartBisect(ATests: TAtlasIdeTests; AOutput: TAtlasIdeTestsOutput; AStop: TAtlasIdeTestStop;
  ADebugger: TAtlasIdeTestDebugger);
begin
  GBisect := TAtlasIdeTestBisect.Create(ATests, AOutput, AStop, ADebugger, GBisectRuns);
end;

procedure StopBisect;
begin
  FreeAndNil(GBisect);
end;

function Bisect: TAtlasIdeTestBisect;
begin
  Result := GBisect;
end;

function BisectRunning: Boolean;
begin
  Result := (GBisect <> nil) and GBisect.Running;
end;

procedure FindCulprit;
begin
  if GBisect <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GBisect.StartAtCursor);
  end;
end;

procedure CancelBisect;
begin
  if GBisect <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GBisect.Cancel);
  end;
end;

function FirstFailedTest(const AProject: string; const ANames: TArray<string>): string;
begin
  Result := '';
  if GBisectRuns <> nil then
  begin
    Result := GBisectRuns.FirstFailed(AProject, ANames);
  end;
end;

function StaleKeys: TAtlasTestStaleKeys;
begin
  Result := GStale.StaleIn;
end;

function ResultCompareHooks: TAtlasTestCompareHooks;
begin
  Result := Default(TAtlasTestCompareHooks);
  Result.CanCompare := GCompare.CanCompare;
  Result.Show := GCompare.Show;
  // Vergleichsdateien (#1881): „Abweichung · Vergleich“ statt „Vergleichen“.
  Result.Caption := GCompare.CaptionOf;
end;

/// <summary>Läufer gestartet (die Kette lebt mit ihm) und Einstellung tests.run an.</summary>
function ResultsVisible: Boolean;
begin
  Result := TAtlasSettings.Current.TestRun and (GStale <> nil);
end;

function StaleTestsVisible: Boolean;
begin
  Result := ResultsVisible and TAtlasTestingSettings.Current.TestsStale;
end;

procedure RunStale;
begin
  if GStale <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GStale.Run);
  end;
end;

function CompareVisible: Boolean;
begin
  Result := ResultsVisible and TAtlasTestingSettings.Current.TestsCompare;
end;

procedure CompareValues;
begin
  if GCompare <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GCompare.Run);
  end;
end;

function SlowestVisible: Boolean;
begin
  Result := ResultsVisible and TAtlasSettings.Current.TestsShowDuration;
end;

procedure ShowSlowest;
begin
  if GSlowest <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GSlowest.Run);
  end;
end;

function ApprovalFilesVisible: Boolean;
begin
  Result := ResultsVisible and TAtlasTestingSettings.Current.TestsApprovalFiles;
end;

procedure CleanApprovalFiles;
begin
  if GCompare <> nil then
  begin
    GCompare.CleanApprovalFiles;
  end;
end;

function ValuesHooks: TAtlasTestsValuesHooks;
begin
  // GCompare erst beim Aufruf lesen: Die Kette entsteht und vergeht mit dem Teil Tests.
  Result := Default(TAtlasTestsValuesHooks);
  Result.HasValuesAt :=
    function(ALine: Integer): Boolean
    begin
      Result := (GCompare <> nil) and GCompare.HasValuesAt(ALine);
    end;
  Result.CompareAt :=
    procedure(ALine: Integer)
    begin
      if GCompare <> nil then
      begin
        GCompare.CompareAt(ALine);
      end;
    end;
  Result.HasValues :=
    function(const AFullName: string): Boolean
    begin
      Result := (GCompare <> nil) and GCompare.HasValues(AFullName);
    end;
  Result.Compare :=
    procedure(const AFullName: string)
    begin
      if GCompare <> nil then
      begin
        GCompare.CompareTest(AFullName);
      end;
    end;
end;

procedure ProvideValues(const AScope: IAtlasModuleScope);
begin
  AScope.Provide(IAtlasTestValues, TAtlasTestsValues.Create(ValuesHooks) as IAtlasTestValues);
end;

end.
