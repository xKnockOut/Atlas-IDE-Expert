/// <summary>Ein Lauf eines Konsolenprogramms im Fenster „Atlas: Konsolenausgabe“.</summary>
/// <remarks>
/// Ein Lauf (#581) gehört zu einem gestarteten Programm: Prozess (IAtlasConsoleProcess), Anhängen des Debuggers der
/// IDE, Zustand, Fundstellen relativ zu seinen Ordnern. Mit Debugger startet das Programm angehalten; der erste Thread
/// läuft weiter, sobald die IDE den Prozess führt, spätestens nach cAttachTimeoutMs. Das Fenster und den Takt hält
/// Atlas.IDE.Debugger.Debug.Hosting.ConsoleCapture. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ConsoleRun;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.IDE.Debugger.Debug.Contract.Console,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Ein Lauf eines Konsolenprogramms: starten, Debugger anhängen und abwarten, Ausgabe in den Puffer,
  /// Eingabe, Beenden; nach dem Ende bleiben Name, Exit-Code und Ordner für Zustand und Fundstellen.</summary>
  TAtlasIdeConsoleRun = class
  private
    FDebug: TAtlasDebugContext;
  public const
    cAttachTimeoutMs = 10000;
  private type
    {$SCOPEDENUMS ON}
    TPhase = (Idle, Attaching, Running, Ended);
    {$SCOPEDENUMS OFF}
  private
    FBuffer: IAtlasConsoleBuffer;
    FMessage: TProc<string>;
    FProcess: IAtlasConsoleProcess;
    FPhase: TPhase;
    FName: string;
    FPid: Cardinal;
    FDebugger: Boolean;
    FExitCode: Cardinal;
    FAttachAt: UInt64;
    FWorkingDir: string;
    FProjectDir: string;
    /// <summary>Gibt AText an die Meldungsausgabe.</summary>
    procedure Say(const AText: string);
    /// <summary>Hängt den Debugger der IDE an den gestarteten Prozess.</summary>
    procedure Attach;
    /// <summary>True, wenn sich der Zustand geändert hat.</summary>
    function CheckAttach: Boolean;
    /// <summary>Prozess der IDE zum gestarteten Programm; nil ohne.</summary>
    function IdeProcess: IOTAProcess;
    /// <summary>Ist der Debugger angehängt (Prozess läuft oder hält)?</summary>
    function IdeReady: Boolean;
    /// <summary>Programm beendet mit AExitCode: Puffer abschließen, verlorene Zeilen melden.</summary>
    procedure Finish(AExitCode: Cardinal);
  public
    /// <summary>ABuffer gehört dem Aufrufer; AMessage schreibt in die Meldungsansicht.</summary>
    constructor Create(ADebug: TAtlasDebugContext; ABuffer: IAtlasConsoleBuffer; const AMessage: TProc<string>);
    /// <summary>Beendet den Lesethread; das Programm läuft weiter.</summary>
    destructor Destroy; override;
    /// <summary>Programm von AProject mit seinen Startoptionen starten, mit ADebug angehalten und mit Debugger.
    /// </summary>
    function Start(const AProject: IOTAProject; ADebug: Boolean): Boolean;
    /// <summary>Anhängen abwarten, Ausgabe abholen, Ende erkennen; True, wenn das Fenster neu zeichnen soll.
    /// </summary>
    function Tick: Boolean;
    /// <summary>Läuft das Programm noch?</summary>
    function Running: Boolean;
    /// <summary>Läuft das Programm frei (nicht mehr angehalten bis zum Anhängen des Debuggers)?</summary>
    function Resumed: Boolean;
    /// <summary>Zustandszeile; ARunning, solange das Programm Eingaben nimmt.</summary>
    function StateText(out ARunning: Boolean): string;
    /// <summary>Schickt AText als Eingabe an das Programm und zeigt sie im Puffer.</summary>
    procedure Send(const AText: string);
    /// <summary>Schließt die Eingabe des Programms.</summary>
    procedure CloseInput;
    /// <summary>Im Debugger über die IDE beenden, damit ihre Sitzung sauber endet.</summary>
    procedure Stop;
    /// <summary>Datei einer Fundstelle: wie angegeben, sonst im Arbeitsordner, sonst im Projektordner.</summary>
    function ResolveFile(const AFileName: string): string;
    /// <summary>Startoptionen von AProject (Parameter, Arbeitsordner, Host, Umgebung); leer, wenn sie fehlen.</summary>
    class function OptionsOf(ADebug: TAtlasDebugContext; const AProject: IOTAProject): TAtlasStartOptions; static;
    /// <summary>Ausgabedatei von AProject; leer ohne.</summary>
    class function TargetOf(const AProject: IOTAProject): string; static;
    /// <summary>Name des Programms.</summary>
    property Name: string read FName;
  end;

implementation

uses
  System.Classes,
  Winapi.Windows,
  Atlas.Plugin.Calls.Optional,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.IDE.Debugger.Debug.Hosting.ConsoleTexts;

/// <summary>Zeit in Millisekunden zum Messen von Abständen.</summary>
function NowMs: UInt64;
begin
  Result := TThread.GetTickCount64;
end;

{ TAtlasIdeConsoleRun }

constructor TAtlasIdeConsoleRun.Create(ADebug: TAtlasDebugContext; ABuffer: IAtlasConsoleBuffer;
  const AMessage: TProc<string>);
begin
  FDebug := ADebug;
  inherited Create;
  FBuffer := ABuffer;
  FMessage := AMessage;
end;

destructor TAtlasIdeConsoleRun.Destroy;
begin
  FProcess := nil;
  FMessage := nil;
  inherited Destroy;
end;

procedure TAtlasIdeConsoleRun.Say(const AText: string);
begin
  TAtlasCalls.Send(FMessage, AText);
end;

function TAtlasIdeConsoleRun.Running: Boolean;
begin
  Result := FProcess <> nil;
end;

function TAtlasIdeConsoleRun.Resumed: Boolean;
begin
  Result := (FProcess <> nil) and (FPhase = TPhase.Running);
end;

function TAtlasIdeConsoleRun.Start(const AProject: IOTAProject; ADebug: Boolean): Boolean;
var
  mOptions: TAtlasStartOptions;
  mStart: TAtlasConsoleStart;
  mError: Cardinal;
  mNote: TAtlasConsoleTextId;
begin
  mOptions := OptionsOf(FDebug, AProject);
  mStart := Default(TAtlasConsoleStart);
  mStart.Exe := TargetOf(AProject);
  mStart.Arguments := mOptions.Parameters;
  mStart.WorkingDir := mOptions.WorkingDir;
  mStart.Environment := mOptions.Environment;
  mStart.Suspended := ADebug;
  FName := ExtractFileName(mStart.Exe);
  FDebugger := ADebug;
  FProjectDir := ExtractFileDir(AProject.FileName);
  FWorkingDir := mStart.WorkingDir;
  if FWorkingDir = '' then
  begin
    FWorkingDir := ExtractFileDir(mStart.Exe);
  end;
  mNote := TAtlasConsoleTextId.NoteStarted;
  if ADebug then
  begin
    mNote := TAtlasConsoleTextId.NoteStartedDebug;
  end;
  FBuffer.AddNote(TAtlasConsoleStrings.Fmt(mNote, [FName, mStart.Arguments]));
  FProcess := nil;
  FProcess := FDebug.RunLogic.Console.NewProcess(Integer(GetACP));
  Result := FProcess.Start(mStart, mError);
  if not Result then
  begin
    FProcess := nil;
    FPhase := TPhase.Idle;
    Say(TAtlasConsoleStrings.Fmt(TAtlasConsoleTextId.StartFailed, [FName, mError]));
    Exit;
  end;
  FPid := FProcess.Pid;
  FPhase := TPhase.Running;
  if ADebug then
  begin
    Attach;
  end;
end;

procedure TAtlasIdeConsoleRun.Attach;
var
  mServices: IOTADebuggerServices;
begin
  mServices := TAtlasIdeDebugger.Services;
  FAttachAt := NowMs;
  FPhase := TPhase.Attaching;
  try
    if mServices = nil then
    begin
      Abort;
    end;
    // In Delphi 13 nur die Form mit PauseAfterAttach und DetachOnReset: kein Halt, Strg+F2 beendet das Programm.
    mServices.AttachProcess(Integer(FPid), False, False);
    FDebug.Host.Log(Format('Console capture: AttachProcess(%d) returned after %d ms',
      [FPid, NowMs - FAttachAt]));
  except
    on E: Exception do
    begin
      // Ohne Debugger weiterlaufen lassen statt das Programm angehalten stehen zu lassen.
      FDebug.Host.Log(Format('Console capture: AttachProcess(%d) failed: %s', [FPid, E.ClassName]));
      Say(TAtlasConsoleStrings.Fmt(TAtlasConsoleTextId.AttachFailed, [FName, FPid]));
      FProcess.ResumeMain;
      FPhase := TPhase.Running;
    end;
  end;
end;

function TAtlasIdeConsoleRun.IdeProcess: IOTAProcess;
var
  mServices: IOTADebuggerServices;
  mIndex: Integer;
begin
  Result := nil;
  mServices := TAtlasIdeDebugger.Services;
  if (mServices = nil) or (FPid = 0) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ProcessCount - 1 do
  begin
    if mServices.Processes[mIndex].ProcessId = FPid then
    begin
      Result := mServices.Processes[mIndex];
      Exit;
    end;
  end;
end;

function TAtlasIdeConsoleRun.IdeReady: Boolean;
var
  mProcess: IOTAProcess;
begin
  mProcess := IdeProcess;
  Result := (mProcess <> nil) and (mProcess.ProcessState in [psRunning, psStopped]);
end;

function TAtlasIdeConsoleRun.CheckAttach: Boolean;
var
  mFacts: TAtlasConsoleAttachFacts;
  mWaited: UInt64;
begin
  mWaited := NowMs - FAttachAt;
  mFacts := Default(TAtlasConsoleAttachFacts);
  mFacts.ElapsedMs := mWaited;
  mFacts.TimeoutMs := cAttachTimeoutMs;
  mFacts.IdeReady := IdeReady;
  mFacts.Alive := FProcess.Alive;
  Result := True;
  case FDebug.RunLogic.Console.AttachNext(mFacts) of
    TAtlasConsoleAttachStep.Resume:
      begin
        FProcess.ResumeMain;
        FPhase := TPhase.Running;
        FDebug.Host.Log(Format('Console capture: debugger ready for %d after %d ms, resumed',
          [FPid, mWaited]));
      end;
    TAtlasConsoleAttachStep.ResumeLate:
      begin
        FProcess.ResumeMain;
        FPhase := TPhase.Running;
        FDebug.Host.Log(Format('Console capture: debugger not ready for %d after %d ms, resumed anyway',
          [FPid, mWaited]));
        Say(TAtlasConsoleStrings.Fmt(TAtlasConsoleTextId.AttachLate, [FName, FPid, mWaited]));
      end;
    TAtlasConsoleAttachStep.Gone:
      begin
        FPhase := TPhase.Running;
        Say(TAtlasConsoleStrings.Fmt(TAtlasConsoleTextId.AttachGone, [FName, FPid]));
      end;
  else
    Result := False;
  end;
end;

procedure TAtlasIdeConsoleRun.Finish(AExitCode: Cardinal);
begin
  FProcess := nil;
  FExitCode := AExitCode;
  FPhase := TPhase.Ended;
  FBuffer.Finish;
  if FBuffer.Dropped > 0 then
  begin
    FBuffer.AddNote(TAtlasConsoleStrings.Fmt(TAtlasConsoleTextId.NoteDropped, [FBuffer.Dropped]));
  end;
  FBuffer.AddNote(TAtlasConsoleStrings.Fmt(TAtlasConsoleTextId.NoteEnded,
    [FDebug.RunLogic.Console.ExitCodeText(AExitCode)]));
end;

function TAtlasIdeConsoleRun.Tick: Boolean;
var
  mChunk: TAtlasConsoleChunk;
  mExitCode: Cardinal;
begin
  Result := False;
  if FProcess = nil then
  begin
    Exit;
  end;
  if FPhase = TPhase.Attaching then
  begin
    Result := CheckAttach;
  end;
  for mChunk in FProcess.TakeChunks do
  begin
    FBuffer.Add(mChunk.Stream, mChunk.Data, Length(mChunk.Data));
    Result := True;
  end;
  if FProcess.Ended(mExitCode) then
  begin
    Finish(mExitCode);
    Result := True;
  end;
end;

function TAtlasIdeConsoleRun.StateText(out ARunning: Boolean): string;
begin
  ARunning := FProcess <> nil;
  case FPhase of
    TPhase.Attaching:
      Result := TAtlasConsoleStrings.Fmt(TAtlasConsoleTextId.StateAttaching, [FName, FPid]);
    TPhase.Running:
      Result := TAtlasConsoleStrings.Fmt(TAtlasConsoleTextId.StateRunning, [FName, FPid]);
    TPhase.Ended:
      Result := TAtlasConsoleStrings.Fmt(TAtlasConsoleTextId.StateEnded,
        [FName, FDebug.RunLogic.Console.ExitCodeText(FExitCode)]);
  else
    Result := TAtlasConsoleStrings.Text(TAtlasConsoleTextId.StateIdle);
  end;
end;

procedure TAtlasIdeConsoleRun.Send(const AText: string);
begin
  if FProcess <> nil then
  begin
    FBuffer.AddInput(AText);
    FProcess.Send(AText);
  end;
end;

procedure TAtlasIdeConsoleRun.CloseInput;
begin
  if FProcess <> nil then
  begin
    FProcess.CloseInput;
    FBuffer.AddNote(TAtlasConsoleStrings.Text(TAtlasConsoleTextId.InputClosed));
  end;
end;

procedure TAtlasIdeConsoleRun.Stop;
var
  mProcess: IOTAProcess;
begin
  if FProcess = nil then
  begin
    Exit;
  end;
  mProcess := nil;
  if FDebugger then
  begin
    mProcess := IdeProcess;
  end;
  if mProcess <> nil then
  begin
    mProcess.Terminate;
  end
  else
  begin
    FProcess.Terminate;
  end;
end;

function TAtlasIdeConsoleRun.ResolveFile(const AFileName: string): string;
begin
  Result := FDebug.RunLogic.Console.ResolveFile(AFileName, TArray<string>.Create(FWorkingDir, FProjectDir));
end;

class function TAtlasIdeConsoleRun.OptionsOf(ADebug: TAtlasDebugContext;
  const AProject: IOTAProject): TAtlasStartOptions;
begin
  Result := Default(TAtlasStartOptions);
  if AProject <> nil then
  begin
    ADebug.Host.ReadStartOptions(AProject, Result);
  end;
end;

class function TAtlasIdeConsoleRun.TargetOf(const AProject: IOTAProject): string;
begin
  Result := '';
  if (AProject <> nil) and (AProject.ProjectOptions <> nil) then
  begin
    Result := AProject.ProjectOptions.TargetName;
  end;
end;

end.
