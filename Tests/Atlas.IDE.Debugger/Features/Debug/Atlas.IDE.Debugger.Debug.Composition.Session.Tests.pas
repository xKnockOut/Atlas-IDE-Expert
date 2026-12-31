unit Atlas.IDE.Debugger.Debug.Composition.Session.Tests;

// Tests der Composition für Sitzung, Halt, Zeitmessung, Notiz, „Warum bin ich hier?“, geöffnete Dateien und
// Ereignisprotokoll (#3093): Das Hosting erreicht die Logik und die Fabriken über die Slots.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugCompositionSessionTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure StopProgressRunsThroughSlot;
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
    procedure ReleaseClearsSlots;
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
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Composition;

procedure TAtlasDebugCompositionSessionTests.Setup;
begin
  UseDebugLogic;
end;

procedure TAtlasDebugCompositionSessionTests.TearDown;
begin
  // Andere Tests des Hostings erwarten die Logik (Atlas.Tests.DebugLogic).
  UseDebugLogic;
end;

procedure TAtlasDebugCompositionSessionTests.StopProgressRunsThroughSlot;
var
  mProgress: TAtlasStopProgress;
  mRequest: Integer;
begin
  mProgress := Default(TAtlasStopProgress);
  TAtlasDebugStopProgressSlot.Get.StopRestart(mProgress, 7);
  Assert.AreEqual(7, mProgress.Stop);
  Assert.IsTrue(mProgress.Phase = TAtlasStopPhase.Location);
  mRequest := TAtlasDebugStopProgressSlot.Get.StopNextRequest(mProgress);
  Assert.IsTrue(TAtlasDebugStopProgressSlot.Get.StopIsNewest(mProgress, mRequest));
  TAtlasDebugStopProgressSlot.Get.StopDiscard(mProgress);
  Assert.IsFalse(TAtlasDebugStopProgressSlot.Get.StopIsNewest(mProgress, mRequest));
  Assert.IsTrue(mProgress.Phase = TAtlasStopPhase.Idle);
end;

procedure TAtlasDebugCompositionSessionTests.ElapsedFactoryMeasures;
var
  mElapsed: IAtlasElapsed;
begin
  mElapsed := TAtlasDebugElapsedSlot.Get.NewElapsed();
  Assert.IsTrue(mElapsed.Add(5000, 'C:\P\Unit1.pas', 3, False));
  Assert.AreEqual(1, Integer(mElapsed.Count));
  Assert.AreNotEqual('', mElapsed.LineText('C:\P\Unit1.pas', 3));
  Assert.AreNotEqual('', TAtlasDebugElapsedSlot.Get.ElapsedHistoryLine(mElapsed.Entries[0]));
end;

procedure TAtlasDebugCompositionSessionTests.WhyHereFactoriesStartIdle;
var
  mWhy: IAtlasWhyHere;
  mForecast: IAtlasForecast;
  mRef: TAtlasWhyHereRef;
  mIsForecast: Boolean;
begin
  mWhy := TAtlasDebugWhyHereSlot.Get.NewWhyHere();
  mForecast := TAtlasDebugWhyHereSlot.Get.NewForecast();
  Assert.IsFalse(mWhy.Active);
  Assert.IsFalse(mForecast.Active);
  Assert.IsFalse(TAtlasDebugWhyHereSlot.Get.WhyHereNextOf(mWhy, mForecast, mRef, mIsForecast));
end;

procedure TAtlasDebugCompositionSessionTests.ConditionBreakdownFactoryStartsIdle;
var
  mBreakdown: IAtlasConditionBreakdown;
  mRef: TAtlasConditionRef;
begin
  mBreakdown := TAtlasDebugConditionSlot.Get.NewBreakdown();
  Assert.IsFalse(mBreakdown.Active);
  Assert.IsFalse(mBreakdown.NextPending(mRef));
  Assert.IsFalse(mBreakdown.Covers('', 0));
end;

procedure TAtlasDebugCompositionSessionTests.OpenedFilesFactoryCountsStopFile;
var
  mFiles: IAtlasOpenedFiles;
begin
  mFiles := TAtlasDebugOpenedFilesSlot.Get.NewOpenedFiles();
  mFiles.BeginSession(nil);
  Assert.IsTrue(mFiles.Active);
  Assert.IsTrue(mFiles.Opened('C:\P\Unit1.pas', True, 100));
  Assert.IsTrue(mFiles.IsOpenedByDebugger('C:\P\Unit1.pas'));
  Assert.AreEqual(1, Integer(mFiles.Count));
end;

procedure TAtlasDebugCompositionSessionTests.EventLogFactoryKeepsEntries;
var
  mLog: IAtlasEventLog;
begin
  mLog := TAtlasDebugEventLogSlot.Get.NewEventLog();
  mLog.Add(TAtlasEventEntry.Create(12, TAtlasEventKind.Output, '', 'Hallo'));
  Assert.AreEqual(1, Integer(mLog.Count));
  Assert.AreEqual('Hallo', mLog[0].Text);
  mLog.Clear;
  Assert.AreEqual(0, Integer(mLog.Count));
end;

procedure TAtlasDebugCompositionSessionTests.NoteLogicGivesEmptyData;
var
  mData: TAtlasDebugNoteData;
begin
  mData := TAtlasDebugNoteSlot.Get.EmptyNoteData();
  Assert.AreEqual('', mData.FileName);
  Assert.AreEqual(0, Integer(Length(mData.Frames)));
end;

procedure TAtlasDebugCompositionSessionTests.AccessViolationLogicReadsMessage;
var
  mMessage: TAtlasAvMessage;
  mChains: TAtlasAvChains;
  mAnalysis: IAtlasAvAnalysis;
  mRequest: TAtlasAvRequest;
begin
  mMessage := TAtlasDebugAccessViolationSlot.Get.ParseMessage('EAccessViolation',
    'Zugriffsverletzung bei Adresse 00451234 in Modul ''Kasse.exe''. Lesen von Adresse 0000001C');
  Assert.IsTrue(mMessage.IsAccessViolation);
  Assert.IsTrue(mMessage.Address = $1C);
  Assert.AreEqual('$0000001C', TAtlasDebugAccessViolationSlot.Get.HexText(mMessage.Address));
  Assert.IsTrue(TAtlasDebugAccessViolationSlot.Get.IsFreedPattern($80808080, 4));
  mChains := Default(TAtlasAvChains);
  Assert.IsTrue(TAtlasDebugAccessViolationSlot.Get.StopFailure(mChains) <> TAtlasAvFailure.None);
  mAnalysis := TAtlasDebugAccessViolationSlot.Get.NewAnalysis(mChains, mMessage, 4, False);
  Assert.IsFalse(mAnalysis.Next(mRequest));
  Assert.IsTrue(mAnalysis.Done);
  Assert.AreEqual(0, Integer(Length(mAnalysis.Checks)));
end;

procedure TAtlasDebugCompositionSessionTests.ReleaseClearsSlots;
begin
  ReleaseDebugLogic;
  Assert.IsFalse(TAtlasDebugSessionSlot.Assigned);
  Assert.IsFalse(TAtlasDebugStopProgressSlot.Assigned);
  Assert.IsFalse(TAtlasDebugElapsedSlot.Assigned);
  Assert.IsFalse(TAtlasDebugWhyHereSlot.Assigned);
  Assert.IsFalse(TAtlasDebugConditionSlot.Assigned);
  Assert.IsFalse(TAtlasDebugOpenedFilesSlot.Assigned);
  Assert.IsFalse(TAtlasDebugEventLogSlot.Assigned);
  Assert.IsFalse(TAtlasDebugNoteSlot.Assigned);
  Assert.IsFalse(TAtlasDebugExceptionsSlot.Assigned);
  Assert.IsFalse(TAtlasDebugThreadsSlot.Assigned);
  Assert.IsFalse(TAtlasDebugAccessViolationSlot.Assigned);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugCompositionSessionTests);

end.
