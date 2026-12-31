/// <summary>Logik der Zugriffsverletzungen für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Bereichs AccessViolation für das Hosting (#3093): füllt TAtlasDebugAccessViolationLogic aus Root und
/// legt sie in TAtlasDebugAccessViolationSlot ab (Atlas.IDE.Debugger.Debug.Hosting.StopsLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.AccessViolation;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.AccessViolation;

/// <summary>Logik aus Root.</summary>
function AccessViolationLogic: TAtlasDebugAccessViolationLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseAccessViolationLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseAccessViolationLogic;

implementation

uses
  Atlas.Plugin.Lsp.Contract.AccessChains,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Internals.AccessViolation;

function AccessViolationLogic: TAtlasDebugAccessViolationLogic;
begin
  Result.NewAnalysis :=
    function(const AChains: TAtlasAvChains; const AMessage: TAtlasAvMessage; APointerSize: Integer;
      AAllowCalls: Boolean): IAtlasAvAnalysis
    begin
      Result := TAtlasAvAnalysis.Create(AChains, AMessage, APointerSize, AAllowCalls);
    end;
  Result.ParseMessage :=
    function(const AClassName, AMessage: string): TAtlasAvMessage
    begin
      Result := TAtlasAvMessage.Parse(AClassName, AMessage);
    end;
  Result.StopPlace :=
    function(const AFileName: string; ALine: Integer): string
    begin
      Result := TAtlasAvStop.Place(AFileName, ALine);
    end;
  Result.StopHeader :=
    function(const AException: TAtlasDebugException; const APlace: string): string
    begin
      Result := TAtlasAvStop.Header(AException, APlace);
    end;
  Result.StopModuleOnly :=
    function(const AFrames: TAtlasDebugFrames): Boolean
    begin
      Result := TAtlasAvStop.ModuleOnly(AFrames);
    end;
  Result.StopWaitStep :=
    function(AStillStopped: Boolean; AElapsedMs, ALimitMs: UInt64; AModal: Boolean;
      var AQuiet: Integer): TAtlasAvWaitStep
    begin
      Result := TAtlasAvStop.WaitStep(AStillStopped, AElapsedMs, ALimitMs, AModal, AQuiet);
    end;
  Result.StopFailure :=
    function(const AChains: TAtlasAvChains): TAtlasAvFailure
    begin
      Result := TAtlasAvStop.Failure(AChains);
    end;
  Result.StopUnderline :=
    function(const AVerdict: TAtlasAvVerdict; const ALines: TArray<string>;
      out ARange: TAtlasAvUnderlineRange): Boolean
    begin
      Result := TAtlasAvStop.Underline(AVerdict, ALines, ARange);
    end;
  Result.HexText :=
    function(AValue: UInt64): string
    begin
      Result := TAtlasAvValues.HexText(AValue);
    end;
  Result.IsFreedPattern :=
    function(AValue: UInt64; APointerSize: Integer): Boolean
    begin
      Result := TAtlasAvValues.IsFreedPattern(AValue, APointerSize);
    end;
end;

procedure UseAccessViolationLogic;
begin
  TAtlasDebugAccessViolationSlot.Use(AccessViolationLogic);
end;

procedure ReleaseAccessViolationLogic;
begin
  TAtlasDebugAccessViolationSlot.Release;
end;

end.
