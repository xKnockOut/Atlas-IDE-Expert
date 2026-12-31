unit Atlas.IDE.Debugger.Debug.Adapters.AssistantControl.Tests;

// Tests für die Steuerung des Debuggers durch KI-Assistenten (#1874) ohne IDE: Phase, Start mit und ohne eigene
// Parameter, Schritte, Zustand, Auswertung und Haltepunkte samt der Gründe, wenn etwas nicht geht.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.DebugControl.Contract,
  Atlas.IDE.Base.Foundation.DebugControl,
  Atlas.IDE.Debugger.Debug.Contract.StopAccess,
  Atlas.IDE.Debugger.Debug.Contract.AssistantControl,
  Atlas.IDE.Debugger.Debug.Adapters.StopSource.Tests;

type
  /// <summary>Nachgestellte Debug-Sitzung; Log hält die Aufrufe fest.</summary>
  TFakeAssistantSession = class(TInterfacedObject, IAtlasDebugAssistantSession)
  public
    Alive: Boolean;
    StartResult: TAtlasDebugAssistantStart;
    StartReason: string;
    /// <summary>Parameter des Starts aus „-alt“ des Projekts; „(keine)“ ohne eigene.</summary>
    Parameters: string;
    Accepts: Boolean;
    RunTo: Boolean;
    HasCode: Boolean;
    BreakpointHere: Boolean;
    NextId: Integer;
    Problems: TArray<TAtlasDebugAssistantProblem>;
    Log: string;
    function ProcessAlive: Boolean;
    function StartProject(const ALaunch: TAtlasDebugControlLaunch; const AParameters: TFunc<string, string>;
      out AReason: string): TAtlasDebugAssistantStart;
    procedure Terminate;
    function Resume: Boolean;
    function Step(AKind: TAtlasDebugControlStep): Boolean;
    function RunToEnabled: Boolean;
    function CodeLine(const AFileName: string; ALine: Integer): Boolean;
    procedure RunToLine(const AFileName: string; ALine: Integer);
    function HasBreakpoint(const AFileName: string; ALine: Integer): Boolean;
    function Locals: TArray<string>;
    function Threads: TArray<TAtlasDebugControlThread>;
    function TakeProblems: TArray<TAtlasDebugAssistantProblem>;
    function AddBreakpoint(const AFileName: string; ALine: Integer; const ACondition: string;
      APassCount: Integer): Integer;
    function RemoveBreakpoint(AId: Integer): Boolean;
    function RemoveAllBreakpoints: Integer;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugAssistantControlAdapterTests = class
  private
    FStop: TFakeStopAccess;
    FStopRef: IAtlasDebugStopAccess;
    FSession: TFakeAssistantSession;
    FSessionRef: IAtlasDebugAssistantSession;
    FControl: IAtlasDebugControl;
    FReason: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PhaseFollowsSession;
    [Test]
    procedure DoesNotLaunchWhileRunning;
    [Test]
    procedure LaunchesWithoutOwnParameters;
    [Test]
    procedure LaunchesTestWithParametersOfRun;
    [Test]
    procedure NamesProjectThatIsNotOpen;
    [Test]
    procedure PassesOnReasonOfFailedStart;
    [Test]
    procedure StepNeedsStop;
    [Test]
    procedure StepToLineNeedsSettingAndCode;
    [Test]
    procedure StopAfterStepIsStep;
    [Test]
    procedure ResumeForgetsStep;
    [Test]
    procedure StateHasFramesLocalsAndThreads;
    [Test]
    procedure StateOfExceptionStop;
    [Test]
    procedure WarningsAlsoWhileRunning;
    [Test]
    procedure EvaluatesCallsOnlyWithPermission;
    [Test]
    procedure BreakpointHasIdAndValidity;
    [Test]
    procedure RejectedBreakpointHasReason;
  end;

implementation

uses
  Atlas.Plugin.Settings.Contract.VisualizerKinds,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Providers.AssistantControl,
  Atlas.IDE.Debugger.Debug.Internals.AssistantTexts,
  Atlas.IDE.Debugger.Debug.Adapters.AssistantControl;

function TextOf(AId: TAtlasAssistantTextId): string;
begin
  Result := TAtlasAssistantStrings.Text(AId);
end;

{ TFakeAssistantSession }

function TFakeAssistantSession.ProcessAlive: Boolean;
begin
  Result := Alive;
end;

function TFakeAssistantSession.StartProject(const ALaunch: TAtlasDebugControlLaunch;
  const AParameters: TFunc<string, string>; out AReason: string): TAtlasDebugAssistantStart;
begin
  AReason := StartReason;
  Parameters := '(keine)';
  if Assigned(AParameters) then
  begin
    Parameters := AParameters('-alt');
  end;
  Log := Log + 'start;';
  Result := StartResult;
end;

procedure TFakeAssistantSession.Terminate;
begin
  Log := Log + 'terminate;';
end;

function TFakeAssistantSession.Resume: Boolean;
begin
  Log := Log + 'resume;';
  Result := Accepts;
end;

function TFakeAssistantSession.Step(AKind: TAtlasDebugControlStep): Boolean;
begin
  Log := Log + 'step;';
  Result := Accepts;
end;

function TFakeAssistantSession.RunToEnabled: Boolean;
begin
  Result := RunTo;
end;

function TFakeAssistantSession.CodeLine(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := HasCode;
end;

procedure TFakeAssistantSession.RunToLine(const AFileName: string; ALine: Integer);
begin
  Log := Log + Format('line %d;', [ALine]);
end;

function TFakeAssistantSession.HasBreakpoint(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := BreakpointHere;
end;

function TFakeAssistantSession.Locals: TArray<string>;
begin
  Result := TArray<string>.Create('mCount', 'mName');
end;

function TFakeAssistantSession.Threads: TArray<TAtlasDebugControlThread>;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0].Id := 77;
end;

function TFakeAssistantSession.TakeProblems: TArray<TAtlasDebugAssistantProblem>;
begin
  Result := Problems;
  Problems := nil;
end;

function TFakeAssistantSession.AddBreakpoint(const AFileName: string; ALine: Integer; const ACondition: string;
  APassCount: Integer): Integer;
begin
  Log := Log + Format('add %d %s %d;', [ALine, ACondition, APassCount]);
  Result := NextId;
end;

function TFakeAssistantSession.RemoveBreakpoint(AId: Integer): Boolean;
begin
  Result := AId = NextId;
end;

function TFakeAssistantSession.RemoveAllBreakpoints: Integer;
begin
  Result := NextId;
end;

{ TAtlasDebugAssistantControlAdapterTests }

procedure TAtlasDebugAssistantControlAdapterTests.Setup;
var
  mLogic: IAtlasDebugAssistantControlLogic;
begin
  FStop := TFakeStopAccess.Create;
  FStopRef := FStop;
  FSession := TFakeAssistantSession.Create;
  FSessionRef := FSession;
  FSession.StartResult := TAtlasDebugAssistantStart.Started;
  FSession.Accepts := True;
  mLogic := TAtlasDebugAssistantControlLogic.Create;
  FControl := TAtlasDebugAssistantControlAdapter.Create(FSessionRef, FStopRef, mLogic);
  FReason := '';
end;

procedure TAtlasDebugAssistantControlAdapterTests.TearDown;
begin
  FControl := nil;
  FSessionRef := nil;
  FStopRef := nil;
  FReason := '';
end;

procedure TAtlasDebugAssistantControlAdapterTests.PhaseFollowsSession;
begin
  Assert.IsTrue(FControl.Phase = TAtlasDebugControlPhase.None);
  FSession.Alive := True;
  Assert.IsTrue(FControl.Phase = TAtlasDebugControlPhase.Running);
  FStop.IsStopped := True;
  Assert.IsTrue(FControl.Phase = TAtlasDebugControlPhase.Stopped);
end;

procedure TAtlasDebugAssistantControlAdapterTests.DoesNotLaunchWhileRunning;
begin
  FSession.Alive := True;
  Assert.IsFalse(FControl.Launch(Default(TAtlasDebugControlLaunch), FReason));
  Assert.AreEqual(TextOf(TAtlasAssistantTextId.Running), FReason);
  Assert.AreEqual('', FSession.Log);
end;

procedure TAtlasDebugAssistantControlAdapterTests.LaunchesWithoutOwnParameters;
begin
  Assert.IsTrue(FControl.Launch(Default(TAtlasDebugControlLaunch), FReason));
  Assert.AreEqual('(keine)', FSession.Parameters);
  Assert.AreEqual('', FReason);
end;

procedure TAtlasDebugAssistantControlAdapterTests.LaunchesTestWithParametersOfRun;
var
  mLaunch: TAtlasDebugControlLaunch;
begin
  mLaunch := Default(TAtlasDebugControlLaunch);
  mLaunch.Test := 'Main.Tests.TA.B';
  Assert.IsTrue(FControl.Launch(mLaunch, FReason));
  Assert.StartsWith('-alt --run:', FSession.Parameters);
end;

procedure TAtlasDebugAssistantControlAdapterTests.NamesProjectThatIsNotOpen;
var
  mLaunch: TAtlasDebugControlLaunch;
begin
  mLaunch := Default(TAtlasDebugControlLaunch);
  mLaunch.Project := 'Kasse.dproj';
  FSession.StartResult := TAtlasDebugAssistantStart.NoProject;
  Assert.IsFalse(FControl.Launch(mLaunch, FReason));
  Assert.Contains(FReason, 'Kasse.dproj');
end;

procedure TAtlasDebugAssistantControlAdapterTests.PassesOnReasonOfFailedStart;
begin
  FSession.StartResult := TAtlasDebugAssistantStart.Failed;
  FSession.StartReason := 'Bau fehlgeschlagen';
  Assert.IsFalse(FControl.Launch(Default(TAtlasDebugControlLaunch), FReason));
  Assert.AreEqual(TAtlasAssistantStrings.Fmt(TAtlasAssistantTextId.StartFailed, ['Bau fehlgeschlagen']), FReason);
end;

procedure TAtlasDebugAssistantControlAdapterTests.StepNeedsStop;
begin
  Assert.IsFalse(FControl.Step(TAtlasDebugControlStep.Over, '', 0, FReason));
  Assert.AreEqual(TextOf(TAtlasAssistantTextId.NotStopped), FReason);
  FStop.IsStopped := True;
  Assert.IsTrue(FControl.Step(TAtlasDebugControlStep.Over, '', 0, FReason));
  Assert.AreEqual('step;', FSession.Log);
end;

procedure TAtlasDebugAssistantControlAdapterTests.StepToLineNeedsSettingAndCode;
begin
  FStop.IsStopped := True;
  Assert.IsFalse(FControl.Step(TAtlasDebugControlStep.ToLine, 'Main.pas', 9, FReason));
  Assert.AreEqual(TextOf(TAtlasAssistantTextId.RunToOff), FReason);
  FSession.RunTo := True;
  Assert.IsFalse(FControl.Step(TAtlasDebugControlStep.ToLine, 'Main.pas', 9, FReason));
  Assert.AreEqual(TAtlasAssistantStrings.Fmt(TAtlasAssistantTextId.NoCode, [9]), FReason);
  FSession.HasCode := True;
  Assert.IsTrue(FControl.Step(TAtlasDebugControlStep.ToLine, 'Main.pas', 9, FReason));
  Assert.AreEqual('line 9;', FSession.Log);
end;

procedure TAtlasDebugAssistantControlAdapterTests.StopAfterStepIsStep;
var
  mState: TAtlasDebugControlState;
begin
  FStop.IsStopped := True;
  FStop.Count := 4;
  FControl.ReadState(5, False, mState);
  Assert.AreEqual('pause', mState.StopReason);
  FControl.Step(TAtlasDebugControlStep.Into, '', 0, FReason);
  FStop.Count := 5;
  FControl.ReadState(5, False, mState);
  Assert.AreEqual('step', mState.StopReason);
end;

procedure TAtlasDebugAssistantControlAdapterTests.ResumeForgetsStep;
var
  mState: TAtlasDebugControlState;
begin
  FStop.IsStopped := True;
  FControl.Step(TAtlasDebugControlStep.Into, '', 0, FReason);
  Assert.IsTrue(FControl.Resume(FReason));
  FStop.Count := 1;
  FControl.ReadState(5, False, mState);
  Assert.AreEqual('pause', mState.StopReason);
  FSession.Accepts := False;
  Assert.IsFalse(FControl.Resume(FReason));
  Assert.AreEqual(TextOf(TAtlasAssistantTextId.NotStopped), FReason);
end;

procedure TAtlasDebugAssistantControlAdapterTests.StateHasFramesLocalsAndThreads;
var
  mState: TAtlasDebugControlState;
begin
  FStop.IsStopped := True;
  FStop.Frames := TAtlasDebugFrames.Create(TAtlasDebugFrame.Create('System.@Raise', '', 0),
    TAtlasDebugFrame.Create('Main.Run', 'Main.pas', 12));
  FStop.Value := '3';
  FSession.BreakpointHere := True;
  Assert.IsTrue(FControl.ReadState(20, True, mState));
  Assert.AreEqual(20, FStop.MaxFrames);
  Assert.AreEqual(2, Integer(Length(mState.Frames)));
  Assert.AreEqual('Main.pas', mState.FileName);
  Assert.AreEqual(12, mState.Line);
  Assert.AreEqual('breakpoint', mState.StopReason);
  Assert.AreEqual(2, Integer(Length(mState.Locals)));
  Assert.AreEqual('mName', mState.Locals[1].Name);
  Assert.AreEqual('3', mState.Locals[1].Value);
  Assert.AreEqual(1, Integer(Length(mState.Threads)));
end;

procedure TAtlasDebugAssistantControlAdapterTests.StateOfExceptionStop;
var
  mState: TAtlasDebugControlState;
begin
  FStop.IsStopped := True;
  FStop.ExceptionClass := 'EFehler';
  FStop.ExceptionMessage := 'kaputt';
  Assert.IsTrue(FControl.ReadState(20, False, mState));
  Assert.AreEqual('exception', mState.StopReason);
  Assert.AreEqual('EFehler', mState.ExceptionClass);
  Assert.AreEqual('kaputt', mState.ExceptionMessage);
  Assert.AreEqual(0, Integer(Length(mState.Locals)));
end;

procedure TAtlasDebugAssistantControlAdapterTests.WarningsAlsoWhileRunning;
var
  mState: TAtlasDebugControlState;
begin
  FSession.Alive := True;
  SetLength(FSession.Problems, 1);
  FSession.Problems[0].Problem.FileName := 'Main.pas';
  FSession.Problems[0].Problem.Line := 6;
  FSession.Problems[0].Problem.Reason := TAtlasBreakpointReason.Inactive;
  FSession.Problems[0].Problem.NextLine := -1;
  FSession.Problems[0].Text := 'inaktiver Zweig';
  Assert.IsTrue(FControl.ReadState(20, True, mState));
  Assert.AreEqual(1, Integer(Length(mState.Warnings)));
  Assert.AreEqual(7, mState.Warnings[0].Line);
  Assert.AreEqual('inaktiver Zweig', mState.Warnings[0].Text);
  Assert.AreEqual(0, Integer(Length(mState.Threads)));
end;

procedure TAtlasDebugAssistantControlAdapterTests.EvaluatesCallsOnlyWithPermission;
var
  mValue, mType: string;
begin
  Assert.IsFalse(FControl.Evaluate('X', False, mValue, mType, FReason));
  Assert.AreEqual(TextOf(TAtlasAssistantTextId.NotStopped), FReason);
  FStop.IsStopped := True;
  FStop.Value := '8';
  Assert.IsTrue(FControl.Evaluate('X', False, mValue, mType, FReason));
  Assert.AreEqual('8', mValue);
  Assert.IsTrue(FStop.Evaluation = TAtlasVisualizerEvaluation.Fields);
  FStop.ValueFails := True;
  Assert.IsFalse(FControl.Evaluate('F(1)', True, mValue, mType, FReason));
  Assert.IsTrue(FStop.Evaluation = TAtlasVisualizerEvaluation.Calls);
  Assert.AreEqual('', mValue);
  Assert.AreEqual(TAtlasAssistantStrings.Fmt(TAtlasAssistantTextId.NoValue, ['8']), FReason);
end;

procedure TAtlasDebugAssistantControlAdapterTests.BreakpointHasIdAndValidity;
var
  mBreakpoint: TAtlasDebugControlBreakpoint;
begin
  FSession.NextId := 3;
  FSession.HasCode := True;
  Assert.IsTrue(FControl.AddBreakpoint('Main.pas', 14, 'I > 2', 5, mBreakpoint, FReason));
  Assert.AreEqual('add 14 I > 2 5;', FSession.Log);
  Assert.AreEqual(3, mBreakpoint.Id);
  Assert.AreEqual(14, mBreakpoint.Line);
  Assert.IsTrue(mBreakpoint.Valid);
  Assert.IsTrue(FControl.RemoveBreakpoint(3));
  Assert.IsFalse(FControl.RemoveBreakpoint(4));
  Assert.AreEqual(3, FControl.RemoveAllBreakpoints);
end;

procedure TAtlasDebugAssistantControlAdapterTests.RejectedBreakpointHasReason;
var
  mBreakpoint: TAtlasDebugControlBreakpoint;
begin
  Assert.IsFalse(FControl.AddBreakpoint('Main.pas', 14, '', 0, mBreakpoint, FReason));
  Assert.AreEqual(TAtlasAssistantStrings.Fmt(TAtlasAssistantTextId.NoBreakpoint, ['Main.pas', 14]), FReason);
  Assert.AreEqual(0, mBreakpoint.Id);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugAssistantControlAdapterTests);

end.
