unit Atlas.Common.Monitor.Runs.Tests;

// Tests für die Läufe des Prüffensters von AtlasMonitor (#1900): ein Lauf je Ziel nacheinander, Abbrechen,
// Fehler nach Exit-Code je Befehl, Stand und Zusammenfassung in beiden Sprachen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMonitorRunsTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RunsOneTargetAfterAnother;
    [Test]
    procedure ReplayHasOneRun;
    [Test]
    procedure CancelStopsWaitingAndRunning;
    [Test]
    procedure FailureDependsOnCommand;
    /// <summary>Export: gescheiterter Lauf meldet keinen Erfolg, und die Meldung kommt nur einmal (#4578).</summary>
    [Test]
    procedure ExportReportsItsResultOnce;
    [Test]
    procedure StateTexts;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Monitor.Commands,
  Atlas.Common.Monitor.Runs;

{ TMonitorRunsTests }

procedure TMonitorRunsTests.Setup;
begin
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TMonitorRunsTests.TearDown;
begin
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TMonitorRunsTests.RunsOneTargetAfterAnother;
var
  mQueue: TMonitorRunQueue;
  mFinding: TMonitorFinding;
begin
  mQueue := TMonitorRunQueue.Create(TMonitorCommand.Check, TArray<string>.Create('A', 'B'));
  Assert.AreEqual(2, Integer(Length(mQueue.Runs)));
  Assert.IsTrue(mQueue.Busy);
  Assert.AreEqual(0, mQueue.NextIndex);
  mQueue.Runs[0].State := TMonitorRunState.Running;
  Assert.AreEqual(-1, mQueue.NextIndex, 'einer läuft');
  Assert.AreEqual(0, mQueue.RunningIndex);
  mFinding := Default(TMonitorFinding);
  mQueue.Runs[0].Findings := TArray<TMonitorFinding>.Create(mFinding, mFinding);
  mQueue.Finish(0, 0);
  Assert.AreEqual<TMonitorRunState>(TMonitorRunState.Done, mQueue.Runs[0].State);
  Assert.AreEqual(1, mQueue.NextIndex);
  Assert.AreEqual('1 von 2 Zielen fertig, 2 Befunde', mQueue.Summary);
  mQueue.Finish(1, 3);
  Assert.AreEqual<TMonitorRunState>(TMonitorRunState.Failed, mQueue.Runs[1].State);
  Assert.IsFalse(mQueue.Busy);
  Assert.AreEqual(2, Integer(Length(mQueue.AllFindings)));
  mQueue.Finish(7, 0);
  mQueue := Default(TMonitorRunQueue);
end;

procedure TMonitorRunsTests.ReplayHasOneRun;
var
  mQueue: TMonitorRunQueue;
begin
  mQueue := TMonitorRunQueue.Create(TMonitorCommand.Replay, TArray<string>.Create('A', 'B'));
  Assert.AreEqual(1, Integer(Length(mQueue.Runs)));
  Assert.AreEqual('', mQueue.Runs[0].Target);
  Assert.AreEqual('0 von 1 Zielen fertig', mQueue.Summary);
  mQueue := Default(TMonitorRunQueue);
end;

procedure TMonitorRunsTests.CancelStopsWaitingAndRunning;
var
  mQueue: TMonitorRunQueue;
begin
  mQueue := TMonitorRunQueue.Create(TMonitorCommand.Metrics, TArray<string>.Create('A', 'B', 'C'));
  mQueue.Finish(0, 0);
  mQueue.Runs[1].State := TMonitorRunState.Running;
  mQueue.CancelAll;
  Assert.AreEqual<TMonitorRunState>(TMonitorRunState.Done, mQueue.Runs[0].State);
  Assert.AreEqual<TMonitorRunState>(TMonitorRunState.Cancelled, mQueue.Runs[1].State);
  Assert.AreEqual<TMonitorRunState>(TMonitorRunState.Cancelled, mQueue.Runs[2].State);
  Assert.AreEqual(-1, mQueue.NextIndex);
  mQueue := Default(TMonitorRunQueue);
end;

procedure TMonitorRunsTests.FailureDependsOnCommand;
begin
  Assert.IsTrue(TMonitorRunQueue.IsFailure(TMonitorCommand.Check, 1), 'Prüfen mit --fail-on never');
  Assert.IsFalse(TMonitorRunQueue.IsFailure(TMonitorCommand.FormatCheck, 1), 'Abweichungen');
  Assert.IsFalse(TMonitorRunQueue.IsFailure(TMonitorCommand.AffectedTests, 2), 'alle Tests nötig');
  Assert.IsTrue(TMonitorRunQueue.IsFailure(TMonitorCommand.Query, 3));
  Assert.IsFalse(TMonitorRunQueue.IsFailure(TMonitorCommand.Replay, 1), 'nachgestellt');
  Assert.IsTrue(TMonitorRunQueue.IsFailure(TMonitorCommand.Replay, 2), 'Fall nicht lesbar');
  Assert.IsTrue(TMonitorRunQueue.IsFailure(TMonitorCommand.Metrics, -1));
end;

procedure TMonitorRunsTests.StateTexts;
var
  mRun: TMonitorRun;
begin
  mRun := Default(TMonitorRun);
  Assert.AreEqual('wartet', TMonitorRunQueue.StateText(TMonitorCommand.Check, mRun));
  mRun.State := TMonitorRunState.Running;
  Assert.AreEqual('läuft', TMonitorRunQueue.StateText(TMonitorCommand.Check, mRun));
  mRun.Done := 3;
  mRun.Total := 10;
  Assert.AreEqual('läuft (3 von 10)', TMonitorRunQueue.StateText(TMonitorCommand.Check, mRun));
  mRun.State := TMonitorRunState.Done;
  Assert.AreEqual('fertig: 0 Befunde', TMonitorRunQueue.StateText(TMonitorCommand.Check, mRun));
  Assert.AreEqual('fertig', TMonitorRunQueue.StateText(TMonitorCommand.Hotspots, mRun));
  mRun.ExitCode := 1;
  Assert.AreEqual('fertig: nachgestellt', TMonitorRunQueue.StateText(TMonitorCommand.Replay, mRun));
  mRun.State := TMonitorRunState.Failed;
  mRun.ExitCode := 3;
  Assert.AreEqual('Fehler (Exit-Code 3)', TMonitorRunQueue.StateText(TMonitorCommand.Check, mRun));
  mRun.State := TMonitorRunState.Cancelled;
  TAtlasLocale.Use(TTextLanguage.English);
  Assert.AreEqual('cancelled', TMonitorRunQueue.StateText(TMonitorCommand.Check, mRun));
  mRun := Default(TMonitorRun);
end;

procedure TMonitorRunsTests.ExportReportsItsResultOnce;
var
  mExport: TMonitorExport;
begin
  Assert.IsFalse(mExport.Pending);
  mExport := TMonitorExport.Create(TMonitorCommand.Metrics, ParamStr(0));
  Assert.IsTrue(mExport.Pending);
  Assert.AreEqual('Gespeichert: ' + ParamStr(0), mExport.Take(0));
  Assert.IsFalse(mExport.Pending, 'schon vor dem Zeigen der Meldung beendet');
  mExport := TMonitorExport.Create(TMonitorCommand.Metrics, ParamStr(0));
  Assert.AreEqual('Export nach ' + ParamStr(0) + ' gescheitert (Exit-Code 3).', mExport.Take(3));
  mExport := TMonitorExport.Create(TMonitorCommand.Metrics, 'fehlt.md');
  Assert.AreEqual('Export nach fehlt.md gescheitert (Exit-Code 0).', mExport.Take(0), 'keine Datei geschrieben');
  mExport := Default(TMonitorExport);
end;

initialization
  TDUnitX.RegisterTestFixture(TMonitorRunsTests);

end.
