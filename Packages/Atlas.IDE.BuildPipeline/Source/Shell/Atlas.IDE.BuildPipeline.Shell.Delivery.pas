/// <summary>Prüfung von SDK und Bereitstellung des Moduls Build-Pipeline: setzt die beiden Teilnehmer
/// zusammen.</summary>
/// <remarks>
/// Prüfung von SDK und Bereitstellung (#2659) des Moduls Build-Pipeline: setzt die beiden Teilnehmer an den
/// Compile-Ereignissen aus den Adaptern (Atlas.IDE.BuildPipeline.Pipeline.Adapters.Delivery), den Providers
/// (….Pipeline.Providers.Delivery, ….DeliveryServer) und dem Hosting (….Pipeline.Hosting.Delivery, ….Steps) zusammen
/// und reicht hinein, was nur Base kennt: laufende Sitzung, Projekte und Projektoptionen der IDE, Einstellungen, die
/// geteilten Erlaubnisse zum einmaligen Übersteuern (#2639).
/// - SDK-Schritt (buildPipeline.sdkCheck): Stufe wie die Prüfung vor dem Compile (build.gate, nach Branch #2634).
/// - Bereitstellungsschritt (buildPipeline.deploymentCheck): eigene Stufe; die Bibliotheken liest der Server aus den
///   Quelltexten des Projekts (nur bei laufender Sitzung, Atlas startet ihn dafür nicht). Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Shell.Delivery;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery;

type
  TAtlasPipelineDelivery = class
  public
    /// <summary>Beide Teilnehmer bei AEvents anmelden; AIsPascal sagt, welche Moduldateien Quelltext sind. Die
    /// Erlaubnisse zum Übersteuern müssen schon laufen (TAtlasPipelineGateOverride.Start).</summary>
    class procedure Start(AEvents: TAtlasCompileEvents; const AIsPascal: TFunc<string, Boolean>); static;
    /// <summary>Beide Teilnehmer abmelden (AEvents nil = Base hat die Ereignisse schon abgebaut).</summary>
    class procedure Stop(AEvents: TAtlasCompileEvents); static;
    /// <summary>Befunde, die die beiden Schritte für AProject (Datei, Konfiguration, Plattform, OutputFile) jetzt
    /// meldeten (#2661); False, wenn die Bereitstellung nicht lesbar ist (dann ohne Befunde). Der Schritt SDK
    /// trägt nur bei, wenn die IDE ihn kennt. Nur nach Start.</summary>
    class function Findings(const AProject: TAtlasCompileProject; out AFindings: TAtlasDeliveryFindings): Boolean;
      static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.Plugin.Projects.OptionValues,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Projects.StartOptions,
  Atlas.ToolsApi.Projects.Context,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Adapters.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.DeliveryServer,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Steps,
  Atlas.IDE.BuildPipeline.Shell.GateLevel,
  Atlas.IDE.BuildPipeline.Shell.GateOverride,
  Atlas.IDE.BuildPipeline.Shell.Settings;

var
  /// <summary>Teilnehmer an den Compile-Ereignissen (#2659); beim Stoppen abgemeldet.</summary>
  GSdk: TAtlasCompileParticipant;
  GFiles: TAtlasCompileParticipant;
  /// <summary>Welche Moduldateien Quelltext sind (von Start), für die Seite „Auslieferung“.</summary>
  GIsPascal: TFunc<string, Boolean>;

{ Einstellungen }

function SdkSettingsFunc: TAtlasDeliveryConfigFunc;
begin
  Result :=
    function(const AProject: TAtlasCompileProject): TAtlasDeliveryConfig
    var
      mSettings: TAtlasPipelineShellValues;
    begin
      mSettings := TAtlasPipelineShellSettings.Current;
      Result := Default(TAtlasDeliveryConfig);
      Result.Enabled := mSettings.BuildSdkCheck;
      Result.Level := TAtlasPipelineGateLevel.Of_(AProject.FileName,
        TAtlasBuildPipelineSettings.GateOf(mSettings.BuildGate));
      Result.OverrideOffered := mSettings.BuildGateOverride;
    end;
end;

function FilesSettingsFunc: TAtlasDeliveryConfigFunc;
begin
  Result :=
    function(const AProject: TAtlasCompileProject): TAtlasDeliveryConfig
    var
      mSettings: TAtlasPipelineShellValues;
    begin
      mSettings := TAtlasPipelineShellSettings.Current;
      Result := Default(TAtlasDeliveryConfig);
      Result.DeploymentCheck := mSettings.BuildDeploymentCheck;
      Result.OverrideOffered := mSettings.BuildGateOverride;
    end;
end;

{ Angaben zum Lauf }

/// <summary>Bibliotheken und Pflichtdateien beim Server; False ohne laufende Sitzung oder ohne Antwort.</summary>
function ServerFiles(const AIdeProject: IOTAProject; const AProject: TAtlasCompileProject;
  const AIsPascal: TFunc<string, Boolean>; out AFiles: TAtlasDeliveryFiles): Boolean;
var
  mDefines: TArray<string>;
  mServer: IAtlasDeliveryServer;
begin
  AFiles := nil;
  Result := False;
  // Ohne laufenden Server keine Prüfung; Atlas startet ihn dafür nicht (#874).
  if (AIdeProject = nil) or (TAtlasIdeHost.RunningSession = nil) then
  begin
    Exit;
  end;
  mDefines := TAtlasProjectOptionValues.List(TAtlasIdeProjectContext.ConfigurationValue(AIdeProject,
    AProject.Configuration, AProject.Platform, 'DCC_Define'));
  mServer := TAtlasDeliveryServer.Create(TAtlasIdeHost.RunningSession);
  Result := mServer.Query(AProject.FileName, AProject.Platform, TAtlasIdeBuildGate.SourceFiles(AIdeProject, AIsPascal),
    mDefines, AFiles);
end;

/// <summary>Dateien und Bereitstellung bzw. Ordner neben der EXE für den Bereitstellungsschritt; False, wenn die
/// Prüfung nichts sagen kann (keine Antwort des Servers, keine Bereitstellung, kein Ausgabeordner).</summary>
function ReadFiles(const AProject: TAtlasCompileProject; const AIsPascal: TFunc<string, Boolean>;
  const AChecks: IAtlasDeliveryChecks; var AInput: TAtlasDeliveryInput): Boolean;
begin
  Result := ServerFiles(TAtlasIdeStartOptions.FindProject(AProject.FileName), AProject, AIsPascal, AInput.Files);
  if not Result then
  begin
    Exit;
  end;
  if AChecks.IsWindows(AProject.Platform) then
  begin
    // Nach dem Bauen: der Ordner neben der EXE; ohne bekannte Ausgabedatei nicht bestimmbar.
    AInput.OutputFolder := ExtractFilePath(AProject.OutputFile);
    Result := AInput.OutputFolder <> '';
  end
  else
  begin
    AInput.HasDeployment := AChecks.ReadDeployed(AProject.FileName, AProject.Configuration, AProject.Platform,
      AInput.Deployed);
    Result := AInput.HasDeployment;
  end;
end;

function ReadFunc(const AIsPascal: TFunc<string, Boolean>): TAtlasDeliveryReadFunc;
var
  mIsPascal: TFunc<string, Boolean>;
  mChecks: IAtlasDeliveryChecks;
begin
  mIsPascal := AIsPascal;
  mChecks := TAtlasDeliveryChecks.Create;
  Result :=
    function(const AProject: TAtlasCompileProject; APart: TAtlasDeliveryPart; out AInput: TAtlasDeliveryInput): Boolean
    begin
      AInput := Default(TAtlasDeliveryInput);
      AInput.Project := AProject.FileName;
      AInput.Configuration := AProject.Configuration;
      AInput.Platform := AProject.Platform;
      Result := False;
      try
        if APart = TAtlasDeliveryPart.Sdk then
        begin
          AInput.Sdk := TAtlasIdeDelivery.ReadSdk(AProject.Platform);
          AInput.Sdk.Needed := mChecks.NeedsSdk(AProject.Platform);
          Result := AInput.Sdk.Known;
        end
        else
        begin
          Result := ReadFiles(AProject, mIsPascal, mChecks, AInput);
        end;
      except
        // Nicht lesbar: keine Prüfung, der Build läuft (#493).
        on E: Exception do
          TAtlasGuard.Report(TAtlasFeature.Build, E);
      end;
    end;
end;

function ReportFunc: TAtlasDeliveryReportFunc;
begin
  Result :=
    function(const AProject: TAtlasCompileProject; const AInfo: TAtlasDeliveryRunInfo; const ALevel: TAtlasGateLevel;
      AAsking: Boolean): string
    begin
      Result := TAtlasIdeDelivery.Report(AProject, AInfo, ALevel, AAsking);
    end;
end;

function StepFunc: TAtlasDeliveryStepFunc;
begin
  Result :=
    function(const AInfo: TAtlasDeliveryRunInfo; const ALevel: TAtlasGateLevel; ARan: Boolean): TAtlasBuildStep
    begin
      Result := TAtlasBuildPipelineSteps.Delivery(AInfo, ALevel, ARan);
    end;
end;

function AddStepProc(AEvents: TAtlasCompileEvents): TAtlasDeliveryAddStepProc;
begin
  Result :=
    procedure(const AProject: TAtlasCompileProject; const AStep: TAtlasBuildStep)
    begin
      AEvents.AddStep(AProject.FileName, AStep);
    end;
end;

/// <summary>Teilnehmer für einen der beiden Schritte, mit Schritt, Erlaubnissen und Frage.</summary>
function NewParticipant(APart: TAtlasDeliveryPart; const ASettings: TAtlasDeliveryConfigFunc;
  const AIsPascal: TFunc<string, Boolean>; AEvents: TAtlasCompileEvents): TAtlasDeliveryParticipant;
begin
  Result := TAtlasDeliveryParticipant.Create(APart, ASettings, ReadFunc(AIsPascal), ReportFunc(), nil, nil);
  Result.OnStep := StepFunc();
  Result.OnAddStep := AddStepProc(AEvents);
  Result.Grants := TAtlasPipelineGateOverride.Grants;
  Result.OnBlocked := TAtlasPipelineGateOverride.Asker();
end;

{ TAtlasPipelineDelivery }

class procedure TAtlasPipelineDelivery.Start(AEvents: TAtlasCompileEvents; const AIsPascal: TFunc<string, Boolean>);
begin
  GIsPascal := AIsPascal;
  GSdk := NewParticipant(TAtlasDeliveryPart.Sdk, SdkSettingsFunc(), AIsPascal, AEvents);
  AEvents.Add(GSdk);
  GFiles := NewParticipant(TAtlasDeliveryPart.Files, FilesSettingsFunc(), AIsPascal, AEvents);
  AEvents.Add(GFiles);
end;

class procedure TAtlasPipelineDelivery.Stop(AEvents: TAtlasCompileEvents);
begin
  if AEvents <> nil then
  begin
    // Remove gibt die Teilnehmer frei.
    AEvents.Remove(GFiles);
    AEvents.Remove(GSdk);
  end;
  GFiles := nil;
  GSdk := nil;
  GIsPascal := nil;
end;

class function TAtlasPipelineDelivery.Findings(const AProject: TAtlasCompileProject;
  out AFindings: TAtlasDeliveryFindings): Boolean;
var
  mRead: TAtlasDeliveryReadFunc;
  mPart: TAtlasDeliveryPart;
  mInput: TAtlasDeliveryInput;
  mChecks: IAtlasDeliveryChecks;
begin
  AFindings := nil;
  Result := False;
  if not Assigned(GIsPascal) then
  begin
    Exit;
  end;
  mRead := ReadFunc(GIsPascal);
  mChecks := TAtlasDeliveryChecks.Create;
  for mPart := Low(TAtlasDeliveryPart) to High(TAtlasDeliveryPart) do
  begin
    if mRead(AProject, mPart, mInput) then
    begin
      AFindings := AFindings + mChecks.Evaluate(mPart, mInput);
      Result := Result or (mPart = TAtlasDeliveryPart.Files);
    end;
  end;
end;

end.
