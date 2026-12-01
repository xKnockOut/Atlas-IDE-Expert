unit Atlas.IDE.Tests.Shell.Services;

// Dienste von Base für das Feature Testing (#3093): Die Shell holt sie aus dem IDE-Teil von Base und reicht sie
// beim Anmelden als Methodenreferenzen an das Feature (Use); Release nimmt sie beim Abmelden zurück (Modulregel 3).

interface

type
  TAtlasTestsShellServices = class
  public
    /// <summary>Dienste setzen (Anmelden).</summary>
    class procedure Use; static;
    /// <summary>Dienste zurücknehmen (Abmelden).</summary>
    class procedure Release; static;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Core.Projects.Summary,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.EditorServices.WorkspaceEdit,
  Atlas.IDE.EditorServices.Rename,
  Atlas.Core.Commands.ProjectSelection,
  Atlas.IDE.Problems.Files,
  Atlas.IDE.Foundation.Host,
  Atlas.IDE.Foundation.StartOptions,
  Atlas.IDE.Foundation.GutterMarks,
  Atlas.IDE.Tests.Testing.Host,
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
    function(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature; const AMethod, AParamsJson: string;
      ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunRequestAsync(AScope, AFeature,
        TAtlasServerRequest.Create(AMethod, AParamsJson, ATimeoutMs, ACancelled), ADone);
    end;
end;

function HostServices: TAtlasTestsHostServices;
begin
  Result := Default(TAtlasTestsHostServices);
  Result.Message := TAtlasIdeHost.Messages();
  Result.Warning := TAtlasIdeHost.Warnings();
  Result.ShowMessages :=
    procedure
    begin
      TAtlasIdeHost.ShowMessages;
    end;
  Result.ActiveSession :=
    function: TLspSession
    begin
      Result := TAtlasIdeHost.ActiveSession;
    end;
  Result.RunServerCommand := ServerCommand();
  Result.RunRequest := ServerRequest();
  Result.CompileEvents :=
    function: TAtlasCompileEvents
    begin
      Result := TAtlasIdeHost.CompileEvents;
    end;
  Result.PopupArea :=
    function: TRect
    begin
      Result := TAtlasIdeHost.PopupArea;
    end;
  Result.ExecuteCommand :=
    procedure(AId: string)
    begin
      TAtlasIdeHost.ExecuteCommand(AId);
    end;
  Result.SetStatusItem :=
    procedure(AExtra: TAtlasStatusExtra)
    begin
      TAtlasIdeHost.SetStatusItem(AExtra);
    end;
  Result.SummaryFolder :=
    function: string
    begin
      Result := TAtlasProjectSummaries.DefaultFolder;
    end;
  Result.ProjectKey :=
    function(AProject: string): string
    begin
      Result := TAtlasProjectSummaries.KeyOf(AProject);
    end;
  Result.VcsForFolder :=
    function(AFolder: string): IAtlasVersionControl
    begin
      Result := TAtlasIdeVcs.ForFolder(AFolder);
    end;
  Result.ApplyEdit :=
    function(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult
    begin
      Result := TAtlasIdeWorkspaceEdit.Apply(AEdit, APolicy, AAction);
    end;
  Result.ConfirmEdit :=
    function(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean
    begin
      Result := TAtlasIdeRename.Confirm(ATitle, AHint, AApply, AEdit);
    end;
  Result.CurrentText :=
    function(AFileName: string): string
    begin
      Result := TAtlasIdeWorkspaceEdit.CurrentText(AFileName);
    end;
  Result.Contributions :=
    function(AIID: TGUID): TArray<IInterface>
    begin
      Result := TAtlasModuleContributions.Active(AtlasModuleRegistry, AIID);
    end;
  Result.SelectedProject :=
    function: string
    begin
      Result := '';
      if TAtlasProjectContext.Active then
      begin
        Result := TAtlasProjectContext.Current.ProjectFile;
      end;
    end;
  Result.SelectedUnits :=
    function: TArray<string>
    begin
      Result := nil;
      if TAtlasProjectContext.Active and TAtlasProjectContext.Current.HasUnits then
      begin
        Result := TAtlasProjectContext.Current.Units;
      end;
    end;
  Result.GroupFiles :=
    function: TArray<string>
    var
      mKey: string;
    begin
      Result := TAtlasIdeProblemFiles.GroupFiles(mKey);
    end;
  Result.DiskLines :=
    function(AFileName: string): TArray<string>
    begin
      Result := TAtlasIdeProblemFiles.DiskLines(AFileName);
    end;
  Result.Ide := TAtlasTestsIdeAccess.Create;
  Result.Dialogs := TAtlasTestsDialogWindows.Create;
  Result.ExplorerWindow := TAtlasTestsExplorerWindowAccess.Create;
  Result.TakeGutterLine :=
    function(const AFileName: string; out ALine: Integer): Boolean
    begin
      Result := TAtlasIdeGutterMarks.TakeLine(AFileName, ALine);
    end;
  Result.InvalidateGutter :=
    procedure
    begin
      TAtlasIdeGutterMarks.Invalidate;
    end;
  Result.RunTemporary :=
    function(const AProject: string; const AParameters: TFunc<string, string>; ADebugger: Boolean;
      out AReason: string): Boolean
    begin
      Result := TAtlasIdeStartOptions.RunTemporary(AProject, AParameters, ADebugger, AReason);
    end;
  Result.EndTemporary :=
    function(const AProject: string; out AChanged: Boolean): Boolean
    begin
      Result := TAtlasIdeStartOptions.EndTemporary(AProject, AChanged);
    end;
end;

{ TAtlasTestsShellServices }

class procedure TAtlasTestsShellServices.Use;
begin
  TAtlasTestsHost.Use(HostServices);
end;

class procedure TAtlasTestsShellServices.Release;
begin
  TAtlasTestsHost.Use(Default(TAtlasTestsHostServices));
end;

end.
