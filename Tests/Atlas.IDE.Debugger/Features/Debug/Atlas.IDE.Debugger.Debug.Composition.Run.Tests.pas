unit Atlas.IDE.Debugger.Debug.Composition.Run.Tests;

// Tests der Composition für Lecks, Konsole, Start, Profiler und Schritte (#3093): Die Logik dieser Bereiche kommt mit
// UseDebugLogic ins Hosting, ruft Root und geht mit ReleaseDebugLogic wieder.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugCompositionRunTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UseSetsLogicOfAllAreas;
    [Test]
    procedure ReleaseClearsLogicOfAllAreas;
    [Test]
    procedure LeaksLogicCallsInternals;
    [Test]
    procedure LeaksHistoryRoundTrip;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.Leaks,
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.IDE.Debugger.Debug.Composition;

procedure TAtlasDebugCompositionRunTests.TearDown;
begin
  // Andere Tests des Hostings erwarten die Logik (Atlas.Tests.DebugLogic).
  UseDebugLogic;
end;

procedure TAtlasDebugCompositionRunTests.UseSetsLogicOfAllAreas;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugConsoleSlot.Assigned);
  Assert.IsTrue(TAtlasDebugLaunchSlot.Assigned);
  Assert.IsTrue(TAtlasDebugReattachSlot.Assigned);
  Assert.IsTrue(TAtlasDebugMemorySlot.Assigned);
  Assert.IsTrue(TAtlasDebugRestartSlot.Assigned);
  Assert.IsTrue(TAtlasDebugRuntimeReportSlot.Assigned);
  Assert.IsTrue(TAtlasDebugStepIntoSlot.Assigned);
  Assert.IsTrue(TAtlasDebugProfilerSlot.Assigned);
  Assert.IsTrue(TAtlasDebugStepFilterSlot.Assigned);
  Assert.IsTrue(TAtlasDebugLeaksSlot.Assigned);
end;

procedure TAtlasDebugCompositionRunTests.ReleaseClearsLogicOfAllAreas;
begin
  UseDebugLogic;
  ReleaseDebugLogic;
  Assert.IsFalse(TAtlasDebugConsoleSlot.Assigned);
  Assert.IsFalse(TAtlasDebugLaunchSlot.Assigned);
  Assert.IsFalse(TAtlasDebugReattachSlot.Assigned);
  Assert.IsFalse(TAtlasDebugMemorySlot.Assigned);
  Assert.IsFalse(TAtlasDebugRestartSlot.Assigned);
  Assert.IsFalse(TAtlasDebugRuntimeReportSlot.Assigned);
  Assert.IsFalse(TAtlasDebugStepIntoSlot.Assigned);
  Assert.IsFalse(TAtlasDebugProfilerSlot.Assigned);
  Assert.IsFalse(TAtlasDebugStepFilterSlot.Assigned);
  Assert.IsFalse(TAtlasDebugLeaksSlot.Assigned);
end;

procedure TAtlasDebugCompositionRunTests.LeaksLogicCallsInternals;
var
  mLogic: IAtlasDebugLeaksLogic;
begin
  UseDebugLogic;
  mLogic := TAtlasDebugLeaksSlot.Get;
  Assert.AreEqual('leaks-debug-win32.txt', mLogic.HistoryFileName('Debug', 'Win32'));
  Assert.AreEqual('C:\P\App_MemoryManager_EventLog.txt', mLogic.LogFileOf('C:\P\App.exe'));
end;

procedure TAtlasDebugCompositionRunTests.LeaksHistoryRoundTrip;
var
  mLogic: IAtlasDebugLeaksLogic;
  mHistory: TAtlasLeakHistory;
begin
  UseDebugLogic;
  mLogic := TAtlasDebugLeaksSlot.Get;
  mHistory := mLogic.MarkKnown(mLogic.HistoryFromText('count:TKunde=3'), 'TKunde', True);
  mHistory := mLogic.HistoryFromText(mLogic.HistoryToText(mHistory));
  Assert.AreEqual(3, mHistory.CountOf('TKunde'));
  Assert.IsTrue(mHistory.IsKnown('TKunde'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugCompositionRunTests);

end.
