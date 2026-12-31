/// <summary>Fenster „Atlas-Tests“ mit Testlisten, Teststand in der Statusleiste und Verlauf der wackelnden
/// Tests.</summary>
/// <remarks>
/// Fenster „Atlas-Tests“ (#1776) mit Testlisten (#2167), Teststand in der Statusleiste (#1777) und dem Verlauf der
/// wackelnden Tests (#1773), aus Atlas.IDE.Tests.Shell.Composition gelöst; die Composition startet und stoppt sie mit
/// dem Läufer:
/// - Befehle „Atlas-Tests“ und „Wackelnde Tests zeigen“ (#1773, Filter „wackelt“),
/// - je Testliste ein Befehl „Testliste ausführen: &lt;Name&gt;“ und die Taste tests.lists.runKey für die zuletzt
///   benutzte,
/// - Einstellungen, Farbschema und gespeicherte Testunits reicht die Composition herein,
/// - das Ende jedes Laufs auch (ExplorerRunEnded): Ging er schief, öffnet sich das Fenster (#2467),
/// - das Fenster als Eintrag „Tests“ der Aktivitätsleisten (#3055).</remarks>
unit Atlas.IDE.Tests.Shell.Explorer;

interface

uses
  Atlas.Text.TestResults,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ActivityBar,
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
/// <summary>Fenster „Atlas-Tests“ als Eintrag der Aktivitätsleisten (#3055).</summary>
function ExplorerActivityItem: IAtlasActivityItem;
/// <summary>Zeile AText einer laufenden Suche (#3932, #4003) unten im Fenster „Atlas-Tests“; '' = wieder der Stand der
/// Tests. Nichts ohne Fenster.</summary>
procedure ShowExplorerNote(const AText: string);
/// <summary>Befehl „Wackelnde Tests zeigen“ sichtbar: zusätzlich tests.flaky.</summary>
function FlakyVisible: Boolean;
/// <summary>Befehl „Wackelnde Tests zeigen“: Fenster mit dem Filter „wackelt“ zeigen.</summary>
procedure ShowFlaky;
/// <summary>Je Testliste des gewählten Testprojekts ein Befehl der Palette.</summary>
function ListCommands: TArray<TAtlasModuleCommand>;
/// <summary>Taste für die zuletzt benutzte Testliste; leer ohne tests.lists oder ohne Taste.</summary>
function ListKeys: TArray<TAtlasModuleKey>;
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
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Contract.Slowdown,
  Atlas.IDE.Tests.Testing.Hosting.ExplorerWindow,
  Atlas.IDE.Tests.Testing.Internals.ExplorerController,
  Atlas.IDE.Tests.Testing.Internals.PropertyCasesCommand,
  Atlas.IDE.Tests.Testing.Internals.FlakyRuns,
  Atlas.IDE.Tests.Testing.Internals.ListCommands,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.StatusItem,
  Atlas.IDE.Tests.Shell.Texts;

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

function ExplorerActivityItem: IAtlasActivityItem;
const
  cId = 'atlas.tests';
  /// <summary>Codepunkt „Prüfliste“ in Segoe Fluent Icons / MDL2 Assets.</summary>
  cGlyph = $E9D5;
  /// <summary>Linke Leiste zwischen „Ausführen und Debuggen“ und „Atlas-Prüfung“.</summary>
  cOrder = 55;
var
  mParts: TAtlasActivityItemParts;
begin
  mParts := Default(TAtlasActivityItemParts);
  mParts.Info := TAtlasActivityItem.NewInfo(cId, TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.ActivityTests),
    cGlyph, TAtlasActivitySide.Left, cOrder);
  mParts.IsShown := TAtlasIdeTestsExplorerWindow.Visible;
  mParts.Show := ShowExplorer;
  mParts.Hide := TAtlasIdeTestsExplorerWindow.Hide;
  mParts.DockTo := TAtlasIdeTestsExplorerWindow.DockTo;
  Result := TAtlasActivityItem.Create(mParts);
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

/// <summary>Befehl „Testliste ausführen: AName“; eigene Routine, damit jeder Befehl seinen Namen fängt.</summary>
function ListCommand(const AName: string): TAtlasModuleCommand;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := 'Atlas.RunTestList:' + AName;
  Result.Caption := TAtlasTestsShellTexts.Fmt(TAtlasTestsShellTextId.ListsRunCommand, [AName]);
  Result.Description := TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.ListsRunCommandHint);
  Result.Run :=
    procedure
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
end;

function ListCommands: TArray<TAtlasModuleCommand>;
var
  mName: string;
begin
  Result := nil;
  // Die Testlisten leben mit dem Läufer; dazu tests.run.
  if (GLists = nil) or not TAtlasSettings.Current.TestRun then
  begin
    Exit;
  end;
  for mName in GLists.Names do
  begin
    Result := Result + [ListCommand(mName)];
  end;
end;

/// <summary>Zuletzt benutzte Testliste ausführen; False ohne eine (die Taste geht dann an die IDE).</summary>
function RunLastList: Boolean;
begin
  Result := (GLists <> nil) and GLists.RunLast;
end;

function ListKeys: TArray<TAtlasModuleKey>;
var
  mKey: TAtlasModuleKey;
begin
  Result := nil;
  // Zuletzt benutzte Testliste (#2167): ohne Liste geht die Taste an die IDE weiter.
  if not TAtlasIdeTestLists.Wanted or (TAtlasSettings.Current.TestsListsRunKey = 0) then
  begin
    Exit;
  end;
  mKey := Default(TAtlasModuleKey);
  mKey.Id := 'Atlas.RunLastTestList';
  mKey.Caption := TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.ListsRunLast);
  mKey.Key := TAtlasSettings.Current.TestsListsRunKey;
  mKey.Attempt := RunLastList;
  Result := [mKey];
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
