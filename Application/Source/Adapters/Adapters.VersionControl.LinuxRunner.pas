/// <summary>Prozessläufer für git und svn unter Linux, Gegenstück zum Windows-Prozessläufer der
/// Versionsverwaltung.</summary>
/// <remarks>
/// Prozessläufer für git und svn unter Linux (#1109): Gegenstück zu
/// Atlas.VersionControl.Repository.Providers.ProcessRunner, das Windows-Pipes nutzt und im
/// Windows-Bau bleibt. Gleiches Verhalten: stdout und stderr getrennt, im Takt
/// von SliceMs gelesen, damit keine volle Pipe den Prozess anhält; Zeitlimit und
/// Abbruch beenden den Prozess; stdin ist leer, git und svn fragen nie nach
/// (dazu GIT_TERMINAL_PROMPT=0 und GCM_INTERACTIVE=never in der Umgebung, #1287).
/// Endet der Server, endet auch der Prozess (TLinuxExitCodes.EndWithParent).
/// Nur im Linux-Bau (Platform.Server), deshalb nicht in AtlasServer.dproj.</remarks>
unit Adapters.VersionControl.LinuxRunner;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

type
  TLinuxVcsRunner = class(TInterfacedObject, IAtlasVcsRunner, IAtlasVcsBytesRunner)
  public const
    /// <summary>Mehr Ausgabe gilt als Fehler (Failed mit OutputTooLarge) und beendet den Prozess, wie im
    /// Windows-Läufer.</summary>
    cMaxOutputBytes = 64 * 1024 * 1024;
  private
    FAllowMainThread: Boolean;
    FCancelled: TFunc<Boolean>;
    /// <summary>Ok, wenn der Lauf beginnen darf; sonst warum nicht.</summary>
    function StartOutcome(const AExecutable: string): TAtlasVcsOutcome;
    /// <summary>Läuft im Kind zwischen fork und exec: Es endet mit dem Server.</summary>
    procedure Join(ASender: TObject);
    /// <summary>Führt AExecutable aus wie Run; ABytes: mit LC_ALL=C.</summary>
    function Execute(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal; ABytes: Boolean): TAtlasVcsRunResult;
  public
    /// <summary>AAllowMainThread: Hauptthread erlauben (Kommandozeile). ACancelled: zusätzlicher Abbruch; nil =
    /// keiner.</summary>
    constructor Create(AAllowMainThread: Boolean; const ACancelled: TFunc<Boolean>);
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
    /// <inheritdoc/>
    function RunBytes(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

implementation

uses
  System.Classes,
  BaseUnix,
  Pipes,
  Process,
  Atlas.Linux.Process.ExitCodes,
  Atlas.VersionControl.Repository.ServerAccess,
  Atlas.VersionControl.Repository.Tools;

const
  cSliceMs = 10;
  cMaxErrorBytes = 4096;

/// <summary>Liest, was im Stream bereitliegt, ohne zu blockieren; über ALimit wird verworfen.</summary>
procedure Drain(AStream: TInputPipeStream; var ABuffer: TBytes; var ACount: Integer; ALimit: Integer);
var
  mChunk: array[0..16383] of Byte;
  mAvailable, mBytesRead: Integer;
begin
  while True do
  begin
    mAvailable := AStream.NumBytesAvailable;
    if mAvailable <= 0 then
    begin
      Exit;
    end;
    if mAvailable > SizeOf(mChunk) then
    begin
      mAvailable := SizeOf(mChunk);
    end;
    mBytesRead := AStream.Read(mChunk, mAvailable);
    if mBytesRead <= 0 then
    begin
      Exit;
    end;
    if ACount < ALimit then
    begin
      if ACount + mBytesRead > Length(ABuffer) then
      begin
        SetLength(ABuffer, (ACount + mBytesRead) * 2);
      end;
      Move(mChunk[0], ABuffer[ACount], mBytesRead);
      Inc(ACount, mBytesRead);
    end;
  end;
end;

type
  /// <summary>Gelesene Ausgabe eines Laufs: stdout bis cMaxOutputBytes + 1, stderr bis MaxErrorBytes.</summary>
  TCapturedOutput = record
    Output: TBytes;
    Errors: TBytes;
    OutputCount: Integer;
    ErrorCount: Integer;
    procedure DrainFrom(AChild: TProcess);
    /// <summary>Mehr stdout als erlaubt?</summary>
    function TooLarge: Boolean;
  end;

{ TCapturedOutput }

procedure TCapturedOutput.DrainFrom(AChild: TProcess);
begin
  Drain(AChild.Output, Output, OutputCount, TLinuxVcsRunner.cMaxOutputBytes + 1);
  Drain(AChild.Stderr, Errors, ErrorCount, cMaxErrorBytes);
end;

function TCapturedOutput.TooLarge: Boolean;
begin
  Result := OutputCount > TLinuxVcsRunner.cMaxOutputBytes;
end;

/// <summary>Programm, Argumente, Ordner und eine eigene Umgebung ohne Rückfrage nach Zugangsdaten; ABytes: mit
/// LC_ALL=C.</summary>
procedure Configure(AChild: TProcess; const AExecutable: string; const AArguments: TArray<string>;
  const AWorkingDir: string; ABytes: Boolean);
var
  mArgument: string;
  mVariables: TArray<string>;
  mIndex: Integer;
begin
  AChild.Executable := AExecutable;
  for mArgument in AArguments do
  begin
    AChild.Parameters.Add(mArgument);
  end;
  if AWorkingDir <> '' then
  begin
    AChild.CurrentDirectory := AWorkingDir;
  end;
  mVariables := nil;
  for mIndex := 1 to GetEnvironmentVariableCount do
  begin
    mVariables := mVariables + [GetEnvironmentString(mIndex)];
  end;
  mVariables := TAtlasVcsServerAccess.NoPromptEnvironment(mVariables);
  if ABytes then
  begin
    mVariables := TAtlasVcsServerAccess.BytesEnvironment(mVariables);
  end;
  for mArgument in mVariables do
  begin
    AChild.Environment.Add(mArgument);
  end;
  AChild.Options := [poUsePipes, poNoConsole];
end;

function ResultOf(AChild: TProcess; AOutcome: TAtlasVcsOutcome; const ACaptured: TCapturedOutput): TAtlasVcsRunResult;
begin
  if (AOutcome = TAtlasVcsOutcome.Ok) and ACaptured.TooLarge then
  begin
    AOutcome := TAtlasVcsOutcome.Failed;
  end;
  Result := TAtlasVcsRunResult.Make(AOutcome, TLinuxExitCodes.WaitFor(AChild), nil);
  Result.OutputTooLarge := (AOutcome = TAtlasVcsOutcome.Failed) and ACaptured.TooLarge;
  if AOutcome = TAtlasVcsOutcome.Ok then
  begin
    Result.Output := Copy(ACaptured.Output, 0, ACaptured.OutputCount);
  end;
  if ACaptured.ErrorCount > 0 then
  begin
    Result.ErrorText := Trim(TEncoding.UTF8.GetString(ACaptured.Errors, 0, ACaptured.ErrorCount));
  end;
end;

{ TLinuxVcsRunner }

constructor TLinuxVcsRunner.Create(AAllowMainThread: Boolean; const ACancelled: TFunc<Boolean>);
begin
  inherited Create;
  FAllowMainThread := AAllowMainThread;
  FCancelled := ACancelled;
end;

function TLinuxVcsRunner.StartOutcome(const AExecutable: string): TAtlasVcsOutcome;
begin
  Result := TAtlasVcsOutcome.Ok;
  if not FAllowMainThread and (TThread.CurrentThread.ThreadID = MainThreadID) then
  begin
    Result := TAtlasVcsOutcome.MainThread;
  end
  else if (AExecutable = '') or not FileExists(AExecutable) then
  begin
    Result := TAtlasVcsOutcome.ToolMissing;
  end
  else if TAtlasVcsCancellation.Requested(FCancelled) then
  begin
    Result := TAtlasVcsOutcome.Cancelled;
  end;
end;

procedure TLinuxVcsRunner.Join(ASender: TObject);
begin
  TLinuxExitCodes.EndWithParent;
end;

/// <summary>Wartet höchstens cSliceMs auf Ausgabe von AChild und endet, sobald welche da ist. Eine feste Pause ließe je
/// 10 ms nur eine Pipe voll (64 KB) durch, für 64 MB also über 10 s.</summary>
procedure AwaitOutput(AChild: TProcess);
var
  mPipes: array[0..1] of tpollfd;
begin
  mPipes[0] := Default(tpollfd);
  mPipes[0].fd := AChild.Output.Handle;
  mPipes[0].events := POLLIN;
  mPipes[1] := mPipes[0];
  mPipes[1].fd := AChild.Stderr.Handle;
  if (fpPoll(@mPipes[0], Length(mPipes), cSliceMs) <> 0) and
    ((mPipes[0].revents or mPipes[1].revents) and POLLIN = 0) then
  begin
    // Pipes schon geschlossen, der Prozess läuft noch: poll kehrt dann sofort zurück.
    Sleep(cSliceMs);
  end;
end;

/// <summary>Liest bis zum Ende des Prozesses; beendet ihn bei Abbruch, Zeitablauf und zu viel Ausgabe.</summary>
function Watch(ARunner: TLinuxVcsRunner; AChild: TProcess; ATimeoutMs: Cardinal;
  var ACaptured: TCapturedOutput): TAtlasVcsOutcome;
var
  mDeadline: UInt64;
begin
  mDeadline := TThread.GetTickCount64 + ATimeoutMs;
  Result := TAtlasVcsOutcome.Ok;
  while AChild.Running do
  begin
    ACaptured.DrainFrom(AChild);
    if TAtlasVcsCancellation.Requested(ARunner.FCancelled) then
    begin
      Result := TAtlasVcsOutcome.Cancelled;
    end
    else if TThread.GetTickCount64 >= mDeadline then
    begin
      Result := TAtlasVcsOutcome.TimedOut;
    end
    else if ACaptured.TooLarge then
    begin
      Result := TAtlasVcsOutcome.Failed;
    end;
    if Result <> TAtlasVcsOutcome.Ok then
    begin
      TLinuxExitCodes.Kill(AChild);
      Break;
    end;
    AwaitOutput(AChild);
  end;
  // Abholen erst in ResultOf (TLinuxExitCodes.WaitFor), nicht über WaitOnExit: sonst wäre der Exit-Code nach Abbruch
  // und Zeitablauf falsch (#4033).
  ACaptured.DrainFrom(AChild);
end;

function TLinuxVcsRunner.Run(const AExecutable: string; const AArguments: TArray<string>;
  const AWorkingDir: string; ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Result := Execute(AExecutable, AArguments, AWorkingDir, ATimeoutMs, False);
end;

function TLinuxVcsRunner.RunBytes(const AExecutable: string; const AArguments: TArray<string>;
  const AWorkingDir: string; ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Result := Execute(AExecutable, AArguments, AWorkingDir, ATimeoutMs, True);
end;

function TLinuxVcsRunner.Execute(const AExecutable: string; const AArguments: TArray<string>;
  const AWorkingDir: string; ATimeoutMs: Cardinal; ABytes: Boolean): TAtlasVcsRunResult;
var
  mChild: TProcess;
  mCaptured: TCapturedOutput;
  mOutcome: TAtlasVcsOutcome;
begin
  mOutcome := StartOutcome(AExecutable);
  if mOutcome <> TAtlasVcsOutcome.Ok then
  begin
    Exit(TAtlasVcsRunResult.Make(mOutcome, -1, nil));
  end;
  mChild := TProcess.Create(nil);
  try
    Configure(mChild, AExecutable, AArguments, AWorkingDir, ABytes);
    mChild.OnForkEvent := Join;
    try
      mChild.Execute;
    except
      on EProcess do
        // Programm verschwunden oder nicht ausführbar: wie nicht installiert.
        Exit(TAtlasVcsRunResult.Make(TAtlasVcsOutcome.ToolMissing, -1, nil));
    end;
    mChild.CloseInput;
    mCaptured := Default(TCapturedOutput);
    mOutcome := Watch(Self, mChild, ATimeoutMs, mCaptured);
    Result := ResultOf(mChild, mOutcome, mCaptured);
  finally
    mChild.Free;
  end;
end;

end.
