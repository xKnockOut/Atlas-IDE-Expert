/// <summary>Startet Prozesse unter Linux ohne Shell und liest ihre Ausgabe zeilenweise (Platform-Feature Compiler,
/// #1109).</summary>
/// <remarks>
/// Platform-Feature "Compiler" für Linux (#1109): Gegenstück zu
/// Atlas.Windows.Compiler.Adapters.ProcessRunner. Startet einen Prozess ohne
/// Shell (Argumente einzeln, kein Quoting nötig), liest stdout und stderr
/// gemeinsam zeilenweise (UTF-8) und liefert den Exit-Code. Cancel beendet alle
/// laufenden Prozesse dieses Läufers; mit WholeTree führt der Prozess eine
/// eigene Sitzung (setsid), und mit ihm endet seine ganze Prozessgruppe, auch
/// wenn er abstürzt. Endet der Server, endet jeder Prozess (EndWithParent).</remarks>
unit Atlas.Linux.Compiler.Adapters.ProcessRunner;

interface

uses
  System.SysUtils,
  Process,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Compiler.ProcessRuns;

type
  TProcessRunner = class(TInterfacedObject, ICompilerProcess)
  private
    /// <summary>Laufende Prozesse für Cancel.</summary>
    FProcesses: TCompilerProcessList<TProcess>;
    /// <summary>Läuft im Kind zwischen fork und exec: Es endet mit dem Server.</summary>
    procedure Join(ASender: TObject);
    /// <summary>Wie Join, dazu eine eigene Sitzung und damit eine eigene Prozessgruppe.</summary>
    procedure LeadOwnGroup(ASender: TObject);
    /// <summary>Im neuen Prozess vor dem Programm: Er rechnet erst, wenn sonst nichts zu tun ist.</summary>
    procedure StepBack(ASender: TObject);
    /// <summary>LeadOwnGroup und StepBack zusammen: Es gibt nur ein Ereignis.</summary>
    procedure LeadOwnGroupStepBack(ASender: TObject);
    /// <summary>Ereignis im neuen Prozess für ARequest.</summary>
    function ForkEventOf(const ARequest: TCompilerRequest): TProcessForkEvent;
    /// <summary>Richtet AChild nach ARequest ein und startet ihn ohne stdin.</summary>
    procedure StartChild(AChild: TProcess; const ARequest: TCompilerRequest);
  public
    /// <summary>Läufer ohne laufende Prozesse, noch nicht abgebrochen.</summary>
    constructor Create;
    destructor Destroy; override;
    { ICompilerProcess }
    /// <inheritdoc/>
    function Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
    /// <inheritdoc/>
    procedure Cancel;
  end;

implementation

uses
  BaseUnix,
  Atlas.Linux.Process.ExitCodes;

const
  /// <summary>So viel gibt ein Prozess mit LowPriority nach (nice); 19 ist am meisten.</summary>
  cLowPriority = 10;
  /// <summary>getpriority meldet 20 minus nice-Wert, damit kein Ergebnis negativ ist.</summary>
  cNiceBase = 20;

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
  FProcesses := TCompilerProcessList<TProcess>.Create;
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

procedure RaiseCancelled(const ARequest: TCompilerRequest);
begin
  raise ECompilerCancelled.CreateFmt('%s: abgebrochen', [ExtractFileName(ARequest.Executable)]);
end;

/// <summary>Liest die Ausgabe des Kindprozesses bis zum Ende und gibt sie zeilenweise an AOnLine.</summary>
procedure ReadOutput(AChild: TProcess; const AOnLine: TCompilerLineEvent);
var
  mBuffer: array[0..4095] of Byte;
  mBytesRead, mStart: Integer;
  mPending: TBytes;
begin
  mPending := nil;
  repeat
    mBytesRead := AChild.Output.Read(mBuffer, SizeOf(mBuffer));
    if mBytesRead <= 0 then
    begin
      Break;
    end;
    mStart := Length(mPending);
    SetLength(mPending, mStart + mBytesRead);
    Move(mBuffer[0], mPending[mStart], mBytesRead);
    TCompilerOutputLines.EmitComplete(mPending, TEncoding.UTF8, AOnLine);
  until False;
  if Length(mPending) > 0 then
  begin
    TCompilerOutputLines.Emit(mPending, 0, Length(mPending), TEncoding.UTF8, AOnLine);
  end;
end;

procedure TProcessRunner.Join(ASender: TObject);
begin
  TLinuxExitCodes.EndWithParent;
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

function TProcessRunner.ForkEventOf(const ARequest: TCompilerRequest): TProcessForkEvent;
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

procedure TProcessRunner.StartChild(AChild: TProcess; const ARequest: TCompilerRequest);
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
      Exception.RaiseOuterException(ECompilerError.CreateFmt('%s lässt sich nicht starten: %s',
        [ARequest.Executable, E.Message]));
  end;
  // Kein stdin: Der Kindprozess soll nie auf eine Eingabe warten.
  AChild.CloseInput;
end;

function TProcessRunner.Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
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
      ReadOutput(mChild, AOnLine);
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
