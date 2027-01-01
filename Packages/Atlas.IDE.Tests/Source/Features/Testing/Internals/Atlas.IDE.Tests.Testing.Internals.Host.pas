/// <summary>Dienste von Base für das Feature Testing: Meldungen, Sitzung, Serverbefehle, Ereignisse und
/// Befehle.</summary>
/// <remarks>
/// Dienste von Base für das Feature Testing (#3093): Meldungsansicht, Warnung, laufende Sitzung, Serverbefehle und
/// -anfragen, Compile-Ereignisse, Popup-Fläche und Befehle. Das Feature sieht den IDE-Teil von Base nicht; die Shell
/// des Moduls setzt die Dienste beim Anmelden (Use) und nimmt sie beim Abmelden zurück (Default, Modulregel 3). Ohne
/// Dienste tut jeder Aufruf nichts bzw. liefert nil, False oder eine leere Fläche.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Host;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.Status.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Contract.Traces,
  Atlas.IDE.Tests.Testing.Contract.BreakingSearch,
  Atlas.IDE.Tests.Testing.Contract.Ide,
  Atlas.IDE.Tests.Testing.Contract.Dialogs,
  Atlas.IDE.Tests.Testing.Contract.Explorer;

type
  TAtlasTestsHost = class
  private const
    /// <summary>Fehler einer Änderung ohne Dienste (Modul abgemeldet).</summary>
    cNoBase = 'Atlas Base is not available.';
  private class var
    FServices: TAtlasTestsHostServices;
  private
    /// <summary>Ergebnis von AFunc; ADefault, wenn nicht gesetzt.</summary>
    class function Ask<T>(const AFunc: TFunc<T>; const ADefault: T): T; static;
    /// <summary>Ergebnis von AFunc für AArg; ADefault, wenn nicht gesetzt.</summary>
    class function AskWith<T>(const AFunc: TFunc<string, T>; const AArg: string; const ADefault: T): T; static;
  public
    /// <summary>Dienste setzen (Shell beim Anmelden); Default(TAtlasTestsHostServices) beim Abmelden.</summary>
    class procedure Use(const AServices: TAtlasTestsHostServices); static;
    /// <summary>Zeile in der Meldungsansicht, Gruppe „Atlas“.</summary>
    class procedure Message(const AText: string); static;
    /// <summary>Warnung (Meldungsansicht und Log).</summary>
    class procedure Warning(const AText: string); static;
    /// <summary>Meldungsansicht zeigen.</summary>
    class procedure ShowMessages; static;
    /// <summary>Scope des Moduls; nil, solange es nicht angemeldet ist.</summary>
    class function Scope: IAtlasModuleScope; static;
    /// <summary>Läuft eine Sitzung des Servers?</summary>
    class function ServerReady: Boolean; static;
    /// <summary>Betroffene Tests aus der laufenden Sitzung; nil ohne Server oder Dienste.</summary>
    class function AffectedTests: IAtlasTestsAffectedQuery; static;
    /// <summary>Pfad des Atlas-Servers; '' ohne Dienste.</summary>
    class function ServerPath: string; static;
    /// <summary>Befehl im Hintergrund an den laufenden Server; False = nicht gestartet.</summary>
    class function RunServerCommandAsync(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
      const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean; static;
    /// <summary>Anfrage im Hintergrund an den laufenden Server; False = nicht gestartet.</summary>
    class function RunRequestAsync(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
      const ARequest: TAtlasTestsServerRequest; const ADone: TProc<string>): Boolean; static;
    /// <summary>Läuft ein Build des Benutzers oder auf Auftrag?</summary>
    class function Compiling: Boolean; static;
    /// <summary>Fläche für Popups (Bildschirm); leer ohne Dienste.</summary>
    class function PopupArea: TRect; static;
    /// <summary>Befehl AId der Palette ausführen.</summary>
    class procedure ExecuteCommand(const AId: string); static;
    /// <summary>Feld der Statuszeile setzen bzw. mit leerem Text entfernen.</summary>
    class procedure SetStatusItem(const AExtra: TAtlasStatusExtra); static;
    /// <summary>Ordner der Projekt-Zusammenfassungen; '' ohne Dienste.</summary>
    class function SummaryFolder: string; static;
    /// <summary>Ergebnis ATests eines Laufs von AProject in die Projekt-Zusammenfassung schreiben.</summary>
    class procedure RecordTests(const AProject: string; const ATests: TAtlasProjectTests); static;
    /// <summary>Schlüssel des Projekts AProject wie in der Projekt-Zusammenfassung; '' ohne Dienste.</summary>
    class function ProjectKey(const AProject: string): string; static;
    /// <summary>Versionsverwaltung des Ordners AFolder; nil ohne Dienste oder Versionsverwaltung.</summary>
    class function VcsForFolder(const AFolder: string): IAtlasVersionControl; static;
    /// <summary>Übernimmt AEdit als Aktion AAction; ohne Dienste mit Fehler.</summary>
    class function ApplyEdit(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult; static;
    /// <summary>Vorschau von AEdit mit Titel, Hinweis und Knopf AApply; False ohne Dienste.</summary>
    class function ConfirmEdit(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
      static;
    /// <summary>Text der Datei AFileName (Puffer der IDE, sonst Platte); '' ohne Dienste.</summary>
    class function CurrentText(const AFileName: string): string; static;
    /// <summary>Beiträge aller laufenden Module unter AIID; nil ohne.</summary>
    class function Contributions(const AIID: TGUID): TArray<IInterface>; static;
    /// <summary>Erster Beitrag eines laufenden Moduls unter AIID als Interface AIID in AItem; False ohne.</summary>
    class function FirstContribution(const AIID: TGUID; out AItem): Boolean; static;
    /// <summary>Projekt des Kontextmenüs der Projektverwaltung; '' ohne.</summary>
    class function SelectedProject: string; static;
    /// <summary>Gewählte Units im Kontextmenü der Projektverwaltung; nil ohne.</summary>
    class function SelectedUnits: TArray<string>; static;
    /// <summary>Dateien aller Projekte der Projektgruppe; nil ohne Dienste.</summary>
    class function GroupFiles: TArray<string>; static;
    /// <summary>Zeilen von AFileName von der Platte; nil ohne Datei oder Dienste.</summary>
    class function DiskLines(const AFileName: string): TArray<string>; static;
    /// <summary>Die IDE; ohne Dienste eine, die nichts kennt, nichts tut und Rückfragen verneint.</summary>
    class function Ide: IAtlasTestsIde; static;
    /// <summary>Startparameter vorübergehend setzen und starten; ohne Dienste False mit Grund.</summary>
    class function RunTemporary(const AProject: string; const AParameters: TFunc<string, string>;
      ADebugger: Boolean; out AReason: string): Boolean; static;
    /// <summary>Vorübergehende Startparameter zurückstellen; False ohne Dienste.</summary>
    class function EndTemporary(const AProject: string; out AChanged: Boolean): Boolean; static;
    /// <summary>Zuletzt rechts geklickte Zeile (ab 0) der Rinne in AFileName; False ohne oder ohne Dienste.
    /// </summary>
    class function TakeGutterLine(const AFileName: string; out ALine: Integer): Boolean; static;
    /// <summary>Rinne des Editors neu zeichnen.</summary>
    class procedure InvalidateGutter; static;
    /// <summary>Dialoge des Features; ohne Dienste bricht jeder Dialog ab.</summary>
    class function Dialogs: IAtlasTestsDialogs; static;
    /// <summary>Fenster „Atlas-Tests“; ohne Dienste eins, das nie da ist.</summary>
    class function ExplorerWindow: IAtlasTestsExplorerWindow; static;
  end;

  /// <summary>Dienste für die Teile, die mit dem Testläufer leben: Fenster der Suchen, Marken, Prozesse, Spuren.
  /// </summary>
  TAtlasTestsRunHost = class
  public
    /// <summary>Fenster der Suchen nach Commit und Block; nil ohne Dienste.</summary>
    class function BreakingWindows: IAtlasBreakingWindows; static;
    /// <summary>Marken AModels hinter dem Zeilenende zeichnen.</summary>
    class procedure ShowLenses(const AModels: TAtlasTestsLensModels); static;
    /// <summary>Marken hinter dem Zeilenende wegnehmen.</summary>
    class procedure HideLenses; static;
    /// <summary>Fabrik für den Prozessläufer; nil ohne Dienste.</summary>
    class function RunnerFactory: TAtlasTestsRunnerFactory; static;
    /// <summary>Neue Quelle für Spuren in der Registry; nil ohne Dienste.</summary>
    class function NewRegistryTraces: IAtlasTraceSource; static;
  end;

implementation

uses
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.Tests.Testing.Contract.Benchmark,
  Atlas.IDE.Tests.Testing.Contract.Bisect,
  Atlas.IDE.Tests.Testing.Contract.BoundaryCases,
  Atlas.IDE.Tests.Testing.Contract.CaseTable,
  Atlas.IDE.Tests.Testing.Contract.Compare,
  Atlas.IDE.Tests.Testing.Contract.Durations,
  Atlas.IDE.Tests.Testing.Contract.FromDebugStop,
  Atlas.IDE.Tests.Testing.Contract.LeakSetup,
  Atlas.IDE.Tests.Testing.Contract.Lists,
  Atlas.IDE.Tests.Testing.Contract.PickTests;

{ TAtlasTestsNoIde }

type
  /// <summary>IDE ohne Base (Modul abgemeldet): kennt nichts, tut nichts, verneint Rückfragen.</summary>
  TAtlasTestsNoIde = class(TInterfacedObject, IAtlasTestsIde)
  public
    function GroupProjects: TArray<string>;
    function ProjectContains(const AProject, AFileName: string): Boolean;
    function ModuleFiles(const AProject: string): TArray<string>;
    function UnsavedFiles: TArray<string>;
    function ProjectInfo(const AProject: string; out AInfo: TAtlasTestProjectInfo): Boolean;
    function ReadOption(const AProject, AConfiguration, AOption: string; out AValue: string): Boolean;
    procedure WriteOption(const AProject, AConfiguration, AOption, AValue: string);
    procedure ChooseFile(const AFiles: TArray<string>; const APrompt: string; const AArea: TRect;
      const AChosen: TProc<Integer>);
    function TopEditor(out AFileName: string; out ALine: Integer): Boolean;
    function ActiveEditorFile: string;
    function Confirm(const AText: string): Boolean;
    function HasMessageView: Boolean;
    procedure MessageTitle(const AGroup, AText: string);
    procedure MessageJump(const AGroup, AFileName, AText, ATool: string; ALine, AColumn: Integer);
    procedure ShowMessageView(const AGroup: string);
    function Debugging: Boolean;
    function ProcessStopped: Boolean;
    procedure PauseProcess;
    function AddBreakpoint(const AFileName: string; ALine: Integer): IInterface;
    procedure RemoveBreakpoint(const ABreakpoint: IInterface);
    procedure ActivateProject(const AProject: string);
    procedure OpenProject(const AFileName: string);
    procedure CloseProject(const AFileName: string);
    function NewTicker(AIntervalMs: Cardinal; const ATick: TProc): IAtlasTestsTicker;
  end;

  /// <summary>Zeitgeber ohne IDE: läuft nie.</summary>
  TAtlasTestsNoTicker = class(TInterfacedObject, IAtlasTestsTicker)
  public
    procedure Start;
    procedure Stop;
  end;

  /// <summary>Dialoge ohne Fenster (Modul abgemeldet): jeder bricht ab.</summary>
  TAtlasTestsNoDialogs = class(TInterfacedObject, IAtlasTestsDialogs)
  public
    procedure Compare(const ATest, AActual: string; const AResult: TAtlasCompareResult);
    function CompareApproval(const ATest, AReceived: string;
      const AResult: TAtlasCompareResult): TAtlasTestsCompareChoice;
    function FromDebugStop(var ADescription: TAtlasStopDescription; var AChoice: TAtlasStopChoice;
      const ALocation: string): Boolean;
    function LeakSetup(const AInfo: TAtlasLeakSetupInfo; out AChoice: TAtlasLeakChoice;
      out AFileReport: Boolean): Boolean;
    function Slowest(const AList: TAtlasTestSlowList): Integer;
    procedure Benchmark(const AView: TAtlasBenchmarkView);
    function Traces(const AView: TAtlasTraceView; const ARemove: TAtlasTraceRemoveFunc): Integer;
    function Bisect(const AInfo: TAtlasBisectInfo; out ACulprit: Integer): TAtlasBisectChoice;
    function BoundaryCases(const ASuggestion: TAtlasBoundarySuggestion; ATodayLocked: Boolean;
      out ACases: TArray<TAtlasBoundaryCase>): TAtlasBoundaryAnswer;
    function CaseTable(const ATable: TAtlasTestCaseTable;
      const AHooks: TAtlasTestCaseTableHooks): IAtlasTestCaseTableView;
    function EditList(var AList: TAtlasTestList; ANew: Boolean; const ATaken, ACategories: TArray<string>): Boolean;
    function AskRepeatCount(ADefault, AMin, AMax: Integer; out AText: string): Boolean;
    function ChooseTestUnit(const ANames: TArray<string>; var AIndex: Integer): Boolean;
    function PickTests(var APick: TAtlasTestPickList): Boolean;
    function ChooseCoverageReport(const ALoaded: string; out APath: string): Boolean;
    procedure PopupMenu(const APoint: TPoint; const ACaptions: TArray<string>; const AEnabled: TArray<Boolean>;
      const AChosen: TProc<Integer>);
  end;

  /// <summary>Fenster ohne IDE: nie angelegt, nie zu sehen.</summary>
  TAtlasTestsNoExplorerWindow = class(TInterfacedObject, IAtlasTestsExplorerWindow)
  public
    procedure Prepare;
    procedure Release;
    function Show: IAtlasTestsExplorerView;
    function View: IAtlasTestsExplorerView;
    function Visible: Boolean;
    procedure Hide;
    procedure DockTo(ASide: TAtlasActivitySide);
    procedure ApplyTheme;
    procedure SetOnView(const AOnView: TProc<IAtlasTestsExplorerView>);
  end;

procedure TAtlasTestsNoTicker.Start;
begin
  // Ohne IDE kein Takt.
end;

procedure TAtlasTestsNoTicker.Stop;
begin
  // Ohne IDE kein Takt.
end;

function TAtlasTestsNoIde.GroupProjects: TArray<string>;
begin
  Result := nil;
end;

function TAtlasTestsNoIde.ProjectContains(const AProject, AFileName: string): Boolean;
begin
  Result := False;
end;

function TAtlasTestsNoIde.ModuleFiles(const AProject: string): TArray<string>;
begin
  Result := nil;
end;

function TAtlasTestsNoIde.UnsavedFiles: TArray<string>;
begin
  Result := nil;
end;

function TAtlasTestsNoIde.ProjectInfo(const AProject: string; out AInfo: TAtlasTestProjectInfo): Boolean;
begin
  AInfo := Default(TAtlasTestProjectInfo);
  Result := False;
end;

function TAtlasTestsNoIde.ReadOption(const AProject, AConfiguration, AOption: string; out AValue: string): Boolean;
begin
  AValue := '';
  Result := False;
end;

procedure TAtlasTestsNoIde.WriteOption(const AProject, AConfiguration, AOption, AValue: string);
begin
  raise EArgumentException.CreateFmt('%s: %s', [ExtractFileName(AProject), AConfiguration]);
end;

procedure TAtlasTestsNoIde.ChooseFile(const AFiles: TArray<string>; const APrompt: string; const AArea: TRect;
  const AChosen: TProc<Integer>);
begin
  // Ohne IDE gibt es keine Wahl.
end;

function TAtlasTestsNoIde.TopEditor(out AFileName: string; out ALine: Integer): Boolean;
begin
  AFileName := '';
  ALine := -1;
  Result := False;
end;

function TAtlasTestsNoIde.ActiveEditorFile: string;
begin
  Result := '';
end;

function TAtlasTestsNoIde.Confirm(const AText: string): Boolean;
begin
  Result := False;
end;

function TAtlasTestsNoIde.HasMessageView: Boolean;
begin
  Result := False;
end;

procedure TAtlasTestsNoIde.MessageTitle(const AGroup, AText: string);
begin
  // Ohne IDE keine Meldungsansicht.
end;

procedure TAtlasTestsNoIde.MessageJump(const AGroup, AFileName, AText, ATool: string; ALine, AColumn: Integer);
begin
  // Ohne IDE keine Meldungsansicht.
end;

procedure TAtlasTestsNoIde.ShowMessageView(const AGroup: string);
begin
  // Ohne IDE keine Meldungsansicht.
end;

function TAtlasTestsNoIde.Debugging: Boolean;
begin
  Result := False;
end;

procedure TAtlasTestsNoIde.PauseProcess;
begin
end;

function TAtlasTestsNoIde.ProcessStopped: Boolean;
begin
  Result := False;
end;

function TAtlasTestsNoIde.AddBreakpoint(const AFileName: string; ALine: Integer): IInterface;
begin
  Result := nil;
end;

procedure TAtlasTestsNoIde.RemoveBreakpoint(const ABreakpoint: IInterface);
begin
  // Ohne IDE keine Haltepunkte.
end;

procedure TAtlasTestsNoIde.ActivateProject(const AProject: string);
begin
  // Ohne IDE keine Projekte.
end;

procedure TAtlasTestsNoIde.OpenProject(const AFileName: string);
begin
  // Ohne IDE keine Projekte.
end;

procedure TAtlasTestsNoIde.CloseProject(const AFileName: string);
begin
  // Ohne IDE keine Projekte.
end;

function TAtlasTestsNoIde.NewTicker(AIntervalMs: Cardinal; const ATick: TProc): IAtlasTestsTicker;
begin
  Result := TAtlasTestsNoTicker.Create;
end;

{ TAtlasTestsNoDialogs }

procedure TAtlasTestsNoDialogs.Compare(const ATest, AActual: string; const AResult: TAtlasCompareResult);
begin
  // Ohne Fenster kein Dialog.
end;

function TAtlasTestsNoDialogs.CompareApproval(const ATest, AReceived: string;
  const AResult: TAtlasCompareResult): TAtlasTestsCompareChoice;
begin
  Result := TAtlasTestsCompareChoice.Close;
end;

function TAtlasTestsNoDialogs.FromDebugStop(var ADescription: TAtlasStopDescription; var AChoice: TAtlasStopChoice;
  const ALocation: string): Boolean;
begin
  Result := False;
end;

function TAtlasTestsNoDialogs.LeakSetup(const AInfo: TAtlasLeakSetupInfo; out AChoice: TAtlasLeakChoice;
  out AFileReport: Boolean): Boolean;
begin
  AChoice := Default(TAtlasLeakChoice);
  AFileReport := False;
  Result := False;
end;

function TAtlasTestsNoDialogs.Slowest(const AList: TAtlasTestSlowList): Integer;
begin
  Result := -1;
end;

procedure TAtlasTestsNoDialogs.Benchmark(const AView: TAtlasBenchmarkView);
begin
  // Ohne Fenster nichts zu zeigen.
end;

function TAtlasTestsNoDialogs.Traces(const AView: TAtlasTraceView; const ARemove: TAtlasTraceRemoveFunc): Integer;
begin
  Result := -1;
end;

function TAtlasTestsNoDialogs.Bisect(const AInfo: TAtlasBisectInfo; out ACulprit: Integer): TAtlasBisectChoice;
begin
  ACulprit := 0;
  Result := TAtlasBisectChoice.Close;
end;

function TAtlasTestsNoDialogs.BoundaryCases(const ASuggestion: TAtlasBoundarySuggestion; ATodayLocked: Boolean;
  out ACases: TArray<TAtlasBoundaryCase>): TAtlasBoundaryAnswer;
begin
  ACases := nil;
  Result := TAtlasBoundaryAnswer.Cancel;
end;

function TAtlasTestsNoDialogs.CaseTable(const ATable: TAtlasTestCaseTable;
  const AHooks: TAtlasTestCaseTableHooks): IAtlasTestCaseTableView;
begin
  Result := nil;
end;

function TAtlasTestsNoDialogs.EditList(var AList: TAtlasTestList; ANew: Boolean;
  const ATaken, ACategories: TArray<string>): Boolean;
begin
  Result := False;
end;

function TAtlasTestsNoDialogs.AskRepeatCount(ADefault, AMin, AMax: Integer; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

function TAtlasTestsNoDialogs.ChooseTestUnit(const ANames: TArray<string>; var AIndex: Integer): Boolean;
begin
  Result := False;
end;

function TAtlasTestsNoDialogs.PickTests(var APick: TAtlasTestPickList): Boolean;
begin
  Result := False;
end;

function TAtlasTestsNoDialogs.ChooseCoverageReport(const ALoaded: string; out APath: string): Boolean;
begin
  APath := '';
  Result := False;
end;

procedure TAtlasTestsNoDialogs.PopupMenu(const APoint: TPoint; const ACaptions: TArray<string>;
  const AEnabled: TArray<Boolean>; const AChosen: TProc<Integer>);
begin
  // Ohne IDE kein Menü.
end;

{ TAtlasTestsNoExplorerWindow }

procedure TAtlasTestsNoExplorerWindow.Prepare;
begin
  // Ohne IDE kein Fenster.
end;

procedure TAtlasTestsNoExplorerWindow.Release;
begin
  // Ohne IDE kein Fenster.
end;

function TAtlasTestsNoExplorerWindow.Show: IAtlasTestsExplorerView;
begin
  Result := nil;
end;

function TAtlasTestsNoExplorerWindow.View: IAtlasTestsExplorerView;
begin
  Result := nil;
end;

function TAtlasTestsNoExplorerWindow.Visible: Boolean;
begin
  Result := False;
end;

procedure TAtlasTestsNoExplorerWindow.Hide;
begin
  // Ohne IDE kein Fenster.
end;

procedure TAtlasTestsNoExplorerWindow.DockTo(ASide: TAtlasActivitySide);
begin
  // Ohne IDE kein Fenster.
end;

procedure TAtlasTestsNoExplorerWindow.ApplyTheme;
begin
  // Ohne IDE kein Fenster.
end;

procedure TAtlasTestsNoExplorerWindow.SetOnView(const AOnView: TProc<IAtlasTestsExplorerView>);
begin
  // Ohne IDE entsteht kein Inhalt.
end;

{ TAtlasTestsServerRequest }

{ TAtlasTestsHost }

class function TAtlasTestsHost.Ask<T>(const AFunc: TFunc<T>; const ADefault: T): T;
begin
  Result := ADefault;
  if Assigned(AFunc) then
  begin
    Result := AFunc();
  end;
end;

class function TAtlasTestsHost.AskWith<T>(const AFunc: TFunc<string, T>; const AArg: string; const ADefault: T): T;
begin
  Result := ADefault;
  if Assigned(AFunc) then
  begin
    Result := AFunc(AArg);
  end;
end;

class procedure TAtlasTestsHost.Use(const AServices: TAtlasTestsHostServices);
begin
  FServices := AServices;
end;

class procedure TAtlasTestsHost.Message(const AText: string);
begin
  TAtlasCalls.Send(FServices.Message, AText);
end;

class procedure TAtlasTestsHost.Warning(const AText: string);
begin
  TAtlasCalls.Send(FServices.Warning, AText);
end;

class procedure TAtlasTestsHost.ShowMessages;
begin
  TAtlasCalls.Call(FServices.ShowMessages);
end;

class function TAtlasTestsHost.Scope: IAtlasModuleScope;
begin
  Result := Ask<IAtlasModuleScope>(FServices.ScopeOf, nil);
end;

class function TAtlasTestsHost.ServerReady: Boolean;
begin
  Result := Ask<Boolean>(FServices.ServerReady, False);
end;

class function TAtlasTestsHost.AffectedTests: IAtlasTestsAffectedQuery;
begin
  Result := Ask<IAtlasTestsAffectedQuery>(FServices.AffectedTests, nil);
end;

class function TAtlasTestsHost.ServerPath: string;
begin
  Result := Ask<string>(FServices.ServerPath, '');
end;

class function TAtlasTestsHost.RunServerCommandAsync(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
  const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := Assigned(FServices.RunServerCommand) and FServices.RunServerCommand(AScope, AFeature, ACommand,
    AArgumentsJson, ATimeoutMs, ADone);
end;

class function TAtlasTestsHost.RunRequestAsync(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
  const ARequest: TAtlasTestsServerRequest; const ADone: TProc<string>): Boolean;
begin
  Result := Assigned(FServices.RunRequest) and FServices.RunRequest(AScope, AFeature, ARequest, ADone);
end;

class function TAtlasTestsHost.Compiling: Boolean;
begin
  Result := Ask<Boolean>(FServices.Compiling, False);
end;

class function TAtlasTestsHost.PopupArea: TRect;
begin
  Result := Ask<TRect>(FServices.PopupArea, Default(TRect));
end;

class procedure TAtlasTestsHost.ExecuteCommand(const AId: string);
begin
  TAtlasCalls.Send(FServices.ExecuteCommand, AId);
end;

class procedure TAtlasTestsHost.SetStatusItem(const AExtra: TAtlasStatusExtra);
begin
  if Assigned(FServices.SetStatusItem) then
  begin
    FServices.SetStatusItem(AExtra);
  end;
end;

class function TAtlasTestsHost.SummaryFolder: string;
begin
  Result := Ask<string>(FServices.SummaryFolder, '');
end;

class procedure TAtlasTestsHost.RecordTests(const AProject: string; const ATests: TAtlasProjectTests);
begin
  if Assigned(FServices.RecordTests) then
  begin
    FServices.RecordTests(AProject, ATests);
  end;
end;

class function TAtlasTestsHost.ProjectKey(const AProject: string): string;
begin
  Result := AskWith<string>(FServices.ProjectKey, AProject, '');
end;

class function TAtlasTestsHost.VcsForFolder(const AFolder: string): IAtlasVersionControl;
begin
  Result := AskWith<IAtlasVersionControl>(FServices.VcsForFolder, AFolder, nil);
end;

class function TAtlasTestsHost.ApplyEdit(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string): TAtlasWorkspaceEditResult;
begin
  if Assigned(FServices.ApplyEdit) then
  begin
    Result := FServices.ApplyEdit(AEdit, APolicy, AAction);
    Exit;
  end;
  Result := Default(TAtlasWorkspaceEditResult);
  Result.Error := cNoBase;
end;

class function TAtlasTestsHost.ConfirmEdit(const ATitle, AHint, AApply: string;
  const AEdit: TLspWorkspaceEdit): Boolean;
begin
  Result := Assigned(FServices.ConfirmEdit) and FServices.ConfirmEdit(ATitle, AHint, AApply, AEdit);
end;

class function TAtlasTestsHost.CurrentText(const AFileName: string): string;
begin
  Result := AskWith<string>(FServices.CurrentText, AFileName, '');
end;

class function TAtlasTestsHost.Contributions(const AIID: TGUID): TArray<IInterface>;
begin
  Result := nil;
  if Assigned(FServices.Contributions) then
  begin
    Result := FServices.Contributions(AIID);
  end;
end;

class function TAtlasTestsHost.FirstContribution(const AIID: TGUID; out AItem): Boolean;
var
  mItem: IInterface;
begin
  IInterface(AItem) := nil;
  for mItem in Contributions(AIID) do
  begin
    if Supports(mItem, AIID, AItem) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasTestsHost.SelectedProject: string;
begin
  Result := Ask<string>(FServices.SelectedProject, '');
end;

class function TAtlasTestsHost.SelectedUnits: TArray<string>;
begin
  Result := nil;
  if Assigned(FServices.SelectedUnits) then
  begin
    Result := FServices.SelectedUnits();
  end;
end;

class function TAtlasTestsHost.GroupFiles: TArray<string>;
begin
  Result := nil;
  if Assigned(FServices.GroupFiles) then
  begin
    Result := FServices.GroupFiles();
  end;
end;

class function TAtlasTestsHost.DiskLines(const AFileName: string): TArray<string>;
begin
  Result := nil;
  if Assigned(FServices.DiskLines) then
  begin
    Result := FServices.DiskLines(AFileName);
  end;
end;

class function TAtlasTestsHost.Ide: IAtlasTestsIde;
begin
  Result := FServices.Ide;
  if Result = nil then
  begin
    Result := TAtlasTestsNoIde.Create;
  end;
end;

class function TAtlasTestsHost.RunTemporary(const AProject: string; const AParameters: TFunc<string, string>;
  ADebugger: Boolean; out AReason: string): Boolean;
begin
  if Assigned(FServices.RunTemporary) then
  begin
    Result := FServices.RunTemporary(AProject, AParameters, ADebugger, AReason);
    Exit;
  end;
  AReason := cNoBase;
  Result := False;
end;

class function TAtlasTestsHost.EndTemporary(const AProject: string; out AChanged: Boolean): Boolean;
begin
  AChanged := False;
  Result := Assigned(FServices.EndTemporary) and FServices.EndTemporary(AProject, AChanged);
end;

class function TAtlasTestsHost.TakeGutterLine(const AFileName: string; out ALine: Integer): Boolean;
begin
  ALine := -1;
  Result := Assigned(FServices.TakeGutterLine) and FServices.TakeGutterLine(AFileName, ALine);
end;

class procedure TAtlasTestsHost.InvalidateGutter;
begin
  TAtlasCalls.Call(FServices.InvalidateGutter);
end;

class function TAtlasTestsHost.Dialogs: IAtlasTestsDialogs;
begin
  Result := FServices.Dialogs;
  if Result = nil then
  begin
    Result := TAtlasTestsNoDialogs.Create;
  end;
end;

class function TAtlasTestsHost.ExplorerWindow: IAtlasTestsExplorerWindow;
begin
  Result := FServices.ExplorerWindow;
  if Result = nil then
  begin
    Result := TAtlasTestsNoExplorerWindow.Create;
  end;
end;

{ TAtlasTestsRunHost }

class function TAtlasTestsRunHost.BreakingWindows: IAtlasBreakingWindows;
begin
  Result := TAtlasTestsHost.FServices.BreakingWindows;
end;

class procedure TAtlasTestsRunHost.ShowLenses(const AModels: TAtlasTestsLensModels);
begin
  if Assigned(TAtlasTestsHost.FServices.ShowLenses) then
  begin
    TAtlasTestsHost.FServices.ShowLenses(AModels);
  end;
end;

class procedure TAtlasTestsRunHost.HideLenses;
begin
  if Assigned(TAtlasTestsHost.FServices.HideLenses) then
  begin
    TAtlasTestsHost.FServices.HideLenses();
  end;
end;

class function TAtlasTestsRunHost.RunnerFactory: TAtlasTestsRunnerFactory;
begin
  Result := TAtlasTestsHost.FServices.NewRunner;
end;

class function TAtlasTestsRunHost.NewRegistryTraces: IAtlasTraceSource;
begin
  Result := TAtlasTestsHost.Ask<IAtlasTraceSource>(TAtlasTestsHost.FServices.NewRegistryTraces, nil);
end;

end.
