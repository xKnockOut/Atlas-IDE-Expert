/// <summary>Logik der Startverbünde für das Hosting, umgesetzt mit den Internals des Features (#867, #3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Launch;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Launch;

type
  /// <summary>Setzt IAtlasDebugLaunchLogic um.</summary>
  TAtlasDebugLaunchLogic = class(TInterfacedObject, IAtlasDebugLaunchLogic)
  public
    /// <inheritdoc/>
    function NewRun(const AGroup: TAtlasLaunchGroup): IAtlasLaunchRun;
    /// <inheritdoc/>
    function Parse(const AJson: string; out AProblems: TArray<string>): TAtlasLaunchGroupList;
    /// <inheritdoc/>
    function IndexOf(const AGroups: TAtlasLaunchGroupList; const AName: string): Integer;
    /// <inheritdoc/>
    function StateOf(AAlive, APaused: Boolean): TAtlasLaunchProcessState;
    /// <inheritdoc/>
    function StatusText(const AStarted: TAtlasLaunchStartedList; const AStates: TArray<TAtlasLaunchProcessState>;
      const ATexts: TAtlasLaunchStateTexts): string;
    /// <inheritdoc/>
    function AnyRunning(const AStates: TArray<TAtlasLaunchProcessState>): Boolean;
    /// <inheritdoc/>
    function FindDebugged(const AStarted: TAtlasLaunchStartedList; APid: Cardinal;
      out AFound: TAtlasLaunchStarted): Boolean;
    /// <inheritdoc/>
    function NextIndex(const APids: TArray<Cardinal>; ACurrent: Cardinal): Integer;
    /// <inheritdoc/>
    function NeedsProbe(const AItem: TAtlasLaunchItem; out APort: Integer): Boolean;
    /// <inheritdoc/>
    function DoneLongEnough(var ADoneAt: UInt64; ANowMs, ADelayMs: UInt64): Boolean;
    /// <inheritdoc/>
    function NewProbe(APort: Integer; APid: Cardinal): IAtlasLaunchProbe;
    /// <inheritdoc/>
    function StartProgram(const AExe, AArgs, AWorkingDir, AEnvironment: string): Cardinal;
    /// <inheritdoc/>
    function KillProgram(APid: Cardinal): Boolean;
    /// <inheritdoc/>
    function ProgramRunning(APid: Cardinal): Boolean;
  end;

implementation

uses
{$IFDEF MSWINDOWS}
  Atlas.IDE.Debugger.Debug.Internals.LaunchProbe,
  Atlas.IDE.Debugger.Debug.Internals.LaunchPrograms,
{$ENDIF}
  Atlas.IDE.Debugger.Debug.Internals.LaunchGroups,
  Atlas.IDE.Debugger.Debug.Internals.LaunchProcesses;

{ TAtlasDebugLaunchLogic }

function TAtlasDebugLaunchLogic.NewRun(const AGroup: TAtlasLaunchGroup): IAtlasLaunchRun;
begin
  Result := TAtlasLaunchRun.Create(AGroup);
end;

function TAtlasDebugLaunchLogic.Parse(const AJson: string; out AProblems: TArray<string>): TAtlasLaunchGroupList;
begin
  Result := TAtlasLaunchGroups.Parse(AJson, AProblems);
end;

function TAtlasDebugLaunchLogic.IndexOf(const AGroups: TAtlasLaunchGroupList; const AName: string): Integer;
begin
  Result := TAtlasLaunchGroups.IndexOf(AGroups, AName);
end;

function TAtlasDebugLaunchLogic.StateOf(AAlive, APaused: Boolean): TAtlasLaunchProcessState;
begin
  Result := TAtlasLaunchProcesses.StateOf(AAlive, APaused);
end;

function TAtlasDebugLaunchLogic.StatusText(const AStarted: TAtlasLaunchStartedList;
  const AStates: TArray<TAtlasLaunchProcessState>; const ATexts: TAtlasLaunchStateTexts): string;
begin
  Result := TAtlasLaunchProcesses.StatusText(AStarted, AStates, ATexts);
end;

function TAtlasDebugLaunchLogic.AnyRunning(const AStates: TArray<TAtlasLaunchProcessState>): Boolean;
begin
  Result := TAtlasLaunchProcesses.AnyRunning(AStates);
end;

function TAtlasDebugLaunchLogic.FindDebugged(const AStarted: TAtlasLaunchStartedList; APid: Cardinal;
  out AFound: TAtlasLaunchStarted): Boolean;
begin
  Result := TAtlasLaunchProcesses.FindDebugged(AStarted, APid, AFound);
end;

function TAtlasDebugLaunchLogic.NextIndex(const APids: TArray<Cardinal>; ACurrent: Cardinal): Integer;
begin
  Result := TAtlasLaunchProcesses.NextIndex(APids, ACurrent);
end;

function TAtlasDebugLaunchLogic.NeedsProbe(const AItem: TAtlasLaunchItem; out APort: Integer): Boolean;
begin
  Result := TAtlasLaunchProcesses.NeedsProbe(AItem, APort);
end;

function TAtlasDebugLaunchLogic.DoneLongEnough(var ADoneAt: UInt64; ANowMs, ADelayMs: UInt64): Boolean;
begin
  Result := TAtlasLaunchProcesses.DoneLongEnough(ADoneAt, ANowMs, ADelayMs);
end;

function TAtlasDebugLaunchLogic.NewProbe(APort: Integer; APid: Cardinal): IAtlasLaunchProbe;
begin
{$IFDEF MSWINDOWS}
  Result := TAtlasLaunchProbe.Create(APort, APid);
{$ELSE}
  Result := nil;
{$ENDIF}
end;

function TAtlasDebugLaunchLogic.StartProgram(const AExe, AArgs, AWorkingDir, AEnvironment: string): Cardinal;
begin
{$IFDEF MSWINDOWS}
  Result := TAtlasLaunchPrograms.Start(AExe, AArgs, AWorkingDir, AEnvironment);
{$ELSE}
  Result := 0;
{$ENDIF}
end;

function TAtlasDebugLaunchLogic.KillProgram(APid: Cardinal): Boolean;
begin
{$IFDEF MSWINDOWS}
  Result := TAtlasLaunchPrograms.Kill(APid);
{$ELSE}
  Result := False;
{$ENDIF}
end;

function TAtlasDebugLaunchLogic.ProgramRunning(APid: Cardinal): Boolean;
begin
{$IFDEF MSWINDOWS}
  Result := TAtlasLaunchPrograms.Running(APid);
{$ELSE}
  Result := False;
{$ENDIF}
end;

end.
