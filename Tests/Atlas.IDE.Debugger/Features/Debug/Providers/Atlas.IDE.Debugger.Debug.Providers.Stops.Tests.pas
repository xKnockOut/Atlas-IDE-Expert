unit Atlas.IDE.Debugger.Debug.Providers.Stops.Tests;

// Tests der Composition für den Halt (#3990): ohne Quelltext, Threads, Herkunft, Assistent, „Warum hier?“,
// Zugriffsverletzung, Fortschritt und geöffnete Dateien bekommen im Hosting eine Logik, die die passende
// Funktion der Internals ruft.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugProvidersStopsTests = class
  private
    FFrames: TAtlasDebugFrames;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Halt ohne Quelltext: Ort, Grund, Wege, Suche und Ablauf wie TAtlasNoSource.</summary>
    [Test]
    procedure NoSourceFollowsInternals;
    /// <summary>Threads im Quelltext: Lesen, Auswahl, Ziele wie TAtlasThreadsInSourceFlow.</summary>
    [Test]
    procedure ThreadsFollowInternals;
    /// <summary>Herkunft eingereihter Methoden: Stellen, Rahmen und Ablauf wie die Internals.</summary>
    [Test]
    procedure AsyncOriginFollowsInternals;
    /// <summary>Steuerung durch den Assistenten und „Warum hier?“ wie die Internals.</summary>
    [Test]
    procedure AssistantAndWhyHereFollowInternals;
    /// <summary>Bedingung zerlegen (#3927): Argumente, Antwort und Zerlegung wie die Internals.</summary>
    [Test]
    procedure ConditionBreakdownFollowsInternals;
    /// <summary>Zugriffsverletzung, Fortschritt des Halts und geöffnete Dateien wie die Internals.</summary>
    [Test]
    procedure StopHelpersFollowInternals;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.DebugControl.Contract,
  Atlas.IDE.Debugger.Debug.Contract.NoSource,
  Atlas.IDE.Debugger.Debug.Contract.Threads,
  Atlas.IDE.Debugger.Debug.Contract.AsyncOrigin,
  Atlas.IDE.Debugger.Debug.Contract.AssistantControl,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Contract.WhyHere,
  Atlas.IDE.Debugger.Debug.Contract.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Contract.AccessViolation,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Contract.StopProgress,
  Atlas.IDE.Debugger.Debug.Contract.OpenedFiles,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Internals.NoSource,
  Atlas.IDE.Debugger.Debug.Internals.NoSourceFlow,
  Atlas.IDE.Debugger.Debug.Internals.ThreadsInSourceFlow,
  Atlas.IDE.Debugger.Debug.Internals.ParallelStacks,
  Atlas.IDE.Debugger.Debug.Internals.AsyncOrigin,
  Atlas.IDE.Debugger.Debug.Internals.AsyncOriginFlow,
  Atlas.IDE.Debugger.Debug.Internals.AssistantControl,
  Atlas.IDE.Debugger.Debug.Internals.WhyHere,
  Atlas.IDE.Debugger.Debug.Internals.WhyHereFlow,
  Atlas.IDE.Debugger.Debug.Internals.Forecast,
  Atlas.IDE.Debugger.Debug.Internals.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Internals.AccessViolation,
  Atlas.IDE.Debugger.Debug.Internals.StopProgress,
  Atlas.IDE.Debugger.Debug.Internals.OpenedFiles,
  Atlas.IDE.Debugger.Debug.Providers.NoSource,
  Atlas.IDE.Debugger.Debug.Providers.Threads,
  Atlas.IDE.Debugger.Debug.Providers.AsyncOrigin,
  Atlas.IDE.Debugger.Debug.Providers.AssistantControl,
  Atlas.IDE.Debugger.Debug.Providers.WhyHere,
  Atlas.IDE.Debugger.Debug.Providers.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Providers.AccessViolation,
  Atlas.IDE.Debugger.Debug.Providers.StopProgress,
  Atlas.IDE.Debugger.Debug.Providers.OpenedFiles;

procedure TAtlasDebugProvidersStopsTests.Setup;
begin
  FFrames := [TAtlasDebugFrame.Create(':7714C3E2 KERNELBASE.RaiseException', '', 0),
    TAtlasDebugFrame.Create('Kunden.TImport.Lies', 'C:\P\Kunden.pas', 41)];
  FFrames[1].Own := True;
end;

procedure TAtlasDebugProvidersStopsTests.TearDown;
begin
  FFrames := nil;
end;

procedure TAtlasDebugProvidersStopsTests.NoSourceFollowsInternals;
var
  mLogic: IAtlasDebugNoSourceLogic;
  mPlace: TAtlasNoSourcePlace;
  mFacts, mExpected: TAtlasNoSourceFacts;
  mNoFile: TFunc<string, Boolean>;
begin
  mLogic := TAtlasDebugNoSourceLogic.Create;
  mPlace := mLogic.ParsePlace(':0040A1B2 System.Classes.TList.Get(5)');
  Assert.AreEqual(TAtlasNoSourcePlace.Parse(':0040A1B2 System.Classes.TList.Get(5)').Routine, mPlace.Routine);
  Assert.AreEqual(TAtlasNoSourcePlace.Parse(':0040A1B2 System.Classes.TList.Get(5)').Address, mPlace.Address);
  mNoFile :=
    function(APath: string): Boolean
    begin
      Result := False;
    end;
  mFacts := Default(TAtlasNoSourceFacts);
  mExpected := mFacts;
  TAtlasNoSource.Locate(mPlace, ['C:\Lib'], mNoFile, mExpected);
  mLogic.Locate(mPlace, ['C:\Lib'], mNoFile, mFacts);
  Assert.AreEqual(mExpected.UnitName, mFacts.UnitName);
  Assert.IsTrue(mLogic.Decide(mFacts) = TAtlasNoSource.Decide(mFacts));
  Assert.IsTrue(TAtlasNoSource.Ways(TAtlasNoSourceReason.DcuOnly, True, True) =
    mLogic.WaysFor(TAtlasNoSourceReason.DcuOnly, True, True));
  Assert.IsTrue(TAtlasNoSource.Ways(TAtlasNoSourceReason.DcuOnly, True, True) <>
    mLogic.WaysFor(TAtlasNoSourceReason.DcuOnly, False, False));
  Assert.IsFalse(mLogic.SourceDebugInfoOff('fehlt.pas'));
  Assert.IsFalse(mLogic.IsSystemModule(''));
  // Mit dem Trenner der Plattform, damit der Vergleich auch unter Linux greift.
  Assert.IsTrue(mLogic.IsUnder('Lib' + PathDelim + 'A.pas', ['Lib']));
  Assert.IsFalse(mLogic.IsUnder('P' + PathDelim + 'A.pas', ['Lib']));
  Assert.AreEqual(TAtlasNoSource.AddIgnored('A', 'B'), mLogic.AddIgnored('A', 'B'));
  Assert.IsTrue(TAtlasNoSourceFlow.Watches(True, False, False, True) = mLogic.Watches(True, False, False, True));
  Assert.IsFalse(mLogic.Watches(False, False, False, True));
  Assert.IsTrue(mLogic.HasOwnFrame(FFrames));
  Assert.IsFalse(mLogic.HasOwnFrame([FFrames[0]]));
  Assert.AreEqual(TAtlasNoSourceFlow.KeepsReturning(FFrames, 1, 3), mLogic.KeepsReturning(FFrames, 1, 3));
  Assert.AreEqual(TAtlasNoSourceFlow.Ignored(mFacts, 'Kunden'), mLogic.Ignored(mFacts, 'Kunden'));
  Assert.AreEqual(TAtlasNoSourceFlow.IgnoreName(mFacts), mLogic.IgnoreName(mFacts));
  Assert.AreEqual(TAtlasNoSourceFlow.SourceName(mFacts), mLogic.SourceName(mFacts));
  Assert.AreEqual('Wert', mLogic.OrUnknown('Wert', '?'));
  Assert.AreEqual('?', mLogic.OrUnknown('', '?'));
end;

procedure TAtlasDebugProvidersStopsTests.ThreadsFollowInternals;
var
  mLogic: IAtlasDebugThreadsLogic;
begin
  mLogic := TAtlasDebugThreadsLogic.Create;
  Assert.AreEqual(Integer(Length(TAtlasDebugStackTree.ParseRoutines('A.B' + sLineBreak + 'C.D'))),
    Integer(Length(mLogic.ParseWaitRoutines('A.B' + sLineBreak + 'C.D'))));
  Assert.AreEqual(TAtlasThreadsInSourceFlow.ReadDone(True, 1, 3), mLogic.ReadDone(True, 1, 3));
  Assert.AreEqual(TAtlasThreadsInSourceFlow.ReadDone(True, 3, 3), mLogic.ReadDone(True, 3, 3));
  Assert.AreEqual(1, Integer(Length(mLogic.CurrentOnly(4))));
  Assert.AreEqual(4, mLogic.CurrentOnly(4)[0]);
  Assert.IsTrue(mLogic.PickOf(True, False, 2) = TAtlasThreadsInSourceFlow.PickOf(True, False, 2));
  Assert.IsTrue(mLogic.PickOf(True, True, 2) = TAtlasThreadsInSourceFlow.PickOf(True, True, 2));
  Assert.AreEqual(TAtlasThreadsInSourceFlow.OffersAll(TAtlasThreadAction.Freeze),
    mLogic.OffersAll(TAtlasThreadAction.Freeze));
  Assert.AreEqual(TAtlasThreadsInSourceFlow.OffersAll(TAtlasThreadAction.Switch),
    mLogic.OffersAll(TAtlasThreadAction.Switch));
  Assert.AreEqual(Integer(Length(TAtlasThreadsInSourceFlow.Targets(-1, [1, 2]))),
    Integer(Length(mLogic.Targets(-1, [1, 2]))));
  Assert.IsTrue(mLogic.ValidThread(1, 2));
  Assert.IsFalse(mLogic.ValidThread(2, 2));
end;

procedure TAtlasDebugProvidersStopsTests.AsyncOriginFollowsInternals;
const
  cText = 'unit U;'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10 +
    '  TThread.Queue(nil, procedure begin end);'#13#10'end;'#13#10'end.';
var
  mLogic: IAtlasDebugAsyncOriginLogic;
  mSites: TAtlasAsyncSiteList;
  mSite, mExpectedSite: Integer;
begin
  mLogic := TAtlasDebugAsyncOriginLogic.Create;
  Assert.IsNotNull(mLogic.NewOrigins());
  mSites := mLogic.FindSites('C:\P\U.pas', cText);
  Assert.AreEqual(Integer(Length(TAtlasAsyncSites.Find('C:\P\U.pas', cText))), Integer(Length(mSites)));
  Assert.AreEqual(TAtlasAsyncSites.SiteOnLine(mSites, 'C:\P\U.pas', 5), mLogic.SiteOnLine(mSites, 'C:\P\U.pas', 5));
  Assert.AreEqual(TAtlasAsyncSites.OriginFrame(mSites, FFrames, mExpectedSite),
    mLogic.OriginFrame(mSites, FFrames, mSite));
  Assert.AreEqual(mExpectedSite, mSite);
  Assert.IsTrue(mLogic.IsSource('C:\P\U.pas'));
  Assert.IsFalse(mLogic.IsSource('C:\P\U.dcu'));
  Assert.AreEqual(TAtlasAsyncOriginFlow.Reassigns(True, 1, 2, 1, 3), mLogic.Reassigns(True, 1, 2, 1, 3));
  Assert.AreEqual(TAtlasAsyncOriginFlow.Reassigns(True, 1, 2, 1, 2), mLogic.Reassigns(True, 1, 2, 1, 2));
  Assert.IsTrue(mLogic.ResumesAtSite(True, False, False, False));
  Assert.IsFalse(mLogic.ResumesAtSite(True, False, True, False));
  Assert.IsTrue(mLogic.ReportOf(True, False) = TAtlasAsyncOriginFlow.ReportOf(True, False));
  Assert.IsTrue(mLogic.ReportOf(False, True) = TAtlasAsyncOriginFlow.ReportOf(False, True));
  Assert.AreEqual(TAtlasAsyncOriginFlow.FrameOf(True, '2', 4), mLogic.FrameOf(True, '2', 4));
  Assert.AreEqual(TAtlasAsyncOriginFlow.FrameOf(False, '2', 4), mLogic.FrameOf(False, '2', 4));
end;

procedure TAtlasDebugProvidersStopsTests.AssistantAndWhyHereFollowInternals;
var
  mLogic: IAtlasDebugAssistantControlLogic;
  mWhy: IAtlasDebugWhyHereLogic;
  mLaunch: TAtlasDebugControlLaunch;
  mFileName: string;
  mLine: Integer;
  mBlocks: TAtlasWhyHereBlocks;
  mBranches: TArray<TAtlasForecastBranches>;
begin
  mLogic := TAtlasDebugAssistantControlLogic.Create;
  mLaunch := Default(TAtlasDebugControlLaunch);
  Assert.AreEqual(TAtlasDebugAssistantControl.Parameters('-x', mLaunch), mLogic.AssistantParameters('-x', mLaunch));
  Assert.AreEqual(TAtlasDebugAssistantControl.NeedsParameters(mLaunch), mLogic.AssistantNeedsParameters(mLaunch));
  Assert.IsTrue(mLogic.AssistantLocation(FFrames, mFileName, mLine));
  Assert.AreEqual(41, mLine);
  Assert.IsTrue(mLogic.AssistantStopOf(True, False, False) = TAtlasDebugAssistantStop.Exception);
  Assert.IsTrue(mLogic.AssistantStopOf(False, True, False) = TAtlasDebugAssistantStop.Breakpoint);
  Assert.AreEqual(TAtlasDebugAssistantControl.cStopNames[TAtlasDebugAssistantStop.Step],
    mLogic.AssistantStopName(TAtlasDebugAssistantStop.Step));
  Assert.AreEqual(TAtlasDebugAssistantControl.Warning(Default(TAtlasBreakpointProblem), 'x').Text,
    mLogic.AssistantWarning(Default(TAtlasBreakpointProblem), 'x').Text);
  mWhy := TAtlasDebugWhyHereLogic.Create;
  Assert.AreEqual(TAtlasWhyHere.Arguments('file:///C:/P/A.pas', 5, 2),
    mWhy.WhyHereArguments('file:///C:/P/A.pas', 5, 2));
  Assert.AreEqual(TAtlasForecast.Arguments('file:///C:/P/A.pas', 5, 2),
    mWhy.ForecastArguments('file:///C:/P/A.pas', 5, 2));
  Assert.IsFalse(mWhy.WhyHereReadAnswerText('kein JSON', mBlocks));
  Assert.IsFalse(mWhy.ForecastReadAnswerText('kein JSON', mBlocks, mBranches));
  Assert.AreEqual(TAtlasWhyHereFlow.LineText('a', 'b'), mWhy.WhyHereLineText('a', 'b'));
  Assert.IsTrue(mWhy.WhyHereClick(2, '') = TAtlasWhyHereFlow.Click(2, ''));
  Assert.IsTrue(mWhy.WhyHereClick(0, 'x') = TAtlasWhyHereFlow.Click(0, 'x'));
end;

procedure TAtlasDebugProvidersStopsTests.ConditionBreakdownFollowsInternals;
const
  cAnswer = '{"format":1,"condition":{"kind":"if","line":3,"endLine":4,"character":5,"fullEval":false,"parts":[' +
    '{"kind":"compare","operator":">","text":"mCount > 0","expression":"mCount > 0","parent":-1,"line":3,' +
    '"character":5,"safe":true}]}}';
var
  mLogic: IAtlasDebugConditionLogic;
  mCondition: TAtlasCondition;
  mBreakdown: IAtlasConditionBreakdown;
  mRef: TAtlasConditionRef;
begin
  mLogic := TAtlasDebugConditionLogic.Create;
  Assert.AreEqual(TAtlasConditionBreakdown.Arguments('file:///A.pas', 7), mLogic.Arguments('file:///A.pas', 7));
  Assert.IsFalse(mLogic.ReadAnswer('{"format":1}', mCondition));
  Assert.IsTrue(mLogic.ReadAnswer(cAnswer, mCondition));
  Assert.AreEqual(4, mCondition.EndLine);
  mBreakdown := mLogic.NewBreakdown();
  Assert.IsFalse(mBreakdown.Active);
  mBreakdown.Start('C:\P\Kunden.pas', mCondition, nil);
  Assert.IsTrue(mBreakdown.NextPending(mRef));
  Assert.AreEqual('mCount > 0', mRef.Expression);
end;

procedure TAtlasDebugProvidersStopsTests.StopHelpersFollowInternals;
var
  mAv: IAtlasDebugAccessViolationLogic;
  mProgress: IAtlasDebugStopProgressLogic;
  mOpened: IAtlasDebugOpenedFilesLogic;
  mException: TAtlasDebugException;
  mQuiet, mExpectedQuiet: Integer;
  mRange: TAtlasAvUnderlineRange;
  mState, mExpectedState: TAtlasStopProgress;
begin
  mAv := TAtlasDebugAccessViolationLogic.Create;
  Assert.AreEqual(TAtlasAvStop.Place('C:\P\A.pas', 5), mAv.StopPlace('C:\P\A.pas', 5));
  mException := TAtlasDebugException.Create(0, 'EAccessViolation', 'Zugriffsverletzung', 1, '');
  Assert.AreEqual(TAtlasAvStop.Header(mException, 'A.pas:5'), mAv.StopHeader(mException, 'A.pas:5'));
  Assert.IsTrue(mAv.StopModuleOnly([FFrames[0]]));
  Assert.IsFalse(mAv.StopModuleOnly([FFrames[1]]));
  mQuiet := 0;
  mExpectedQuiet := 0;
  Assert.IsTrue(mAv.StopWaitStep(True, 10, 1000, False, mQuiet) =
    TAtlasAvStop.WaitStep(True, 10, 1000, False, mExpectedQuiet));
  Assert.AreEqual(TAtlasAvStop.Underline(Default(TAtlasAvVerdict), ['X := Y.Z;'], mRange),
    mAv.StopUnderline(Default(TAtlasAvVerdict), ['X := Y.Z;'], mRange));
  mProgress := TAtlasDebugStopProgressLogic.Create;
  mState := Default(TAtlasStopProgress);
  mExpectedState := Default(TAtlasStopProgress);
  Assert.IsTrue(mProgress.StopLocate(mState, True, False, True, 3) = mExpectedState.Locate(True, False, True, 3));
  Assert.AreEqual(mState.Accepts(0), mProgress.StopAccepts(mState, 0));
  Assert.AreEqual(mState.StillAt(0, True), mProgress.StopStillAt(mState, 0, True));
  Assert.IsTrue(mProgress.StopNext(mState, False) = Default(TAtlasStopProgress).Next(False));
  mOpened := TAtlasDebugOpenedFilesLogic.Create;
  Assert.IsTrue(mOpened.OpenedFilesModeOf('auto') = TAtlasOpenedFiles.ModeOf('auto'));
  Assert.IsTrue(mOpened.OpenedFilesModeOf('ask') = TAtlasOpenedFiles.ModeOf('ask'));
  Assert.AreEqual(TAtlasOpenedFiles.NameOf(TAtlasCloseOpenedFiles.Auto),
    mOpened.OpenedFilesNameOf(TAtlasCloseOpenedFiles.Auto));
  Assert.AreEqual(TAtlasOpenedFiles.KeyOf('C:\P\A.pas'), mOpened.OpenedFileKeyOf('C:\P\A.pas'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugProvidersStopsTests);

end.
