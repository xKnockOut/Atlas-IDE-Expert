unit Atlas.IDE.Debugger.Debug.Composition.Stops.Tests;

// Tests der Composition für Sitzung, Halt, Zeitmessung, Notiz, „Warum bin ich hier?“, geöffnete Dateien und
// Ereignisprotokoll (#3093): NewDebugLogic liefert dem Hosting die Logik und die Fabriken.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugCompositionStopsTests = class
  private
    FLogic: TAtlasDebugLogicSet;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure StopProgressRuns;
    [Test]
    procedure ElapsedFactoryMeasures;
    [Test]
    procedure WhyHereFactoriesStartIdle;
    [Test]
    procedure ConditionBreakdownFactoryStartsIdle;
    [Test]
    procedure OpenedFilesFactoryCountsStopFile;
    [Test]
    procedure EventLogFactoryKeepsEntries;
    [Test]
    procedure NoteLogicGivesEmptyData;
    [Test]
    procedure AccessViolationLogicReadsMessage;
    [Test]
    procedure EveryStopLogicIsSet;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.StopProgress,
  Atlas.IDE.Debugger.Debug.Contract.Elapsed,
  Atlas.IDE.Debugger.Debug.Contract.WhyHere,
  Atlas.IDE.Debugger.Debug.Contract.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Contract.OpenedFiles,
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Contract.Note,
  Atlas.Plugin.Lsp.Contract.AccessChains,
  Atlas.IDE.Debugger.Debug.Contract.AccessViolation,
  Atlas.IDE.Debugger.Debug.Composition;

procedure TAtlasDebugCompositionStopsTests.Setup;
begin
  FLogic := NewDebugLogic;
end;

procedure TAtlasDebugCompositionStopsTests.TearDown;
begin
  FLogic := Default(TAtlasDebugLogicSet);
end;

procedure TAtlasDebugCompositionStopsTests.StopProgressRuns;
var
  mProgress: TAtlasStopProgress;
  mRequest: Integer;
begin
  mProgress := Default(TAtlasStopProgress);
  FLogic.Stops.StopProgress.StopRestart(mProgress, 7);
  Assert.AreEqual(7, mProgress.Stop);
  Assert.IsTrue(mProgress.Phase = TAtlasStopPhase.Location);
  mRequest := FLogic.Stops.StopProgress.StopNextRequest(mProgress);
  Assert.IsTrue(FLogic.Stops.StopProgress.StopIsNewest(mProgress, mRequest));
  FLogic.Stops.StopProgress.StopDiscard(mProgress);
  Assert.IsFalse(FLogic.Stops.StopProgress.StopIsNewest(mProgress, mRequest));
  Assert.IsTrue(mProgress.Phase = TAtlasStopPhase.Idle);
end;

procedure TAtlasDebugCompositionStopsTests.ElapsedFactoryMeasures;
var
  mElapsed: IAtlasElapsed;
begin
  mElapsed := FLogic.Stops.Elapsed.NewElapsed();
  Assert.IsTrue(mElapsed.Add(5000, 'C:\P\Unit1.pas', 3, False));
  Assert.AreEqual(1, Integer(mElapsed.Count));
  Assert.AreNotEqual('', mElapsed.LineText('C:\P\Unit1.pas', 3));
  Assert.AreNotEqual('', FLogic.Stops.Elapsed.ElapsedHistoryLine(mElapsed.Entries[0], ''));
end;

procedure TAtlasDebugCompositionStopsTests.WhyHereFactoriesStartIdle;
var
  mWhy: IAtlasWhyHere;
  mForecast: IAtlasForecast;
  mRef: TAtlasWhyHereRef;
  mIsForecast: Boolean;
begin
  mWhy := FLogic.Stops.WhyHere.NewWhyHere();
  mForecast := FLogic.Stops.WhyHere.NewForecast();
  Assert.IsFalse(mWhy.Active);
  Assert.IsFalse(mForecast.Active);
  Assert.IsFalse(FLogic.Stops.WhyHere.WhyHereNextOf(mWhy, mForecast, mRef, mIsForecast));
end;

procedure TAtlasDebugCompositionStopsTests.ConditionBreakdownFactoryStartsIdle;
var
  mBreakdown: IAtlasConditionBreakdown;
  mRef: TAtlasConditionRef;
begin
  mBreakdown := FLogic.Stops.Condition.NewBreakdown();
  Assert.IsFalse(mBreakdown.Active);
  Assert.IsFalse(mBreakdown.NextPending(mRef));
  Assert.IsFalse(mBreakdown.Covers('', 0));
end;

procedure TAtlasDebugCompositionStopsTests.OpenedFilesFactoryCountsStopFile;
var
  mFiles: IAtlasOpenedFiles;
begin
  mFiles := FLogic.Stops.OpenedFiles.NewOpenedFiles();
  mFiles.BeginSession(nil);
  Assert.IsTrue(mFiles.Active);
  Assert.IsTrue(mFiles.Opened('C:\P\Unit1.pas', True, 100));
  Assert.IsTrue(mFiles.IsOpenedByDebugger('C:\P\Unit1.pas'));
  Assert.AreEqual(1, Integer(mFiles.Count));
end;

procedure TAtlasDebugCompositionStopsTests.EventLogFactoryKeepsEntries;
var
  mLog: IAtlasEventLog;
begin
  mLog := FLogic.Stops.EventLog.NewEventLog();
  mLog.Add(TAtlasEventEntry.Create(12, TAtlasEventKind.Output, '', 'Hallo'));
  Assert.AreEqual(1, Integer(mLog.Count));
  Assert.AreEqual('Hallo', mLog[0].Text);
  mLog.Clear;
  Assert.AreEqual(0, Integer(mLog.Count));
end;

procedure TAtlasDebugCompositionStopsTests.NoteLogicGivesEmptyData;
var
  mData: TAtlasDebugNoteData;
begin
  mData := FLogic.Stops.Note.EmptyNoteData();
  Assert.AreEqual('', mData.FileName);
  Assert.AreEqual(0, Integer(Length(mData.Frames)));
end;

procedure TAtlasDebugCompositionStopsTests.AccessViolationLogicReadsMessage;
var
  mMessage: TAtlasAvMessage;
  mChains: TAtlasAvChains;
  mAnalysis: IAtlasAvAnalysis;
  mRequest: TAtlasAvRequest;
begin
  mMessage := FLogic.Stops.AccessViolation.ParseMessage('EAccessViolation',
    'Zugriffsverletzung bei Adresse 00451234 in Modul ''Kasse.exe''. Lesen von Adresse 0000001C');
  Assert.IsTrue(mMessage.IsAccessViolation);
  Assert.IsTrue(mMessage.Address = $1C);
  Assert.AreEqual('$0000001C', FLogic.Stops.AccessViolation.HexText(mMessage.Address));
  Assert.IsTrue(FLogic.Stops.AccessViolation.IsFreedPattern($80808080, 4));
  mChains := Default(TAtlasAvChains);
  Assert.IsTrue(FLogic.Stops.AccessViolation.StopFailure(mChains) <> TAtlasAvFailure.None);
  mAnalysis := FLogic.Stops.AccessViolation.NewAnalysis(mChains, mMessage, 4, False);
  Assert.IsFalse(mAnalysis.Next(mRequest));
  Assert.IsTrue(mAnalysis.Done);
  Assert.AreEqual(0, Integer(Length(mAnalysis.Checks)));
end;

procedure TAtlasDebugCompositionStopsTests.EveryStopLogicIsSet;
begin
  Assert.IsNotNull(FLogic.Stops.Session, 'Session');
  Assert.IsNotNull(FLogic.Stops.Threads, 'Threads');
  Assert.IsNotNull(FLogic.Stops.Exceptions, 'Exceptions');
  Assert.IsNotNull(FLogic.Stops.ExceptionRules, 'ExceptionRules');
  Assert.IsNotNull(FLogic.Stops.ExceptionBar, 'ExceptionBar');
  Assert.IsNotNull(FLogic.Stops.Modules, 'Modules');
  Assert.IsNotNull(FLogic.Stops.AsyncOrigin, 'AsyncOrigin');
  Assert.IsNotNull(FLogic.Stops.NoSource, 'NoSource');
  Assert.IsNotNull(FLogic.Stops.StopProgress, 'StopProgress');
  Assert.IsNotNull(FLogic.Stops.Elapsed, 'Elapsed');
  Assert.IsNotNull(FLogic.Stops.Note, 'Note');
  Assert.IsNotNull(FLogic.Stops.WhyHere, 'WhyHere');
  Assert.IsNotNull(FLogic.Stops.Condition, 'Condition');
  Assert.IsNotNull(FLogic.Stops.AssistantControl, 'AssistantControl');
  Assert.IsNotNull(FLogic.Stops.OpenedFiles, 'OpenedFiles');
  Assert.IsNotNull(FLogic.Stops.EventLog, 'EventLog');
  Assert.IsNotNull(FLogic.Stops.EventSites, 'EventSites');
  Assert.IsNotNull(FLogic.Stops.LogTail, 'LogTail');
  Assert.IsNotNull(FLogic.Stops.AccessViolation, 'AccessViolation');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugCompositionStopsTests);

end.
