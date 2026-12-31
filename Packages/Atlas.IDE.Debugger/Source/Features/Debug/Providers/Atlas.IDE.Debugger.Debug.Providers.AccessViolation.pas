/// <summary>Logik der Zugriffsverletzungen für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.AccessViolation;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.AccessViolation,
  Atlas.Plugin.Lsp.Contract.AccessChains,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

type
  /// <summary>Setzt IAtlasDebugAccessViolationLogic um.</summary>
  TAtlasDebugAccessViolationLogic = class(TInterfacedObject, IAtlasDebugAccessViolationLogic)
  public
    /// <inheritdoc/>
    function NewAnalysis(const AChains: TAtlasAvChains; const AMessage: TAtlasAvMessage; APointerSize: Integer;
      AAllowCalls: Boolean): IAtlasAvAnalysis;
    /// <inheritdoc/>
    function ParseMessage(const AClassName, AMessage: string): TAtlasAvMessage;
    /// <inheritdoc/>
    function StopPlace(const AFileName: string; ALine: Integer): string;
    /// <inheritdoc/>
    function StopHeader(const AException: TAtlasDebugException; const APlace: string): string;
    /// <inheritdoc/>
    function StopModuleOnly(const AFrames: TAtlasDebugFrames): Boolean;
    /// <inheritdoc/>
    function StopWaitStep(AStillStopped: Boolean; AElapsedMs, ALimitMs: UInt64; AModal: Boolean;
      var AQuiet: Integer): TAtlasAvWaitStep;
    /// <inheritdoc/>
    function StopFailure(const AChains: TAtlasAvChains): TAtlasAvFailure;
    /// <inheritdoc/>
    function StopUnderline(const AVerdict: TAtlasAvVerdict; const ALines: TArray<string>;
      out ARange: TAtlasAvUnderlineRange): Boolean;
    /// <inheritdoc/>
    function HexText(AValue: UInt64): string;
    /// <inheritdoc/>
    function IsFreedPattern(AValue: UInt64; APointerSize: Integer): Boolean;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.AccessViolation;

{ TAtlasDebugAccessViolationLogic }

function TAtlasDebugAccessViolationLogic.NewAnalysis(const AChains: TAtlasAvChains; const AMessage: TAtlasAvMessage;
  APointerSize: Integer; AAllowCalls: Boolean): IAtlasAvAnalysis;
begin
  Result := TAtlasAvAnalysis.Create(AChains, AMessage, APointerSize, AAllowCalls);
end;

function TAtlasDebugAccessViolationLogic.ParseMessage(const AClassName, AMessage: string): TAtlasAvMessage;
begin
  Result := TAtlasAvMessage.Parse(AClassName, AMessage);
end;

function TAtlasDebugAccessViolationLogic.StopPlace(const AFileName: string; ALine: Integer): string;
begin
  Result := TAtlasAvStop.Place(AFileName, ALine);
end;

function TAtlasDebugAccessViolationLogic.StopHeader(const AException: TAtlasDebugException;
  const APlace: string): string;
begin
  Result := TAtlasAvStop.Header(AException, APlace);
end;

function TAtlasDebugAccessViolationLogic.StopModuleOnly(const AFrames: TAtlasDebugFrames): Boolean;
begin
  Result := TAtlasAvStop.ModuleOnly(AFrames);
end;

function TAtlasDebugAccessViolationLogic.StopWaitStep(AStillStopped: Boolean; AElapsedMs, ALimitMs: UInt64;
  AModal: Boolean; var AQuiet: Integer): TAtlasAvWaitStep;
begin
  Result := TAtlasAvStop.WaitStep(AStillStopped, AElapsedMs, ALimitMs, AModal, AQuiet);
end;

function TAtlasDebugAccessViolationLogic.StopFailure(const AChains: TAtlasAvChains): TAtlasAvFailure;
begin
  Result := TAtlasAvStop.Failure(AChains);
end;

function TAtlasDebugAccessViolationLogic.StopUnderline(const AVerdict: TAtlasAvVerdict; const ALines: TArray<string>;
  out ARange: TAtlasAvUnderlineRange): Boolean;
begin
  Result := TAtlasAvStop.Underline(AVerdict, ALines, ARange);
end;

function TAtlasDebugAccessViolationLogic.HexText(AValue: UInt64): string;
begin
  Result := TAtlasAvValues.HexText(AValue);
end;

function TAtlasDebugAccessViolationLogic.IsFreedPattern(AValue: UInt64; APointerSize: Integer): Boolean;
begin
  Result := TAtlasAvValues.IsFreedPattern(AValue, APointerSize);
end;

end.
