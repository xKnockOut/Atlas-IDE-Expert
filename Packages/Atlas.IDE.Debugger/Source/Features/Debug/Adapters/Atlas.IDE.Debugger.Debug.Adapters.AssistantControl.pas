/// <summary>Steuerung des Debuggers für KI-Assistenten: stellt IAtlasDebugControl bereit.</summary>
/// <remarks>
/// Das Modul KI-Assistenten nimmt die Aufträge der MCP-Werkzeuge an und fragt den Vertrag über die Registry; den
/// Debugger kennt es nicht (#1874).
///   - Launch: startet nur, solange nichts läuft. Eigene Argumente oder ein Test gelten nur für diesen Lauf; Funde
///     der Haltepunkt-Prüfung stehen einmal im nächsten Zustand (Warnings, #2895).
///   - Zustand: Aufrufstapel mit eigenem Code (#578), Exception aus dem Exception-Verlauf (#517), lokale Namen aus
///     dem Fenster Variablen (ohne das Fenster keine), Threads des Prozesses.
///   - Der Grund des Halts ergibt sich aus Exception, Haltepunkt an der Stelle und dem letzten Schritt.
/// Die IDE erreicht der Adapter über IAtlasDebugAssistantSession und IAtlasDebugStopAccess (Hosting). Nur im
/// Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Adapters.AssistantControl;

interface

uses
  Atlas.Plugin.DebugControl.Contract,
  Atlas.IDE.Base.Foundation.DebugControl,
  Atlas.IDE.Debugger.Debug.Contract.StopAccess,
  Atlas.IDE.Debugger.Debug.Contract.AssistantControl;

type
  /// <summary>Steuerung des Debuggers für KI-Assistenten.</summary>
  TAtlasDebugAssistantControlAdapter = class(TInterfacedObject, IAtlasDebugControl)
  private
    FSession: IAtlasDebugAssistantSession;
    FAccess: IAtlasDebugStopAccess;
    FLogic: IAtlasDebugAssistantControlLogic;
    /// <summary>Halt vor dem letzten Schritt; -1 ohne Schritt.</summary>
    FStepFrom: Integer;
    /// <summary>Startet ALaunch; False mit Grund AReason.</summary>
    function Start(const ALaunch: TAtlasDebugControlLaunch; out AReason: string): Boolean;
    /// <summary>Lässt das Programm bis zur Zeile ALine laufen; False mit Grund AReason.</summary>
    function StepToLine(const AFileName: string; ALine: Integer; out AReason: string): Boolean;
    /// <summary>Name des Grunds für den aktuellen Halt an AFileName, Zeile ALine (1-basiert): Exception, Haltepunkt,
    /// Schritt oder Pause.</summary>
    function StopReason(const AFileName: string; ALine: Integer; AException: Boolean): string;
    /// <summary>Lokale Variablen mit Werten.</summary>
    function ReadLocals: TArray<TAtlasDebugControlVariable>;
    /// <summary>Funde der Haltepunkt-Prüfung als Warnungen des Vertrags.</summary>
    function ReadWarnings: TArray<TAtlasDebugControlWarning>;
  public
    /// <summary>ASession steuert die Debug-Sitzung, AAccess liest den Halt, ALogic übersetzt für den Vertrag.</summary>
    constructor Create(const ASession: IAtlasDebugAssistantSession; const AAccess: IAtlasDebugStopAccess;
      const ALogic: IAtlasDebugAssistantControlLogic);
    /// <inheritdoc/>
    function Phase: TAtlasDebugControlPhase;
    /// <inheritdoc/>
    function StopCount: Integer;
    /// <inheritdoc/>
    function Launch(const ALaunch: TAtlasDebugControlLaunch; out AReason: string): Boolean;
    /// <inheritdoc/>
    procedure Terminate;
    /// <inheritdoc/>
    function Resume(out AReason: string): Boolean;
    /// <inheritdoc/>
    function Step(AKind: TAtlasDebugControlStep; const AFileName: string; ALine: Integer;
      out AReason: string): Boolean;
    /// <inheritdoc/>
    function ReadState(AFrames: Integer; ALocals: Boolean; out AState: TAtlasDebugControlState): Boolean;
    /// <inheritdoc/>
    function Evaluate(const AExpression: string; ASideEffects: Boolean; out AValue, ATypeName,
      AReason: string): Boolean;
    /// <inheritdoc/>
    function AddBreakpoint(const AFileName: string; ALine: Integer; const ACondition: string; APassCount: Integer;
      out ABreakpoint: TAtlasDebugControlBreakpoint; out AReason: string): Boolean;
    /// <inheritdoc/>
    function RemoveBreakpoint(AId: Integer): Boolean;
    /// <inheritdoc/>
    function RemoveAllBreakpoints: Integer;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Contract.VisualizerKinds,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Internals.AssistantTexts;

/// <summary>Startparameter dieses Laufs aus ALaunch und den Argumenten des Projekts (eigene Routine, damit die
/// Methodenreferenz nur ihre beiden Werte festhält).</summary>
function ParametersOf(const ALogic: IAtlasDebugAssistantControlLogic;
  const ALaunch: TAtlasDebugControlLaunch): TFunc<string, string>;
var
  mLaunch: TAtlasDebugControlLaunch;
begin
  mLaunch := ALaunch;
  Result :=
    function(AExisting: string): string
    begin
      Result := ALogic.AssistantParameters(AExisting, mLaunch);
    end;
end;

{ TAtlasDebugAssistantControlAdapter }

constructor TAtlasDebugAssistantControlAdapter.Create(const ASession: IAtlasDebugAssistantSession;
  const AAccess: IAtlasDebugStopAccess; const ALogic: IAtlasDebugAssistantControlLogic);
begin
  inherited Create;
  FSession := ASession;
  FAccess := AAccess;
  FLogic := ALogic;
  FStepFrom := -1;
end;

function TAtlasDebugAssistantControlAdapter.Phase: TAtlasDebugControlPhase;
begin
  if FAccess.Stopped then
  begin
    Exit(TAtlasDebugControlPhase.Stopped);
  end;
  if FSession.ProcessAlive then
  begin
    Exit(TAtlasDebugControlPhase.Running);
  end;
  Result := TAtlasDebugControlPhase.None;
end;

function TAtlasDebugAssistantControlAdapter.StopCount: Integer;
begin
  Result := FAccess.StopCount;
end;

function TAtlasDebugAssistantControlAdapter.Start(const ALaunch: TAtlasDebugControlLaunch;
  out AReason: string): Boolean;
var
  mParameters: TFunc<string, string>;
  mStart: TAtlasDebugAssistantStart;
begin
  mParameters := nil;
  if FLogic.AssistantNeedsParameters(ALaunch) then
  begin
    mParameters := ParametersOf(FLogic, ALaunch);
  end;
  mStart := FSession.StartProject(ALaunch, mParameters, AReason);
  if mStart = TAtlasDebugAssistantStart.NoProject then
  begin
    AReason := TAtlasAssistantStrings.Fmt(TAtlasAssistantTextId.NoProject, [ExtractFileName(ALaunch.Project)]);
  end;
  Result := mStart = TAtlasDebugAssistantStart.Started;
end;

function TAtlasDebugAssistantControlAdapter.Launch(const ALaunch: TAtlasDebugControlLaunch;
  out AReason: string): Boolean;
begin
  AReason := '';
  if Phase <> TAtlasDebugControlPhase.None then
  begin
    AReason := TAtlasAssistantStrings.Text(TAtlasAssistantTextId.Running);
    Exit(False);
  end;
  FStepFrom := -1;
  Result := Start(ALaunch, AReason);
  if not Result then
  begin
    AReason := TAtlasAssistantStrings.Fmt(TAtlasAssistantTextId.StartFailed, [AReason]);
  end;
end;

procedure TAtlasDebugAssistantControlAdapter.Terminate;
begin
  FSession.Terminate;
end;

function TAtlasDebugAssistantControlAdapter.Resume(out AReason: string): Boolean;
begin
  AReason := '';
  FStepFrom := -1;
  Result := FSession.Resume;
  if not Result then
  begin
    AReason := TAtlasAssistantStrings.Text(TAtlasAssistantTextId.NotStopped);
  end;
end;

function TAtlasDebugAssistantControlAdapter.Step(AKind: TAtlasDebugControlStep; const AFileName: string;
  ALine: Integer; out AReason: string): Boolean;
begin
  AReason := '';
  if not FAccess.Stopped then
  begin
    AReason := TAtlasAssistantStrings.Text(TAtlasAssistantTextId.NotStopped);
    Exit(False);
  end;
  FStepFrom := FAccess.StopCount;
  if AKind = TAtlasDebugControlStep.ToLine then
  begin
    Result := StepToLine(AFileName, ALine, AReason);
    Exit;
  end;
  Result := FSession.Step(AKind);
  if not Result then
  begin
    AReason := TAtlasAssistantStrings.Text(TAtlasAssistantTextId.NotStopped);
  end;
end;

function TAtlasDebugAssistantControlAdapter.StepToLine(const AFileName: string; ALine: Integer;
  out AReason: string): Boolean;
begin
  AReason := '';
  if not FSession.RunToEnabled then
  begin
    AReason := TAtlasAssistantStrings.Text(TAtlasAssistantTextId.RunToOff);
    Exit(False);
  end;
  if not FSession.CodeLine(AFileName, ALine) then
  begin
    AReason := TAtlasAssistantStrings.Fmt(TAtlasAssistantTextId.NoCode, [ALine]);
    Exit(False);
  end;
  FSession.RunToLine(AFileName, ALine);
  Result := True;
end;

function TAtlasDebugAssistantControlAdapter.StopReason(const AFileName: string; ALine: Integer;
  AException: Boolean): string;
var
  mBreakpoint, mStepped: Boolean;
begin
  mBreakpoint := (AFileName <> '') and FSession.HasBreakpoint(AFileName, ALine);
  mStepped := (FStepFrom >= 0) and (FAccess.StopCount = FStepFrom + 1);
  Result := FLogic.AssistantStopName(FLogic.AssistantStopOf(AException, mBreakpoint, mStepped));
end;

function TAtlasDebugAssistantControlAdapter.ReadLocals: TArray<TAtlasDebugControlVariable>;
var
  mNames: TArray<string>;
  mIndex: Integer;
  mText: string;
begin
  Result := nil;
  mNames := FSession.Locals;
  SetLength(Result, Length(mNames));
  for mIndex := 0 to High(mNames) do
  begin
    Result[mIndex].Name := mNames[mIndex];
    // Ohne Wert steht der Grund dort.
    FAccess.Evaluate(mNames[mIndex], TAtlasVisualizerEvaluation.Fields, mText);
    Result[mIndex].Value := mText;
  end;
end;

function TAtlasDebugAssistantControlAdapter.ReadWarnings: TArray<TAtlasDebugControlWarning>;
var
  mProblems: TArray<TAtlasDebugAssistantProblem>;
  mIndex: Integer;
begin
  Result := nil;
  mProblems := FSession.TakeProblems;
  SetLength(Result, Length(mProblems));
  for mIndex := 0 to High(mProblems) do
  begin
    Result[mIndex] := FLogic.AssistantWarning(mProblems[mIndex].Problem, mProblems[mIndex].Text);
  end;
end;

function TAtlasDebugAssistantControlAdapter.ReadState(AFrames: Integer; ALocals: Boolean;
  out AState: TAtlasDebugControlState): Boolean;
var
  mFrames: TAtlasDebugFrames;
  mException: Boolean;
begin
  AState := Default(TAtlasDebugControlState);
  AState.Phase := Phase;
  AState.Warnings := ReadWarnings;
  Result := True;
  if AState.Phase <> TAtlasDebugControlPhase.Stopped then
  begin
    Exit;
  end;
  if FAccess.ReadFrames(AFrames, mFrames) then
  begin
    AState.Frames := FLogic.AssistantFrames(mFrames, AFrames);
    FLogic.AssistantLocation(mFrames, AState.FileName, AState.Line);
  end;
  mException := FAccess.StopException(AState.ExceptionClass, AState.ExceptionMessage);
  AState.StopReason := StopReason(AState.FileName, AState.Line, mException);
  if ALocals then
  begin
    AState.Locals := ReadLocals;
  end;
  AState.Threads := FSession.Threads;
end;

function TAtlasDebugAssistantControlAdapter.Evaluate(const AExpression: string; ASideEffects: Boolean; out AValue,
  ATypeName, AReason: string): Boolean;
var
  mEvaluation: TAtlasVisualizerEvaluation;
begin
  AValue := '';
  ATypeName := '';
  AReason := '';
  if not FAccess.Stopped then
  begin
    AReason := TAtlasAssistantStrings.Text(TAtlasAssistantTextId.NotStopped);
    Exit(False);
  end;
  mEvaluation := TAtlasVisualizerEvaluation.Fields;
  if ASideEffects then
  begin
    // Mit Erlaubnis auch Funktionsaufrufe (debug_evaluate: „getters, functions“); Properties ließe nur Getter zu.
    mEvaluation := TAtlasVisualizerEvaluation.Calls;
  end;
  Result := FAccess.Evaluate(AExpression, mEvaluation, AValue);
  if not Result then
  begin
    AReason := TAtlasAssistantStrings.Fmt(TAtlasAssistantTextId.NoValue, [AValue]);
    AValue := '';
  end;
end;

function TAtlasDebugAssistantControlAdapter.AddBreakpoint(const AFileName: string; ALine: Integer;
  const ACondition: string; APassCount: Integer; out ABreakpoint: TAtlasDebugControlBreakpoint;
  out AReason: string): Boolean;
var
  mId: Integer;
begin
  ABreakpoint := Default(TAtlasDebugControlBreakpoint);
  AReason := '';
  mId := FSession.AddBreakpoint(AFileName, ALine, ACondition, APassCount);
  if mId = 0 then
  begin
    AReason := TAtlasAssistantStrings.Fmt(TAtlasAssistantTextId.NoBreakpoint, [ExtractFileName(AFileName), ALine]);
    Exit(False);
  end;
  ABreakpoint.Id := mId;
  ABreakpoint.FileName := AFileName;
  ABreakpoint.Line := ALine;
  ABreakpoint.Valid := FSession.CodeLine(AFileName, ALine);
  Result := True;
end;

function TAtlasDebugAssistantControlAdapter.RemoveBreakpoint(AId: Integer): Boolean;
begin
  Result := FSession.RemoveBreakpoint(AId);
end;

function TAtlasDebugAssistantControlAdapter.RemoveAllBreakpoints: Integer;
begin
  Result := FSession.RemoveAllBreakpoints;
end;

end.
