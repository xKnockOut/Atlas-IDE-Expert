/// <summary>Logik des Profilers für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Profilers (#2057) für das Hosting (#3093): füllt TAtlasDebugProfilerLogic mit
/// Atlas.IDE.Debugger.Debug.Internals.Profiler und .ProfilerFlow (Root).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Profiler;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Profiler;

/// <summary>Logik aus Root.</summary>
function ProfilerLogic: TAtlasDebugProfilerLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseProfilerLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseProfilerLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  System.SysUtils,
  Atlas.Text.Profile.Contract,
  Atlas.IDE.Debugger.Debug.Internals.Profiler,
  Atlas.IDE.Debugger.Debug.Internals.ProfilerFlow;

procedure AddProfilerProtocol(var ALogic: TAtlasDebugProfilerLogic);
begin
  ALogic.StartArguments :=
    function(const ATarget: TAtlasProfilerTarget): string
    begin
      Result := TAtlasProfilerProtocol.StartArguments(ATarget);
    end;
  ALogic.ReadStart :=
    function(const AJson: string; out AAnswer: TAtlasProfilerStartAnswer): Boolean
    begin
      Result := TAtlasProfilerProtocol.ReadStart(AJson, AAnswer);
    end;
  ALogic.ReadStatus :=
    function(const AJson: string; out AAnswer: TAtlasProfilerStatusAnswer): Boolean
    begin
      Result := TAtlasProfilerProtocol.ReadStatus(AJson, AAnswer);
    end;
  ALogic.ReadStop :=
    function(const AJson: string; out AAnswer: TAtlasProfilerStopAnswer): Boolean
    begin
      Result := TAtlasProfilerProtocol.ReadStop(AJson, AAnswer);
    end;
end;

procedure AddProfileTable(var ALogic: TAtlasDebugProfilerLogic);
begin
  ALogic.MethodRows :=
    function(const AProfile: TAtlasProfile; AOwnOnly: Boolean;
      const AFormat: TFormatSettings): TArray<TAtlasProfileRow>
    begin
      Result := TAtlasProfileTable.MethodRows(AProfile, AOwnOnly, AFormat);
    end;
  ALogic.CompareRows :=
    function(const ABefore, AAfter: TAtlasProfile; AOwnOnly: Boolean;
      const AFormat: TFormatSettings): TArray<TAtlasProfileRow>
    begin
      Result := TAtlasProfileTable.CompareRows(ABefore, AAfter, AOwnOnly, AFormat);
    end;
  ALogic.PreviousRun :=
    function(const AFiles: TArray<string>; const ACurrent: string): string
    begin
      Result := TAtlasProfileTable.PreviousRun(AFiles, ACurrent);
    end;
  ALogic.RunTitle :=
    function(const AFileName: string): string
    begin
      Result := TAtlasProfileTable.RunTitle(AFileName);
    end;
end;

procedure AddProfilerFlow(var ALogic: TAtlasDebugProfilerLogic);
begin
  ALogic.Toggle :=
    function(ABusy, ARunning: Boolean; AProcessId: Cardinal): TAtlasProfilerToggle
    begin
      Result := TAtlasProfilerFlow.Toggle(ABusy, ARunning, AProcessId);
    end;
  ALogic.ActsAsToggle :=
    function(ABusy, ARunning: Boolean): Boolean
    begin
      Result := TAtlasProfilerFlow.ActsAsToggle(ABusy, ARunning);
    end;
  ALogic.SelectedRun :=
    function(const ARuns: TArray<string>; const ASelect: string): Integer
    begin
      Result := TAtlasProfilerFlow.SelectedRun(ARuns, ASelect);
    end;
  ALogic.ResultFile :=
    function(const APath, AFileName: string): string
    begin
      Result := TAtlasProfilerFlow.ResultFile(APath, AFileName);
    end;
  ALogic.IsLoaded :=
    function(const ALoadedPath, APath: string): Boolean
    begin
      Result := TAtlasProfilerFlow.IsLoaded(ALoadedPath, APath);
    end;
  ALogic.EditorLine :=
    function(ALine: Integer): Integer
    begin
      Result := TAtlasProfilerFlow.EditorLine(ALine);
    end;
end;

function ProfilerLogic: TAtlasDebugProfilerLogic;
begin
  Result := Default(TAtlasDebugProfilerLogic);
  AddProfilerProtocol(Result);
  AddProfileTable(Result);
  AddProfilerFlow(Result);
end;

procedure UseProfilerLogic;
begin
  TAtlasDebugProfilerSlot.Use(ProfilerLogic);
end;

procedure ReleaseProfilerLogic;
begin
  TAtlasDebugProfilerSlot.Release;
end;

end.
