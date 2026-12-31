/// <summary>Logik der Steuerung durch den Assistenten für das Hosting: setzt die Logik aus der Root und nimmt sie beim
/// Abmelden zurück.</summary>
/// <remarks>
/// Logik des Bereichs AssistantControl für das Hosting (#3093): füllt TAtlasDebugAssistantControlLogic aus Root und
/// legt sie in TAtlasDebugAssistantControlSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.AssistantControl;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.AssistantControl;

/// <summary>Logik aus Root.</summary>
function AssistantControlLogic: TAtlasDebugAssistantControlLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseAssistantControlLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseAssistantControlLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck,
  Atlas.Plugin.DebugControl.Contract,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Internals.AssistantControl;

function AssistantControlLogic: TAtlasDebugAssistantControlLogic;
begin
  Result.AssistantParameters :=
    function(const AExisting: string; const ALaunch: TAtlasDebugControlLaunch): string
    begin
      Result := TAtlasDebugAssistantControl.Parameters(AExisting, ALaunch);
    end;
  Result.AssistantNeedsParameters :=
    function(const ALaunch: TAtlasDebugControlLaunch): Boolean
    begin
      Result := TAtlasDebugAssistantControl.NeedsParameters(ALaunch);
    end;
  Result.AssistantFrames :=
    function(const AFrames: TAtlasDebugFrames; AMax: Integer): TArray<TAtlasDebugControlFrame>
    begin
      Result := TAtlasDebugAssistantControl.Frames(AFrames, AMax);
    end;
  Result.AssistantLocation :=
    function(const AFrames: TAtlasDebugFrames; out AFileName: string; out ALine: Integer): Boolean
    begin
      Result := TAtlasDebugAssistantControl.Location(AFrames, AFileName, ALine);
    end;
  Result.AssistantStopOf :=
    function(AException, ABreakpoint, AStepped: Boolean): TAtlasDebugAssistantStop
    begin
      Result := TAtlasDebugAssistantControl.StopOf(AException, ABreakpoint, AStepped);
    end;
  Result.AssistantStopName :=
    function(AStop: TAtlasDebugAssistantStop): string
    begin
      Result := TAtlasDebugAssistantControl.cStopNames[AStop];
    end;
  Result.AssistantWarning :=
    function(const AProblem: TAtlasBreakpointProblem; const AText: string): TAtlasDebugControlWarning
    begin
      Result := TAtlasDebugAssistantControl.Warning(AProblem, AText);
    end;
end;

procedure UseAssistantControlLogic;
begin
  TAtlasDebugAssistantControlSlot.Use(AssistantControlLogic);
end;

procedure ReleaseAssistantControlLogic;
begin
  TAtlasDebugAssistantControlSlot.Release;
end;

end.
