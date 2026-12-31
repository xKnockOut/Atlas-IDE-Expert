/// <summary>Laufendes Programm vor dem Build beenden: Teilnehmer an den Compile-Ereignissen aus Entscheidung,
/// Prozessen, Rückfrage und Debugger.</summary>
/// <remarks>
/// Laufendes Programm vor dem Build beenden (#551), Teilnehmer an den Compile-Ereignissen
/// (#527); setzt Entscheidung (Internals.Plan), Prozesse (IAtlasRunningProcesses), Rückfrage und Debugger der IDE
/// (TAtlasRunningProgramHost) zusammen.
/// Vor jedem Compile entscheidet TAtlasRunningProgram nach
/// build.stopRunningProgram, den laufenden Prozessen und den Prozessen im Debugger der IDE.
/// - Rückfrage (ask): Ja beendet und baut, Nein baut wie bisher (scheitert dann mit F2039),
///   Immer beendet und stellt die Einstellung auf always.
/// - Beenden: WM_CLOSE, nach 2 s TerminateProcess. Gelingt es nicht, bricht der Compile mit
///   Grund ab, statt erst am Ende zu scheitern.
/// - Package: Hinweis in der Gruppe Atlas des Meldungsfensters mit den Prozessen.
/// - Schritt „Laufendes Programm“ für die Schrittübersicht (#2302), wenn ein Programm lief.
/// Nur im Hauptthread (BeforeCompile der IDE).</remarks>
unit Atlas.IDE.Build.RunningProgram.Adapters.Participant;

interface

uses
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Build.RunningProgram.Contract,
  Atlas.IDE.Build.RunningProgram.Internals.Plan;

type
  /// <summary>Teilnehmer an den Compile-Ereignissen; diese übernehmen ihn.</summary>
  TAtlasRunningProgramParticipant = class(TAtlasCompileParticipant)
  private
    FProcesses: IAtlasRunningProcesses;
    FHost: TAtlasRunningProgramHost;
    /// <summary>Schritt des letzten Compiles (#2302); FHasStep = noch nicht abgeholt.</summary>
    FStep: TAtlasBuildStep;
    FHasStep: Boolean;
    /// <summary>Beendet die Prozesse aus APlan; True mit Grund, wenn einer bleibt (der Compile bricht ab).</summary>
    function Stop(const APlan: TAtlasRunningProgramPlan; out AReason: string): Boolean;
    /// <summary>Fragt und handelt nach der Antwort; True mit Grund, wenn der Compile abbricht.</summary>
    function Ask(const APlan: TAtlasRunningProgramPlan; out AReason: string): Boolean;
    /// <summary>Gilt build.stopRunningProgram für diesen Compile? Sonst gibt es nichts zu melden.</summary>
    class function Applies(const AProject: TAtlasCompileProject): Boolean; static;
    /// <summary>Merkt den Schritt AStep für die Schrittübersicht.</summary>
    procedure Note(const AStep: TAtlasBuildStep);
  public
    /// <summary>Teilnehmer mit den Prozessen AProcesses und dem Host AHost.</summary>
    constructor Create(const AProcesses: IAtlasRunningProcesses; const AHost: TAtlasRunningProgramHost);
    /// <inheritdoc/>
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
    /// <inheritdoc/>
    function StepReport(const AProject: TAtlasCompileProject; ARan: Boolean; out AStep: TAtlasBuildStep): Boolean;
      override;
    /// <summary>Gilt build.stopRunningProgram, steht es also nicht auf never?</summary>
    class function Wanted: Boolean; static;
    /// <summary>Meldet die Grenzen der Einstellung an; gehört in den Scope des Moduls.</summary>
    class function AddSettingsRule: IAtlasRegistration; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.RunningProgram.Internals.Settings,
  Atlas.IDE.Build.RunningProgram.Internals.Steps,
  Atlas.IDE.Build.RunningProgram.Internals.Texts;

/// <summary>build.stopRunningProgram auf always stellen (Antwort „Immer“).</summary>
procedure RememberAlways;
var
  mSettings: TAtlasRunningProgramValues;
begin
  mSettings := TAtlasRunningProgramSettings.Stored;
  mSettings.BuildStopRunningProgram := TAtlasRunningProgram.cModeNames[TAtlasStopRunningMode.Always];
  TAtlasRunningProgramSettings.Update(mSettings);
end;

{ TAtlasRunningProgramParticipant }

constructor TAtlasRunningProgramParticipant.Create(const AProcesses: IAtlasRunningProcesses;
  const AHost: TAtlasRunningProgramHost);
begin
  inherited Create;
  FProcesses := AProcesses;
  FHost := AHost;
end;

class function TAtlasRunningProgramParticipant.Applies(const AProject: TAtlasCompileProject): Boolean;
begin
  Result := Wanted and (Trim(AProject.OutputFile) <> '');
end;

procedure TAtlasRunningProgramParticipant.Note(const AStep: TAtlasBuildStep);
begin
  FStep := AStep;
  FHasStep := True;
end;

function TAtlasRunningProgramParticipant.StepReport(const AProject: TAtlasCompileProject; ARan: Boolean;
  out AStep: TAtlasBuildStep): Boolean;
begin
  AStep := Default(TAtlasBuildStep);
  if ARan then
  begin
    Result := FHasStep;
    AStep := FStep;
    FHasStep := False;
    Exit;
  end;
  Result := Applies(AProject);
  if Result then
  begin
    AStep := TAtlasRunningProgramSteps.NotRun;
  end;
end;

function TAtlasRunningProgramParticipant.CancelCompile(const AProject: TAtlasCompileProject;
  out AReason: string): Boolean;
var
  mMode: TAtlasStopRunningMode;
  mPlan: TAtlasRunningProgramPlan;
  mRunning: TArray<TAtlasRunningProcess>;
begin
  AReason := '';
  Result := False;
  FHasStep := False;
  if not Applies(AProject) then
  begin
    Exit;
  end;
  mMode := TAtlasRunningProgram.ModeOf(TAtlasRunningProgramSettings.Current.BuildStopRunningProgram);
  if TAtlasRunningProgram.IsPackage(AProject.OutputFile) then
  begin
    mRunning := FProcesses.LoadingModule(AProject.OutputFile);
  end
  else
  begin
    mRunning := FProcesses.Programs;
  end;
  mPlan := TAtlasRunningProgram.Plan(AProject, mMode, mRunning, FHost.Debugged(), FProcesses.OwnPid);
  case mPlan.Action of
    TAtlasRunningProgramAction.None:
      Exit;
    TAtlasRunningProgramAction.Ask:
      Result := Ask(mPlan, AReason);
    TAtlasRunningProgramAction.Stop:
      Result := Stop(mPlan, AReason);
    TAtlasRunningProgramAction.Notice:
      begin
        FHost.Message(TAtlasRunningProgramTexts.Fmt(TAtlasRunningProgramTextId.PackageLoaded,
          [mPlan.ProgramName, mPlan.ProcessNames]));
        Note(TAtlasRunningProgramSteps.Package(mPlan.ProgramName, mPlan.ProcessNames));
      end;
  end;
end;

function TAtlasRunningProgramParticipant.Stop(const APlan: TAtlasRunningProgramPlan; out AReason: string): Boolean;
var
  mProcess: TAtlasRunningProcess;
begin
  AReason := '';
  for mProcess in APlan.Processes do
  begin
    if not FProcesses.Stop(mProcess.Pid, TAtlasRunningProgram.cGraceMs) then
    begin
      AReason := TAtlasRunningProgramTexts.Fmt(TAtlasRunningProgramTextId.NotStopped, [mProcess.Name, mProcess.Pid]);
      Note(TAtlasRunningProgramSteps.NotStopped(AReason));
      Exit(True);
    end;
  end;
  Note(TAtlasRunningProgramSteps.Stopped(APlan.ProgramName));
  Result := False;
end;

function TAtlasRunningProgramParticipant.Ask(const APlan: TAtlasRunningProgramPlan; out AReason: string): Boolean;
begin
  AReason := '';
  case FHost.Ask(APlan.ProgramName, APlan.ProcessNames) of
    TAtlasRunningPromptChoice.Stop:
      Result := Stop(APlan, AReason);
    TAtlasRunningPromptChoice.Always:
      begin
        RememberAlways;
        Result := Stop(APlan, AReason);
      end;
  else
    // Nein: der Build läuft wie bisher.
    Note(TAtlasRunningProgramSteps.Kept(APlan.ProgramName));
    Result := False;
  end;
end;

class function TAtlasRunningProgramParticipant.Wanted: Boolean;
begin
  Result := TAtlasRunningProgram.ModeOf(TAtlasRunningProgramSettings.Current.BuildStopRunningProgram) <>
    TAtlasStopRunningMode.Never;
end;

class function TAtlasRunningProgramParticipant.AddSettingsRule: IAtlasRegistration;
begin
  Result := TAtlasRunningProgramSettings.AddRule;
end;

end.
