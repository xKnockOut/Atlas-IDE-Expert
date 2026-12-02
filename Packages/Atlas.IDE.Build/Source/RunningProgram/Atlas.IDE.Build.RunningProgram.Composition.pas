unit Atlas.IDE.Build.RunningProgram.Composition;

// Laufendes Programm vor dem Build beenden (#551), Teilnehmer an den Compile-Ereignissen
// (#527); setzt Entscheidung (Plan), Prozesse (Processes), Rückfrage und Debugger der IDE (Hosting) zusammen.
// Vor jedem Compile entscheidet TAtlasRunningProgram nach
// build.stopRunningProgram, den laufenden Prozessen und den Prozessen im Debugger der IDE.
// - Rückfrage (ask): Ja beendet und baut, Nein baut wie bisher (scheitert dann mit F2039),
//   Immer beendet und stellt die Einstellung auf always.
// - Beenden: WM_CLOSE, nach 2 s TerminateProcess. Gelingt es nicht, bricht der Compile mit
//   Grund ab, statt erst am Ende zu scheitern.
// - Package: Hinweis in der Gruppe Atlas des Meldungsfensters mit den Prozessen.
// Nur im Hauptthread (BeforeCompile der IDE).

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
  end;

implementation

uses
  Atlas.IDE.Build.RunningProgram.Plan,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Build.RunningProgram.Processes,
  Atlas.IDE.Build.RunningProgram.Hosting.Debugger,
  Atlas.IDE.Build.RunningProgram.Hosting.Prompt,
  Atlas.IDE.Build.RunningProgram.Hosting.Texts;

type
  TParticipant = class(TAtlasCompileParticipant)
  private
    FMessage: TProc<string>;
    class function Stop(const APlan: TAtlasRunningProgramPlan; out AReason: string): Boolean; static;
    class function Ask(const APlan: TAtlasRunningProgramPlan; out AReason: string): Boolean; static;
  public
    constructor Create(const AMessage: TProc<string>);
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
  end;

/// <summary>build.stopRunningProgram auf always stellen (Antwort „Immer“).</summary>
procedure RememberAlways;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Stored;
  mSettings.BuildStopRunningProgram := TAtlasRunningProgram.cModeNames[TAtlasStopRunningMode.Always];
  TAtlasSettings.Update(mSettings);
end;

{ TParticipant }

constructor TParticipant.Create(const AMessage: TProc<string>);
begin
  inherited Create;
  FMessage := AMessage;
end;

function TParticipant.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
var
  mMode: TAtlasStopRunningMode;
  mPlan: TAtlasRunningProgramPlan;
  mRunning: TArray<TAtlasRunningProcess>;
begin
  AReason := '';
  Result := False;
  mMode := TAtlasRunningProgram.ModeOf(TAtlasSettings.Current.BuildStopRunningProgram);
  if (mMode = TAtlasStopRunningMode.Never) or (Trim(AProject.OutputFile) = '') then
  begin
    Exit;
  end;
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
      FMessage(TAtlasRunningProgramTexts.Fmt(TAtlasRunningProgramTextId.PackageLoaded,
        [mPlan.ProgramName, mPlan.ProcessNames]));
  end;
end;

class function TParticipant.Stop(const APlan: TAtlasRunningProgramPlan; out AReason: string): Boolean;
var
  mProcess: TAtlasRunningProcess;
begin
  AReason := '';
  for mProcess in APlan.Processes do
  begin
    if not TAtlasIdeRunningProcesses.Stop(mProcess.Pid, TAtlasRunningProgram.cGraceMs) then
    begin
      AReason := TAtlasRunningProgramTexts.Fmt(TAtlasRunningProgramTextId.NotStopped, [mProcess.Name, mProcess.Pid]);
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TParticipant.Ask(const APlan: TAtlasRunningProgramPlan; out AReason: string): Boolean;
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
    Result := False;
  end;
end;

{ TAtlasIdeRunningProgram }

class function TAtlasIdeRunningProgram.CreateParticipant(const AMessage: TProc<string>): TAtlasCompileParticipant;
begin
  Result := TParticipant.Create(AMessage);
end;

end.
