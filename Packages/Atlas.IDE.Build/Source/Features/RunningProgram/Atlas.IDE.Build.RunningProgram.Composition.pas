/// <summary>Laufendes Programm vor dem Build beenden: Teilnehmer an den Compile-Ereignissen aus Entscheidung,
/// Prozessen, Rückfrage und Debugger.</summary>
/// <remarks>
/// Laufendes Programm vor dem Build beenden (#551), Teilnehmer an den Compile-Ereignissen
/// (#527); setzt Entscheidung (Plan), Prozesse (Processes), Rückfrage und Debugger der IDE (Hosting) zusammen.
/// Vor jedem Compile entscheidet TAtlasRunningProgram nach
/// build.stopRunningProgram, den laufenden Prozessen und den Prozessen im Debugger der IDE.
/// - Rückfrage (ask): Ja beendet und baut, Nein baut wie bisher (scheitert dann mit F2039),
///   Immer beendet und stellt die Einstellung auf always.
/// - Beenden: WM_CLOSE, nach 2 s TerminateProcess. Gelingt es nicht, bricht der Compile mit
///   Grund ab, statt erst am Ende zu scheitern.
/// - Package: Hinweis in der Gruppe Atlas des Meldungsfensters mit den Prozessen.
/// - Schritt „Laufendes Programm“ für die Schrittübersicht (#2302), wenn ein Programm lief.
/// Nur im Hauptthread (BeforeCompile der IDE).</remarks>
unit Atlas.IDE.Build.RunningProgram.Composition;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events;

type
  TAtlasIdeRunningProgram = class
  public
    /// <summary>Neuer Teilnehmer; die Compile-Ereignisse übernehmen ihn. AMessage schreibt eine Zeile in die
    /// Meldungsansicht (Gruppe Atlas).</summary>
    class function CreateParticipant(const AMessage: TProc<string>): TAtlasCompileParticipant; static;
    /// <summary>Gilt build.stopRunningProgram, steht es also nicht auf never?</summary>
    class function Wanted: Boolean; static;
  end;

implementation

uses
  Atlas.IDE.Build.RunningProgram.Plan,
  Atlas.IDE.Build.RunningProgram.Processes,
  Atlas.IDE.Build.RunningProgram.Hosting.Debugger,
  Atlas.IDE.Build.RunningProgram.Hosting.Prompt,
  Atlas.IDE.Build.RunningProgram.Hosting.Steps,
  Atlas.IDE.Build.RunningProgram.Hosting.Texts,
  Atlas.IDE.Build.RunningProgram.Settings;

type
  TParticipant = class(TAtlasCompileParticipant)
  private
    FMessage: TProc<string>;
    /// <summary>Schritt des letzten Compiles (#2302); FHasStep = noch nicht abgeholt.</summary>
    FStep: TAtlasBuildStep;
    FHasStep: Boolean;
    function Stop(const APlan: TAtlasRunningProgramPlan; out AReason: string): Boolean;
    function Ask(const APlan: TAtlasRunningProgramPlan; out AReason: string): Boolean;
    /// <summary>Gilt build.stopRunningProgram für diesen Compile? Sonst gibt es nichts zu melden.</summary>
    class function Applies(const AProject: TAtlasCompileProject): Boolean; static;
    procedure Note(const AStep: TAtlasBuildStep);
  public
    constructor Create(const AMessage: TProc<string>);
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
    function StepReport(const AProject: TAtlasCompileProject; ARan: Boolean; out AStep: TAtlasBuildStep): Boolean;
      override;
  end;

/// <summary>build.stopRunningProgram auf always stellen (Antwort „Immer“).</summary>
procedure RememberAlways;
var
  mSettings: TAtlasRunningProgramValues;
begin
  mSettings := TAtlasRunningProgramSettings.Stored;
  mSettings.BuildStopRunningProgram := TAtlasRunningProgram.cModeNames[TAtlasStopRunningMode.Always];
  TAtlasRunningProgramSettings.Update(mSettings);
end;

{ TParticipant }

constructor TParticipant.Create(const AMessage: TProc<string>);
begin
  inherited Create;
  FMessage := AMessage;
end;

class function TParticipant.Applies(const AProject: TAtlasCompileProject): Boolean;
begin
  Result := TAtlasIdeRunningProgram.Wanted and (Trim(AProject.OutputFile) <> '');
end;

procedure TParticipant.Note(const AStep: TAtlasBuildStep);
begin
  FStep := AStep;
  FHasStep := True;
end;

function TParticipant.StepReport(const AProject: TAtlasCompileProject; ARan: Boolean;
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

function TParticipant.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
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
    mRunning := TAtlasIdeRunningProcesses.LoadingModule(AProject.OutputFile);
  end
  else
  begin
    mRunning := TAtlasIdeRunningProcesses.Programs;
  end;
  mPlan := TAtlasRunningProgram.Plan(AProject, mMode, mRunning, TAtlasIdeDebuggedProcesses.Pids,
    TAtlasIdeRunningProcesses.OwnPid);
  case mPlan.Action of
    TAtlasRunningProgramAction.None:
      Exit;
    TAtlasRunningProgramAction.Ask:
      Result := Ask(mPlan, AReason);
    TAtlasRunningProgramAction.Stop:
      Result := Stop(mPlan, AReason);
    TAtlasRunningProgramAction.Notice:
      begin
        FMessage(TAtlasRunningProgramTexts.Fmt(TAtlasRunningProgramTextId.PackageLoaded,
          [mPlan.ProgramName, mPlan.ProcessNames]));
        Note(TAtlasRunningProgramSteps.Package(mPlan.ProgramName, mPlan.ProcessNames));
      end;
  end;
end;

function TParticipant.Stop(const APlan: TAtlasRunningProgramPlan; out AReason: string): Boolean;
var
  mProcess: TAtlasRunningProcess;
begin
  AReason := '';
  for mProcess in APlan.Processes do
  begin
    if not TAtlasIdeRunningProcesses.Stop(mProcess.Pid, TAtlasRunningProgram.cGraceMs) then
    begin
      AReason := TAtlasRunningProgramTexts.Fmt(TAtlasRunningProgramTextId.NotStopped, [mProcess.Name, mProcess.Pid]);
      Note(TAtlasRunningProgramSteps.NotStopped(AReason));
      Exit(True);
    end;
  end;
  Note(TAtlasRunningProgramSteps.Stopped(APlan.ProgramName));
  Result := False;
end;

function TParticipant.Ask(const APlan: TAtlasRunningProgramPlan; out AReason: string): Boolean;
begin
  AReason := '';
  case TAtlasRunningPrompt.Ask(APlan.ProgramName, APlan.ProcessNames) of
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

{ TAtlasIdeRunningProgram }

class function TAtlasIdeRunningProgram.CreateParticipant(const AMessage: TProc<string>): TAtlasCompileParticipant;
begin
  Result := TParticipant.Create(AMessage);
end;

class function TAtlasIdeRunningProgram.Wanted: Boolean;
begin
  Result := TAtlasRunningProgram.ModeOf(TAtlasRunningProgramSettings.Current.BuildStopRunningProgram) <>
    TAtlasStopRunningMode.Never;
end;

end.
