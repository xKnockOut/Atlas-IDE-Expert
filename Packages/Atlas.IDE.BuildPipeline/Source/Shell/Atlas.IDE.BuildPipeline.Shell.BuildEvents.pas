/// <summary>Befehl „Build-Ereignisse anzeigen“: Ereignisse der aktiven Konfiguration mit Befunden im Meldungsfenster.
/// </summary>
/// <remarks>
/// Abschnitt „Build-Ereignisse“ (#3950) des Moduls Build-Pipeline als Befehl „Build-Ereignisse anzeigen“: Pre-Build-,
/// Pre-Link- und Post-Build-Ereignis des aktiven Projekts in der aktiven Konfiguration und Plattform mit den Befunden
/// der Prüfung buildEvents im Meldungsfenster, ohne zu bauen. Gezeigt wird die Sicht der IDE
/// (IOTABuildEventProvider, Atlas.ToolsApi.Build.Events); bietet die IDE sie nicht an oder scheitert das Lesen, gelten
/// die Projektoptionen, die letzte Zeile nennt die Quelle. Entscheidungen im Provider
/// (Atlas.IDE.BuildPipeline.Pipeline.Providers.BuildEventsPage), Texte im Hosting (….Hosting.BuildEventsTexts). Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Shell.BuildEvents;

interface

type
  /// <summary>Befehl „Build-Ereignisse anzeigen“.</summary>
  TAtlasPipelineBuildEvents = class
  public
    /// <summary>Build-Ereignisse des aktiven Projekts lesen, prüfen und im Meldungsfenster zeigen.</summary>
    class procedure Show; static;
    /// <summary>Befehl nur sichtbar, solange buildPipeline.buildEvents an ist.</summary>
    class function Visible: Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Text.BuildEvents,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Build.Events,
  Atlas.ToolsApi.Windows.Messages,
  Atlas.ToolsApi.Projects.Context,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.BuildEvents,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.BuildEventRules,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.BuildEventsPage,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.BuildEventsTexts,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Shell.Checks,
  Atlas.IDE.BuildPipeline.Shell.Settings,
  Atlas.IDE.BuildPipeline.Shell.Texts;

/// <summary>Build-Ereignisse von AProject in der aktiven Konfiguration und Plattform aus den Projektoptionen,
/// verglichen mit Debug bzw. in Debug mit der Release-Konfiguration; ohne IdeEvents.</summary>
function OptionEvents(const AProject: IOTAProject): TAtlasBuildEventsInput;
var
  mPage: IAtlasBuildEventsPage;
begin
  mPage := TAtlasBuildEventsPage.Create;
  Result := Default(TAtlasBuildEventsInput);
  Result.Project := AProject.FileName;
  Result.Configuration := AProject.CurrentConfiguration;
  Result.Platform := AProject.CurrentPlatform;
  Result.OtherConfiguration := mPage.OtherConfiguration(Result.Configuration,
    TAtlasPipelineChecks.ReleaseConfiguration(AProject), TAtlasIdeProjectContext.Configurations(AProject));
  Result.Events := TAtlasIdeReleaseGuard.BuildEvents(AProject, Result.Configuration, Result.Platform,
    Result.OtherConfiguration, TAtlasPipelineChecks.ProjectAccess);
end;

/// <summary>Schlüssel der Konfiguration AName in der .dproj (Cfg_1 …); '' ohne.</summary>
function KeyOf(const AProject: IOTAProject; const AName: string): string;
var
  mBuild: IOTABuildConfiguration;
begin
  Result := '';
  if AName = '' then
  begin
    Exit;
  end;
  mBuild := TAtlasIdeProjectContext.BuildConfiguration(AProject, AName);
  if mBuild <> nil then
  begin
    Result := mBuild.Key;
  end;
end;

/// <summary>Ereignis AName in der Sicht der IDE für die Konfiguration mit dem Schlüssel AKey, mit AOtherKey auch der
/// Befehl der Vergleichskonfiguration.</summary>
function IdeEvent(const AProvider: IOTABuildEventProvider; const AName, AKey, AOtherKey,
  APlatform: string): TAtlasReleaseBuildEvent;
var
  mCancels: Boolean;
begin
  Result := Default(TAtlasReleaseBuildEvent);
  Result.Name := AName;
  if TAtlasIdeBuildEvents.Read(AProvider, AName, AKey, APlatform, Result.Command, mCancels) then
  begin
    Result.IgnoresExitCode := not mCancels;
  end;
  if AOtherKey <> '' then
  begin
    TAtlasIdeBuildEvents.Read(AProvider, AName, AOtherKey, APlatform, Result.OtherCommand, mCancels);
  end;
end;

/// <summary>Ereignisse von AProject in der Sicht der IDE, Reihenfolge wie AInput.Events; nil, wenn die IDE sie nicht
/// anbietet oder das Lesen scheitert.</summary>
function IdeEvents(const AProject: IOTAProject; const AInput: TAtlasBuildEventsInput):
  TArray<TAtlasReleaseBuildEvent>;
var
  mProvider: IOTABuildEventProvider;
  mKey, mOtherKey, mName: string;
begin
  Result := nil;
  try
    mKey := KeyOf(AProject, AInput.Configuration);
    mOtherKey := KeyOf(AProject, AInput.OtherConfiguration);
    mProvider := TAtlasIdeBuildEvents.Provider(AProject, TAtlasIdeProjectContext.BuildConfiguration(AProject,
      AInput.Configuration));
    if (mProvider = nil) or (mKey = '') then
    begin
      Exit;
    end;
    for mName in TBuildEventScan.cEvents do
    begin
      Result := Result + [IdeEvent(mProvider, mName, mKey, mOtherKey, AInput.Platform)];
    end;
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('Build-Ereignisse der IDE nicht lesbar: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      Result := nil;
    end;
  end;
end;

/// <summary>Kopfzeile, Ereignisse mit Befunden und Quelle für das aktive Projekt im Meldungsfenster.</summary>
procedure ShowActive;
var
  mProject: IOTAProject;
  mInput: TAtlasBuildEventsInput;
  mRows: TArray<TAtlasBuildEventRow>;
  mRow: TAtlasBuildEventRow;
  mLine: string;
  mPage: IAtlasBuildEventsPage;
  mRules: IAtlasBuildEventRules;
begin
  mProject := GetActiveProject;
  if mProject = nil then
  begin
    TAtlasIdeMessages.Add(TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SourceInfoNoProject));
    TAtlasIdeMessages.Show;
    Exit;
  end;
  mInput := OptionEvents(mProject);
  mInput.IdeEvents := IdeEvents(mProject, mInput);
  mRules := TAtlasBuildEventRules.Create(TAtlasIdeHost.RunningSession);
  mInput.Rule := mRules.RuleOf(mInput.Project, mInput.Events + mInput.IdeEvents);
  mPage := TAtlasBuildEventsPage.Create;
  mRows := mPage.Rows(mInput);
  TAtlasIdeMessages.Add(TAtlasBuildEventsTexts.Headline(mInput, mPage.FindingCount(mRows)));
  for mRow in mRows do
  begin
    for mLine in TAtlasBuildEventsTexts.RowLines(mRow) do
    begin
      TAtlasIdeMessages.Add(mLine);
    end;
  end;
  TAtlasIdeMessages.Add(TAtlasBuildEventsTexts.Source(mInput));
  TAtlasIdeMessages.Show;
end;

{ TAtlasPipelineBuildEvents }

class procedure TAtlasPipelineBuildEvents.Show;
begin
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      ShowActive;
    end);
end;

class function TAtlasPipelineBuildEvents.Visible: Boolean;
begin
  Result := TAtlasPipelineShellSettings.Current.BuildEventsView;
end;

end.
