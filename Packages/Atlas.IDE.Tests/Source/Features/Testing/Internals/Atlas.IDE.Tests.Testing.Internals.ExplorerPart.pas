/// <summary>Fenster „Atlas-Tests“ mit Testlisten, Teststand in der Statusleiste und Verlauf der wackelnden
/// Tests.</summary>
/// <remarks>
/// Fenster „Atlas-Tests“ (#1776) mit Testlisten (#2167), Teststand in der Statusleiste (#1777) und dem Verlauf der
/// wackelnden Tests (#1773); Testing.Internals.Session startet und stoppt sie mit dem Läufer:
/// - Befehle „Atlas-Tests“ und „Wackelnde Tests zeigen“ (#1773, Filter „wackelt“),
/// - Namen der Testlisten und ihr Start, auch der zuletzt benutzten,
/// - Einstellungen, Farbschema und gespeicherte Testunits reicht die Session herein,
/// - das Ende jedes Laufs auch (ExplorerRunEnded): Ging er schief, öffnet sich das Fenster (#2467).</remarks>
unit Atlas.IDE.Tests.Testing.Internals.ExplorerPart;

interface

uses
  Atlas.Text.TestResults,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.Durations,
  Atlas.IDE.Tests.Testing.Internals.LastRun,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.Debugger,
  Atlas.IDE.Tests.Testing.Internals.ExplorerSeries;

/// <summary>Wackelnde Tests, Testlisten, Fenster und Teststand anlegen; das Fenster hängt sich als OnReported an
/// ATests und reicht jeden Lauf an die wackelnden Tests, die an ANext. Veraltete Tests nach AStaleKeys. ATests,
/// ADebugger und AMeasuring (Serien, Benchmarks und Spuren im Kontextmenü) leben länger; AScope dient dem Knopf „Als
/// [TestCase] übernehmen“ (#2629) für Anfragen an den Server.</summary>
procedure StartExplorer(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger;
  AMeasuring: TAtlasIdeExplorerSeries; const AStaleKeys: TAtlasTestStaleKeys; const ANext: TAtlasTestsReportedProc);
/// <summary>Abfragen veralteter (AStaleKeys) und wackelnder Tests, etwa für die Testlinse.</summary>
function StateQueries(const AStaleKeys: TAtlasTestStaleKeys): TAtlasTestStateQueries;
/// <summary>Wackelnde Tests des Testprojekts AProject für den letzten Testlauf (#2409); fragt erst beim Aufruf, ob
/// es sie gibt.</summary>
function FlakyCountFor(const AProject: string): TAtlasTestFlakyCount;
/// <summary>Vergleich der Dauer eines Tests mit seinen Läufen davor für die Liste „Langsamste Tests“ (#2398); fragt
/// erst beim Aufruf, ob es den Verlauf gibt.</summary>
function SlowdownTrendOf: TAtlasTestProjectTrendOf;
/// <summary>Teststand, Fenster und Testlisten freigeben (in dieser Reihenfolge: Der Teststand liest aus dem
/// Fenster, das Fenster findet die Testlisten).</summary>
procedure StopExplorer;
/// <summary>Wackelnde Tests freigeben; nach Fenster und allem, was StateQueries abfragt.</summary>
procedure StopFlakyTests;
/// <summary>Befehl „Atlas-Tests“ sichtbar: tests.run, tests.window und Fenster angelegt.</summary>
function ExplorerVisible: Boolean;
/// <summary>Befehl „Atlas-Tests“: Fenster mit allen Tests zeigen.</summary>
procedure ShowExplorer;
/// <summary>Zeile AText einer laufenden Suche (#3932, #4003) unten im Fenster „Atlas-Tests“; '' = wieder der Stand der
/// Tests. Nichts ohne Fenster.</summary>
procedure ShowExplorerNote(const AText: string);
/// <summary>Befehl „Wackelnde Tests zeigen“ sichtbar: zusätzlich tests.flaky.</summary>
function FlakyVisible: Boolean;
/// <summary>Befehl „Wackelnde Tests zeigen“: Fenster mit dem Filter „wackelt“ zeigen.</summary>
procedure ShowFlaky;
/// <summary>Namen der Testlisten (#2167) des gewählten Testprojekts; nil ohne tests.run oder Testlisten.</summary>
function ListNames: TArray<string>;
/// <summary>Testliste AName ausführen; nichts ohne Testlisten.</summary>
procedure RunList(const AName: string);
/// <summary>Zuletzt benutzte Testliste ausführen; False ohne eine (die Taste geht dann an die IDE).</summary>
function RunLastList: Boolean;
/// <summary>tests.window, tests.lists und editor.statusBar.tests neu anwenden.</summary>
procedure ApplyExplorerSettings;
/// <summary>Fenster „Atlas-Tests“ an das geänderte Thema der IDE anpassen.</summary>
procedure ExplorerThemeChanged;
/// <summary>Gespeicherte Testunit im Fenster neu lesen.</summary>
procedure ExplorerFileSaved(const AFileName: string);
/// <summary>Ein Lauf von AProject endete mit AFinish und Bericht ARun (Haken OnEnded der Ausgabe): Ging er schief,
/// das Fenster „Atlas-Tests“ zeigen (#2467).</summary>
procedure ExplorerRunEnded(const AProject: string; AFinish: TAtlasTestFinish; const ARun: TTestRunResult);

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Contract.Slowdown,
  Atlas.IDE.Tests.Testing.Internals.ExplorerController,
  Atlas.IDE.Tests.Testing.Internals.PropertyCasesCommand,
  Atlas.IDE.Tests.Testing.Internals.FlakyRuns,
  Atlas.IDE.Tests.Testing.Internals.ListCommands,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.StatusItem;

var
  GFlaky: TAtlasIdeFlakyTests;
  GExplorer: TAtlasIdeTestExplorer;
  GLists: TAtlasIdeTestLists;
  GPins: TAtlasIdePropertyCases;
  GStatusField: TAtlasIdeTestStatusField;

procedure StartExplorer(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger;
  AMeasuring: TAtlasIdeExplorerSeries; const AStaleKeys: TAtlasTestStaleKeys; const ANext: TAtlasTestsReportedProc);
begin
  // Wackelnde Tests (#1773): Verlauf je Test.
  GFlaky := TAtlasIdeFlakyTests.Create(ATests, ANext);
  // Testlisten (#2167): vor dem Fenster, das sie über TAtlasIdeTestLists.Instance findet, und nach ihm frei.
  GLists := TAtlasIdeTestLists.Create(ATests);
  // Verkleinerte Fälle von Eigenschaftsprüfungen übernehmen (#2629): vor dem Fenster, das sie anbietet, und nach
  // ihm frei.
  GPins := TAtlasIdePropertyCases.Create(AScope, ATests);
  GExplorer := TAtlasIdeTestExplorer.Create(ATests, ADebugger, AMeasuring, GPins, GFlaky.QueriesWith(AStaleKeys),
    GFlaky.Remember);
  ATests.Report.OnReported := GExplorer.Remember;
  GStatusField := TAtlasIdeTestStatusField.Create(ATests, GExplorer);
end;

function StateQueries(const AStaleKeys: TAtlasTestStaleKeys): TAtlasTestStateQueries;
begin
  Result := GFlaky.QueriesWith(AStaleKeys);
end;

function FlakyCountFor(const AProject: string): TAtlasTestFlakyCount;
var
  mProject: string;
begin
  mProject := AProject;
  Result :=
    function(const ACase: TTestCaseResult; out AFailed, ARuns: Integer): Boolean
    begin
      AFailed := 0;
      ARuns := 0;
      Result := (GFlaky <> nil) and GFlaky.CountOf(mProject, ACase, AFailed, ARuns);
    end;
end;

function SlowdownTrendOf: TAtlasTestProjectTrendOf;
begin
  Result :=
    function(const AProject: string; const ACase: TTestCaseResult; out ATrend: TAtlasTestTrend): Boolean
    begin
      ATrend := Default(TAtlasTestTrend);
      Result := (GFlaky <> nil) and GFlaky.TrendOf(AProject, ACase, ATrend);
    end;
end;

procedure StopExplorer;
begin
  FreeAndNil(GStatusField);
  FreeAndNil(GExplorer);
  FreeAndNil(GPins);
  FreeAndNil(GLists);
end;

procedure StopFlakyTests;
begin
  FreeAndNil(GFlaky);
end;

{ Fenster „Atlas-Tests“ (#1776) }

/// <summary>Fenster „Atlas-Tests“ mit allen Tests.</summary>
procedure ShowAll;
begin
  GExplorer.Show(False);
end;

procedure ShowExplorerNote(const AText: string);
begin
  if GExplorer <> nil then
  begin
    GExplorer.ShowNote(AText);
  end;
end;

/// <summary>Fenster „Atlas-Tests“ nur mit wackelnden Tests (#1773).</summary>
procedure ShowFlakyOnly;
begin
  GExplorer.Show(True);
end;

function ExplorerVisible: Boolean;
begin
  Result := TAtlasSettings.Current.TestRun and TAtlasIdeTestExplorer.Wanted and (GExplorer <> nil);
end;

procedure ShowExplorer;
begin
  if GExplorer <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, ShowAll);
  end;
end;

function FlakyVisible: Boolean;
begin
  Result := ExplorerVisible and TAtlasTestingSettings.Current.TestsFlaky;
end;

procedure ShowFlaky;
begin
  if GExplorer <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, ShowFlakyOnly);
  end;
end;

{ Testlisten (#2167) }

function ListNames: TArray<string>;
begin
  Result := nil;
  // Die Testlisten leben mit dem Läufer; dazu tests.run.
  if (GLists <> nil) and TAtlasSettings.Current.TestRun then
  begin
    Result := GLists.Names;
  end;
end;

procedure RunList(const AName: string);
begin
  if GLists <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build,
      procedure
      begin
        GLists.RunByName(AName);
      end);
  end;
end;

function RunLastList: Boolean;
begin
  Result := (GLists <> nil) and GLists.RunLast;
end;

{ Einstellungen und Ereignisse }

procedure ApplyExplorerSettings;
begin
  // tests.window aus (#1776): Fenster weg.
  if GExplorer <> nil then
  begin
    GExplorer.ApplySettings;
  end;
  // tests.lists (#2167): Reiter zeigen bzw. verbergen.
  if GLists <> nil then
  begin
    GLists.ApplySettings;
  end;
  // editor.statusBar.tests (#1777): Feld neu bzw. weg.
  if GStatusField <> nil then
  begin
    GStatusField.ApplySettings;
  end;
end;

procedure ExplorerThemeChanged;
begin
  if GExplorer <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build,
      procedure
      begin
        TAtlasTestsHost.ExplorerWindow.ApplyTheme;
      end);
  end;
end;

procedure ExplorerFileSaved(const AFileName: string);
begin
  // Gespeicherte Testunit neu lesen.
  if GExplorer <> nil then
  begin
    GExplorer.FileSaved(AFileName);
  end;
end;

procedure ExplorerRunEnded(const AProject: string; AFinish: TAtlasTestFinish; const ARun: TTestRunResult);
var
  mProject: string;
  mFocus: HWND;
begin
  if (GExplorer = nil) or not TAtlasTestRun.WentWrong(AFinish, ARun) then
  begin
    Exit;
  end;
  mProject := AProject;
  // Ein Lauf beim Speichern (#1775) darf das Tippen im Editor nicht unterbrechen: Fokus danach zurückgeben.
  mFocus := GetFocus;
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      GExplorer.ShowFailedRun(mProject);
    end);
  if (mFocus <> 0) and IsWindow(mFocus) and (GetFocus <> mFocus) then
  begin
    Winapi.Windows.SetFocus(mFocus);
  end;
end;

end.
