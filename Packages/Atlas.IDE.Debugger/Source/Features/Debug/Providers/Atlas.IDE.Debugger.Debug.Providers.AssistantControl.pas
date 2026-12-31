/// <summary>Logik der Steuerung durch den Assistenten für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.AssistantControl;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.AssistantControl,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck,
  Atlas.Plugin.DebugControl.Contract,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

type
  /// <summary>Setzt IAtlasDebugAssistantControlLogic um.</summary>
  TAtlasDebugAssistantControlLogic = class(TInterfacedObject, IAtlasDebugAssistantControlLogic)
  public
    /// <inheritdoc/>
    function AssistantParameters(const AExisting: string; const ALaunch: TAtlasDebugControlLaunch): string;
    /// <inheritdoc/>
    function AssistantNeedsParameters(const ALaunch: TAtlasDebugControlLaunch): Boolean;
    /// <inheritdoc/>
    function AssistantFrames(const AFrames: TAtlasDebugFrames; AMax: Integer): TArray<TAtlasDebugControlFrame>;
    /// <inheritdoc/>
    function AssistantLocation(const AFrames: TAtlasDebugFrames; out AFileName: string; out ALine: Integer): Boolean;
    /// <inheritdoc/>
    function AssistantStopOf(AException, ABreakpoint, AStepped: Boolean): TAtlasDebugAssistantStop;
    /// <inheritdoc/>
    function AssistantStopName(AStop: TAtlasDebugAssistantStop): string;
    /// <inheritdoc/>
    function AssistantWarning(const AProblem: TAtlasBreakpointProblem; const AText: string): TAtlasDebugControlWarning;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.AssistantControl;

{ TAtlasDebugAssistantControlLogic }

function TAtlasDebugAssistantControlLogic.AssistantParameters(const AExisting: string;
  const ALaunch: TAtlasDebugControlLaunch): string;
begin
  Result := TAtlasDebugAssistantControl.Parameters(AExisting, ALaunch);
end;

function TAtlasDebugAssistantControlLogic.AssistantNeedsParameters(const ALaunch: TAtlasDebugControlLaunch): Boolean;
begin
  Result := TAtlasDebugAssistantControl.NeedsParameters(ALaunch);
end;

function TAtlasDebugAssistantControlLogic.AssistantFrames(const AFrames: TAtlasDebugFrames;
  AMax: Integer): TArray<TAtlasDebugControlFrame>;
begin
  Result := TAtlasDebugAssistantControl.Frames(AFrames, AMax);
end;

function TAtlasDebugAssistantControlLogic.AssistantLocation(const AFrames: TAtlasDebugFrames; out AFileName: string;
  out ALine: Integer): Boolean;
begin
  Result := TAtlasDebugAssistantControl.Location(AFrames, AFileName, ALine);
end;

function TAtlasDebugAssistantControlLogic.AssistantStopOf(AException, ABreakpoint,
  AStepped: Boolean): TAtlasDebugAssistantStop;
begin
  Result := TAtlasDebugAssistantControl.StopOf(AException, ABreakpoint, AStepped);
end;

function TAtlasDebugAssistantControlLogic.AssistantStopName(AStop: TAtlasDebugAssistantStop): string;
begin
  Result := TAtlasDebugAssistantControl.cStopNames[AStop];
end;

function TAtlasDebugAssistantControlLogic.AssistantWarning(const AProblem: TAtlasBreakpointProblem;
  const AText: string): TAtlasDebugControlWarning;
begin
  Result := TAtlasDebugAssistantControl.Warning(AProblem, AText);
end;

end.
