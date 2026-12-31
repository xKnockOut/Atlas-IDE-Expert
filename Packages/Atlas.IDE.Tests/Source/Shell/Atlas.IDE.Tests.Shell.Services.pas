/// <summary>Dienste von Base für das Feature Testing: beim Anmelden als Methodenreferenzen übergeben, beim Abmelden
/// zurückgenommen; dazu der gemeinsame Stand der gelesenen Testunits.</summary>
/// <remarks>
/// Dienste von Base für das Feature Testing (#3093): Die Shell holt sie aus dem IDE-Teil von Base und reicht sie
/// beim Anmelden als Methodenreferenzen an das Feature (Use); Release nimmt sie beim Abmelden zurück (Modulregel
/// 3). So lange lebt auch der Stand der gelesenen Units, den sich Läufer, Fenster „Atlas-Tests“ und Testliste teilen:
/// Die Testliste gibt es ab der Anmeldung, die beiden anderen nur, solange der Teil Tests läuft.</remarks>
unit Atlas.IDE.Tests.Shell.Services;

interface

uses
  Atlas.IDE.Tests.Testing.Internals.UnitScans;

type
  TAtlasTestsShellServices = class
  private
    class var FScans: IAtlasTestUnitScans;
  public
    /// <summary>Dienste setzen (Anmelden).</summary>
    class procedure Use; static;
    /// <summary>Dienste zurücknehmen (Abmelden).</summary>
    class procedure Release; static;
    /// <summary>Gelesene Units der Testprojekte: Text aus dem Editor, sonst von der Platte; nil, solange das Modul
    /// nicht angemeldet ist.</summary>
    class property Scans: IAtlasTestUnitScans read FScans;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Status.Contract,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Projects.Summary,
  Atlas.IDE.Base.Core.VersionControl,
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
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Hosting.Ide,
  Atlas.IDE.Tests.Testing.Hosting.Dialogs,
  Atlas.IDE.Tests.Testing.Hosting.ExplorerWindow;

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

/// <summary>Meldungen, Server, Befehle und Statuszeile von Base.</summary>
procedure FillServer(var AServices: TAtlasTestsHostServices);
begin
  AServices.Message := TAtlasIdeHost.Messages();
  AServices.Warning := TAtlasIdeHost.Warnings();
  AServices.ShowMessages :=
    procedure
    begin
      TAtlasIdeHost.ShowMessages;
    end;
  AServices.ActiveSession :=
    function: TLspSession
    begin
      Result := TAtlasIdeHost.ActiveSession;
    end;
  AServices.RunServerCommand := ServerCommand();
  AServices.RunRequest := ServerRequest();
  AServices.CompileEvents :=
    function: TAtlasCompileEvents
    begin
      Result := TAtlasIdeHost.CompileEvents;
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

/// <summary>Projektverwaltung, Dateien, IDE, Dialoge, Fenster, Rinne und Startparameter.</summary>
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
  AServices.Dialogs := TAtlasTestsDialogWindows.Create;
  AServices.ExplorerWindow := TAtlasTestsExplorerWindowAccess.Create;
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

function HostServices: TAtlasTestsHostServices;
begin
  Result := Default(TAtlasTestsHostServices);
  FillServer(Result);
  FillProjects(Result);
  FillIde(Result);
end;

{ TAtlasTestsShellServices }

class procedure TAtlasTestsShellServices.Use;
begin
  TAtlasTestsHost.Use(HostServices);
  FScans := TAtlasTestUnitScans.Create(TAtlasIdeFiles.LineReader(), nil);
end;

class procedure TAtlasTestsShellServices.Release;
begin
  FScans := nil;
  TAtlasTestsHost.Use(Default(TAtlasTestsHostServices));
end;

end.
