/// <summary>Startet git bzw. svn unter Windows unsichtbar mit getrennten Pipes, Zeitgrenze und Abbruch.</summary>
/// <remarks>
/// Startet git bzw. svn für die Versionsverwaltung (#571):
///   - unsichtbar: CREATE_NO_WINDOW und SW_HIDE, kein Konsolenfenster blitzt auf
///   - stdout und stderr über getrennte Pipes, gelesen mit PeekNamedPipe im
///     Takt von 10 ms; so blockiert weder eine volle Pipe noch ein Enkelprozess,
///     der die Pipe offen hält
///   - Zeitlimit: danach wird der Prozess beendet (Outcome TimedOut)
///   - Abbruch: endet der aufrufende Thread (TThread.Terminate, z. B.
///     TAtlasBackgroundJobs.Stop) oder meldet ACancelled True (Entladen der IDE), wird
///     der Prozess sofort beendet (Outcome Cancelled)
///   - beides beendet auch, was der Prozess gestartet hat (Hooks, Hilfsprogramme), über ein
///     Job-Objekt, dem er schon angehört, bevor er läuft; endet der Prozess von selbst, laufen
///     sie weiter (git gc im Hintergrund)
///   - endet der eigene Prozess, während git bzw. svn noch arbeitet (Absturz, Task-Manager),
///     beendet Windows sie mit demselben Job (#4337)
///   - im Hauptthread abgelehnt (Outcome MainThread), außer der Aufrufer erlaubt
///     es ausdrücklich (Server auf der Kommandozeile, Tests)
/// stdin ist NUL: svn und git fragen nie nach. Mit RunWithInput ist es eine
/// temporäre Datei mit der Eingabe, die Windows mit dem Prozess löscht: Eine
/// Pipe müsste gleichzeitig zur Ausgabe gefüllt werden. Dazu bekommt jeder Prozess die
/// Umgebung der IDE mit GIT_TERMINAL_PROMPT=0 und GCM_INTERACTIVE=never
/// (#1287): Auch Git Credential Manager öffnet kein Fenster; fehlt die
/// Anmeldung, erkennt Atlas das am Fehler (Atlas.VersionControl.Repository.ServerAccess).</remarks>
unit Atlas.VersionControl.Repository.Providers.ProcessRunner;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

type
  TAtlasVcsProcessRunner = class(TInterfacedObject, IAtlasVcsRunner, IAtlasVcsBytesRunner, IAtlasVcsInputRunner)
  public const
    /// <summary>Mehr Ausgabe gilt als Fehler (Failed); schützt vor riesigen Dateien bei FileAt.</summary>
    cMaxOutputBytes = 64 * 1024 * 1024;
  private
    FAllowMainThread: Boolean;
    FCancelled: TFunc<Boolean>;
    /// <summary>stdout lesen und wegwerfen statt aufheben.</summary>
    FDiscardOutput: Boolean;
    /// <summary>True, wenn gar nicht gestartet wird (Hauptthread, Programm fehlt, Abbruch); AOutcome sagt
    /// warum.</summary>
    function Refused(const AExecutable: string; out AOutcome: TAtlasVcsOutcome): Boolean;
    /// <summary>Führt AExecutable aus wie Run; AInput wie RunWithInput, ABytes: mit LC_ALL=C.</summary>
    function Execute(const AExecutable: string; const AArguments: TArray<string>; const AInput: TBytes;
      const AWorkingDir: string; ATimeoutMs: Cardinal; ABytes: Boolean): TAtlasVcsRunResult;
  public
    /// <summary>Lehnt den Hauptthread ab; Abbruch nur über das Ende des aufrufenden Threads.</summary>
    constructor Create; overload;
    /// <summary>AAllowMainThread: Hauptthread erlauben (Kommandozeile, Tests). ACancelled: zusätzlicher
    /// Abbruch, z. B. TAtlasShutdown.Signalled; nil = keiner.</summary>
    constructor Create(AAllowMainThread: Boolean; const ACancelled: TFunc<Boolean>); overload;
    /// <summary>Wie oben; ADiscardOutput: stdout wird gelesen und verworfen (Output bleibt leer), cMaxOutputBytes gilt
    /// dann nicht. Für Programme, deren Ergebnis in einer Datei steht.</summary>
    constructor Create(AAllowMainThread: Boolean; const ACancelled: TFunc<Boolean>; ADiscardOutput: Boolean); overload;
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
    /// <inheritdoc/>
    function RunBytes(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
    /// <inheritdoc/>
    function RunWithInput(const AExecutable: string; const AArguments: TArray<string>; const AInput: TBytes;
      const AWorkingDir: string; ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.IOUtils,
  Atlas.WinBase.Process,
  Atlas.WinBase.Process.Job,
  Atlas.Text.CommandLine,
  Atlas.VersionControl.Repository.Internals.Text,
  Atlas.VersionControl.Repository.ServerAccess,
  Atlas.VersionControl.Repository.Tools;

const
  cSliceMs = 10;
  cMaxErrorBytes = 4096;
  /// <summary>Anfangsgröße eines Puffers für die Ausgabe einer Pipe.</summary>
  cMinBufferBytes = 4096;
  /// <summary>Größe der Pipes für Ausgabe und Fehler. Ohne Angabe fasst eine Pipe 4 KB: Mehr schreibt der Prozess je
  /// Takt von cSliceMs nicht, eine Ausgabe von 5 MB dauerte so über zehn Sekunden.</summary>
  cOutputPipeBytes = 1024 * 1024;
  cErrorPipeBytes = 64 * 1024;
  /// <summary>So lange darf ein abgebrochener Prozess nach TerminateProcess noch brauchen (ms).</summary>
  cTerminateWaitMs = 1000;

type
  TPipeBuffer = record
    Data: TBytes;
    Count: Integer;
    procedure Append(const ABuffer; ACount: Integer);
    function Bytes: TBytes;
  end;

{ TPipeBuffer }

procedure TPipeBuffer.Append(const ABuffer; ACount: Integer);
var
  mCapacity: Integer;
begin
  if ACount <= 0 then
  begin
    Exit;
  end;
  mCapacity := Length(Data);
  if Count + ACount > mCapacity then
  begin
    if mCapacity < cMinBufferBytes then
    begin
      mCapacity := cMinBufferBytes;
    end;
    while mCapacity < Count + ACount do
    begin
      mCapacity := mCapacity * 2;
    end;
    SetLength(Data, mCapacity);
  end;
  Move(ABuffer, Data[Count], ACount);
  Inc(Count, ACount);
end;

function TPipeBuffer.Bytes: TBytes;
begin
  Result := Copy(Data, 0, Count);
end;

/// <summary>Liest, was in der Pipe bereitliegt, ohne zu blockieren; False, wenn die Pipe geschlossen ist.</summary>
function Drain(APipe: THandle; var ABuffer: TPipeBuffer; ALimit: Integer): Boolean;
var
  mAvailable, mBytesRead: DWORD;
  mChunk: array[0..16383] of Byte;
  mToRead: DWORD;
begin
  Result := True;
  while True do
  begin
    mAvailable := 0;
    if not PeekNamedPipe(APipe, nil, 0, nil, @mAvailable, nil) then
    begin
      Exit(False);
    end;
    if mAvailable = 0 then
    begin
      Exit;
    end;
    mToRead := mAvailable;
    if mToRead > SizeOf(mChunk) then
    begin
      mToRead := SizeOf(mChunk);
    end;
    if not ReadFile(APipe, mChunk, mToRead, mBytesRead, nil) or (mBytesRead = 0) then
    begin
      Exit(False);
    end;
    // Über der Grenze weiterlesen, aber verwerfen: Der Prozess soll nicht an einer vollen Pipe hängen.
    if ABuffer.Count < ALimit then
    begin
      ABuffer.Append(mChunk, Integer(mBytesRead));
    end;
  end;
end;

/// <summary>Umgebung des eigenen Prozesses als Einträge NAME=Wert.</summary>
function CurrentEnvironment: TArray<string>;
var
  mBlock, mEntry: PChar;
begin
  Result := nil;
  mBlock := GetEnvironmentStrings;
  if mBlock = nil then
  begin
    Exit;
  end;
  try
    mEntry := mBlock;
    while mEntry^ <> #0 do
    begin
      Result := Result + [string(mEntry)];
      Inc(mEntry, StrLen(mEntry) + 1);
    end;
  finally
    FreeEnvironmentStrings(mBlock);
  end;
end;

/// <summary>Umgebungsblock für CreateProcess (CREATE_UNICODE_ENVIRONMENT): ohne Rückfrage nach Zugangsdaten,
/// nach Namen sortiert (ohne Rücksicht auf Groß-/Kleinschreibung), Einträge mit #0 getrennt, am Ende #0#0. ABytes: mit
/// LC_ALL=C.</summary>
function NoPromptBlock(ABytes: Boolean): string;
var
  mEntries: TArray<string>;
  mEntry: string;
begin
  mEntries := TAtlasVcsServerAccess.NoPromptEnvironment(CurrentEnvironment);
  if ABytes then
  begin
    mEntries := TAtlasVcsServerAccess.BytesEnvironment(mEntries);
  end;
  // Namen sind eindeutig; bei Gleichstand (nur Einträge ohne Namen) nach dem ganzen Text.
  TArray.Sort<string>(mEntries, TComparer<string>.Construct(
    function(const ALeft, ARight: string): Integer
    begin
      Result := CompareText(TAtlasVcsServerAccess.VariableName(ALeft), TAtlasVcsServerAccess.VariableName(ARight));
      if Result = 0 then
      begin
        Result := CompareStr(ALeft, ARight);
      end;
    end));
  Result := '';
  for mEntry in mEntries do
  begin
    Result := Result + mEntry + #0;
  end;
  Result := Result + #0;
end;

{ TAtlasVcsProcessRunner }

constructor TAtlasVcsProcessRunner.Create;
begin
  Create(False, nil);
end;

constructor TAtlasVcsProcessRunner.Create(AAllowMainThread: Boolean; const ACancelled: TFunc<Boolean>);
begin
  Create(AAllowMainThread, ACancelled, False);
end;

constructor TAtlasVcsProcessRunner.Create(AAllowMainThread: Boolean; const ACancelled: TFunc<Boolean>;
  ADiscardOutput: Boolean);
begin
  inherited Create;
  FAllowMainThread := AAllowMainThread;
  FCancelled := ACancelled;
  FDiscardOutput := ADiscardOutput;
end;

function TAtlasVcsProcessRunner.Refused(const AExecutable: string; out AOutcome: TAtlasVcsOutcome): Boolean;
begin
  AOutcome := TAtlasVcsOutcome.Ok;
  if not FAllowMainThread and (GetCurrentThreadId = MainThreadID) then
  begin
    AOutcome := TAtlasVcsOutcome.MainThread;
  end
  else if (AExecutable = '') or not FileExists(AExecutable) then
  begin
    AOutcome := TAtlasVcsOutcome.ToolMissing;
  end
  else if TAtlasVcsCancellation.Requested(FCancelled) then
  begin
    AOutcome := TAtlasVcsOutcome.Cancelled;
  end;
  Result := AOutcome <> TAtlasVcsOutcome.Ok;
end;

type
  /// <summary>Ein Kindprozess mit seinen Pipes; der Destruktor schließt alle Handles.</summary>
  TChildProcess = class
  private
    FOutRead: THandle;
    FOutWrite: THandle;
    FErrRead: THandle;
    FErrWrite: THandle;
    /// <summary>Eingabe des Prozesses; nil ohne.</summary>
    FInput: TBytes;
    /// <summary>stdin des Prozesses: Datei mit FInput, sonst NUL.</summary>
    FInputHandle: THandle;
    /// <summary>Job mit dem Prozess und allem, was er startet; nil, solange Windows den Prozess in keinen aufnahm.
    /// </summary>
    FJob: TAtlasProcessJob;
    FProcess: TProcessInformation;
    FOutput: TPipeBuffer;
    /// <summary>So viele Bytes von stdout hebt FOutput auf, den Rest verwirft Drain; 0 = nichts.</summary>
    FOutputLimit: Integer;
    FErrors: TPipeBuffer;
    /// <summary>Legt FInput in eine temporäre Datei, die mit ihrem letzten Handle verschwindet, und öffnet sie am
    /// Anfang; False, wenn das nicht geht.</summary>
    function OpenInputFile: Boolean;
    function OpenPipes: Boolean;
    /// <summary>Startet das Programm; ABytes: mit LC_ALL=C.</summary>
    function Start(const AExecutable, ACommandLine, AWorkingDir: string; ABytes: Boolean): Boolean;
    procedure DrainAll;
    /// <summary>Beendet den Prozess samt allem, was er gestartet hat.</summary>
    procedure Kill;
    function Wait(ARunner: TAtlasVcsProcessRunner; ATimeoutMs: Cardinal): TAtlasVcsOutcome;
    function Finish(AOutcome: TAtlasVcsOutcome): TAtlasVcsRunResult;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Startet das Programm, wartet auf sein Ende und liest seine Ausgabe; ABytes: mit LC_ALL=C.</summary>
    function Execute(ARunner: TAtlasVcsProcessRunner; const AExecutable, ACommandLine, AWorkingDir: string;
      ATimeoutMs: Cardinal; ABytes: Boolean): TAtlasVcsRunResult;
  end;

procedure CloseHandleOf(var AHandle: THandle; AEmpty: THandle);
begin
  if AHandle <> AEmpty then
  begin
    CloseHandle(AHandle);
    AHandle := AEmpty;
  end;
end;

function CommandLineOf(const AExecutable: string; const AArguments: TArray<string>): string;
begin
  Result := TTextCommandLine.Join(AExecutable, AArguments);
end;

/// <summary>Abbruch oder Zeitlimit während der Prozess läuft; sonst Ok.</summary>
function Interruption(ARunner: TAtlasVcsProcessRunner; ADeadline: UInt64): TAtlasVcsOutcome;
begin
  Result := TAtlasVcsOutcome.Ok;
  if TAtlasVcsCancellation.Requested(ARunner.FCancelled) then
  begin
    Result := TAtlasVcsOutcome.Cancelled;
  end
  else if TThread.GetTickCount64 >= ADeadline then
  begin
    Result := TAtlasVcsOutcome.TimedOut;
  end;
end;

{ TChildProcess }

constructor TChildProcess.Create;
begin
  inherited Create;
  FInputHandle := INVALID_HANDLE_VALUE;
  FOutputLimit := TAtlasVcsProcessRunner.cMaxOutputBytes + 1;
end;

destructor TChildProcess.Destroy;
begin
  CloseHandleOf(FProcess.hThread, 0);
  CloseHandleOf(FProcess.hProcess, 0);
  FJob.Free;
  CloseHandleOf(FInputHandle, INVALID_HANDLE_VALUE);
  CloseHandleOf(FOutRead, 0);
  CloseHandleOf(FOutWrite, 0);
  CloseHandleOf(FErrRead, 0);
  CloseHandleOf(FErrWrite, 0);
  inherited;
end;

function TChildProcess.OpenInputFile: Boolean;
var
  mName: string;
  mWritten: DWORD;
begin
  mName := TPath.Combine(TPath.GetTempPath, 'Atlas-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  FInputHandle := CreateFile(PChar(mName), GENERIC_READ or GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_DELETE, nil,
    CREATE_NEW, FILE_ATTRIBUTE_TEMPORARY or FILE_FLAG_DELETE_ON_CLOSE, 0);
  Result := (FInputHandle <> INVALID_HANDLE_VALUE) and
    WriteFile(FInputHandle, FInput[0], DWORD(Length(FInput)), mWritten, nil) and
    (mWritten = DWORD(Length(FInput))) and (SetFilePointer(FInputHandle, 0, nil, FILE_BEGIN) = 0);
end;

function TChildProcess.OpenPipes: Boolean;
begin
  // Nicht vererbbar: Nur die Schreibenden und NUL erbt der Kindprozess, gezielt über TAtlasProcessLauncher.
  Result := CreatePipe(FOutRead, FOutWrite, nil, cOutputPipeBytes) and
    CreatePipe(FErrRead, FErrWrite, nil, cErrorPipeBytes);
  if Result and (FInput <> nil) then
  begin
    Result := OpenInputFile;
  end
  else if Result then
  begin
    FInputHandle := CreateFile('NUL', GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
  end;
end;

function TChildProcess.Start(const AExecutable, ACommandLine, AWorkingDir: string; ABytes: Boolean): Boolean;
var
  mLaunch: TAtlasProcessLaunch;
  mInput: THandle;
begin
  mInput := 0;
  if FInputHandle <> INVALID_HANDLE_VALUE then
  begin
    mInput := FInputHandle;
  end;
  mLaunch := TAtlasProcessLaunch.Create(AExecutable, ACommandLine, AWorkingDir, mInput, FOutWrite, FErrWrite);
  mLaunch.Hidden := True;
  mLaunch.Environment := NoPromptBlock(ABytes);
  // Angehalten starten, damit der Prozess im Job ist, bevor er Hilfsprogramme startet.
  mLaunch.Flags := mLaunch.Flags or CREATE_SUSPENDED;
  Result := TAtlasProcessLauncher.Launch(mLaunch, FProcess);
  if Result then
  begin
    // Beim Schließen beenden, bis git von selbst endet (Wait): So bleibt nichts zurück, wenn der eigene Prozess stirbt.
    FJob := TAtlasProcessJob.Create;
    if not FJob.Assign(FProcess.hProcess) then
    begin
      FreeAndNil(FJob);
    end;
    ResumeThread(FProcess.hThread);
    // Eigene Schreibenden schließen, damit die Pipes mit dem Prozess enden.
    CloseHandleOf(FOutWrite, 0);
    CloseHandleOf(FErrWrite, 0);
  end;
end;

procedure TChildProcess.DrainAll;
begin
  Drain(FOutRead, FOutput, FOutputLimit);
  Drain(FErrRead, FErrors, cMaxErrorBytes);
end;

procedure TChildProcess.Kill;
begin
  if (FJob = nil) or not FJob.Terminate(1) then
  begin
    TerminateProcess(FProcess.hProcess, 1);
  end;
  WaitForSingleObject(FProcess.hProcess, cTerminateWaitMs);
end;

function TChildProcess.Wait(ARunner: TAtlasVcsProcessRunner; ATimeoutMs: Cardinal): TAtlasVcsOutcome;
var
  mDeadline: UInt64;
begin
  mDeadline := TThread.GetTickCount64 + ATimeoutMs;
  repeat
    DrainAll;
    if WaitForSingleObject(FProcess.hProcess, cSliceMs) = WAIT_OBJECT_0 then
    begin
      Result := TAtlasVcsOutcome.Ok;
      Break;
    end;
    Result := Interruption(ARunner, mDeadline);
    if (Result = TAtlasVcsOutcome.Ok) and (FOutput.Count > TAtlasVcsProcessRunner.cMaxOutputBytes) then
    begin
      Result := TAtlasVcsOutcome.Failed;
    end;
  until Result <> TAtlasVcsOutcome.Ok;
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Kill;
  end
  else if FJob <> nil then
  begin
    // Von selbst beendet: Was git im Hintergrund gestartet hat (git gc), läuft weiter.
    FJob.KeepOnClose;
  end;
  // Rest nach dem Ende; ein Enkelprozess mit offener Pipe hält hier nicht auf.
  DrainAll;
end;

function TChildProcess.Finish(AOutcome: TAtlasVcsOutcome): TAtlasVcsRunResult;
var
  mExitCode: DWORD;
  mOutcome: TAtlasVcsOutcome;
begin
  if not GetExitCodeProcess(FProcess.hProcess, mExitCode) then
  begin
    mExitCode := $FFFFFFFF;
  end;
  mOutcome := AOutcome;
  if (mOutcome = TAtlasVcsOutcome.Ok) and (FOutput.Count > TAtlasVcsProcessRunner.cMaxOutputBytes) then
  begin
    mOutcome := TAtlasVcsOutcome.Failed;
  end;
  Result := TAtlasVcsRunResult.Make(mOutcome, Integer(mExitCode), nil);
  Result.OutputTooLarge := (mOutcome = TAtlasVcsOutcome.Failed) and
    (FOutput.Count > TAtlasVcsProcessRunner.cMaxOutputBytes);
  if mOutcome = TAtlasVcsOutcome.Ok then
  begin
    Result.Output := FOutput.Bytes;
  end;
  if FErrors.Count > 0 then
  begin
    // Auch von Hooks und Hilfsprogrammen, die in der Codepage der Konsole schreiben.
    Result.ErrorText := Trim(VcsConsoleText(FErrors.Bytes));
  end;
end;

function TChildProcess.Execute(ARunner: TAtlasVcsProcessRunner; const AExecutable, ACommandLine,
  AWorkingDir: string; ATimeoutMs: Cardinal; ABytes: Boolean): TAtlasVcsRunResult;
begin
  Result := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Failed, -1, nil);
  if not OpenPipes then
  begin
    Exit;
  end;
  if not Start(AExecutable, ACommandLine, AWorkingDir, ABytes) then
  begin
    // Programm verschwunden oder nicht ausführbar: wie nicht installiert.
    Result.Outcome := TAtlasVcsOutcome.ToolMissing;
    Exit;
  end;
  Result := Finish(Wait(ARunner, ATimeoutMs));
end;

function TAtlasVcsProcessRunner.Run(const AExecutable: string; const AArguments: TArray<string>;
  const AWorkingDir: string; ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Result := Execute(AExecutable, AArguments, nil, AWorkingDir, ATimeoutMs, False);
end;

function TAtlasVcsProcessRunner.RunBytes(const AExecutable: string; const AArguments: TArray<string>;
  const AWorkingDir: string; ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Result := Execute(AExecutable, AArguments, nil, AWorkingDir, ATimeoutMs, True);
end;

function TAtlasVcsProcessRunner.RunWithInput(const AExecutable: string; const AArguments: TArray<string>;
  const AInput: TBytes; const AWorkingDir: string; ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Result := Execute(AExecutable, AArguments, AInput, AWorkingDir, ATimeoutMs, False);
end;

function TAtlasVcsProcessRunner.Execute(const AExecutable: string; const AArguments: TArray<string>;
  const AInput: TBytes; const AWorkingDir: string; ATimeoutMs: Cardinal; ABytes: Boolean): TAtlasVcsRunResult;
var
  mOutcome: TAtlasVcsOutcome;
  mChild: TChildProcess;
begin
  if Refused(AExecutable, mOutcome) then
  begin
    Exit(TAtlasVcsRunResult.Make(mOutcome, -1, nil));
  end;
  mChild := TChildProcess.Create;
  try
    mChild.FInput := AInput;
    if FDiscardOutput then
    begin
      mChild.FOutputLimit := 0;
    end;
    Result := mChild.Execute(Self, AExecutable, CommandLineOf(AExecutable, AArguments), AWorkingDir, ATimeoutMs,
      ABytes);
  finally
    mChild.Free;
  end;
end;

end.
