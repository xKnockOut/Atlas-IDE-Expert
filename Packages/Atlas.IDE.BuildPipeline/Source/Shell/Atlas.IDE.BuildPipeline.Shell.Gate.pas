/// <summary>Prüfung vor dem Kompilieren in der IDE: setzt den Teilnehmer an den Compile-Ereignissen zusammen.</summary>
/// <remarks>
/// Prüfung vor dem Kompilieren (#529) des Moduls Build-Pipeline: setzt den Teilnehmer aus der Root des Features
/// (Atlas.IDE.BuildPipeline.Pipeline.Gate, .CoChange) und dem Hosting (….Pipeline.Hosting.Gate, .CoChangeServer)
/// zusammen und reicht hinein, was nur Base kennt: laufende Sitzung, Projekte der IDE, Einstellungen. Fehlende
/// Begleitänderungen (#3921) fragt dieselbe Prüfung über denselben Server mit der Restzeit ihres Zeitlimits ab. An- und
/// abgemeldet wird der Teilnehmer in Atlas.IDE.BuildPipeline.Shell.Checks. Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Shell.Gate;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events;

type
  /// <summary>Setzt den Teilnehmer der Prüfung vor dem Compile aus den Diensten der IDE zusammen.</summary>
  TAtlasPipelineGate = class
  public
    /// <summary>Neuer Teilnehmer der Prüfung; gehört dem Aufrufer (bzw. den Compile-Ereignissen, an denen er ihn
    /// anmeldet). Erst nach TAtlasPipelineGateOverride.Start aufrufen.</summary>
    class function NewParticipant: TAtlasCompileParticipant; static;
    /// <summary>Zählt die Prüfung die Datei als Quelltext?</summary>
    class function PascalFiles: TFunc<string, Boolean>; static;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Platform.StartOptions,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Plan,
  Atlas.IDE.BuildPipeline.Pipeline.CoChange,
  Atlas.IDE.BuildPipeline.Pipeline.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.CoChangeServer,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Steps,
  Atlas.IDE.BuildPipeline.Shell.GateLevel,
  Atlas.IDE.BuildPipeline.Shell.GateOverride;

/// <summary>Zeile der Prüfung für die Zusammenfassung der Build-Schritte.</summary>
function GateStep: TAtlasGateStepFunc;
begin
  Result :=
    function(const AInfo: TAtlasGateRunInfo; const ALevel: TAtlasGateLevel; ARan: Boolean): TAtlasBuildStep
    begin
      Result := TAtlasBuildPipelineSteps.Gate(AInfo, ALevel, ARan);
    end;
end;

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
    .WithOverride(mSettings.BuildGateOverride).WithCoChange(mSettings.BuildGateCoChange);
end;

/// <summary>GateSettings als Methodenreferenz.</summary>
function GateSettingsFunc: TAtlasGateSettingsFunc;
begin
  Result :=
    function(const AProject: TAtlasCompileProject): TAtlasGateSettings
    begin
      Result := GateSettings(AProject.FileName);
    end;
end;

/// <summary>Geänderte Units des Projekts aus der IDE; ohne laufenden Server keine.</summary>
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
          AProject.OutputFile, TAtlasPipelineGate.PascalFiles(), AUnits, AOutputTime);
      except
        // Nicht lesbar: keine Prüfung, der Compile läuft (#493).
        on E: Exception do
          TAtlasGuard.Report(TAtlasFeature.Build, E);
      end;
    end;
end;

/// <summary>Prüft eine Unit über den laufenden Server.</summary>
function GateCheck: TAtlasGateCheckFunc;
begin
  Result :=
    function(const AFileName: string; ATimeoutMs: Integer; out AProblems: TArray<TAtlasProblem>): Boolean
    begin
      Result := TAtlasIdeBuildGate.CheckUnit(TAtlasIdeHost.RunningSession, AFileName, ATimeoutMs, AProblems);
    end;
end;

/// <summary>Schreibt das Ergebnis der Prüfung in die Meldungsansicht.</summary>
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

/// <summary>Prüfung der Begleitänderungen über die laufende Sitzung (#3921); gehört dem Aufrufer.</summary>
function GateCoChange: TAtlasGateCoChange;
begin
  Result := TAtlasGateCoChange.Create(
    function(const AProject: TAtlasCompileProject; ATimeoutMs: Integer; out AAnswer: TAtlasGateCoChangeAnswer): Boolean
    begin
      Result := TAtlasIdeCoChangeServer.Query(TAtlasIdeHost.RunningSession, AProject.FileName, ATimeoutMs, AAnswer);
    end,
    procedure(const AProject: TAtlasCompileProject; const AAnswer: TAtlasGateCoChangeAnswer)
    begin
      TAtlasIdeBuildGate.ReportCoChange(AProject, AAnswer);
    end);
end;

{ TAtlasPipelineGate }

class function TAtlasPipelineGate.PascalFiles: TFunc<string, Boolean>;
begin
  Result :=
    function(AFileName: string): Boolean
    begin
      Result := TAtlasBuildPipelinePlan.IsPascalFile(AFileName);
    end;
end;

class function TAtlasPipelineGate.NewParticipant: TAtlasCompileParticipant;
var
  mGate: TAtlasBuildGateParticipant;
begin
  mGate := TAtlasBuildGateParticipant.Create(GateSettingsFunc(), GateUnits(), GateCheck(), GateReport(), nil);
  mGate.OnStep := GateStep();
  mGate.CoChange := GateCoChange();
  mGate.Grants := TAtlasPipelineGateOverride.Grants;
  mGate.OnBlocked := TAtlasPipelineGateOverride.Asker();
  Result := mGate;
end;

end.
