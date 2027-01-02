/// <summary>Startet Prozesse unter Linux ohne Shell und liest ihre Ausgabe zeilenweise (Framework-Feature Compiler,
/// #1109).</summary>
/// <remarks>
/// Framework-Feature "Compiler" für Linux (#1109): Gegenstück zu
/// Atlas.Windows.Process.Adapters.Runner. Startet einen Prozess ohne
/// Shell (Argumente einzeln, kein Quoting nötig), liest stdout und stderr
/// gemeinsam zeilenweise (UTF-8) und liefert den Exit-Code. Cancel beendet alle
/// laufenden Prozesse dieses Läufers. Mit WholeTree führt der Prozess eine
/// eigene Sitzung (setsid): Der Lauf endet mit ihm, auch wenn ein Kind die
/// Ausgabe offen hält, und seine ganze Prozessgruppe endet dann, auch wenn er
/// abstürzt. Endet der Server, bevor Cancel lief (Signal, Absturz), beendet der
/// Kernel nur den direkt gestarteten Prozess (EndWithParent); was dieser
/// gestartet hat, läuft anders als im Job unter Windows weiter.</remarks>
unit Atlas.Linux.Process.Adapters.Runner;

interface

uses
  System.SysUtils,
  Process,
  Atlas.Common.Process.Contract,
  Atlas.Common.Process.Runs;

type
  TProcessRunner = class(TInterfacedObject, IProcessRunner)
  private
    /// <summary>Laufende Prozesse für Cancel.</summary>
    FProcesses: TProcessList<TProcess>;
    /// <summary>Läuft im Kind zwischen fork und exec: Es endet mit dem Server und erbt nur stdin, stdout und
    /// stderr.</summary>
    procedure Join(ASender: TObject);
    /// <summary>Wie Join, dazu eine eigene Sitzung und damit eine eigene Prozessgruppe.</summary>
    procedure LeadOwnGroup(ASender: TObject);
    /// <summary>Im neuen Prozess vor dem Programm: Er rechnet erst, wenn sonst nichts zu tun ist.</summary>
    procedure StepBack(ASender: TObject);
    /// <summary>LeadOwnGroup und StepBack zusammen: Es gibt nur ein Ereignis.</summary>
    procedure LeadOwnGroupStepBack(ASender: TObject);
    /// <summary>Ereignis im neuen Prozess für ARequest.</summary>
    function ForkEventOf(const ARequest: TProcessRequest): TProcessForkEvent;
    /// <summary>Richtet AChild nach ARequest ein und startet ihn ohne stdin.</summary>
    procedure StartChild(AChild: TProcess; const ARequest: TProcessRequest);
  public
    /// <summary>Läufer ohne laufende Prozesse, noch nicht abgebrochen.</summary>
    constructor Create;
    destructor Destroy; override;
    { IProcessRunner }
    /// <inheritdoc/>
    function Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
    /// <inheritdoc/>
    procedure Cancel;
  end;

implementation

uses
  System.Math,
  BaseUnix,
  Atlas.Linux.Process.ExitCodes;

const
  /// <summary>So viel gibt ein Prozess mit LowPriority nach (nice); 19 ist am meisten.</summary>
  cLowPriority = 10;
  /// <summary>getpriority meldet 20 minus nice-Wert, damit kein Ergebnis negativ ist.</summary>
  cNiceBase = 20;
  /// <summary>So viele Bytes der Ausgabe werden höchstens auf einmal gelesen.</summary>
  cChunkBytes = 4096;
  /// <summary>Takt, in dem ein Lauf mit WholeTree ohne neue Ausgabe nach dem Ende des Prozesses sieht.</summary>
  cPollMs = 50;

/// <summary>Senkt im neuen Prozess die Priorität um cLowPriority. FpNice von FPC liest sie nur und setzt sie
/// nicht.</summary>
procedure LowerPriority;
begin
  FpSetPriority(Prio_Process, 0, cNiceBase - FpGetPriority(Prio_Process, 0) + cLowPriority);
end;

{ TProcessRunner }

constructor TProcessRunner.Create;
begin
  inherited Create;
  FProcesses := TProcessList<TProcess>.Create;
end;

destructor TProcessRunner.Destroy;
begin
  FProcesses.Free;
  inherited;
end;

procedure TProcessRunner.Cancel;
begin
  FProcesses.Cancel(
    procedure(const AProcess: TProcess)
    begin
      TLinuxExitCodes.Kill(AProcess);
    end);
end;

procedure RaiseCancelled(const ARequest: TProcessRequest);
begin
  raise EProcessCancelled.CreateFmt('%s: abgebrochen', [ExtractFileName(ARequest.Executable)]);
end;

/// <summary>Liest höchstens AMaxBytes der Ausgabe hinter APending, gibt fertige Zeilen an AOnLine und liefert die
/// Zahl der gelesenen Bytes; 0 = Ende der Ausgabe. Wartet, solange keine da ist.</summary>
function ReadChunk(AChild: TProcess; AMaxBytes: Integer; var APending: TBytes;
  const AOnLine: TProcessLineEvent): Integer;
var
  mBuffer: array[0..cChunkBytes - 1] of Byte;
  mStart: Integer;
begin
  Result := Max(0, AChild.Output.Read(mBuffer, Min(AMaxBytes, cChunkBytes)));
  if Result > 0 then
  begin
    mStart := Length(APending);
    SetLength(APending, mStart + Result);
    Move(mBuffer[0], APending[mStart], Result);
    TProcessOutputLines.EmitComplete(APending, TEncoding.UTF8, AOnLine);
  end;
end;

/// <summary>Wartet höchstens cPollMs auf Ausgabe von AChild; True, wenn ReadChunk ohne Warten etwas oder das Ende der
/// Ausgabe liefert.</summary>
function HasOutput(AChild: TProcess): Boolean;
var
  mPoll: TPollFd;
begin
  mPoll.fd := AChild.Output.Handle;
  mPoll.events := POLLIN;
  mPoll.revents := 0;
  Result := FpPoll(@mPoll, 1, cPollMs) > 0;
end;

/// <summary>Liest die Ausgabe von AChild, bis er endet oder sie schließt. Danach zählt nur, was in diesem Augenblick in
/// der Pipe steht: Darin ist alles, was er selbst geschrieben hat; ein Kind, das weiterschreibt oder die Ausgabe nur
/// offen hält, verlängert den Lauf nicht.</summary>
procedure ReadUntilExit(AChild: TProcess; var APending: TBytes; const AOnLine: TProcessLineEvent);
var
  mLeft, mBytesRead: Integer;
begin
  while AChild.Running do
  begin
    if HasOutput(AChild) and (ReadChunk(AChild, cChunkBytes, APending, AOnLine) = 0) then
    begin
      Exit;
    end;
  end;
  mLeft := AChild.Output.NumBytesAvailable;
  while mLeft > 0 do
  begin
    mBytesRead := ReadChunk(AChild, mLeft, APending, AOnLine);
    if mBytesRead = 0 then
    begin
      Break;
    end;
    Dec(mLeft, mBytesRead);
  end;
end;

/// <summary>Gibt die Ausgabe des Kindprozesses zeilenweise an AOnLine: mit AWholeTree bis zu seinem Ende, sonst bis zum
/// Ende der Ausgabe.</summary>
procedure ReadOutput(AChild: TProcess; AWholeTree: Boolean; const AOnLine: TProcessLineEvent);
var
  mPending: TBytes;
begin
  mPending := nil;
  if AWholeTree then
  begin
    ReadUntilExit(AChild, mPending, AOnLine);
  end
  else
  begin
    while ReadChunk(AChild, cChunkBytes, mPending, AOnLine) > 0 do
    begin
      // Bis zum Ende der Ausgabe; die Zeilen gibt ReadChunk weiter.
    end;
  end;
  if Length(mPending) > 0 then
  begin
    TProcessOutputLines.Emit(mPending, 0, Length(mPending), TEncoding.UTF8, AOnLine);
  end;
end;

procedure TProcessRunner.Join(ASender: TObject);
begin
  TLinuxExitCodes.EndWithParent;
  TLinuxExitCodes.CloseInheritedOnExec;
end;

procedure TProcessRunner.LeadOwnGroup(ASender: TObject);
begin
  Join(ASender);
  FpSetsid;
end;

procedure TProcessRunner.StepBack(ASender: TObject);
begin
  Join(ASender);
  LowerPriority;
end;

procedure TProcessRunner.LeadOwnGroupStepBack(ASender: TObject);
begin
  LeadOwnGroup(ASender);
  LowerPriority;
end;

function TProcessRunner.ForkEventOf(const ARequest: TProcessRequest): TProcessForkEvent;
begin
  Result := Join;
  if ARequest.WholeTree and ARequest.LowPriority then
  begin
    Result := LeadOwnGroupStepBack;
  end
  else if ARequest.WholeTree then
  begin
    Result := LeadOwnGroup;
  end
  else if ARequest.LowPriority then
  begin
    Result := StepBack;
  end;
end;

procedure TProcessRunner.StartChild(AChild: TProcess; const ARequest: TProcessRequest);
var
  mArgument: string;
begin
  AChild.Executable := ARequest.Executable;
  for mArgument in ARequest.Arguments do
  begin
    AChild.Parameters.Add(mArgument);
  end;
  if ARequest.WorkingDir <> '' then
  begin
    AChild.CurrentDirectory := ARequest.WorkingDir;
  end;
  AChild.Options := [poUsePipes, poStderrToOutPut, poNoConsole];
  AChild.OnForkEvent := ForkEventOf(ARequest);
  try
    AChild.Execute;
  except
    on E: EProcess do
      Exception.RaiseOuterException(EProcessError.CreateFmt('%s lässt sich nicht starten: %s',
        [ARequest.Executable, E.Message]));
  end;
  // Kein stdin: Der Kindprozess soll nie auf eine Eingabe warten.
  AChild.CloseInput;
end;

function TProcessRunner.Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
var
  mChild: TProcess;
begin
  if FProcesses.WasCancelled then
  begin
    RaiseCancelled(ARequest);
  end;
  mChild := TProcess.Create(nil);
  try
    StartChild(mChild, ARequest);
    if not FProcesses.Track(mChild) then
    begin
      TLinuxExitCodes.Kill(mChild);
    end;
    try
      ReadOutput(mChild, ARequest.WholeTree, AOnLine);
      Result := TLinuxExitCodes.WaitFor(mChild);
      if ARequest.WholeTree then
      begin
        TLinuxExitCodes.KillLeftGroup(mChild);
      end;
    finally
      FProcesses.Untrack(mChild);
    end;
    if FProcesses.WasCancelled then
    begin
      RaiseCancelled(ARequest);
    end;
  finally
    mChild.Free;
  end;
end;

end.
