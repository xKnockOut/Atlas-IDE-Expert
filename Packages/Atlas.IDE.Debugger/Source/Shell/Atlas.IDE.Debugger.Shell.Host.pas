/// <summary>Dienste von Base für das Hosting des Debuggers (#3093).</summary>
/// <remarks>
/// Füllt TAtlasDebugHost (Atlas.IDE.Debugger.Debug.Hosting.Host) mit TAtlasIdeHost, der Registry, der Rinne, dem
/// Ergebnisfenster, den Startoptionen, dem Projektkontext, der Teamdatei, der Versionsverwaltung und den
/// Arbeitsbereichsänderungen von Base. Atlas.IDE.Debugger.Shell.Composition gibt die Dienste beim Anmelden an die
/// Objekte
/// des Debuggers; sie gelten bis zum Abmelden.</remarks>
unit Atlas.IDE.Debugger.Shell.Host;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Debugger.Debug.Hosting.Host;

/// <summary>Dienste von Base für das Hosting; jedes Feld ist besetzt. AScopeOf liefert den Scope des Moduls für
/// Antworten des Servers (nil vor dem Anmelden: dann fragt niemand).</summary>
function NewDebugHost(const AScopeOf: TFunc<IAtlasModuleScope>): TAtlasDebugHost;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.PathMacros,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.ExpressionCompletion,
  Atlas.IDE.Base.Foundation.KnownErrors,
  Atlas.IDE.Base.Foundation.IssueDrafts,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.ToolsApi.Windows.Messages,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Editor.GutterMarks,
  Atlas.ToolsApi.Results.Window,
  Atlas.ToolsApi.Projects.StartOptions,
  Atlas.ToolsApi.Projects.TeamFile,
  Atlas.ToolsApi.Projects.Context,
  Atlas.ToolsApi.CodeEdits.WorkspaceEdit,
  Atlas.IDE.Debugger.Debug.Hosting.ServerRequests;

/// <summary>Meldungen, Server und Befehle.</summary>
procedure FillServer(var AHost: TAtlasDebugHost);
begin
  AHost.Message :=
    procedure(const AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end;
  AHost.Log :=
    procedure(const AText: string)
    begin
      TAtlasIdeHost.Log(AText);
    end;
  AHost.MessageGroup :=
    function(const AMessages: IOTAMessageServices; const AName: string): IOTAMessageGroup
    begin
      Result := TAtlasIdeMessages.Group(AMessages, AName);
    end;
  AHost.ShowMessages :=
    procedure
    begin
      TAtlasIdeHost.ShowMessages;
    end;
  AHost.ExecuteCommand :=
    procedure(const AText: string)
    begin
      TAtlasIdeHost.ExecuteCommand(AText);
    end;
  AHost.SetStatusExtra :=
    procedure(const AId, AText: string)
    begin
      TAtlasIdeHost.SetStatusExtra(AId, AText);
    end;
  AHost.StartSession :=
    function: Boolean
    begin
      Result := TAtlasIdeHost.ActiveSession <> nil;
    end;
  AHost.SessionRunning :=
    function: Boolean
    begin
      Result := TAtlasIdeHost.RunningSession <> nil;
    end;
  AHost.RunningSession :=
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end;
  AHost.RunServerCommand :=
    function(const AScope: IAtlasModuleScope; const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
      const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Debugger, ACommand, AArgumentsJson,
        ATimeoutMs, ADone);
    end;
end;

/// <summary>Anfragen an den laufenden Server über den Scope aus AScopeOf; eigene Routine, damit die Methodenreferenz
/// nur AScopeOf festhält.</summary>
function RequestRunner(const AScopeOf: TFunc<IAtlasModuleScope>): TAtlasDebugRequestRunner;
begin
  Result :=
    function(const AMethod, AParamsJson: string; ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>;
      const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunRequestAsync(AScopeOf(), TAtlasFeature.Debugger,
        TAtlasServerRequest.Create(AMethod, AParamsJson, ATimeoutMs, ACancelled), ADone);
    end;
end;

/// <summary>Beiträge anderer Module aus der Registry, bei jedem Aufruf neu gefragt (Modulregel 2).</summary>
procedure FillRegistry(var AHost: TAtlasDebugHost);
begin
  AHost.CommandOffered :=
    function(const ACommand: string): Boolean
    begin
      Result := TAtlasModuleContributions.Offers(AtlasModuleRegistry, ACommand);
    end;
  AHost.ExpressionCompletion :=
    function: IAtlasExpressionCompletion
    begin
      TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasExpressionCompletion, Result);
    end;
  AHost.IssueDrafts :=
    function: IAtlasIssueDrafts
    begin
      TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasIssueDrafts, Result);
    end;
  AHost.KnownErrors :=
    function: IAtlasKnownErrors
    var
      mItem: IInterface;
    begin
      Result := nil;
      for mItem in AtlasModuleRegistry.FindAll(IAtlasKnownErrors) do
      begin
        if Supports(mItem, IAtlasKnownErrors, Result) then
        begin
          Exit;
        end;
      end;
    end;
end;

/// <summary>Rinne, Ergebnisfenster und Änderungen im Arbeitsbereich.</summary>
procedure FillEditor(var AHost: TAtlasDebugHost);
begin
  AHost.TakeGutterLine :=
    function(const AFileName: string; out ALine: Integer): Boolean
    begin
      Result := TAtlasIdeGutterMarks.TakeLine(AFileName, ALine);
    end;
  AHost.RememberGutterLine :=
    procedure(const AFileName: string; ALine: Integer)
    begin
      TAtlasIdeGutterMarks.RememberLine(AFileName, ALine);
    end;
  AHost.InvalidateGutter :=
    procedure
    begin
      TAtlasIdeGutterMarks.Invalidate;
    end;
  AHost.ShowResults :=
    procedure(const AList: TAtlasResultsItemList)
    begin
      TAtlasIdeResultsWindow.ShowItems(AList);
    end;
  AHost.ReleaseResults :=
    procedure(const AText: string)
    begin
      TAtlasIdeResultsWindow.ReleaseItems(AText);
    end;
  AHost.ApplyEdit :=
    function(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult
    begin
      Result := TAtlasIdeWorkspaceEdit.Apply(AEdit, APolicy, AAction);
    end;
  AHost.VcsFor :=
    function(const AFolder: string): IAtlasVersionControl
    begin
      Result := TAtlasIdeVcs.ForFolder(AFolder);
    end;
  AHost.VcsRun :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := TAtlasIdeVcs.Run(AWork, ADone);
    end;
end;

/// <summary>Projekte, Start und Startoptionen.</summary>
procedure FillStart(var AHost: TAtlasDebugHost);
begin
  AHost.StartFolder :=
    function: string
    begin
      Result := TAtlasIdeStartOptions.Folder;
    end;
  AHost.ActiveProject :=
    function: IOTAProject
    begin
      Result := TAtlasIdeStartOptions.ActiveProject;
    end;
  AHost.OpenProject :=
    function(const AFileName: string): IOTAProject
    begin
      Result := TAtlasIdeStartOptions.OpenProject(AFileName);
    end;
  AHost.FindProject :=
    function(const AFileName: string): IOTAProject
    begin
      Result := TAtlasIdeStartOptions.FindProject(AFileName);
    end;
  AHost.MakeActive :=
    procedure(const AProject: IOTAProject)
    begin
      TAtlasIdeStartOptions.MakeActive(AProject);
    end;
  AHost.ReadStartOptions :=
    function(const AProject: IOTAProject; out AOptions: TAtlasStartOptions): Boolean
    begin
      Result := TAtlasIdeStartOptions.ReadOptions(AProject, AOptions);
    end;
  AHost.Execute :=
    function(ADebugger: Boolean; out AReason: string): Boolean
    begin
      Result := TAtlasIdeStartOptions.Execute(ADebugger, AReason);
    end;
  AHost.RunTemporary :=
    function(const AProject: string; const AParameters: TFunc<string, string>; ADebugger: Boolean;
      out AReason: string): Boolean
    begin
      Result := TAtlasIdeStartOptions.RunTemporary(AProject, AParameters, ADebugger, AReason);
    end;
  AHost.EndTemporary :=
    function(const AProject: string; out AChanged: Boolean): Boolean
    begin
      Result := TAtlasIdeStartOptions.EndTemporary(AProject, AChanged);
    end;
end;

/// <summary>Projektkontext und Konfigurationen.</summary>
procedure FillProjects(var AHost: TAtlasDebugHost);
begin
  AHost.ReadContext :=
    function(const AProject: IOTAProject): TAtlasProjectContext
    begin
      Result := TAtlasIdeProjectContext.Read(AProject);
    end;
  AHost.Macros :=
    function(const AContext: TAtlasProjectContext): TAtlasPathMacros
    begin
      Result := TAtlasIdeProjectContext.Macros(AContext);
    end;
  AHost.ConfigurationValue :=
    function(const AProject: IOTAProject; const AConfiguration, APlatform, AName: string): string
    begin
      Result := TAtlasIdeProjectContext.ConfigurationValue(AProject, AConfiguration, APlatform, AName);
    end;
  AHost.Configurations :=
    function(const AProject: IOTAProject): TArray<string>
    begin
      Result := TAtlasIdeProjectContext.Configurations(AProject);
    end;
  AHost.BuildConfiguration :=
    function(const AProject: IOTAProject; const AName: string): IOTABuildConfiguration
    begin
      Result := TAtlasIdeProjectContext.BuildConfiguration(AProject, AName);
    end;
end;

/// <summary>Teamdatei .atlas.</summary>
procedure FillTeam(var AHost: TAtlasDebugHost);
begin
  AHost.Team :=
    function: TAtlasTeamSettings
    begin
      Result := TAtlasIdeTeamFile.Current;
    end;
  AHost.TeamVersion :=
    function: Integer
    begin
      Result := TAtlasIdeTeamFile.Version;
    end;
  AHost.TeamFor :=
    function(const AProject: string): TAtlasTeamSettings
    begin
      Result := TAtlasIdeTeamFile.ForProject(AProject);
    end;
  AHost.RefreshTeam :=
    procedure
    begin
      TAtlasIdeTeamFile.Refresh;
    end;
  AHost.OpenTeamFile :=
    procedure
    begin
      TAtlasIdeTeamFile.OpenInEditor;
    end;
  AHost.TeamTargetFile :=
    function: string
    begin
      Result := TAtlasIdeTeamFile.TargetFile;
    end;
end;

function NewDebugHost(const AScopeOf: TFunc<IAtlasModuleScope>): TAtlasDebugHost;
begin
  Result := Default(TAtlasDebugHost);
  FillServer(Result);
  Result.RunRequest := RequestRunner(AScopeOf);
  FillRegistry(Result);
  FillEditor(Result);
  FillStart(Result);
  FillProjects(Result);
  FillTeam(Result);
end;

end.
