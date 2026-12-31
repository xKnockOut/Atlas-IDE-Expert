/// <summary>Suchen nach dem verursachenden Commit und Block: Lebensdauer, Dienste der IDE und Befehle.</summary>
/// <remarks>
/// „Verursachenden Commit suchen“ (#3932) und „Ursache unter meinen Änderungen suchen“ (#4003); Atlas.IDE.Tests.Shell.
/// Measuring startet und stoppt sie mit den Serien:
/// - verbindet Testing.Internals.BreakingRun mit Läufer, Debugger-Teil (Test am Cursor), gemerkten Läufen,
///   Serverwerkzeugen von Base, Statusleiste, Fenster „Atlas-Tests“ und den Dialogen,
/// - zeigt den gefundenen Commit in „Atlas-Ergebnisse“ und seine Unterschiede (Atlas.IDE.Tests.Testing.
///   BreakingCommit),
/// - die Befehle für den Test am Cursor mit ihrer Sichtbarkeit.</remarks>
unit Atlas.IDE.Tests.Shell.Breaking;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.Debugger,
  Atlas.IDE.Tests.Testing.Internals.BreakingRun;

/// <summary>Suchen anlegen; AScope, ATests und ADebugger leben länger.</summary>
procedure StartBreaking(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger);
/// <summary>Suchen freigeben, eine laufende abbrechen; nach dem Fenster „Atlas-Tests“, dessen Menü auf sie zeigt, vor
/// dem Läufer.</summary>
procedure StopBreaking;
/// <summary>Die Suchen für das Fenster „Atlas-Tests“; nil ohne StartBreaking.</summary>
function BreakingSearch: TAtlasIdeBreakingSearch;
/// <summary>Läuft eine der Suchen?</summary>
function BreakingRunning: Boolean;
/// <summary>Laufende Suche abbrechen; nichts ohne.</summary>
procedure CancelBreaking;
/// <summary>Ist „Verursachenden Commit suchen“ sichtbar (tests.run und tests.breakingCommit an)?</summary>
function BreakingCommitVisible: Boolean;
/// <summary>Ist „Ursache unter meinen Änderungen suchen“ sichtbar (tests.run und tests.breakingChange an)?</summary>
function BreakingChangeVisible: Boolean;
/// <summary>Verursachenden Commit zum Test am Cursor suchen.</summary>
procedure FindBreakingCommit;
/// <summary>Ursache zum Test am Cursor unter den eigenen Änderungen suchen.</summary>
procedure FindBreakingChange;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Results.Model,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.ServerTools,
  Atlas.ToolsApi.Results.Window,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Contract.BreakingSearch,
  Atlas.IDE.Tests.Testing.Contract.Ide,
  Atlas.IDE.Tests.Testing.Internals.BreakingCommit,
  Atlas.IDE.Tests.Testing.Internals.BreakingResult,
  Atlas.IDE.Tests.Testing.Hosting.BreakingWindows,
  Atlas.IDE.Tests.Shell.Explorer,
  Atlas.IDE.Tests.Shell.Results;

var
  GScope: IAtlasModuleScope;
  GTests: TAtlasIdeTests;
  GDebugger: TAtlasIdeTestDebugger;
  /// <summary>Fenster der Suchen.</summary>
  GWindows: IAtlasBreakingWindows;
  /// <summary>Dateien und Unterschiede des gefundenen Commits.</summary>
  GCommit: TAtlasIdeBreakingCommit;
  GSearch: TAtlasIdeBreakingSearch;

/// <summary>Zeile in der Meldungsansicht.</summary>
procedure SayLine(AText: string);
begin
  TAtlasTestsHost.Message(AText);
end;

/// <summary>Versionsverwaltung des Ordners AFolder; nil ohne.</summary>
function VcsOf(AFolder: string): IAtlasVersionControl;
begin
  Result := TAtlasTestsHost.VcsForFolder(AFolder);
end;

/// <summary>Testprojekt zur Testunit AFileName bestimmen.</summary>
procedure ResolveTest(const AFileName: string; const ADone: TProc<string>);
var
  mDone: TProc<string>;
begin
  mDone := ADone;
  GTests.ResolveProject(AFileName,
    procedure(const AProject: string)
    begin
      mDone(AProject);
    end);
end;

/// <summary>Testunit und Namen des Tests am Cursor; False mit Meldung.</summary>
function TestAtCursor(out AFileName: string; out ANames: TArray<string>): Boolean;
var
  mSelection: TAtlasTestSelection;
begin
  Result := GDebugger.AtCursor(AFileName, mSelection);
  ANames := mSelection.Names;
end;

/// <summary>Werkzeug ACall des Servers starten; nil mit Grund AReason, wenn es nicht geht.</summary>
function StartServerTool(const ACall: TAtlasServerToolCall; out AReason: string): IAtlasServerToolRun;
var
  mTools: IAtlasServerTools;
begin
  Result := nil;
  AReason := '';
  if TAtlasTestsHost.FirstContribution(IAtlasServerTools, mTools) then
  begin
    Result := mTools.Start(GScope, ACall, AReason);
  end;
end;

/// <summary>Zeitgeber der IDE.</summary>
function NewIdeTicker(AIntervalMs: Cardinal; const ATick: TProc): IAtlasTestsTicker;
begin
  Result := TAtlasTestsHost.Ide.NewTicker(AIntervalMs, ATick);
end;

/// <summary>Kontextmenü mit dem Eintrag ACaption an APoint.</summary>
procedure PopupCancel(const APoint: TPoint; const ACaption: string; const AChosen: TProc);
var
  mChosen: TProc;
begin
  mChosen := AChosen;
  TAtlasTestsHost.Dialogs.PopupMenu(APoint, TArray<string>.Create(ACaption), nil,
    procedure(AIndex: Integer)
    begin
      mChosen();
    end);
end;

/// <summary>Zeile AText unten im Fenster „Atlas-Tests“.</summary>
procedure ShowNoteInWindow(AText: string);
begin
  ShowExplorerNote(AText);
end;

/// <summary>Fundstellen AEntries unter ATitle in „Atlas-Ergebnisse“.</summary>
procedure ShowInResults(ATitle: string; AEntries: TArray<TAtlasResultEntry>);
begin
  TAtlasIdeResultsWindow.ShowEntries(ATitle, AEntries);
end;

/// <summary>Unterschiede ALines unter ATitle zeigen.</summary>
procedure ShowDifferences(ATitle: string; ALines: TArray<string>);
begin
  GWindows.ShowDiff(ATitle, ALines);
end;

/// <summary>Dateien von ACommit im Repository ARoot zeigen.</summary>
procedure ShowCommitFiles(ARoot: string; ACommit: TAtlasBreakingCommit);
begin
  GCommit.Show(ARoot, ACommit);
end;

/// <summary>Unterschiede von ACommit im Repository ARoot zeigen, danach AAfter.</summary>
procedure CompareCommitFiles(const ARoot: string; const ACommit: TAtlasBreakingCommit; const AAfter: TProc);
begin
  GCommit.Compare(ARoot, ACommit, AAfter);
end;

/// <summary>Dienste für die Anzeige des Commits.</summary>
function CommitHooks: TAtlasBreakingCommitHooks;
begin
  Result := Default(TAtlasBreakingCommitHooks);
  Result.VcsFor := VcsOf;
  Result.Say := SayLine;
  Result.ShowFiles := ShowInResults;
  Result.ShowDiff := ShowDifferences;
end;

/// <summary>Dienste für die Suchen.</summary>
function SearchHooks: TAtlasBreakingHooks;
begin
  Result := Default(TAtlasBreakingHooks);
  Result.Say := SayLine;
  Result.Resolve := ResolveTest;
  Result.AtCursor := TestAtCursor;
  Result.FirstFailed := FirstFailedTest;
  Result.StartTool := StartServerTool;
  Result.ShowCommit := ShowCommitFiles;
  Result.CompareCommit := CompareCommitFiles;
  Result.Windows := GWindows;
  Result.Progress.NewTicker := NewIdeTicker;
  Result.Progress.Popup := PopupCancel;
  Result.Progress.ShowInWindow := ShowNoteInWindow;
end;

procedure StartBreaking(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger);
begin
  GScope := AScope;
  GTests := ATests;
  GDebugger := ADebugger;
  GWindows := TAtlasTestsBreakingWindows.Create;
  GCommit := TAtlasIdeBreakingCommit.Create(CommitHooks);
  GSearch := TAtlasIdeBreakingSearch.Create(SearchHooks);
end;

procedure StopBreaking;
begin
  // Erst die Suche (bricht das Werkzeug ab), dann die Anzeige, deren Abfragen auf die Fenster zeigen.
  FreeAndNil(GSearch);
  FreeAndNil(GCommit);
  GWindows := nil;
  GDebugger := nil;
  GTests := nil;
  GScope := nil;
end;

function BreakingSearch: TAtlasIdeBreakingSearch;
begin
  Result := GSearch;
end;

function BreakingRunning: Boolean;
begin
  Result := (GSearch <> nil) and GSearch.Running;
end;

procedure CancelBreaking;
begin
  if GSearch <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GSearch.Cancel);
  end;
end;

/// <summary>Ist die Suche AKind für den Test am Cursor da (Tests ausführen an, Suche eingeschaltet)?</summary>
function SearchVisible(AKind: TAtlasBreakingKind): Boolean;
begin
  Result := (GSearch <> nil) and TAtlasSettings.Current.TestRun and TAtlasIdeBreakingSearch.Wanted(AKind);
end;

function BreakingCommitVisible: Boolean;
begin
  Result := SearchVisible(TAtlasBreakingKind.Commit);
end;

function BreakingChangeVisible: Boolean;
begin
  Result := SearchVisible(TAtlasBreakingKind.Change);
end;

/// <summary>Suche AKind für den Test am Cursor starten.</summary>
procedure StartSearch(AKind: TAtlasBreakingKind);
begin
  if GSearch = nil then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      GSearch.StartAtCursor(AKind);
    end);
end;

procedure FindBreakingCommit;
begin
  StartSearch(TAtlasBreakingKind.Commit);
end;

procedure FindBreakingChange;
begin
  StartSearch(TAtlasBreakingKind.Change);
end;

end.
