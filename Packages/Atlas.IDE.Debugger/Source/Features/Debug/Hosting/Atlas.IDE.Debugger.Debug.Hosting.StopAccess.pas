/// <summary>Halt der Debug-Sitzung aus der Open Tools API für die Adapters des Features.</summary>
/// <remarks>
/// Setzt IAtlasDebugStopAccess um: Aufrufstapel und eigener Code (#578) aus der Debug-Sitzung, die Exception des
/// Halts aus dem Exception-Verlauf (#517), Auswerten über TAtlasIdeDebugEvaluator mit der Zeitgrenze der
/// Visualisierer. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.StopAccess;

interface

uses
  Atlas.Plugin.Settings.Contract.VisualizerKinds,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.Session,
  Atlas.IDE.Debugger.Debug.Contract.StopAccess,
  Atlas.IDE.Debugger.Debug.Hosting.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Halt der Debug-Sitzung aus der Open Tools API.</summary>
  TAtlasIdeDebugStopAccess = class(TInterfacedObject, IAtlasDebugStopAccess)
  private
    FDebug: TAtlasDebugContext;
    FExceptions: TAtlasIdeDebugExceptions;
    /// <summary>Zuletzt aufgenommener Halt wegen einer Exception (für Klasse und Meldung).</summary>
    FLast: TAtlasDebugExceptionStop;
    /// <summary>Halt zu FLast samt Sitzung: Die Nummer allein trifft auch einen Halt der nächsten (#4573).</summary>
    FLastStop: TAtlasDebugStopId;
    FHandler: Integer;
    /// <summary>Merkt den Halt an der Exception AStop.</summary>
    procedure ExceptionTaken(const AStop: TAtlasDebugExceptionStop);
  public
    /// <summary>Meldet sich beim Exception-Verlauf an.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AExceptions: TAtlasIdeDebugExceptions);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Stopped: Boolean;
    /// <inheritdoc/>
    function StopCount: Integer;
    /// <inheritdoc/>
    function ReadFrames(AMax: Integer; out AFrames: TAtlasDebugFrames): Boolean;
    /// <inheritdoc/>
    function Resolve(const AFileName: string): string;
    /// <inheritdoc/>
    function StopException(out AExceptionClass, AMessage: string): Boolean;
    /// <inheritdoc/>
    function Evaluate(const AExpression: string; AEvaluation: TAtlasVisualizerEvaluation;
      out AText: string): Boolean;
  end;

implementation

uses
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluator;

{ TAtlasIdeDebugStopAccess }

constructor TAtlasIdeDebugStopAccess.Create(ADebug: TAtlasDebugContext; AExceptions: TAtlasIdeDebugExceptions);
begin
  FDebug := ADebug;
  FExceptions := AExceptions;
  inherited Create;
  FHandler := FExceptions.AddExceptionHandler(ExceptionTaken);
end;

destructor TAtlasIdeDebugStopAccess.Destroy;
begin
  FExceptions.RemoveExceptionHandler(FHandler);
  inherited Destroy;
end;

procedure TAtlasIdeDebugStopAccess.ExceptionTaken(const AStop: TAtlasDebugExceptionStop);
begin
  FLast := AStop;
  FLastStop := TAtlasDebugStopId.Create(FDebug.Session.SessionNumber, AStop.Stop);
end;

function TAtlasIdeDebugStopAccess.Stopped: Boolean;
begin
  Result := TAtlasIdeDebugSession.StoppedThread <> nil;
end;

function TAtlasIdeDebugStopAccess.StopCount: Integer;
begin
  Result := FDebug.Session.StopCount;
end;

function TAtlasIdeDebugStopAccess.ReadFrames(AMax: Integer; out AFrames: TAtlasDebugFrames): Boolean;
var
  mThread: IOTAThread;
begin
  AFrames := nil;
  mThread := TAtlasIdeDebugSession.StoppedThread;
  Result := (mThread <> nil) and
    (TAtlasIdeDebugSession.ReadStack(mThread, AMax, AFrames) = TAtlasDebugStackRead.Ready);
  if Result then
  begin
    FDebug.Sources.MarkFrames(AFrames);
  end;
end;

function TAtlasIdeDebugStopAccess.Resolve(const AFileName: string): string;
begin
  Result := FDebug.Sources.Resolve(AFileName);
end;

function TAtlasIdeDebugStopAccess.StopException(out AExceptionClass, AMessage: string): Boolean;
begin
  AExceptionClass := '';
  AMessage := '';
  Result := FLastStop.Same(TAtlasDebugStopId.Create(FDebug.Session.SessionNumber,
    FDebug.Session.StopCount));
  if Result then
  begin
    AExceptionClass := FLast.Exception.ExceptionClass;
    AMessage := FLast.Exception.Message;
  end;
end;

function TAtlasIdeDebugStopAccess.Evaluate(const AExpression: string; AEvaluation: TAtlasVisualizerEvaluation;
  out AText: string): Boolean;
begin
  Result := TAtlasIdeDebugEvaluator.Evaluate(AExpression, AEvaluation,
    TAtlasDebuggerSettings.Current.DebugVisualizerTimeoutMs, AText);
end;

end.
