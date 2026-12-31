/// <summary>Logik des Profilers für das Hosting, umgesetzt mit den Internals des Features (#2057, #3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Profiler;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.Profiler,
  Atlas.Text.Profile.Contract;

type
  /// <summary>Setzt IAtlasDebugProfilerLogic um.</summary>
  TAtlasDebugProfilerLogic = class(TInterfacedObject, IAtlasDebugProfilerLogic)
  public
    /// <inheritdoc/>
    function StartArguments(const ATarget: TAtlasProfilerTarget): string;
    /// <inheritdoc/>
    function ReadStart(const AJson: string; out AAnswer: TAtlasProfilerStartAnswer): Boolean;
    /// <inheritdoc/>
    function ReadStatus(const AJson: string; out AAnswer: TAtlasProfilerStatusAnswer): Boolean;
    /// <inheritdoc/>
    function ReadStop(const AJson: string; out AAnswer: TAtlasProfilerStopAnswer): Boolean;
    /// <inheritdoc/>
    function MethodRows(const AProfile: TAtlasProfile; AOwnOnly: Boolean;
      const AFormat: TFormatSettings): TArray<TAtlasProfileRow>;
    /// <inheritdoc/>
    function CompareRows(const ABefore, AAfter: TAtlasProfile; AOwnOnly: Boolean;
      const AFormat: TFormatSettings): TArray<TAtlasProfileRow>;
    /// <inheritdoc/>
    function PreviousRun(const AFiles: TArray<string>; const ACurrent: string): string;
    /// <inheritdoc/>
    function RunTitle(const AFileName: string): string;
    /// <inheritdoc/>
    function Toggle(ABusy, ARunning: Boolean; AProcessId: Cardinal): TAtlasProfilerToggle;
    /// <inheritdoc/>
    function ActsAsToggle(ABusy, ARunning: Boolean): Boolean;
    /// <inheritdoc/>
    function SelectedRun(const ARuns: TArray<string>; const ASelect: string): Integer;
    /// <inheritdoc/>
    function ResultFile(const APath, AFileName: string): string;
    /// <inheritdoc/>
    function IsLoaded(const ALoadedPath, APath: string): Boolean;
    /// <inheritdoc/>
    function EditorLine(ALine: Integer): Integer;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.Profiler,
  Atlas.IDE.Debugger.Debug.Internals.ProfilerFlow;

{ TAtlasDebugProfilerLogic }

function TAtlasDebugProfilerLogic.StartArguments(const ATarget: TAtlasProfilerTarget): string;
begin
  Result := TAtlasProfilerProtocol.StartArguments(ATarget);
end;

function TAtlasDebugProfilerLogic.ReadStart(const AJson: string; out AAnswer: TAtlasProfilerStartAnswer): Boolean;
begin
  Result := TAtlasProfilerProtocol.ReadStart(AJson, AAnswer);
end;

function TAtlasDebugProfilerLogic.ReadStatus(const AJson: string; out AAnswer: TAtlasProfilerStatusAnswer): Boolean;
begin
  Result := TAtlasProfilerProtocol.ReadStatus(AJson, AAnswer);
end;

function TAtlasDebugProfilerLogic.ReadStop(const AJson: string; out AAnswer: TAtlasProfilerStopAnswer): Boolean;
begin
  Result := TAtlasProfilerProtocol.ReadStop(AJson, AAnswer);
end;

function TAtlasDebugProfilerLogic.MethodRows(const AProfile: TAtlasProfile; AOwnOnly: Boolean;
  const AFormat: TFormatSettings): TArray<TAtlasProfileRow>;
begin
  Result := TAtlasProfileTable.MethodRows(AProfile, AOwnOnly, AFormat);
end;

function TAtlasDebugProfilerLogic.CompareRows(const ABefore, AAfter: TAtlasProfile; AOwnOnly: Boolean;
  const AFormat: TFormatSettings): TArray<TAtlasProfileRow>;
begin
  Result := TAtlasProfileTable.CompareRows(ABefore, AAfter, AOwnOnly, AFormat);
end;

function TAtlasDebugProfilerLogic.PreviousRun(const AFiles: TArray<string>; const ACurrent: string): string;
begin
  Result := TAtlasProfileTable.PreviousRun(AFiles, ACurrent);
end;

function TAtlasDebugProfilerLogic.RunTitle(const AFileName: string): string;
begin
  Result := TAtlasProfileTable.RunTitle(AFileName);
end;

function TAtlasDebugProfilerLogic.Toggle(ABusy, ARunning: Boolean; AProcessId: Cardinal): TAtlasProfilerToggle;
begin
  Result := TAtlasProfilerFlow.Toggle(ABusy, ARunning, AProcessId);
end;

function TAtlasDebugProfilerLogic.ActsAsToggle(ABusy, ARunning: Boolean): Boolean;
begin
  Result := TAtlasProfilerFlow.ActsAsToggle(ABusy, ARunning);
end;

function TAtlasDebugProfilerLogic.SelectedRun(const ARuns: TArray<string>; const ASelect: string): Integer;
begin
  Result := TAtlasProfilerFlow.SelectedRun(ARuns, ASelect);
end;

function TAtlasDebugProfilerLogic.ResultFile(const APath, AFileName: string): string;
begin
  Result := TAtlasProfilerFlow.ResultFile(APath, AFileName);
end;

function TAtlasDebugProfilerLogic.IsLoaded(const ALoadedPath, APath: string): Boolean;
begin
  Result := TAtlasProfilerFlow.IsLoaded(ALoadedPath, APath);
end;

function TAtlasDebugProfilerLogic.EditorLine(ALine: Integer): Integer;
begin
  Result := TAtlasProfilerFlow.EditorLine(ALine);
end;

end.
