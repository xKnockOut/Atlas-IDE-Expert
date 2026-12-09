unit Atlas.IDE.BuildPipeline.Shell.Checks;

// Prüfung vor dem Kompilieren (#529), Release-Build-Wächter (#533) und Prüfung von SDK und Bereitstellung (#2659,
// Atlas.IDE.BuildPipeline.Shell.Delivery) des Moduls Build-Pipeline: setzt die
// Teilnehmer an den Compile-Ereignissen aus der Root des Features (Atlas.IDE.BuildPipeline.Pipeline.Gate,
// .ReleaseGuard) und dem Hosting (….Pipeline.Hosting.Gate, .ReleaseGuard) zusammen und reicht hinein, was nur
// Base kennt: laufende Sitzung, Projekte und Projektoptionen der IDE, Projekt-Zusammenfassungen (#592),
// Einstellungen. Dazu der Befehl „Release-Build prüfen“ (Atlas.CheckRelease) und der Wächter, der nach einem
// Abbruch vor dem Compile den Ablauf zeigt (#2302).
// Nur im Hauptthread.

interface

uses
  ToolsAPI,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseGuard;

type
  TAtlasPipelineChecks = class
  public
    /// <summary>Release-Build-Wächter und Prüfung bei AEvents anmelden (Teil BuildPipeline).</summary>
    class procedure Start(AEvents: TAtlasCompileEvents); static;
    /// <summary>Beide Teilnehmer abmelden (AEvents nil = Base hat die Ereignisse schon abgebaut).</summary>
    class procedure Stop(AEvents: TAtlasCompileEvents); static;
    /// <summary>Befehl „Release-Build prüfen“: aktives Projekt ohne Build prüfen.</summary>
    class procedure CheckRelease; static;
    /// <summary>Befehl nur sichtbar, solange build.releaseGuard an ist.</summary>
    class function CheckReleaseVisible: Boolean; static;
    /// <summary>Optionen und Verstöße des Release-Wächters für das aktive Projekt (Konfiguration wie beim Befehl
    /// „Release-Build prüfen“); Clean, wenn gelesen, sonst die Meldung, warum nicht.</summary>
    class function ActiveRelease(out AProject: IOTAProject; out AOptions: TAtlasReleaseOptions;
      out AFindings: TAtlasReleaseFindings): TAtlasReleaseNotice; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.Plugin.Projects.Summary,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Platform.StartOptions,
  Atlas.IDE.Base.Platform.Projects.Context,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Plan,
  Atlas.IDE.BuildPipeline.Pipeline.StepOverview,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.StepOverview,
  Atlas.IDE.BuildPipeline.Pipeline.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Steps,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Summary,
  Atlas.IDE.BuildPipeline.Shell.Delivery,
  Atlas.IDE.BuildPipeline.Shell.GateLevel,
  Atlas.IDE.BuildPipeline.Shell.GateOverride,
  Atlas.IDE.BuildPipeline.Shell.ReleaseVersion;

var
  /// <summary>Teilnehmer an den Compile-Ereignissen (#533, #529, #2302); beim Stoppen abgemeldet.</summary>
  GReleaseGuard: TAtlasCompileParticipant;
  GGate: TAtlasCompileParticipant;
  GSteps: TAtlasCompileParticipant;

{ Schrittübersicht (#2302) }

function GateStep: TAtlasGateStepFunc;
begin
  Result :=
    function(const AInfo: TAtlasGateRunInfo; const ALevel: TAtlasGateLevel; ARan: Boolean): TAtlasBuildStep
    begin
      Result := TAtlasBuildPipelineSteps.Gate(AInfo, ALevel, ARan);
    end;
end;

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
begin
  Result :=
    function(const AProject: TAtlasCompileProject): TAtlasStepView
    begin
      Result := TAtlasStepOverview.CancelledView(
        TAtlasBuildPipelineSteps.Localized(AEvents.StepsOf(AProject.FileName), AProject));
    end;
end;

{ Prüfung vor dem Kompilieren (#529) }

/// <summary>Einstellungen der Prüfung aus den aktuellen Plugin-Einstellungen; die Stufe gilt für den Branch der
/// Arbeitskopie von AProjectFile (build.gateByBranch, #2634).</summary>
function GateSettings(const AProjectFile: string): TAtlasGateSettings;
var
  mSettings: TAtlasPluginSettings;
  mPlain: TAtlasGateSettings;
begin
  mSettings := TAtlasSettings.Current;
  mPlain := TAtlasGateSettings.Create(mSettings.BuildGate, mSettings.BuildGateTimeoutMs);
  Result := mPlain.WithLevel(TAtlasPipelineGateLevel.Of_(AProjectFile, mPlain.Gate))
    .WithOverride(mSettings.BuildGateOverride);
end;

function GateSettingsFunc: TAtlasGateSettingsFunc;
begin
  Result :=
    function(const AProject: TAtlasCompileProject): TAtlasGateSettings
    begin
      Result := GateSettings(AProject.FileName);
    end;
end;

/// <summary>Zählt die Prüfung die Datei als Quelltext?</summary>
function PascalFiles: TFunc<string, Boolean>;
begin
  Result :=
    function(AFileName: string): Boolean
    begin
      Result := TAtlasBuildPipelinePlan.IsPascalFile(AFileName);
    end;
end;

function GateUnits: TAtlasGateUnitsFunc;
begin
  Result :=
    function(const AProject: TAtlasCompileProject; out AUnits: TAtlasGateUnits; out AOutputTime: TDateTime): Boolean
    begin
      AUnits := nil;
      AOutputTime := 0;
      Result := False;
      // Ohne laufenden Server keine Prüfung; Atlas startet ihn dafür nicht (#874).
      if TAtlasIdeHost.RunningSession = nil then
      begin
        Exit;
      end;
      try
        Result := TAtlasIdeBuildGate.ReadUnits(TAtlasIdeStartOptions.FindProject(AProject.FileName),
          AProject.OutputFile, PascalFiles(), AUnits, AOutputTime);
      except
        // Nicht lesbar: keine Prüfung, der Compile läuft (#493).
        on E: Exception do
          TAtlasGuard.Report(TAtlasFeature.Build, E);
      end;
    end;
end;

function GateCheck: TAtlasGateCheckFunc;
begin
  Result :=
    function(const AFileName: string; ATimeoutMs: Integer; out AProblems: TArray<TAtlasProblem>): Boolean
    begin
      Result := TAtlasIdeBuildGate.CheckUnit(TAtlasIdeHost.RunningSession, AFileName, ATimeoutMs, AProblems);
    end;
end;

function GateReport: TAtlasGateReportFunc;
begin
  Result :=
    function(const AProject: TAtlasCompileProject; const AFindings: TAtlasGateFindings; ACheckedUnits: Integer;
      AOutcome: TAtlasGateOutcome; ANotifyTimeout: Boolean; const ALevel: TAtlasGateLevel; AAsking: Boolean): string
    var
      mReport: TAtlasIdeGateReport;
    begin
      mReport := Default(TAtlasIdeGateReport);
      mReport.Outcome := AOutcome;
      mReport.CheckedUnits := ACheckedUnits;
      mReport.Level := ALevel;
      mReport.Asking := AAsking;
      if ANotifyTimeout then
      begin
        mReport.TimeoutNoticeMs := GateSettings(AProject.FileName).TimeoutMs;
      end;
      Result := TAtlasIdeBuildGate.Report(AProject, AFindings, mReport);
    end;
end;

{ Release-Build-Wächter (#533) }

/// <summary>Einstellungen des Wächters aus den aktuellen Plugin-Einstellungen; dieselbe Stufe wie die Prüfung vor
/// dem Compile für den Branch der Arbeitskopie von AProjectFile (#2634).</summary>
function ReleaseSettings(const AProjectFile: string): TAtlasReleaseSettings;
var
  mSettings: TAtlasPluginSettings;
  mPlain: TAtlasReleaseSettings;
begin
  mSettings := TAtlasSettings.Current;
  mPlain := TAtlasReleaseSettings.Create(mSettings.ReleaseGuard, mSettings.BuildGate, mSettings.ReleaseConfigs,
    mSettings.ReleaseChecks);
  Result := mPlain.WithLevel(TAtlasPipelineGateLevel.Of_(AProjectFile, mPlain.Gate))
    .WithOverride(mSettings.BuildGateOverride).WithDebugUnits(mSettings.ReleaseDebugUnits);
end;

function ReleaseSettingsFunc: TAtlasReleaseSettingsFunc;
begin
  Result :=
    function(const AProject: TAtlasCompileProject): TAtlasReleaseSettings
    begin
      Result := ReleaseSettings(AProject.FileName);
    end;
end;

function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

/// <summary>Projektoptionen aus der laufenden IDE (#396).</summary>
function ProjectAccess: TAtlasReleaseProjectAccess;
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

/// <summary>Version des letzten erfolgreichen Release-Builds aus der Projekt-Zusammenfassung; '' = keiner.</summary>
function LastVersion(const AFolder, AProject, AConfiguration, APlatform: string): string;
var
  mSummary: TAtlasProjectSummary;
begin
  Result := '';
  if (AFolder <> '') and TAtlasProjectSummaries.Load(AFolder, AProject, mSummary) then
  begin
    Result := mSummary.Release.VersionOf(AConfiguration, APlatform);
  end;
end;

/// <summary>Optionen von AProject samt Version des letzten Release-Builds; False, wenn nicht lesbar.</summary>
function ReadRelease(const AFolder: string; const AProject: IOTAProject; const AConfiguration, APlatform: string;
  out AOptions: TAtlasReleaseOptions): Boolean;
begin
  Result := TAtlasIdeReleaseGuard.ReadOptions(AProject, AConfiguration, APlatform, ProjectAccess, AOptions);
  if Result then
  begin
    AOptions.LastVersion := LastVersion(AFolder, AOptions.Project, AConfiguration, APlatform);
    TAtlasPipelineReleaseVersion.Apply(AProject.FileName, AOptions);
  end;
end;

/// <summary>Regel-IDs der Verstöße ohne Doppelte.</summary>
function RulesOf(const AFindings: TAtlasReleaseFindings): TArray<string>;
var
  mRules: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mRules, Length(AFindings));
  for mIndex := 0 to High(AFindings) do
  begin
    mRules[mIndex] := AFindings[mIndex].Rule;
  end;
  Result := TAtlasBuildPipelinePlan.UniqueRules(mRules);
end;

/// <summary>Projekt-Zusammenfassung (#592): letzte Prüfung, auch ohne Befund.</summary>
procedure RecordSummary(const AFolder: string; const AOptions: TAtlasReleaseOptions; ACount: Integer;
  ABlocked: Boolean; const ARules: TArray<string>);
var
  mOptions: TAtlasReleaseOptions;
  mStamp: TDateTime;
begin
  mOptions := AOptions;
  mStamp := NowUtc;
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      TAtlasProjectSummaries.Update(AFolder, mOptions.Project,
        procedure(var ASummary: TAtlasProjectSummary)
        begin
          ASummary.Release.Known := True;
          ASummary.Release.CheckedAt := mStamp;
          ASummary.Release.Configuration := mOptions.Configuration;
          ASummary.Release.Platform := mOptions.Platform;
          ASummary.Release.Findings := ACount;
          ASummary.Release.Blocked := ABlocked;
          ASummary.Release.Rules := ARules;
        end);
    end);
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
    RecordSummary(AFolder, AOptions, Length(AFindings), AOutcome = TAtlasReleaseOutcome.Blocked, mRules);
  end;
  Result := TAtlasIdeReleaseGuard.Report(AOptions, AFindings, AOutcome, mRules, ALevel, AAsking);
end;

/// <summary>Version eines erfolgreichen Release-Builds in der Projekt-Zusammenfassung merken.</summary>
procedure RememberRelease(const AFolder: string; const AOptions: TAtlasReleaseOptions; const AVersion: string);
var
  mOptions: TAtlasReleaseOptions;
  mVersion: string;
  mStamp: TDateTime;
begin
  if (AFolder = '') or (AVersion = '') then
  begin
    Exit;
  end;
  mOptions := AOptions;
  mVersion := AVersion;
  mStamp := NowUtc;
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      TAtlasProjectSummaries.Update(AFolder, mOptions.Project,
        procedure(var ASummary: TAtlasProjectSummary)
        begin
          ASummary.Release.Remember(mOptions.Configuration, mOptions.Platform, mVersion, mStamp);
        end);
    end);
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
      RememberRelease(mFolder, AOptions, AVersion);
    end;
end;

/// <summary>Konfiguration für den Befehl: aktive, wenn Release; sonst „Release“ bzw. die erste aus
/// build.releaseConfigs, die das Projekt hat; '' ohne.</summary>
function CheckConfiguration(const AProject: IOTAProject; const ASettings: TAtlasReleaseSettings): string;
var
  mSettings: TAtlasReleaseSettings;
begin
  mSettings := ASettings;
  Result := TAtlasBuildPipelinePlan.CheckConfiguration(AProject.CurrentConfiguration,
    TAtlasIdeProjectContext.Configurations(AProject), TAtlasBuildPipelineSettings.cReleaseConfiguration,
    function(AName: string): Boolean
    begin
      Result := mSettings.IsRelease(AName);
    end);
end;

/// <summary>Optionen und Verstöße des aktiven Projekts in der Konfiguration, die der Befehl „Release-Build prüfen“
/// prüft; Clean, wenn gelesen, sonst die Meldung, warum nicht.</summary>
function ReadActiveRelease(const AFolder: string; out AProject: IOTAProject; out ASettings: TAtlasReleaseSettings;
  out AOptions: TAtlasReleaseOptions; out AFindings: TAtlasReleaseFindings): TAtlasReleaseNotice;
var
  mConfiguration: string;
begin
  AFindings := nil;
  AOptions := Default(TAtlasReleaseOptions);
  ASettings := Default(TAtlasReleaseSettings);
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
  AFindings := TAtlasReleaseGuard.Evaluate(ASettings, AOptions);
  Result := TAtlasReleaseNotice.Clean;
end;

/// <summary>Aktives Projekt ohne Build prüfen, in der aktiven Konfiguration, wenn sie Release ist, sonst in
/// „Release“ bzw. der ersten Konfiguration aus build.releaseConfigs.</summary>
procedure CheckActive(const AFolder: string);
var
  mProject: IOTAProject;
  mSettings: TAtlasReleaseSettings;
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
  mGate: TAtlasBuildGateParticipant;
begin
  mFolder := TAtlasIdeProjectSummaries.Folder;
  // Einmaliges Übersteuern (#2639): Beide Teilnehmer teilen die Erlaubnisse und fragen nach dem Abbruch.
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
  TAtlasPipelineDelivery.Start(AEvents, PascalFiles());
  // Prüfung vor dem Kompilieren (#529): geänderte Units über den laufenden Server, nur Builds des Benutzers.
  mGate := TAtlasBuildGateParticipant.Create(GateSettingsFunc(), GateUnits(), GateCheck(), GateReport(), nil);
  mGate.OnStep := GateStep();
  mGate.Grants := TAtlasPipelineGateOverride.Grants;
  mGate.OnBlocked := TAtlasPipelineGateOverride.Asker();
  GGate := mGate;
  AEvents.Add(GGate);
  // Ablauf nach einem Abbruch (#2302): zuletzt, damit er die Schritte aller Teilnehmer vorfindet.
  GSteps := TAtlasIdeBuildStepsWatcher.Create(CancelledViewOf(AEvents));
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
  mSettings: TAtlasReleaseSettings;
begin
  Result := ReadActiveRelease(TAtlasIdeProjectSummaries.Folder, AProject, mSettings, AOptions, AFindings);
end;

class function TAtlasPipelineChecks.CheckReleaseVisible: Boolean;
begin
  Result := TAtlasSettings.Current.ReleaseGuard;
end;

end.
