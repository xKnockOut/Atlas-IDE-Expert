unit Atlas.IDE.Debugger.Debug.Composition.Run.Tests;

// Tests der Composition für Lecks, Konsole, Start, Profiler und Schritte (#3093): NewDebugLogic liefert dem Hosting die
// Logik dieser Bereiche, und sie rechnet wie die Internals.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugCompositionRunTests = class
  private
    FLogic: TAtlasDebugLogicSet;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EveryRunLogicIsSet;
    [Test]
    procedure LeaksLogicCallsInternals;
    [Test]
    procedure LeaksHistoryRoundTrip;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Debugger.Debug.Contract.Leaks,
  Atlas.IDE.Debugger.Debug.Composition;

procedure TAtlasDebugCompositionRunTests.Setup;
begin
  FLogic := NewDebugLogic;
end;

procedure TAtlasDebugCompositionRunTests.TearDown;
begin
  FLogic := Default(TAtlasDebugLogicSet);
end;

procedure TAtlasDebugCompositionRunTests.EveryRunLogicIsSet;
begin
  Assert.IsNotNull(FLogic.Run.Console, 'Console');
  Assert.IsNotNull(FLogic.Run.Launch, 'Launch');
  Assert.IsNotNull(FLogic.Run.Reattach, 'Reattach');
  Assert.IsNotNull(FLogic.Run.Memory, 'Memory');
  Assert.IsNotNull(FLogic.Run.Restart, 'Restart');
  Assert.IsNotNull(FLogic.Run.RuntimeReport, 'RuntimeReport');
  Assert.IsNotNull(FLogic.Run.StepInto, 'StepInto');
  Assert.IsNotNull(FLogic.Run.Profiler, 'Profiler');
  Assert.IsNotNull(FLogic.Run.StepFilter, 'StepFilter');
  Assert.IsNotNull(FLogic.Run.Leaks, 'Leaks');
end;

procedure TAtlasDebugCompositionRunTests.LeaksLogicCallsInternals;
var
  mLogic: IAtlasDebugLeaksLogic;
begin
  mLogic := FLogic.Run.Leaks;
  Assert.AreEqual('leaks-debug-win32.txt', mLogic.HistoryFileName('Debug', 'Win32'));
  Assert.AreEqual('C:\P\App_MemoryManager_EventLog.txt', mLogic.LogFileOf('C:\P\App.exe'));
end;

procedure TAtlasDebugCompositionRunTests.LeaksHistoryRoundTrip;
var
  mLogic: IAtlasDebugLeaksLogic;
  mHistory: TAtlasLeakHistory;
  mFolder, mFile: string;
begin
  mLogic := FLogic.Run.Leaks;
  mFolder := TPath.Combine(TPath.GetTempPath, TGUID.NewGuid.ToString);
  mFile := TPath.Combine(mFolder, 'leaks.txt');
  TDirectory.CreateDirectory(mFolder);
  try
    TFile.WriteAllText(mFile, 'count:TKunde=3', TEncoding.UTF8);
    mLogic.WriteHistory(mLogic.MarkKnown(mLogic.ReadHistory(mFile), 'TKunde', True));
    mHistory := mLogic.ReadHistory(mFile);
  finally
    TDirectory.Delete(mFolder, True);
  end;
  Assert.AreEqual(3, mHistory.CountOf('TKunde'));
  Assert.IsTrue(mHistory.IsKnown('TKunde'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugCompositionRunTests);

end.
