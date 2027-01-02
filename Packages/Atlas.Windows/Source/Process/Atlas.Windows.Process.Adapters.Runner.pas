/// <summary>Startet den Compiler unter Windows unsichtbar und liest stdout und stderr zeilenweise über eine Pipe
/// (#40).</summary>
/// <remarks>
/// Der Server spricht über die eigenen Standardkanäle mit dem Editor; der Kindprozess bekommt deshalb keine Eingabe
/// und schreibt nur in die Pipe. Die Ausgabe von dcc32/dcc64 ist im ANSI-Zeichensatz des Systems kodiert, die des
/// eigenen Servers in UTF-8 (Utf8Output), die von cmd, MSBuild und PowerShell in der OEM-Codepage ihrer Konsole
/// (ConsoleOutput). Cancel beendet laufende Prozesse per TerminateProcess: Damit schließt sich
/// das Schreibende der Pipe, ReadFile endet, und Run löst EProcessCancelled aus. Startet der Prozess selbst weitere,
/// hielten diese die Pipe offen und liefen weiter: Mit WholeTree läuft er deshalb in einem Job, und Cancel beendet den
/// ganzen Job. Endet der Prozess von selbst, beendet ein Wächter (TProcessEndWatch) den Job: Was er zurückließ, hält
/// das Lesen dann nicht mehr auf, und was er schrieb, steht noch in der Pipe.</remarks>
unit Atlas.Windows.Process.Adapters.Runner;

interface

uses
  System.SysUtils,
  Atlas.Common.Process.Contract,
  Atlas.Common.Process.Runs,
  Atlas.WinBase.Process.Job;

type
  /// <summary>Laufender Prozess eines Läufers.</summary>
  TRunningProcess = record
    Handle: THandle;
    /// <summary>Job des Prozesses bei WholeTree; nil = nur der Prozess selbst.</summary>
    Job: TAtlasProcessJob;
    /// <summary>Beendet den Prozess, mit Job auch alles, was er gestartet hat.</summary>
    procedure Stop;
  end;

  TProcessRunner = class(TInterfacedObject, IProcessRunner)
  private
    /// <summary>Laufende Prozesse für Cancel.</summary>
    FProcesses: TProcessList<TRunningProcess>;
    /// <summary>Verfolgt den gestarteten Prozess AProcess für Cancel, liest seine Ausgabe aus AReadPipe und
    /// liefert den Exit-Code; EProcessCancelled nach Cancel.</summary>
    function Supervise(const ARequest: TProcessRequest; AReadPipe: THandle; const AProcess: TRunningProcess;
      const AOnLine: TProcessLineEvent): Integer;
    /// <summary>Startet und überwacht den Prozess, in AJob, wenn gesetzt.</summary>
    function RunIn(const ARequest: TProcessRequest; AJob: TAtlasProcessJob;
      const AOnLine: TProcessLineEvent): Integer;
  public
    /// <summary>Läufer ohne laufende Prozesse, noch nicht abgebrochen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    function Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
    /// <inheritdoc/>
    procedure Cancel;
  end;

implementation

uses
  System.Classes,
  System.SyncObjs,
  Winapi.Windows,
  Atlas.WinBase.Process,
  Atlas.Text.CommandLine;

const
  /// <summary>Exit-Code der Prozesse, die Cancel oder der Wächter beendet.</summary>
  cCancelledExitCode = 1;
  /// <summary>BELOW_NORMAL_PRIORITY_CLASS aus WinBase.h: hinter allem, was der Benutzer gerade tut.</summary>
  cBelowNormalPriority = $00004000;

type
  /// <summary>Wächter eines Laufs mit WholeTree: Endet der Prozess, beendet er den Job und damit alles, was der Prozess
  /// zurückließ. ReadFile liefert danach noch, was in der Pipe steht, und dann ihr Ende.</summary>
  /// <remarks>Er wartet auf Prozess und Stoppereignis zugleich: Wer ihn freigibt, wartet nie auf den Prozess, auch
  /// nicht nach einer Ausnahme beim Lesen. Nahm der Job den Prozess nicht auf, bewirkt der Wächter nichts, und der Lauf
  /// endet wie ohne WholeTree mit der Ausgabe.</remarks>
  TProcessEndWatch = class(TThread)
  private
    /// <summary>Prozess, auf dessen Ende er wartet; gehört dem Lauf.</summary>
    FProcess: THandle;
    /// <summary>Job des Prozesses; gehört dem Lauf.</summary>
    FJob: TAtlasProcessJob;
    /// <summary>Gesetzt, sobald der Lauf den Wächter nicht mehr braucht.</summary>
    FStop: TEvent;
  protected
    /// <inheritdoc/>
    procedure Execute; override;
  public
    /// <summary>Wächter für AProcess in AJob; läuft sofort an. Beide müssen ihn überleben.</summary>
    constructor Create(AProcess: THandle; AJob: TAtlasProcessJob);
    /// <summary>Hält den Wächter an, falls er noch wartet; danach fasst er Prozess und Job nicht mehr an.</summary>
    destructor Destroy; override;
  end;

{ TProcessEndWatch }

constructor TProcessEndWatch.Create(AProcess: THandle; AJob: TAtlasProcessJob);
begin
  FProcess := AProcess;
  FJob := AJob;
  FStop := TEvent.Create(nil, True, False, '');
  inherited Create(False);
end;

destructor TProcessEndWatch.Destroy;
begin
  if FStop <> nil then
  begin
    FStop.SetEvent;
  end;
  inherited Destroy;
  FStop.Free;
end;

procedure TProcessEndWatch.Execute;
var
  mHandles: array[0..1] of THandle;
begin
  mHandles[0] := FProcess;
  mHandles[1] := FStop.Handle;
  // Sind beide gesetzt, meldet Windows das erste: Der Prozess ist zu Ende, sein Exit-Code steht schon fest.
  if WaitForMultipleObjects(Length(mHandles), @mHandles[0], False, INFINITE) = WAIT_OBJECT_0 then
  begin
    FJob.Terminate(cCancelledExitCode);
  end;
end;

{ TRunningProcess }

procedure TRunningProcess.Stop;
begin
  if Job <> nil then
  begin
    Job.Terminate(cCancelledExitCode);
  end;
  // Auch mit Job: Ließ er sich nicht anlegen, endet wenigstens der Prozess selbst.
  TerminateProcess(Handle, cCancelledExitCode);
end;

{ TProcessRunner }

constructor TProcessRunner.Create;
begin
  inherited Create;
  FProcesses := TProcessList<TRunningProcess>.Create;
end;

destructor TProcessRunner.Destroy;
begin
  FProcesses.Free;
  inherited;
end;

procedure TProcessRunner.Cancel;
begin
  FProcesses.Cancel(
    procedure(const AProcess: TRunningProcess)
    begin
      AProcess.Stop;
    end);
end;

procedure RaiseCancelled(const ARequest: TProcessRequest);
begin
  raise EProcessCancelled.CreateFmt('%s: abgebrochen', [ExtractFileName(ARequest.Executable)]);
end;

/// <summary>Liest die Pipe bis zum Ende und gibt die Ausgabe (in AEncoding) zeilenweise an AOnLine; AFallback wie bei
/// TProcessOutputLines.Emit.</summary>
procedure ReadOutput(AReadPipe: THandle; AEncoding, AFallback: TEncoding; const AOnLine: TProcessLineEvent);
var
  mBuffer: array[0..4095] of Byte;
  mBytesRead: DWORD;
  mStart: Integer;
  mPending: TBytes;
begin
  mPending := nil;
  while ReadFile(AReadPipe, mBuffer, SizeOf(mBuffer), mBytesRead, nil) and (mBytesRead > 0) do
  begin
    mStart := Length(mPending);
    SetLength(mPending, mStart + Integer(mBytesRead));
    Move(mBuffer[0], mPending[mStart], mBytesRead);
    TProcessOutputLines.EmitComplete(mPending, AEncoding, AOnLine, AFallback);
  end;
  if Length(mPending) > 0 then
  begin
    TProcessOutputLines.Emit(mPending, 0, Length(mPending), AEncoding, AOnLine, AFallback);
  end;
end;

function CommandLineOf(const ARequest: TProcessRequest): string;
begin
  Result := TTextCommandLine.Join(ARequest.Executable, ARequest.Arguments);
end;

function EncodingOf(const ARequest: TProcessRequest): TEncoding;
begin
  Result := TEncoding.ANSI;
  if ARequest.Utf8Output or ARequest.ConsoleOutput then
  begin
    Result := TEncoding.UTF8;
  end;
end;

/// <summary>Kodierung der Zeilen von ARequest, die kein UTF-8 sind: mit ConsoleOutput die OEM-Codepage, sonst nil. Der
/// Aufrufer gibt sie frei.</summary>
function FallbackOf(const ARequest: TProcessRequest): TEncoding;
begin
  Result := nil;
  if ARequest.ConsoleOutput then
  begin
    Result := TEncoding.GetEncoding(Integer(GetOEMCP));
  end;
end;

/// <summary>Startet den Prozess unsichtbar, ohne Eingabe, stdout und stderr in AWritePipe; nur dieses Handle erbt
/// er. Mit AJob gehört er dazu, bevor er läuft.</summary>
procedure StartProcess(const ARequest: TProcessRequest; AWritePipe: THandle; AJob: TAtlasProcessJob;
  out AProcessInfo: TProcessInformation);
var
  mLaunch: TAtlasProcessLaunch;
begin
  mLaunch := TAtlasProcessLaunch.Create(ARequest.Executable, CommandLineOf(ARequest), ARequest.WorkingDir, 0,
    AWritePipe, AWritePipe);
  mLaunch.Hidden := True;
  if ARequest.LowPriority then
  begin
    // Kindprozesse erben die Klasse, auch der Compiler hinter MSBuild.
    mLaunch.Flags := mLaunch.Flags or cBelowNormalPriority;
  end;
  if AJob <> nil then
  begin
    mLaunch.Flags := mLaunch.Flags or CREATE_SUSPENDED;
  end;
  if not TAtlasProcessLauncher.Launch(mLaunch, AProcessInfo) then
  begin
    raise EProcessError.CreateFmt('%s lässt sich nicht starten: %s',
      [ARequest.Executable, SysErrorMessage(GetLastError)]);
  end;
  if AJob <> nil then
  begin
    AJob.Assign(AProcessInfo.hProcess);
    ResumeThread(AProcessInfo.hThread);
  end;
end;

function WaitForExitCode(AProcess: THandle): Integer;
var
  mExitCode: DWORD;
begin
  WaitForSingleObject(AProcess, INFINITE);
  if not GetExitCodeProcess(AProcess, mExitCode) then
  begin
    RaiseLastOSError;
  end;
  Result := Integer(mExitCode);
end;

function TProcessRunner.Supervise(const ARequest: TProcessRequest; AReadPipe: THandle;
  const AProcess: TRunningProcess; const AOnLine: TProcessLineEvent): Integer;
var
  mFallback: TEncoding;
begin
  mFallback := nil;
  if not FProcesses.Track(AProcess) then
  begin
    AProcess.Stop;
  end;
  try
    mFallback := FallbackOf(ARequest);
    ReadOutput(AReadPipe, EncodingOf(ARequest), mFallback, AOnLine);
    Result := WaitForExitCode(AProcess.Handle);
  finally
    mFallback.Free;
    // Vor CloseHandle: Cancel darf nie ein geschlossenes Handle beenden.
    FProcesses.Untrack(AProcess);
  end;
  if FProcesses.WasCancelled then
  begin
    RaiseCancelled(ARequest);
  end;
end;

function TProcessRunner.Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
var
  mJob: TAtlasProcessJob;
begin
  if FProcesses.WasCancelled then
  begin
    RaiseCancelled(ARequest);
  end;
  mJob := nil;
  if ARequest.WholeTree then
  begin
    mJob := TAtlasProcessJob.Create;
  end;
  try
    Result := RunIn(ARequest, mJob, AOnLine);
  finally
    mJob.Free;
  end;
end;

function TProcessRunner.RunIn(const ARequest: TProcessRequest; AJob: TAtlasProcessJob;
  const AOnLine: TProcessLineEvent): Integer;
var
  mReadPipe, mWritePipe: THandle;
  mProcessInfo: TProcessInformation;
  mProcess: TRunningProcess;
  mEndWatch: TProcessEndWatch;
begin
  // Nicht vererbbar: Das Schreibende vererbt TAtlasProcessLauncher gezielt an den Compiler.
  if not CreatePipe(mReadPipe, mWritePipe, nil, 0) then
  begin
    RaiseLastOSError;
  end;
  try
    StartProcess(ARequest, mWritePipe, AJob, mProcessInfo);
    mProcess.Handle := mProcessInfo.hProcess;
    mProcess.Job := AJob;
    // Eigenes Schreibende schließen, damit ReadFile beim Prozessende False liefert.
    CloseHandle(mWritePipe);
    mWritePipe := 0;
    mEndWatch := nil;
    try
      if AJob <> nil then
      begin
        mEndWatch := TProcessEndWatch.Create(mProcess.Handle, AJob);
      end;
      Result := Supervise(ARequest, mReadPipe, mProcess, AOnLine);
    finally
      // Vor den Handles und vor dem Job, den Run erst danach freigibt.
      mEndWatch.Free;
      CloseHandle(mProcessInfo.hThread);
      CloseHandle(mProcessInfo.hProcess);
    end;
  finally
    CloseHandle(mReadPipe);
    if mWritePipe <> 0 then
    begin
      CloseHandle(mWritePipe);
    end;
  end;
end;

end.
