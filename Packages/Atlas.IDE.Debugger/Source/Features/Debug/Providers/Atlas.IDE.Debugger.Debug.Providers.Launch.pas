/// <summary>Logik der Startverbünde für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik der Startverbünde (#867) für das Hosting (#3093): füllt TAtlasDebugLaunchLogic mit
/// Atlas.IDE.Debugger.Debug.Internals.LaunchGroups und .LaunchProcesses (Root).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Launch;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Launch;

/// <summary>Logik aus Root.</summary>
function LaunchLogic: TAtlasDebugLaunchLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseLaunchLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseLaunchLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.IDE.Debugger.Debug.Internals.LaunchGroups,
  Atlas.IDE.Debugger.Debug.Internals.LaunchProcesses;

function LaunchLogic: TAtlasDebugLaunchLogic;
begin
  Result.NewRun :=
    function(const AGroup: TAtlasLaunchGroup): IAtlasLaunchRun
    begin
      Result := TAtlasLaunchRun.Create(AGroup);
    end;
  Result.Parse :=
    function(const AJson: string; out AProblems: TArray<string>): TAtlasLaunchGroupList
    begin
      Result := TAtlasLaunchGroups.Parse(AJson, AProblems);
    end;
  Result.IndexOf :=
    function(const AGroups: TAtlasLaunchGroupList; const AName: string): Integer
    begin
      Result := TAtlasLaunchGroups.IndexOf(AGroups, AName);
    end;
  Result.StateOf :=
    function(AAlive, APaused: Boolean): TAtlasLaunchProcessState
    begin
      Result := TAtlasLaunchProcesses.StateOf(AAlive, APaused);
    end;
  Result.StatusText :=
    function(const AStarted: TAtlasLaunchStartedList; const AStates: TArray<TAtlasLaunchProcessState>;
      const ATexts: TAtlasLaunchStateTexts): string
    begin
      Result := TAtlasLaunchProcesses.StatusText(AStarted, AStates, ATexts);
    end;
  Result.AnyRunning :=
    function(const AStates: TArray<TAtlasLaunchProcessState>): Boolean
    begin
      Result := TAtlasLaunchProcesses.AnyRunning(AStates);
    end;
  Result.FindDebugged :=
    function(const AStarted: TAtlasLaunchStartedList; APid: Cardinal; out AFound: TAtlasLaunchStarted): Boolean
    begin
      Result := TAtlasLaunchProcesses.FindDebugged(AStarted, APid, AFound);
    end;
  Result.NextIndex :=
    function(const APids: TArray<Cardinal>; ACurrent: Cardinal): Integer
    begin
      Result := TAtlasLaunchProcesses.NextIndex(APids, ACurrent);
    end;
  Result.NeedsProbe :=
    function(const AItem: TAtlasLaunchItem; out APort: Integer): Boolean
    begin
      Result := TAtlasLaunchProcesses.NeedsProbe(AItem, APort);
    end;
  Result.DoneLongEnough :=
    function(var ADoneAt: UInt64; ANowMs, ADelayMs: UInt64): Boolean
    begin
      Result := TAtlasLaunchProcesses.DoneLongEnough(ADoneAt, ANowMs, ADelayMs);
    end;
end;

procedure UseLaunchLogic;
begin
  TAtlasDebugLaunchSlot.Use(LaunchLogic);
end;

procedure ReleaseLaunchLogic;
begin
  TAtlasDebugLaunchSlot.Release;
end;

end.
