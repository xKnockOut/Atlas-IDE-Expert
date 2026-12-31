/// <summary>Halt der Debug-Sitzung für andere Module (#1873): stellt IAtlasDebugStopSource bereit.</summary>
/// <remarks>
/// Das Modul Tests („Test daraus anlegen …“) fragt den Vertrag über die Registry und kennt den Debugger nicht.
///   - StopFrame: Rahmen des Halts. Steht der oberste Rahmen in eigenem Code (#578), ist er es und wird ausgewertet;
///     sonst der erste eigene Rahmen (Exception in RTL oder VCL), dessen Werte nur aus der Kopfzeile kommen.
///   - Evaluate: ohne Nebenwirkungen (nur Felder), auf Wunsch mit Gettern.
/// Den Halt liest IAtlasDebugStopAccess (Hosting). Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Adapters.StopSource;

interface

uses
  Atlas.IDE.Base.Foundation.DebugStop,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.StopAccess;

type
  /// <summary>Halt der Debug-Sitzung für andere Module.</summary>
  TAtlasDebugStopSourceAdapter = class(TInterfacedObject, IAtlasDebugStopSource)
  private
    FAccess: IAtlasDebugStopAccess;
    FStack: IAtlasDebugCallStackLogic;
  public
    /// <summary>AAccess liest den Halt, AStack wählt den Rahmen.</summary>
    constructor Create(const AAccess: IAtlasDebugStopAccess; const AStack: IAtlasDebugCallStackLogic);
    /// <inheritdoc/>
    function StopFrame(out AFrame: TAtlasDebugStopFrame): Boolean;
    /// <inheritdoc/>
    function Evaluate(const AExpression: string; AProperties: Boolean; out AText: string): Boolean;
  end;

implementation

uses
  Atlas.Plugin.Settings.Contract.VisualizerKinds;

{ TAtlasDebugStopSourceAdapter }

constructor TAtlasDebugStopSourceAdapter.Create(const AAccess: IAtlasDebugStopAccess;
  const AStack: IAtlasDebugCallStackLogic);
begin
  inherited Create;
  FAccess := AAccess;
  FStack := AStack;
end;

function TAtlasDebugStopSourceAdapter.StopFrame(out AFrame: TAtlasDebugStopFrame): Boolean;
var
  mFrames: TAtlasDebugFrames;
  mIndex: Integer;
begin
  AFrame := Default(TAtlasDebugStopFrame);
  if not FAccess.ReadFrames(cAtlasDebugMaxFrames, mFrames) then
  begin
    Exit(False);
  end;
  // Erster eigener Rahmen mit Quelltext, ohne eigenen der oberste mit Quelltext.
  mIndex := FStack.LocationIndex(mFrames, True);
  if mIndex < 0 then
  begin
    Exit(False);
  end;
  AFrame.FileName := FAccess.Resolve(mFrames[mIndex].FileName);
  if AFrame.FileName = '' then
  begin
    AFrame.FileName := mFrames[mIndex].FileName;
  end;
  AFrame.Line := mFrames[mIndex].Line;
  AFrame.Header := mFrames[mIndex].Header;
  AFrame.Current := mIndex = 0;
  FAccess.StopException(AFrame.ExceptionClass, AFrame.ExceptionMessage);
  Result := True;
end;

function TAtlasDebugStopSourceAdapter.Evaluate(const AExpression: string; AProperties: Boolean;
  out AText: string): Boolean;
var
  mEvaluation: TAtlasVisualizerEvaluation;
begin
  mEvaluation := TAtlasVisualizerEvaluation.Fields;
  if AProperties then
  begin
    mEvaluation := TAtlasVisualizerEvaluation.Properties;
  end;
  Result := FAccess.Evaluate(AExpression, mEvaluation, AText);
end;

end.
