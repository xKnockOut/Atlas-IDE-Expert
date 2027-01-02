/// <summary>Prüfung vor dem Kompilieren, Release-Build-Wächter und Prüfung von SDK und Bereitstellung als Teilnehmer
/// der Compile-Ereignisse.</summary>
/// <remarks>
/// Prüfung vor dem Kompilieren (#529, Atlas.IDE.BuildPipeline.Shell.Gate), Release-Build-Wächter (#533) und Prüfung von
/// SDK und Bereitstellung (#2659, Atlas.IDE.BuildPipeline.Shell.Delivery) des Moduls Build-Pipeline: meldet die
/// Teilnehmer in ihrer Reihenfolge an den Compile-Ereignissen an. Den Wächter setzt die Unit selbst aus den Adaptern
/// des Features (Atlas.IDE.BuildPipeline.Pipeline.Adapters.ReleaseGuard) und dem Hosting (….Hosting.ReleaseGuard)
/// zusammen und reicht hinein, was nur Base kennt: Projekte und Projektoptionen der IDE, Projekt-Zusammenfassungen
/// (#592), Einstellungen. Dazu der Befehl „Release-Build prüfen“ (Atlas.CheckRelease) und der Teilnehmer, der nach
/// einem Abbruch vor dem Compile den Ablauf zeigt (#2302, ….Pipeline.Adapters.StepOverview). Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Shell.Checks;

interface

uses
  ToolsAPI,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseGuard;

type
  TAtlasPipelineChecks = class
  public
    /// <summary>Alle Teilnehmer bei AEvents anmelden (Teil BuildPipeline).</summary>
    class procedure Start(AEvents: TAtlasCompileEvents); static;
    /// <summary>Alle Teilnehmer abmelden (AEvents nil = Base hat die Ereignisse schon abgebaut).</summary>
    class procedure Stop(AEvents: TAtlasCompileEvents); static;
    /// <summary>Befehl „Release-Build prüfen“: aktives Projekt ohne Build prüfen.</summary>
    class procedure CheckRelease; static;
    /// <summary>Befehl nur sichtbar, solange build.releaseGuard an ist.</summary>
    class function CheckReleaseVisible: Boolean; static;
    /// <summary>Optionen und Verstöße des Release-Wächters für das aktive Projekt (Konfiguration wie beim Befehl
    /// „Release-Build prüfen“); Clean, wenn gelesen, sonst die Meldung, warum nicht.</summary>
    class function ActiveRelease(out AProject: IOTAProject; out AOptions: TAtlasReleaseOptions;
      out AFindings: TAtlasReleaseFindings): TAtlasReleaseNotice; static;
    /// <summary>Konfiguration von AProject, die der Befehl „Release-Build prüfen“ prüft; '' = keine.</summary>
    class function ReleaseConfiguration(const AProject: IOTAProject): string; static;
    /// <summary>Projektoptionen aus der laufenden IDE (#396).</summary>
    class function ProjectAccess: TAtlasReleaseProjectAccess; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.ToolsApi.Projects.StartOptions,
  Atlas.ToolsApi.Projects.Context,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Plan,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.Plan,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.StepOverview,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.StepOverview,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.BuildEventRules,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Adapters.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Adapters.StepOverview,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Steps,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Summary,
  Atlas.IDE.BuildPipeline.Shell.Delivery,
  Atlas.IDE.BuildPipeline.Shell.Gate,
  Atlas.IDE.BuildPipeline.Shell.GateLevel,
  Atlas.IDE.BuildPipeline.Shell.GateOverride,
  Atlas.IDE.BuildPipeline.Shell.ReleaseSummary,
  Atlas.IDE.BuildPipeline.Shell.ReleaseVersion,
  Atlas.IDE.BuildPipeline.Shell.Sbom,
  Atlas.IDE.BuildPipeline.Shell.Settings;

var
  /// <summary>Teilnehmer an den Compile-Ereignissen (#533, #529, #2302); beim Stoppen abgemeldet.</summary>
  GReleaseGuard: TAtlasCompileParticipant;
  GGate: TAtlasCompileParticipant;
  GSteps: TAtlasCompileParticipant;

{ Schrittübersicht (#2302) }

function ReleaseStep: TAtlasReleaseStepFunc;
begin
  Result :=
    function(const AInfo: TAtlasReleaseRunInfo; const ALevel: TAtlasGateLevel; ARan: Boolean): TAtlasBuildStep
    begin
      Result := TAtlasBuildPipelineSteps.Release(AInfo, ALevel, ARan);
    end;
end;

/// <summary>Ansicht des Ablaufs nach einem Abbruch aus den Schritten, die Base zum Projekt kennt.</summary>
function CancelledViewOf(AEvents: TAtlasCompileEvents): TAtlasStepViewOfFunc;
var
  mOverview: IAtlasStepOverview;
begin
  mOverview := TAtlasStepOverview.Create;
  Result :=
    function(const AProject: TAtlasCompileProject): TAtlasStepView
    begin
      Result := mOverview.CancelledView(
        TAtlasBuildPipelineSteps.Localized(AEvents.StepsOf(AProject.FileName), AProject));
    end;
end;

/// <summary>Ausgabe des Ablaufs ins Meldungsfenster.</summary>
function ShowCancelled: TAtlasStepShowProc;
begin
  Result :=
    procedure(const AView: TAtlasStepView)
    begin
      TAtlasIdeBuildSummary.ReportCancelled(AView);
    end;
end;

{ Release-Build-Wächter (#533) }

/// <summary>Einstellungen des Wächters aus den aktuellen Plugin-Einstellungen; dieselbe Stufe wie die Prüfung vor
/// dem Compile für den Branch der Arbeitskopie von AProjectFile (#2634).</summary>
function ReleaseSettings(const AProjectFile: string): TAtlasReleaseConfig;
var
  mPipeline: TAtlasPipelineShellValues;
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  mPipeline := TAtlasPipelineShellSettings.From(mSettings);
  Result.Enabled := mSettings.ReleaseGuard;
  Result.Level := TAtlasPipelineGateLevel.Of_(AProjectFile, TAtlasBuildPipelineSettings.GateOf(mPipeline.BuildGate));
  Result.Configurations := mPipeline.ReleaseConfigs;
  Result.Checks := mPipeline.ReleaseChecks;
  Result.DebugUnits := mPipeline.ReleaseDebugUnits;
  Result.OverrideOffered := mPipeline.BuildGateOverride;
end;

function ReleaseSettingsFunc: TAtlasReleaseConfigFunc;
begin
  Result :=
    function(const AProject: TAtlasCompileProject): TAtlasReleaseConfig
    begin
      Result := ReleaseSettings(AProject.FileName);
    end;
end;

/// <summary>Trägt die Optionen der Prüfregel release-build-events aus der atlas.json des Projekts ein (#4320), wenn die
/// Prüfung buildEvents an ist.</summary>
procedure ApplyBuildEventRule(var AOptions: TAtlasReleaseOptions);
var
  mRules: IAtlasBuildEventRules;
begin
  if TAtlasReleaseChecks.Parse(TAtlasPipelineShellSettings.Current.ReleaseChecks)
    .Items[TAtlasReleaseCheck.BuildEvents].Enabled then
  begin
    mRules := TAtlasBuildEventRules.Create(TAtlasIdeHost.RunningSession);
    AOptions.BuildEventRule := mRules.RuleOf(AOptions.Project, AOptions.BuildEvents);
  end;
end;

/// <summary>Optionen von AProject samt Version des letzten Release-Builds; False, wenn nicht lesbar.</summary>
function ReadRelease(const AFolder: string; const AProject: IOTAProject; const AConfiguration, APlatform: string;
  out AOptions: TAtlasReleaseOptions): Boolean;
begin
  Result := TAtlasIdeReleaseGuard.ReadOptions(AProject, AConfiguration, APlatform, TAtlasPipelineChecks.ProjectAccess,
    AOptions);
  if Result then
  begin
    AOptions.LastVersion := TAtlasPipelineReleaseSummary.LastVersion(AFolder, AOptions.Project, AConfiguration,
      APlatform);
    TAtlasPipelineReleaseVersion.Apply(AProject.FileName, AOptions);
    TAtlasPipelineSbom.Apply(AOptions);
    ApplyBuildEventRule(AOptions);
  end;
end;

/// <summary>Regel-IDs der Verstöße ohne Doppelte.</summary>
function RulesOf(const AFindings: TAtlasReleaseFindings): TArray<string>;
var
  mPlan: IAtlasBuildPipelinePlan;
  mRules: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mRules, Length(AFindings));
  for mIndex := 0 to High(AFindings) do
  begin
    mRules[mIndex] := AFindings[mIndex].Rule;
  end;
  mPlan := TAtlasBuildPipelinePlan.Create;
  Result := mPlan.UniqueRules(mRules);
end;

/// <summary>Meldungsfenster und Projekt-Zusammenfassung; liefert bei Blocked den Grund für den Abbruch.</summary>
function ReportRelease(const AFolder: string; const AOptions: TAtlasReleaseOptions;
  const AFindings: TAtlasReleaseFindings; AOutcome: TAtlasReleaseOutcome; const ALevel: TAtlasGateLevel;
  AAsking: Boolean): string;
var
  mRules: TArray<string>;
begin
  mRules := RulesOf(AFindings);
  if AFolder <> '' then
  begin
    TAtlasPipelineReleaseSummary.Checked(AFolder, AOptions, Length(AFindings),
      AOutcome = TAtlasReleaseOutcome.Blocked, mRules);
  end;
  Result := TAtlasIdeReleaseGuard.Report(AOptions, AFindings, AOutcome, mRules, ALevel, AAsking);
end;

function ReleaseRead(const AFolder: string): TAtlasReleaseReadFunc;
var
  mFolder: string;
begin
  mFolder := AFolder;
  Result :=
    function(const AProject: TAtlasCompileProject; out AOptions: TAtlasReleaseOptions): Boolean
    begin
      AOptions := Default(TAtlasReleaseOptions);
      Result := False;
      try
        Result := ReadRelease(mFolder, TAtlasIdeStartOptions.FindProject(AProject.FileName), AProject.Configuration,
          AProject.Platform, AOptions);
      except
        // Nicht lesbar: keine Prüfung, der Build läuft (#493).
        on E: Exception do
          TAtlasGuard.Report(TAtlasFeature.Build, E);
      end;
      if not Result then
      begin
        TAtlasIdeReleaseGuard.Notify(TAtlasReleaseNotice.Unreadable, AProject.FileName, '', '');
      end;
    end;
end;

function ReleaseReport(const AFolder: string): TAtlasReleaseReportFunc;
var
  mFolder: string;
begin
  mFolder := AFolder;
  Result :=
    function(const AOptions: TAtlasReleaseOptions; const AFindings: TAtlasReleaseFindings;
      AOutcome: TAtlasReleaseOutcome; const ALevel: TAtlasGateLevel; AAsking: Boolean): string
    begin
      Result := ReportRelease(mFolder, AOptions, AFindings, AOutcome, ALevel, AAsking);
    end;
end;

function ReleaseRemember(const AFolder: string): TAtlasReleaseRememberProc;
var
  mFolder: string;
begin
  mFolder := AFolder;
  Result :=
    procedure(const AOptions: TAtlasReleaseOptions; const AVersion: string)
    begin
      // Die Stückliste (#3617) hängt nicht an der Version.
      TAtlasPipelineSbom.AfterRelease(mFolder, AOptions);
      TAtlasPipelineReleaseSummary.Remember(mFolder, AOptions, AVersion);
    end;
end;

/// <summary>Konfiguration für den Befehl: aktive, wenn Release; sonst „Release“ bzw. die erste aus
/// build.releaseConfigs, die das Projekt hat; '' ohne.</summary>
function CheckConfiguration(const AProject: IOTAProject; const ASettings: TAtlasReleaseConfig): string;
var
  mSettings: TAtlasReleaseConfig;
  mPlan: IAtlasBuildPipelinePlan;
  mGuard: IAtlasReleaseGuard;
begin
  mSettings := ASettings;
  mPlan := TAtlasBuildPipelinePlan.Create;
  mGuard := TAtlasReleaseGuardDecisions.Create;
  Result := mPlan.CheckConfiguration(AProject.CurrentConfiguration,
    TAtlasIdeProjectContext.Configurations(AProject), TAtlasBuildPipelineSettings.cReleaseConfiguration,
    function(AName: string): Boolean
    begin
      Result := mGuard.IsRelease(mSettings, AName);
    end);
end;

/// <summary>Optionen und Verstöße des aktiven Projekts in der Konfiguration, die der Befehl „Release-Build prüfen“
/// prüft; Clean, wenn gelesen, sonst die Meldung, warum nicht.</summary>
function ReadActiveRelease(const AFolder: string; out AProject: IOTAProject; out ASettings: TAtlasReleaseConfig;
  out AOptions: TAtlasReleaseOptions; out AFindings: TAtlasReleaseFindings): TAtlasReleaseNotice;
var
  mConfiguration: string;
  mGuard: IAtlasReleaseGuard;
begin
  AFindings := nil;
  AOptions := Default(TAtlasReleaseOptions);
  ASettings := Default(TAtlasReleaseConfig);
  AProject := GetActiveProject;
  if AProject = nil then
  begin
    Exit(TAtlasReleaseNotice.NoProject);
  end;
  ASettings := ReleaseSettings(AProject.FileName);
  mConfiguration := CheckConfiguration(AProject, ASettings);
  if mConfiguration = '' then
  begin
    Exit(TAtlasReleaseNotice.NoConfiguration);
  end;
  if not ReadRelease(AFolder, AProject, mConfiguration, AProject.CurrentPlatform, AOptions) then
  begin
    Exit(TAtlasReleaseNotice.Unreadable);
  end;
  mGuard := TAtlasReleaseGuardDecisions.Create;
  AFindings := mGuard.Evaluate(ASettings, AOptions);
  Result := TAtlasReleaseNotice.Clean;
end;

/// <summary>Aktives Projekt ohne Build prüfen, in der aktiven Konfiguration, wenn sie Release ist, sonst in
/// „Release“ bzw. der ersten Konfiguration aus build.releaseConfigs.</summary>
procedure CheckActive(const AFolder: string);
var
  mProject: IOTAProject;
  mSettings: TAtlasReleaseConfig;
  mOptions: TAtlasReleaseOptions;
  mFindings: TAtlasReleaseFindings;
  mNotice: TAtlasReleaseNotice;
  mFile: string;
begin
  mNotice := ReadActiveRelease(AFolder, mProject, mSettings, mOptions, mFindings);
  if mNotice <> TAtlasReleaseNotice.Clean then
  begin
    mFile := '';
    if mProject <> nil then
    begin
      mFile := mProject.FileName;
    end;
    TAtlasIdeReleaseGuard.Notify(mNotice, mFile, '', '');
    Exit;
  end;
  if Length(mFindings) = 0 then
  begin
    TAtlasIdeReleaseGuard.Notify(TAtlasReleaseNotice.Clean, mOptions.Project, mOptions.Configuration,
      mOptions.Platform);
  end;
  ReportRelease(AFolder, mOptions, mFindings, TAtlasReleaseOutcome.Reported, mSettings.Level, False);
end;

{ TAtlasPipelineChecks }

class procedure TAtlasPipelineChecks.Start(AEvents: TAtlasCompileEvents);
var
  mFolder: string;
  mGuard: TAtlasReleaseGuardParticipant;
begin
  mFolder := TAtlasIdeProjectSummaries.Folder;
  // Einmaliges Übersteuern (#2639): Wächter, SDK, Bereitstellung und Prüfung teilen die Erlaubnisse und fragen nach
  // dem Abbruch.
  TAtlasPipelineGateOverride.Start;
  // Release-Build-Wächter (#533): prüft vor make und build in einer Release-Konfiguration, auch für Aufträge des
  // Läufers (#261, #764); mit build.gate = block bricht er ab.
  mGuard := TAtlasReleaseGuardParticipant.Create(ReleaseSettingsFunc(), ReleaseRead(mFolder),
    ReleaseReport(mFolder), ReleaseRemember(mFolder), nil);
  mGuard.OnStep := ReleaseStep();
  mGuard.Grants := TAtlasPipelineGateOverride.Grants;
  mGuard.OnBlocked := TAtlasPipelineGateOverride.Asker();
  GReleaseGuard := mGuard;
  AEvents.Add(GReleaseGuard);
  // SDK und Bereitstellung (#2659): nach dem Wächter, vor der teuren Prüfung über den Server.
  TAtlasPipelineDelivery.Start(AEvents, TAtlasPipelineGate.PascalFiles());
  // Prüfung vor dem Kompilieren (#529): geänderte Units über den laufenden Server, nur Builds des Benutzers.
  GGate := TAtlasPipelineGate.NewParticipant;
  AEvents.Add(GGate);
  // Ablauf nach einem Abbruch (#2302): zuletzt, damit er die Schritte aller Teilnehmer vorfindet.
  GSteps := TAtlasStepOverviewParticipant.Create(CancelledViewOf(AEvents), ShowCancelled());
  AEvents.Add(GSteps);
end;

class procedure TAtlasPipelineChecks.Stop(AEvents: TAtlasCompileEvents);
begin
  TAtlasPipelineDelivery.Stop(AEvents);
  if AEvents <> nil then
  begin
    // Remove gibt die Teilnehmer frei.
    AEvents.Remove(GSteps);
    AEvents.Remove(GGate);
    AEvents.Remove(GReleaseGuard);
  end;
  GSteps := nil;
  GGate := nil;
  GReleaseGuard := nil;
  // Nach den Teilnehmern: Sie halten die Erlaubnisse.
  TAtlasPipelineGateOverride.Stop;
end;

class procedure TAtlasPipelineChecks.CheckRelease;
begin
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      CheckActive(TAtlasIdeProjectSummaries.Folder);
    end);
end;

class function TAtlasPipelineChecks.ActiveRelease(out AProject: IOTAProject; out AOptions: TAtlasReleaseOptions;
  out AFindings: TAtlasReleaseFindings): TAtlasReleaseNotice;
var
  mSettings: TAtlasReleaseConfig;
begin
  Result := ReadActiveRelease(TAtlasIdeProjectSummaries.Folder, AProject, mSettings, AOptions, AFindings);
end;

class function TAtlasPipelineChecks.ReleaseConfiguration(const AProject: IOTAProject): string;
begin
  Result := CheckConfiguration(AProject, ReleaseSettings(AProject.FileName));
end;

class function TAtlasPipelineChecks.ProjectAccess: TAtlasReleaseProjectAccess;
begin
  Result := Default(TAtlasReleaseProjectAccess);
  Result.Value :=
    function(const AProject: IOTAProject; const AConfiguration, APlatform, AName: string): string
    begin
      Result := TAtlasIdeProjectContext.ConfigurationValue(AProject, AConfiguration, APlatform, AName);
    end;
  Result.HasConfiguration :=
    function(const AProject: IOTAProject; const AName: string): Boolean
    begin
      Result := TAtlasIdeProjectContext.HasConfiguration(AProject, AName);
    end;
end;

class function TAtlasPipelineChecks.CheckReleaseVisible: Boolean;
begin
  Result := TAtlasSettings.Current.ReleaseGuard;
end;

end.
