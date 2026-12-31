/// <summary>Dienste von Base für das Feature Testing: Die Shell reicht sie beim Anmelden als Methodenreferenzen und
/// Interfaces an das Feature.</summary>
/// <remarks>
/// Dienste von Base für das Feature Testing (#3093): Die Shell holt sie aus dem IDE-Teil von Base, legt die Fenster des
/// Features dazu und übergibt alles beim Anmelden über IAtlasTestsLifetime.Attach. Beim Abmelden nimmt das Feature sie
/// zurück (Modulregel 3).</remarks>
unit Atlas.IDE.Tests.Shell.Services;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Contract.Host;

/// <summary>Alle Dienste für das Feature; AScopeOf liefert den Scope des Moduls, nil vor dem Anmelden.</summary>
function TestingServices(const AScopeOf: TFunc<IAtlasModuleScope>): TAtlasTestsHostServices;

implementation

uses
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Status.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Providers.ProcessRunner,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.Projects.Summary,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.IDE.Base.Core.Session.Paths,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.ToolsApi.CodeEdits.WorkspaceEdit,
  Atlas.ToolsApi.CodeEdits.Rename,
  Atlas.Plugin.Commands.ProjectSelection,
  Atlas.ToolsApi.Problems.Files,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Projects.StartOptions,
  Atlas.ToolsApi.Editor.GutterMarks,
  Atlas.IDE.Tests.Adapters.AffectedTests,
  Atlas.IDE.Tests.Testing.Contract.Traces,
  Atlas.IDE.Tests.Testing.Providers.TraceRegistry,
  Atlas.IDE.Tests.Testing.Hosting.Ide,
  Atlas.IDE.Tests.Testing.Hosting.Dialogs,
  Atlas.IDE.Tests.Testing.Hosting.BreakingWindows,
  Atlas.IDE.Tests.Testing.Hosting.ExplorerWindow,
  Atlas.IDE.Tests.Shell.Lenses;

function ServerCommand: TAtlasTestsServerCommandFunc;
begin
  Result :=
    function(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature; const ACommand, AArgumentsJson: string;
      ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunServerCommandAsync(AScope, AFeature, ACommand, AArgumentsJson, ATimeoutMs, ADone);
    end;
end;

function ServerRequest: TAtlasTestsServerRequestFunc;
begin
  Result :=
    function(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature; const ARequest: TAtlasTestsServerRequest;
      const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunRequestAsync(AScope, AFeature, TAtlasServerRequest.Create(ARequest.Method,
        ARequest.ParamsJson, ARequest.TimeoutMs, ARequest.Cancelled), ADone);
    end;
end;

/// <summary>Sitzung, Pfad, Befehle und Anfragen des Servers.</summary>
procedure FillServer(var AServices: TAtlasTestsHostServices);
begin
  AServices.ServerReady :=
    function: Boolean
    begin
      Result := TAtlasIdeHost.ActiveSession <> nil;
    end;
  AServices.AffectedTests :=
    function: IAtlasTestsAffectedQuery
    var
      mSession: TLspSession;
    begin
      Result := nil;
      mSession := TAtlasIdeHost.ActiveSession;
      if mSession <> nil then
      begin
        Result := TAtlasTestsAffectedTests.Create(mSession);
      end;
    end;
  AServices.ServerPath :=
    function: string
    var
      mArguments: string;
    begin
      Result := TAtlasCodeInsightPaths.ServerPath(mArguments);
    end;
  AServices.RunServerCommand := ServerCommand();
  AServices.RunRequest := ServerRequest();
end;

/// <summary>Meldungen, Build, Befehle und Statuszeile von Base.</summary>
procedure FillBase(var AServices: TAtlasTestsHostServices);
begin
  AServices.Message := TAtlasIdeHost.Messages();
  AServices.Warning := TAtlasIdeHost.Warnings();
  AServices.ShowMessages :=
    procedure
    begin
      TAtlasIdeHost.ShowMessages;
    end;
  AServices.Compiling :=
    function: Boolean
    begin
      Result := (TAtlasIdeHost.CompileEvents <> nil) and TAtlasIdeHost.CompileEvents.Compiling;
    end;
  AServices.PopupArea :=
    function: TRect
    begin
      Result := TAtlasIdeHost.PopupArea;
    end;
  AServices.ExecuteCommand :=
    procedure(AId: string)
    begin
      TAtlasIdeHost.ExecuteCommand(AId);
    end;
  AServices.SetStatusItem :=
    procedure(AExtra: TAtlasStatusExtra)
    begin
      TAtlasIdeHost.SetStatusItem(AExtra);
    end;
end;

/// <summary>Projekt-Zusammenfassungen, Versionsverwaltung, Änderungen und Beiträge anderer Module.</summary>
procedure FillProjects(var AServices: TAtlasTestsHostServices);
begin
  AServices.SummaryFolder :=
    function: string
    begin
      Result := TAtlasProjectSummaries.DefaultFolder;
    end;
  AServices.RecordTests :=
    procedure(const AProject: string; const ATests: TAtlasProjectTests)
    begin
      if TAtlasIdeProjectSummaries.Current <> nil then
      begin
        TAtlasIdeProjectSummaries.Current.RecordTests(AProject, ATests);
      end;
    end;
  AServices.ProjectKey :=
    function(AProject: string): string
    begin
      Result := TAtlasProjectSummaries.KeyOf(AProject);
    end;
  AServices.VcsForFolder :=
    function(AFolder: string): IAtlasVersionControl
    begin
      Result := TAtlasIdeVcs.ForFolder(AFolder);
    end;
  AServices.ApplyEdit :=
    function(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult
    begin
      Result := TAtlasIdeWorkspaceEdit.Apply(AEdit, APolicy, AAction);
    end;
  AServices.ConfirmEdit :=
    function(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean
    begin
      Result := TAtlasIdeRename.Confirm(ATitle, AHint, AApply, AEdit);
    end;
  AServices.CurrentText :=
    function(AFileName: string): string
    begin
      Result := TAtlasIdeWorkspaceEdit.CurrentText(AFileName);
    end;
  AServices.Contributions :=
    function(AIID: TGUID): TArray<IInterface>
    begin
      Result := TAtlasModuleContributions.Active(AtlasModuleRegistry, AIID);
    end;
end;

/// <summary>Projektverwaltung, Dateien, IDE, Rinne und Startparameter.</summary>
procedure FillIde(var AServices: TAtlasTestsHostServices);
begin
  AServices.SelectedProject :=
    function: string
    begin
      Result := '';
      if TAtlasProjectMenuContext.Active then
      begin
        Result := TAtlasProjectMenuContext.Current.ProjectFile;
      end;
    end;
  AServices.SelectedUnits :=
    function: TArray<string>
    begin
      Result := nil;
      if TAtlasProjectMenuContext.Active and TAtlasProjectMenuContext.Current.HasUnits then
      begin
        Result := TAtlasProjectMenuContext.Current.Units;
      end;
    end;
  AServices.GroupFiles :=
    function: TArray<string>
    var
      mKey: string;
    begin
      Result := TAtlasIdeProblemFiles.GroupFiles(mKey);
    end;
  AServices.DiskLines :=
    function(AFileName: string): TArray<string>
    begin
      Result := TAtlasIdeProblemFiles.DiskLines(AFileName);
    end;
  AServices.Ide := TAtlasTestsIdeAccess.Create;
  AServices.TakeGutterLine :=
    function(const AFileName: string; out ALine: Integer): Boolean
    begin
      Result := TAtlasIdeGutterMarks.TakeLine(AFileName, ALine);
    end;
  AServices.InvalidateGutter :=
    procedure
    begin
      TAtlasIdeGutterMarks.Invalidate;
    end;
  AServices.RunTemporary :=
    function(const AProject: string; const AParameters: TFunc<string, string>; ADebugger: Boolean;
      out AReason: string): Boolean
    begin
      Result := TAtlasIdeStartOptions.RunTemporary(AProject, AParameters, ADebugger, AReason);
    end;
  AServices.EndTemporary :=
    function(const AProject: string; out AChanged: Boolean): Boolean
    begin
      Result := TAtlasIdeStartOptions.EndTemporary(AProject, AChanged);
    end;
end;

/// <summary>Dialoge, Fenster und Marken hinter dem Zeilenende.</summary>
procedure FillWindows(var AServices: TAtlasTestsHostServices);
begin
  AServices.Dialogs := TAtlasTestsDialogWindows.Create;
  AServices.ExplorerWindow := TAtlasTestsExplorerWindowAccess.Create;
  AServices.BreakingWindows := TAtlasTestsBreakingWindows.Create;
  AServices.ShowLenses :=
    procedure(AModels: TAtlasTestsLensModels)
    begin
      ShowLenses(AModels);
    end;
  AServices.HideLenses :=
    procedure
    begin
      HideLenses;
    end;
end;

/// <summary>Prozesse und Registry für die Läufe.</summary>
procedure FillRuns(var AServices: TAtlasTestsHostServices);
begin
  AServices.NewRunner :=
    function(ACancelled: TFunc<Boolean>): IAtlasVcsRunner
    begin
      Result := TAtlasVcsProcessRunner.Create(False, ACancelled);
    end;
  AServices.NewRegistryTraces :=
    function: IAtlasTraceSource
    begin
      Result := TAtlasTraceRegistry.Create;
    end;
end;

function TestingServices(const AScopeOf: TFunc<IAtlasModuleScope>): TAtlasTestsHostServices;
begin
  Result := Default(TAtlasTestsHostServices);
  Result.ScopeOf := AScopeOf;
  FillServer(Result);
  FillBase(Result);
  FillProjects(Result);
  FillIde(Result);
  FillWindows(Result);
  FillRuns(Result);
end;

end.
