/// <summary>Halt der Debug-Sitzung für andere Module (#1873): stellt IAtlasDebugStopSource bereit.</summary>
/// <remarks>
/// Halt der Debug-Sitzung für andere Module (#1873): stellt
/// IAtlasDebugStopSource bereit. Das Modul Tests („Test daraus anlegen …“)
/// fragt den Vertrag über die Registry und kennt den Debugger nicht.
///   - StopFrame: Rahmen des Halts. Steht der oberste Rahmen in eigenem Code
///     (#578), ist er es und wird ausgewertet; sonst der erste eigene Rahmen
///     (Exception in RTL oder VCL), dessen Werte nur aus der Kopfzeile kommen.
///     Klasse und Meldung der Exception, wenn der Exception-Verlauf (#517)
///     diesen Halt aufgenommen hat.
///   - Evaluate: über TAtlasIdeDebugEvaluator ohne Nebenwirkungen (nur Felder),
///     auf Wunsch mit Gettern; Zeitgrenze wie bei den Visualisierern.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.StopSourceAdapter;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.Exceptions,
  Atlas.IDE.Base.Foundation.DebugStop;

type
  TAtlasIdeDebugStopSource = class(TInterfacedObject, IAtlasDebugStopSource)
  private class var
    /// <summary>Zuletzt aufgenommener Halt wegen einer Exception (für Klasse und Meldung).</summary>
    FLast: TAtlasDebugExceptionStop;
    FHandler: Integer;
    /// <summary>Merkt den Halt an der Exception AStop.</summary>
    class procedure ExceptionTaken(const AStop: TAtlasDebugExceptionStop); static;
  public
    /// <summary>Legt die Quelle an und meldet sich für Exceptions an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    function StopFrame(out AFrame: TAtlasDebugStopFrame): Boolean;
    /// <inheritdoc/>
    function Evaluate(const AExpression: string; AProperties: Boolean; out AText: string): Boolean;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  ToolsAPI,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.Sources,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluator,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

{ TAtlasIdeDebugStopSource }

constructor TAtlasIdeDebugStopSource.Create;
begin
  inherited Create;
  FLast := Default(TAtlasDebugExceptionStop);
  FHandler := TAtlasIdeDebugExceptions.AddExceptionHandler(ExceptionTaken);
end;

destructor TAtlasIdeDebugStopSource.Destroy;
begin
  TAtlasIdeDebugExceptions.RemoveExceptionHandler(FHandler);
  FHandler := 0;
  FLast := Default(TAtlasDebugExceptionStop);
  inherited Destroy;
end;

class procedure TAtlasIdeDebugStopSource.ExceptionTaken(const AStop: TAtlasDebugExceptionStop);
begin
  FLast := AStop;
end;

function TAtlasIdeDebugStopSource.StopFrame(out AFrame: TAtlasDebugStopFrame): Boolean;
var
  mThread: IOTAThread;
  mFrames: TAtlasDebugFrames;
  mIndex: Integer;
begin
  AFrame := Default(TAtlasDebugStopFrame);
  mThread := TAtlasIdeDebugSession.StoppedThread;
  if (mThread = nil) or (TAtlasIdeDebugSession.ReadStack(mThread, cAtlasDebugMaxFrames,
    mFrames) <> TAtlasDebugStackRead.Ready) then
  begin
    Exit(False);
  end;
  TAtlasIdeDebugSources.MarkFrames(mFrames);
  // Erster eigener Rahmen mit Quelltext, ohne eigenen der oberste mit Quelltext.
  mIndex := TAtlasDebugCallStackSlot.Get.LocationIndex(mFrames, True);
  if mIndex < 0 then
  begin
    Exit(False);
  end;
  AFrame.FileName := TAtlasIdeDebugSources.Resolve(mFrames[mIndex].FileName);
  if AFrame.FileName = '' then
  begin
    AFrame.FileName := mFrames[mIndex].FileName;
  end;
  AFrame.Line := mFrames[mIndex].Line;
  AFrame.Header := mFrames[mIndex].Header;
  AFrame.Current := mIndex = 0;
  if FLast.Stop = TAtlasIdeDebugSession.StopCount then
  begin
    AFrame.ExceptionClass := FLast.Exception.ExceptionClass;
    AFrame.ExceptionMessage := FLast.Exception.Message;
  end;
  Result := True;
end;

function TAtlasIdeDebugStopSource.Evaluate(const AExpression: string; AProperties: Boolean;
  out AText: string): Boolean;
var
  mEvaluation: TAtlasVisualizerEvaluation;
begin
  mEvaluation := TAtlasVisualizerEvaluation.Fields;
  if AProperties then
  begin
    mEvaluation := TAtlasVisualizerEvaluation.Properties;
  end;
  Result := TAtlasIdeDebugEvaluator.Evaluate(AExpression, mEvaluation,
    TAtlasDebuggerSettings.Current.DebugVisualizerTimeoutMs, AText);
end;

end.
