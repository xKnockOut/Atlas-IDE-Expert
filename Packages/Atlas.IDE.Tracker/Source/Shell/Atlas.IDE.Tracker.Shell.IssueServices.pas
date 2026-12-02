unit Atlas.IDE.Tracker.Shell.IssueServices;

// Dienste der IDE für „Prüfen“ (#2126, Atlas.IDE.Tracker.Issues.IdeReview) und „Issue anlegen“ (#1268,
// Atlas.IDE.Tracker.Issues.IdeNewIssue), Rolle Shell: Builds des Moduls Build-Pipeline über die Registry,
// Befehle der Palette, aktives Projekt und tracker.templateFields der .atlas. Atlas.IDE.Tracker.Shell.Parts setzt
// sie in Install und nimmt sie in Uninstall zurück.

interface

uses
  Atlas.IDE.Tracker.Issues.IdeReview,
  Atlas.IDE.Tracker.Issues.IdeNewIssue;

type
  TAtlasTrackerIssueServices = class
  public
    class function Review: TAtlasReviewServices; static;
    class function NewIssue: TAtlasNewIssueServices; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.BuildRequests,
  Atlas.IDE.Foundation.Host,
  Atlas.IDE.Foundation.TeamFile,
  Atlas.ToolsApi.Files.Service;

/// <summary>Builds des Moduls Build-Pipeline; nil, solange es fehlt oder nicht läuft.</summary>
function BuildRequests: IAtlasBuildRequests;
begin
  TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasBuildRequests, Result);
end;

/// <summary>Gibt es den Befehl AId in der Palette (Modul Tests geladen)?</summary>
function HasCommand(AId: string): Boolean;
var
  mCommand: TAtlasCommand;
begin
  Result := False;
  for mCommand in TAtlasIdeHost.PaletteCommands do
  begin
    if SameText(mCommand.Id, AId) then
    begin
      Exit(True);
    end;
  end;
end;

procedure ExecuteCommand(AId: string);
begin
  TAtlasIdeHost.ExecuteCommand(AId);
end;

function ActiveProjectFile: string;
begin
  Result := TAtlasIdeFiles.ActiveProjectFile;
end;

function TeamTemplateFields(AProject: string): TArray<TAtlasTeamVariable>;
begin
  Result := TAtlasIdeTeamFile.ForProject(AProject).Tracker.TemplateFields;
end;

{ TAtlasTrackerIssueServices }

class function TAtlasTrackerIssueServices.Review: TAtlasReviewServices;
begin
  Result := Default(TAtlasReviewServices);
  Result.BuildRequests :=
    function: IAtlasBuildRequests
    begin
      Result := BuildRequests;
    end;
  Result.HasCommand := HasCommand;
  Result.ExecuteCommand := ExecuteCommand;
  Result.ActiveProjectFile :=
    function: string
    begin
      Result := ActiveProjectFile;
    end;
end;

class function TAtlasTrackerIssueServices.NewIssue: TAtlasNewIssueServices;
begin
  Result := Default(TAtlasNewIssueServices);
  Result.ActiveProjectFile :=
    function: string
    begin
      Result := ActiveProjectFile;
    end;
  Result.TeamTemplateFields := TeamTemplateFields;
end;

end.
