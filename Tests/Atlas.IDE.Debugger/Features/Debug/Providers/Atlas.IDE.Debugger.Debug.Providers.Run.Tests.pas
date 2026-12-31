unit Atlas.IDE.Debugger.Debug.Providers.Run.Tests;

// Tests der Composition für Schritte, Start und Laufzeit (#3990): Schrittfilter, gezieltes Hineinspringen, erneutes
// Anhängen, Startgruppen und Profiler bekommen im Hosting eine Logik, die die passende Funktion der Internals ruft.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugProvidersRunTests = class
  public
    /// <summary>Schrittfilter: Optionen, Abfragen, Antworten, Urteil und Bearbeiten wie die Internals.</summary>
    [Test]
    procedure StepFilterFollowsInternals;
    /// <summary>Muster des Schrittfilters hinzufügen und ersetzen wie TAtlasStepFilterEdit.</summary>
    [Test]
    procedure StepFilterPatternsFollowInternals;
    /// <summary>Gezielt hineinspringen: Abfrage, Antwort, Zeilen, Tasten und Ankunft wie die Internals.</summary>
    [Test]
    procedure StepIntoFollowsInternals;
    /// <summary>Erneut anhängen: Name, Entscheidung, Ankunft und Ablauf wie die Internals.</summary>
    [Test]
    procedure ReattachFollowsInternals;
    /// <summary>Startgruppen und gestartete Prozesse wie TAtlasLaunchGroups und TAtlasLaunchProcesses.</summary>
    [Test]
    procedure LaunchFollowsInternals;
    /// <summary>Profiler: Protokoll, Läufe und Ablauf wie die Internals.</summary>
    [Test]
    procedure ProfilerFollowsInternals;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Debugger.Debug.Contract.StepFilter,
  Atlas.IDE.Debugger.Debug.Contract.StepInto,
  Atlas.IDE.Debugger.Debug.Contract.Reattach,
  Atlas.IDE.Debugger.Debug.Contract.Launch,
  Atlas.IDE.Debugger.Debug.Contract.Profiler,
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.IDE.Debugger.Debug.Internals.StepFilter,
  Atlas.IDE.Debugger.Debug.Internals.StepFilterEdit,
  Atlas.IDE.Debugger.Debug.Internals.StepInto,
  Atlas.IDE.Debugger.Debug.Internals.StepIntoJump,
  Atlas.IDE.Debugger.Debug.Internals.Reattach,
  Atlas.IDE.Debugger.Debug.Internals.ReattachFlow,
  Atlas.IDE.Debugger.Debug.Internals.LaunchGroups,
  Atlas.IDE.Debugger.Debug.Internals.LaunchProcesses,
  Atlas.IDE.Debugger.Debug.Internals.Profiler,
  Atlas.IDE.Debugger.Debug.Internals.ProfilerFlow,
  Atlas.IDE.Debugger.Debug.Providers.StepFilter,
  Atlas.IDE.Debugger.Debug.Providers.StepInto,
  Atlas.IDE.Debugger.Debug.Providers.Reattach,
  Atlas.IDE.Debugger.Debug.Providers.Launch,
  Atlas.IDE.Debugger.Debug.Providers.Profiler;

procedure TAtlasDebugProvidersRunTests.StepFilterFollowsInternals;
var
  mLogic: IAtlasDebugStepFilterLogic;
  mOptions: TAtlasStepFilterOptions;
  mRoutine: TAtlasStepRoutine;
  mCounts: TAtlasStepCounts;
  mJson: TJSONValue;
begin
  mLogic := TAtlasDebugStepFilterLogic.Create;
  mOptions := mLogic.OptionsOf(True, 'property', 'System.*');
  Assert.AreEqual(TAtlasStepFilter.OptionsOf(True, 'property', 'System.*').Enabled, mOptions.Enabled);
  Assert.AreEqual(TAtlasStepFilter.Arguments('file:///C:/P/A.pas', 5), mLogic.Arguments('file:///C:/P/A.pas', 5));
  Assert.AreEqual(TAtlasStepFilter.CountsArguments(['System.*']), mLogic.CountsArguments(['System.*']));
  Assert.AreNotEqual(mLogic.Arguments('file:///C:/P/A.pas', 5), mLogic.CountsArguments(['System.*']));
  mJson := TJsonRead.Parse('{"format":1}');
  try
    Assert.AreEqual(TAtlasStepFilter.ReadRoutine(mJson, mRoutine), mLogic.ReadRoutine(mJson, mRoutine));
    Assert.AreEqual(TAtlasStepFilter.ReadCounts(mJson, 1, mCounts), mLogic.ReadCounts(mJson, 1, mCounts));
  finally
    mJson.Free;
  end;
  mRoutine := Default(TAtlasStepRoutine);
  Assert.IsTrue(mLogic.Verdict(mOptions, mRoutine).Kind = TAtlasStepFilter.Verdict(mOptions, mRoutine).Kind);
  Assert.IsNotNull(mLogic.NewRun());
  Assert.IsNotNull(mLogic.NewCache());
  Assert.IsTrue(mLogic.Trace(True, False, True) = TAtlasStepFilterEdit.Trace(True, False, True));
  Assert.IsTrue(mLogic.Trace(False, True, False) = TAtlasStepFilterEdit.Trace(False, True, False));
  Assert.IsTrue(mLogic.BelongsToRun(4, 3));
  Assert.IsFalse(mLogic.BelongsToRun(3, 3));
  Assert.AreEqual(TAtlasStepFilterEdit.BreakpointAt(nil, 'A.pas', 'C:\P\A.pas', 5),
    mLogic.BreakpointAt(nil, 'A.pas', 'C:\P\A.pas', 5));
  Assert.IsTrue(mLogic.Skip(mOptions, mRoutine).Outcome = TAtlasStepFilterEdit.Skip(mOptions, mRoutine).Outcome);
  Assert.IsTrue(mLogic.Unskip(mOptions, mRoutine).Outcome =
    TAtlasStepFilterEdit.Unskip(mOptions, mRoutine).Outcome);
end;

procedure TAtlasDebugProvidersRunTests.StepFilterPatternsFollowInternals;
var
  mLogic: IAtlasDebugStepFilterLogic;
begin
  mLogic := TAtlasDebugStepFilterLogic.Create;
  Assert.IsTrue(mLogic.CanAddPattern(['System.*'], 'Vcl.*'));
  Assert.IsFalse(mLogic.CanAddPattern(['System.*'], 'System.*'));
  Assert.IsFalse(mLogic.CanAddPattern(['System.*'], '  '));
  Assert.IsTrue(mLogic.CanReplacePattern(['System.*', 'Vcl.*'], 0, 'Data.*'));
  Assert.IsFalse(mLogic.CanReplacePattern(['System.*', 'Vcl.*'], 0, 'Vcl.*'));
end;

procedure TAtlasDebugProvidersRunTests.StepIntoFollowsInternals;
var
  mLogic: IAtlasDebugStepIntoLogic;
  mJson: TJSONValue;
  mAnswer: TAtlasStepAnswer;
  mRows: TArray<TAtlasStepRow>;
  mDigit: Integer;
  mJump: TAtlasStepJump;
begin
  mLogic := TAtlasDebugStepIntoLogic.Create;
  Assert.AreEqual(TAtlasStepInto.Arguments('file:///C:/P/A.pas', 5), mLogic.Arguments('file:///C:/P/A.pas', 5));
  mJson := TJsonRead.Parse('{"format":1,"calls":[]}');
  try
    Assert.AreEqual(TAtlasStepInto.ReadAnswer(mJson, mAnswer), mLogic.ReadAnswer(mJson, mAnswer));
  finally
    mJson.Free;
  end;
  SetLength(mRows, 3);
  Assert.AreEqual(TAtlasStepInto.NextAvailable(mRows, 0, 1), mLogic.NextAvailable(mRows, 0, 1));
  Assert.AreEqual(TAtlasStepInto.DigitRow(mRows, 2), mLogic.DigitRow(mRows, 2));
  Assert.IsTrue(mLogic.IsLibraryFile('C:\Delphi\source\rtl\System.pas', 'C:\Delphi'));
  Assert.IsFalse(mLogic.IsLibraryFile('C:\P\A.pas', 'C:\Delphi'));
  Assert.IsTrue(mLogic.Offer(mRows) = TAtlasStepIntoJump.Offer(mRows));
  Assert.IsTrue(mLogic.Offer(nil) = TAtlasStepIntoJump.Offer(nil));
  Assert.IsTrue(mLogic.KeyOf(13, mDigit) = TAtlasStepKey.Accept);
  Assert.IsTrue(mLogic.KeyOf(27, mDigit) = TAtlasStepKey.Cancel);
  Assert.AreEqual(TAtlasStepIntoJump.CanAccept(mRows, 1), mLogic.CanAccept(mRows, 1));
  Assert.IsFalse(mLogic.CanAccept(mRows, 7));
  Assert.AreEqual(TAtlasStepIntoJump.DebugDcus('True'), mLogic.DebugDcus('True'));
  Assert.IsTrue(mLogic.DebugDcus('True') <> mLogic.DebugDcus('False'));
  mJump := Default(TAtlasStepJump);
  Assert.AreEqual(TAtlasStepIntoJump.NeedsFollowBreak(mJump, 'C:\P\A.pas'),
    mLogic.NeedsFollowBreak(mJump, 'C:\P\A.pas'));
  Assert.IsTrue(mLogic.Arrival(mJump, 'C:\P\A.pas', 5, 'C:\P\A.pas', True) =
    TAtlasStepIntoJump.Arrival(mJump, 'C:\P\A.pas', 5, 'C:\P\A.pas', True));
end;

procedure TAtlasDebugProvidersRunTests.ReattachFollowsInternals;
var
  mLogic: IAtlasDebugReattachLogic;
  mProcesses, mCandidates: TAtlasReattachProcesses;
  mProcess: TAtlasReattachProcess;
begin
  mLogic := TAtlasDebugReattachLogic.Create;
  Assert.AreEqual('App.exe', mLogic.NameOf('C:\P\App.exe'));
  SetLength(mProcesses, 1);
  mProcesses[0].Pid := 42;
  mProcesses[0].Path := 'C:\P\App.exe';
  Assert.IsTrue(mLogic.Decide('C:\P\App.exe', mProcesses, mCandidates) =
    TAtlasReattach.Decide('C:\P\App.exe', mProcesses, mCandidates));
  Assert.IsTrue(mLogic.Decide('C:\P\Fremd.exe', mProcesses, mCandidates) = TAtlasReattachDecision.Wait);
  Assert.IsTrue(mLogic.Arrival('C:\P\App.exe', mProcesses, nil, mProcess));
  Assert.IsTrue(mProcess.Pid = 42);
  Assert.IsFalse(mLogic.Arrival('C:\P\App.exe', mProcesses, [42], mProcess));
  Assert.AreEqual(TAtlasReattachFlow.OffersWait('C:\P\App.exe', False), mLogic.OffersWait('C:\P\App.exe', False));
  Assert.IsTrue(mLogic.Launched(100, 200));
  Assert.IsFalse(mLogic.Launched(0, 200));
  Assert.AreEqual(TAtlasReattachFlow.OffersWait('', False), mLogic.OffersWait('', False));
  Assert.AreEqual(TAtlasReattachFlow.Counts(2, 2, True), mLogic.Counts(2, 2, True));
  Assert.AreEqual(TAtlasReattachFlow.Counts(1, 2, True), mLogic.Counts(1, 2, True));
  Assert.AreEqual(TAtlasReattachFlow.GroupLeft(True, 'A', 'B'), mLogic.GroupLeft(True, 'A', 'B'));
  Assert.IsFalse(mLogic.GroupLeft(False, 'A', 'B'));
  Assert.IsTrue(mLogic.MenuStale('A', 'B'));
  Assert.IsFalse(mLogic.MenuStale('A', 'A'));
  // Die Liste steht mit dem zuletzt gewählten Eintrag vorn.
  Assert.AreEqual('a', mLogic.LastOf(['a', 'b', 'c']));
  Assert.AreEqual('', mLogic.LastOf(nil));
  Assert.AreEqual(TAtlasReattachFlow.DefaultExe('C:\Alt.exe', 'C:\P\App.exe'),
    mLogic.DefaultExe('C:\Alt.exe', 'C:\P\App.exe'));
  Assert.AreEqual('C:\P\App.exe', mLogic.DefaultExe('', 'C:\P\App.exe'));
end;

procedure TAtlasDebugProvidersRunTests.LaunchFollowsInternals;
var
  mLogic: IAtlasDebugLaunchLogic;
  mProblems: TArray<string>;
  mGroups: TAtlasLaunchGroupList;
  mFound: TAtlasLaunchStarted;
  mPort: Integer;
  mDoneAt: UInt64;
begin
  mLogic := TAtlasDebugLaunchLogic.Create;
  mGroups := mLogic.Parse('{"groups":[{"name":"Alle","items":[]}]}', mProblems);
  Assert.AreEqual(Integer(Length(TAtlasLaunchGroups.Parse('{"groups":[{"name":"Alle","items":[]}]}',
    mProblems))), Integer(Length(mGroups)));
  Assert.AreEqual(TAtlasLaunchGroups.IndexOf(mGroups, 'Alle'), mLogic.IndexOf(mGroups, 'Alle'));
  Assert.AreEqual(-1, mLogic.IndexOf(mGroups, 'Fehlt'));
  Assert.IsNotNull(mLogic.NewRun(Default(TAtlasLaunchGroup)));
  Assert.IsTrue(mLogic.StateOf(True, False) = TAtlasLaunchProcessState.Running);
  Assert.IsTrue(mLogic.StateOf(True, True) = TAtlasLaunchProcessState.Paused);
  Assert.IsTrue(mLogic.StateOf(False, False) = TAtlasLaunchProcessState.Ended);
  Assert.AreEqual(TAtlasLaunchProcesses.StatusText(nil, nil, Default(TAtlasLaunchStateTexts)),
    mLogic.StatusText(nil, nil, Default(TAtlasLaunchStateTexts)));
  Assert.IsTrue(mLogic.AnyRunning([TAtlasLaunchProcessState.Ended, TAtlasLaunchProcessState.Paused]));
  Assert.IsFalse(mLogic.AnyRunning([TAtlasLaunchProcessState.Ended]));
  Assert.IsFalse(mLogic.FindDebugged(nil, 42, mFound));
  Assert.AreEqual(TAtlasLaunchProcesses.NextIndex([1, 2, 3], 2), mLogic.NextIndex([1, 2, 3], 2));
  Assert.AreEqual(TAtlasLaunchProcesses.NeedsProbe(Default(TAtlasLaunchItem), mPort),
    mLogic.NeedsProbe(Default(TAtlasLaunchItem), mPort));
  mDoneAt := 0;
  Assert.AreEqual(TAtlasLaunchProcesses.DoneLongEnough(mDoneAt, 1000, 500),
    mLogic.DoneLongEnough(mDoneAt, 1000, 500));
end;

procedure TAtlasDebugProvidersRunTests.ProfilerFollowsInternals;
var
  mLogic: IAtlasDebugProfilerLogic;
  mStart: TAtlasProfilerStartAnswer;
  mStatus: TAtlasProfilerStatusAnswer;
  mStop: TAtlasProfilerStopAnswer;
begin
  mLogic := TAtlasDebugProfilerLogic.Create;
  Assert.AreEqual(TAtlasProfilerProtocol.StartArguments(Default(TAtlasProfilerTarget)),
    mLogic.StartArguments(Default(TAtlasProfilerTarget)));
  Assert.AreEqual(TAtlasProfilerProtocol.ReadStart('{}', mStart), mLogic.ReadStart('{}', mStart));
  Assert.AreEqual(TAtlasProfilerProtocol.ReadStatus('{}', mStatus), mLogic.ReadStatus('{}', mStatus));
  Assert.AreEqual(TAtlasProfilerProtocol.ReadStop('{}', mStop), mLogic.ReadStop('{}', mStop));
  Assert.IsFalse(mLogic.ReadStart('kein JSON', mStart));
  Assert.AreEqual(TAtlasProfileTable.PreviousRun(['a.json', 'b.json'], 'b.json'),
    mLogic.PreviousRun(['a.json', 'b.json'], 'b.json'));
  Assert.AreEqual(TAtlasProfileTable.RunTitle('profile-20260504-101500.json'),
    mLogic.RunTitle('profile-20260504-101500.json'));
  Assert.IsTrue(mLogic.Toggle(True, False, 1) = TAtlasProfilerToggle.Ignore);
  Assert.IsTrue(mLogic.Toggle(False, True, 1) = TAtlasProfilerFlow.Toggle(False, True, 1));
  Assert.IsTrue(mLogic.Toggle(False, False, 0) = TAtlasProfilerFlow.Toggle(False, False, 0));
  Assert.AreEqual(TAtlasProfilerFlow.ActsAsToggle(False, True), mLogic.ActsAsToggle(False, True));
  Assert.AreEqual(1, mLogic.SelectedRun(['a', 'b'], 'b'));
  Assert.AreEqual(TAtlasProfilerFlow.ResultFile('C:\P', 'r.json'), mLogic.ResultFile('C:\P', 'r.json'));
  Assert.IsTrue(mLogic.IsLoaded('C:\P\r.json', 'C:\P\r.json'));
  Assert.IsFalse(mLogic.IsLoaded('C:\P\r.json', 'C:\P\s.json'));
  Assert.AreEqual(TAtlasProfilerFlow.EditorLine(7), mLogic.EditorLine(7));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugProvidersRunTests);

end.
