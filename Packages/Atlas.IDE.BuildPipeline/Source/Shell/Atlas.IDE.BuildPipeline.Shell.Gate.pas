/// <summary>Prüfung vor dem Kompilieren in der IDE: setzt den Teilnehmer an den Compile-Ereignissen zusammen.</summary>
/// <remarks>
/// Prüfung vor dem Kompilieren (#529) des Moduls Build-Pipeline: setzt den Teilnehmer aus den Adaptern des Features
/// (Atlas.IDE.BuildPipeline.Pipeline.Adapters.Gate), dem Hosting (….Pipeline.Hosting.Gate) und der Abfrage der
/// Begleitänderungen (….Pipeline.Providers.CoChangeServer) zusammen und reicht hinein, was nur Base kennt: laufende
/// Sitzung, Projekte der IDE, Einstellungen. Fehlende Begleitänderungen (#3921) fragt dieselbe Prüfung über denselben
/// Server ab und nennt ihm die ungespeicherten Dateien der IDE (#4320). An- und abgemeldet wird der Teilnehmer in
/// Atlas.IDE.BuildPipeline.Shell.Checks. Nur im Hauptthread.</remarks>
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
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Files.DirtyExport,
  Atlas.ToolsApi.Projects.StartOptions,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Plan,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.Plan,
  Atlas.IDE.BuildPipeline.Pipeline.Adapters.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.CoChangeServer,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Steps,
  Atlas.IDE.BuildPipeline.Shell.GateLevel,
  Atlas.IDE.BuildPipeline.Shell.GateOverride,
  Atlas.IDE.BuildPipeline.Shell.Settings,
  Atlas.Plugin.Build.PipelineSettings;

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
function GateSettings(const AProjectFile: string): TAtlasGateConfig;
var
  mSettings: TAtlasPipelineShellValues;
begin
  mSettings := TAtlasPipelineShellSettings.Current;
  Result.TimeoutMs := mSettings.BuildGateTimeoutMs;
  Result.Level := TAtlasPipelineGateLevel.Of_(AProjectFile, TAtlasBuildPipelineSettings.GateOf(mSettings.BuildGate));
  Result.OverrideOffered := mSettings.BuildGateOverride;
  Result.CoChange := mSettings.BuildGateCoChange;
end;

/// <summary>GateSettings als Methodenreferenz.</summary>
function GateSettingsFunc: TAtlasGateConfigFunc;
begin
  Result :=
    function(const AProject: TAtlasCompileProject): TAtlasGateConfig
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

/// <summary>Fragt die laufende Sitzung nach fehlenden Begleitänderungen (#3921).</summary>
function CoChangeQuery: TAtlasGateCoChangeFunc;
var
  mServer: IAtlasCoChangeServer;
begin
  mServer := TAtlasCoChangeServer.Create(TAtlasIdeHost.RunningSession);
  Result :=
    function(const AProject: TAtlasCompileProject; ATimeoutMs: Integer; out AAnswer: TAtlasGateCoChangeAnswer): Boolean
    begin
      Result := mServer.Query(AProject.FileName, TAtlasDirtyExport.ModifiedFiles, ATimeoutMs, AAnswer);
    end;
end;

/// <summary>Schreibt fehlende Begleitänderungen in die Meldungsansicht.</summary>
function CoChangeReport: TAtlasGateCoChangeReport;
begin
  Result :=
    procedure(const AProject: TAtlasCompileProject; const AAnswer: TAtlasGateCoChangeAnswer)
    begin
      TAtlasIdeBuildGate.ReportCoChange(AProject, AAnswer);
    end;
end;

{ TAtlasPipelineGate }

class function TAtlasPipelineGate.PascalFiles: TFunc<string, Boolean>;
var
  mPlan: IAtlasBuildPipelinePlan;
begin
  mPlan := TAtlasBuildPipelinePlan.Create;
  Result :=
    function(AFileName: string): Boolean
    begin
      Result := mPlan.IsPascalFile(AFileName);
    end;
end;

class function TAtlasPipelineGate.NewParticipant: TAtlasCompileParticipant;
var
  mGate: TAtlasBuildGateParticipant;
begin
  mGate := TAtlasBuildGateParticipant.Create(GateSettingsFunc(), GateUnits(), GateCheck(), GateReport(), nil);
  mGate.OnStep := GateStep();
  mGate.UseCoChange(CoChangeQuery(), CoChangeReport());
  mGate.Grants := TAtlasPipelineGateOverride.Grants;
  mGate.OnBlocked := TAtlasPipelineGateOverride.Asker();
  Result := mGate;
end;

end.
