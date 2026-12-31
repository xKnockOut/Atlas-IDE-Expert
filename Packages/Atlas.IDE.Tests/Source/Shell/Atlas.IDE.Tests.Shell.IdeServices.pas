/// <summary>Dienste der IDE und der Projekte für das Feature Testing.</summary>
/// <remarks>
/// Teil von Atlas.IDE.Tests.Shell.Services (#3093), ausgegliedert, damit deren uses-Klausel klein bleibt:
/// Projekt-Zusammenfassungen, Versionsverwaltung, Änderungen, Beiträge anderer Module, Projektverwaltung, Dateien,
/// Rinne und Startparameter.</remarks>
unit Atlas.IDE.Tests.Shell.IdeServices;

interface

uses
  Atlas.IDE.Tests.Testing.Contract.Host;

/// <summary>Projekt-Zusammenfassungen, Versionsverwaltung, Änderungen und Beiträge anderer Module.</summary>
procedure FillProjects(var AServices: TAtlasTestsHostServices);
/// <summary>Projektverwaltung, Dateien, IDE, Rinne und Startparameter.</summary>
procedure FillIde(var AServices: TAtlasTestsHostServices);

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Projects.Summary,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.ToolsApi.CodeEdits.WorkspaceEdit,
  Atlas.ToolsApi.CodeEdits.Rename,
  Atlas.Plugin.Commands.ProjectSelection,
  Atlas.ToolsApi.Problems.Files,
  Atlas.ToolsApi.Projects.StartOptions,
  Atlas.ToolsApi.Editor.GutterMarks,
  Atlas.IDE.Tests.Testing.Hosting.Ide;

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

end.
