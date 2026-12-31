/// <summary>Dienste der IDE für „Prüfen“ und „Issue anlegen“: Builds, Befehle der Palette, aktives Projekt,
/// Vorlagenfelder.</summary>
/// <remarks>
/// Dienste der IDE für „Prüfen“ (#2126, Atlas.IDE.Tracker.Issues.Internals.IdeReview) und „Issue anlegen“ (#1268,
/// Atlas.IDE.Tracker.Issues.Internals.IdeNewIssue), Rolle Shell: Builds des Moduls Build-Pipeline über die Registry,
/// Befehle der Palette, aktives Projekt und tracker.templateFields der .atlas. Atlas.IDE.Tracker.Shell.Services
/// trägt sie in TAtlasTrackerServices ein. Dazu Anfragen an den laufenden Server (#2053) und der Bericht des Debuggers
/// für den Dialog „Anhängen“ (#1455); beide holt Atlas.IDE.Tracker.Shell.Windows.</remarks>
unit Atlas.IDE.Tracker.Shell.IssueServices;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.DebugReport,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.Contract.Services;

type
  TAtlasTrackerIssueServices = class
  public
    /// <summary>Felder für „Prüfen“ und „Issue anlegen“ in AServices setzen.</summary>
    class procedure AddTo(var AServices: TAtlasTrackerServices); static;
    /// <summary>Abbrechbare Anfrage an den laufenden Server (startet keinen) über AScope; die Antwort kommt nur,
    /// solange das Modul angemeldet ist (#2053).</summary>
    class function Requester(const AScope: IAtlasModuleScope): TAtlasTrackerRequest; static;
    /// <summary>Bericht des Debuggers (#1455) aus der Registry; nil, solange kein laufendes Modul ihn liefert.
    /// </summary>
    class function DebugReports: TFunc<IAtlasDebugReportSource>; static;
  end;

implementation

uses
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.BuildRequests,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Projects.TeamFile,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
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

/// <summary>tracker.templateFields aus der .atlas von AProject als Zuordnung.</summary>
function TeamTemplateFields(AProject: string): TAtlasIssueFormMappings;
var
  mFields: TArray<TAtlasTeamVariable>;
  mIndex: Integer;
begin
  mFields := TAtlasIdeTeamFile.ForProject(AProject).Tracker.TemplateFields;
  Result := nil;
  SetLength(Result, Length(mFields));
  for mIndex := 0 to High(mFields) do
  begin
    Result[mIndex] := TAtlasIssueFormMapping.Create(mFields[mIndex].Name, mFields[mIndex].Value);
  end;
end;

{ TAtlasTrackerIssueServices }

class procedure TAtlasTrackerIssueServices.AddTo(var AServices: TAtlasTrackerServices);
begin
  AServices.BuildRequests :=
    function: IAtlasBuildRequests
    begin
      Result := BuildRequests;
    end;
  AServices.HasCommand := HasCommand;
  AServices.ExecuteCommand := ExecuteCommand;
  AServices.ActiveProjectFile :=
    function: string
    begin
      Result := TAtlasIdeFiles.ActiveProjectFile;
    end;
  AServices.TeamTemplateFields := TeamTemplateFields;
end;

class function TAtlasTrackerIssueServices.Requester(const AScope: IAtlasModuleScope): TAtlasTrackerRequest;
begin
  // Eigene Routine: Die anonyme Methode hält nur den Scope.
  Result :=
    function(const AMethod, AParamsJson: string; ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>;
      const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunRequestAsync(AScope, TAtlasFeature.Tracker,
        TAtlasServerRequest.Create(AMethod, AParamsJson, ATimeoutMs, ACancelled), ADone);
    end;
end;

class function TAtlasTrackerIssueServices.DebugReports: TFunc<IAtlasDebugReportSource>;
begin
  Result :=
    function: IAtlasDebugReportSource
    begin
      TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasDebugReportSource, Result);
    end;
end;

end.
