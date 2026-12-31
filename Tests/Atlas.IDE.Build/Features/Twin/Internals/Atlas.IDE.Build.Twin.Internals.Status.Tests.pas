/// <summary>Stand eines Laufs des Bau-Zwillings.</summary>
/// <remarks>
/// Stand eines Laufs des Bau-Zwillings (#2303): Schritte, Zählung der Projekte über alle Ziele, Zeilen während des
/// Laufs, Abbruch und Fehler.</remarks>
unit Atlas.IDE.Build.Twin.Internals.Status.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Framework.MatrixRows.Contract,
  Atlas.IDE.Build.Twin.Contract.Run,
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Internals.Status;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinStatusTests = class
  private
    FStatus: TAtlasTwinStatus;
    FNow: TDateTime;
    FState: TAtlasTwinRunState;
    FChanges: Integer;
    /// <summary>Lauf mit ATargets Zielen beginnen, ohne Kopie, das erste läuft.</summary>
    procedure BeginRun(ATargets: Integer);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NothingBeforeTheFirstRun;
    [Test]
    procedure BeginCopiesAndRemembersTheStart;
    [Test]
    procedure PreparedStateNamesRevisionAndChanges;
    [Test]
    procedure TargetStepWithoutProgressCountsTargets;
    [Test]
    procedure ProgressNamesTheProjectAndCountsAllTargets;
    [Test]
    procedure StepTimeStartsWithEachProject;
    [Test]
    procedure FinishedTargetReplacesItsProgress;
    [Test]
    procedure TestRunIsShownWhileRunning;
    [Test]
    procedure TestRunsAreNotProjects;
    /// <summary>Das Ziel ist mit seinem Bau schon gezählt; ein gescheiterter Testlauf zählt kein weiteres.</summary>
    [Test]
    procedure FailedTestRunClosesNoSecondTarget;
    [Test]
    procedure CancelKeepsFinishedRowsAndMarksOpenOnes;
    [Test]
    procedure MissingResultKeepsProgressAndNamesTheReason;
    [Test]
    procedure RefusedStartKeepsTheLastResult;
    [Test]
    procedure RowsOfTheCopyNameTheOriginal;
    /// <summary>Der Weg wird einmal gemeldet und bleibt stehen; ein unbekannter ändert nichts.</summary>
    [Test]
    procedure WayIsReportedOnce;
    [Test]
    procedure EveryStepIsReported;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Tests.MatrixRows;

const
  cGroup = 'C:\G\Atlas.groupproj';

procedure TAtlasTwinStatusTests.SetUp;
begin
  FNow := EncodeDate(2026, 12, 22) + EncodeTime(14, 0, 0, 0);
  FChanges := 0;
  FStatus := TAtlasTwinStatus.Create(
    function: TDateTime
    begin
      Result := FNow;
    end,
    procedure(const AState: TAtlasTwinRunState)
    begin
      FState := AState;
      Inc(FChanges);
    end);
end;

procedure TAtlasTwinStatusTests.TearDown;
begin
  FreeAndNil(FStatus);
  FState := Default(TAtlasTwinRunState);
end;

procedure TAtlasTwinStatusTests.BeginRun(ATargets: Integer);
var
  mPrepared: TAtlasTwinPrepared;
begin
  FStatus.BeginRun(cGroup, ATargets);
  mPrepared := Default(TAtlasTwinPrepared);
  mPrepared.Project := cGroup;
  FStatus.TakePrepared(mPrepared);
  FStatus.BeginTarget(0, 'Win64/Debug');
end;

procedure TAtlasTwinStatusTests.NothingBeforeTheFirstRun;
begin
  Assert.AreEqual('', FStatus.State.Project);
  Assert.IsFalse(FStatus.Running);
  Assert.AreEqual(0, Integer(Length(FStatus.State.Rows)));
end;

procedure TAtlasTwinStatusTests.BeginCopiesAndRemembersTheStart;
begin
  FStatus.BeginRun(cGroup, 2);
  Assert.IsTrue(FStatus.Running);
  Assert.AreEqual(Ord(TAtlasTwinPhase.Copying), Ord(FState.Phase));
  Assert.AreEqual(cGroup, FState.Project);
  Assert.AreEqual(2, FState.Targets);
  Assert.AreEqual(Double(FNow), Double(FState.StartedAt));
  Assert.AreEqual(Double(0), Double(FState.FinishedAt));
end;

procedure TAtlasTwinStatusTests.PreparedStateNamesRevisionAndChanges;
var
  mPrepared: TAtlasTwinPrepared;
begin
  FStatus.BeginRun(cGroup, 1);
  mPrepared := Default(TAtlasTwinPrepared);
  mPrepared.Revision := 'a7340db';
  mPrepared.Changed := 3;
  mPrepared.Unsaved := 1;
  FStatus.TakePrepared(mPrepared);
  Assert.AreEqual('a7340db', FStatus.State.Revision);
  Assert.AreEqual(3, FStatus.State.Changed);
  Assert.AreEqual(1, FStatus.State.Unsaved);
end;

procedure TAtlasTwinStatusTests.TargetStepWithoutProgressCountsTargets;
begin
  BeginRun(2);
  Assert.AreEqual(Ord(TAtlasTwinPhase.Target), Ord(FState.Phase));
  Assert.AreEqual('Win64/Debug', FState.StepTarget);
  Assert.AreEqual('', FState.Step);
  Assert.AreEqual(1, FState.Target);
  Assert.AreEqual(0, FState.Total);
  FStatus.TakeTarget([TMatrixRows.Project('A.dproj', TAtlasMatrixState.Succeeded),
    TMatrixRows.Project('B.dproj', TAtlasMatrixState.Succeeded)]);
  FStatus.BeginTarget(1, 'Win32/Debug');
  Assert.AreEqual(2, FState.Target);
  Assert.AreEqual(2, FState.Done);
  Assert.AreEqual(4, FState.Total, 'das zweite Ziel baut dieselben Projekte');
end;

procedure TAtlasTwinStatusTests.ProgressNamesTheProjectAndCountsAllTargets;
begin
  BeginRun(2);
  FStatus.TakeProgress([TMatrixRows.Project('C:\G\A.dproj', TAtlasMatrixState.Succeeded),
    TMatrixRows.Project('C:\G\B.dproj', TAtlasMatrixState.Building),
    TMatrixRows.Project('C:\G\C.dproj', TAtlasMatrixState.Pending)]);
  Assert.AreEqual(Ord(TAtlasTwinPhase.Project), Ord(FState.Phase));
  Assert.EndsWith('B', FState.Step);
  Assert.AreEqual('Win64/Debug', FState.StepTarget);
  Assert.AreEqual(1, FState.Done);
  Assert.AreEqual(6, FState.Total);
  Assert.AreEqual(3, Integer(Length(FState.Rows)));
end;

procedure TAtlasTwinStatusTests.StepTimeStartsWithEachProject;
begin
  BeginRun(1);
  FStatus.TakeProgress([TMatrixRows.Project('A.dproj', TAtlasMatrixState.Building),
    TMatrixRows.Project('B.dproj', TAtlasMatrixState.Pending)]);
  FNow := FNow + EncodeTime(0, 0, 5, 0);
  FStatus.TakeProgress([TMatrixRows.Project('A.dproj', TAtlasMatrixState.Building),
    TMatrixRows.Project('B.dproj', TAtlasMatrixState.Pending)]);
  Assert.AreEqual(Double(FState.StartedAt), Double(FState.StepStartedAt), 'dasselbe Projekt läuft weiter');
  FStatus.TakeProgress([TMatrixRows.Project('A.dproj', TAtlasMatrixState.Succeeded),
    TMatrixRows.Project('B.dproj', TAtlasMatrixState.Building)]);
  Assert.AreEqual(Double(FNow), Double(FState.StepStartedAt));
end;

procedure TAtlasTwinStatusTests.FinishedTargetReplacesItsProgress;
begin
  BeginRun(1);
  FStatus.TakeProgress([TMatrixRows.Project('A.dproj', TAtlasMatrixState.Building)]);
  FStatus.TakeTarget([TMatrixRows.Project('A.dproj', TAtlasMatrixState.Failed)]);
  Assert.AreEqual(1, Integer(Length(FState.Rows)));
  Assert.AreEqual(Ord(TAtlasMatrixState.Failed), Ord(FState.Rows[0].State));
end;

procedure TAtlasTwinStatusTests.TestRunIsShownWhileRunning;
var
  mResult: TAtlasMatrixRow;
begin
  BeginRun(1);
  FStatus.TakeTarget([TMatrixRows.Project('A.Tests.dproj', TAtlasMatrixState.Succeeded)]);
  FStatus.BeginTests(TMatrixRows.Project('A.Tests.dproj', TAtlasMatrixState.Succeeded));
  Assert.AreEqual(Ord(TAtlasTwinPhase.Tests), Ord(FState.Phase));
  Assert.AreEqual('A.Tests', FState.Step);
  Assert.AreEqual(2, Integer(Length(FState.Rows)));
  Assert.IsTrue(FState.Rows[1].IsTestRun);
  Assert.AreEqual(Ord(TAtlasMatrixState.Building), Ord(FState.Rows[1].State));
  mResult := TMatrixRows.Project('A.Tests.dproj', TAtlasMatrixState.Succeeded);
  mResult.IsTestRun := True;
  mResult.TestsTotal := 10;
  FStatus.TakeTests(mResult);
  Assert.AreEqual(2, Integer(Length(FState.Rows)));
  Assert.AreEqual(10, FState.Rows[1].TestsTotal);
end;

procedure TAtlasTwinStatusTests.TestRunsAreNotProjects;
var
  mResult: TAtlasMatrixRow;
begin
  BeginRun(1);
  FStatus.TakeTarget([TMatrixRows.Project('A.Tests.dproj', TAtlasMatrixState.Succeeded)]);
  FStatus.BeginTests(TMatrixRows.Project('A.Tests.dproj', TAtlasMatrixState.Succeeded));
  Assert.AreEqual(1, FState.Total);
  mResult := TMatrixRows.Project('A.Tests.dproj', TAtlasMatrixState.Succeeded);
  mResult.IsTestRun := True;
  FStatus.TakeTests(mResult);
  Assert.AreEqual(1, FState.Done);
  Assert.AreEqual(1, Integer(Length(FStatus.ProjectRows)));
end;

procedure TAtlasTwinStatusTests.FailedTestRunClosesNoSecondTarget;
begin
  BeginRun(2);
  FStatus.TakeTarget([TMatrixRows.Project('A.dproj', TAtlasMatrixState.Succeeded),
    TMatrixRows.Project('A.Tests.dproj', TAtlasMatrixState.Succeeded)]);
  FStatus.BeginTests(TMatrixRows.Project('A.Tests.dproj', TAtlasMatrixState.Succeeded));
  FStatus.TakeFailure('kein Speicher');
  Assert.AreEqual(4, FState.Total, 'zwei Projekte in zwei Zielen');
  Assert.AreEqual(2, FState.Done);
  Assert.AreEqual(Ord(TAtlasMatrixState.NotBuilt), Ord(FState.Rows[2].State));
  Assert.AreEqual('kein Speicher', FState.Rows[2].Reason);
end;

procedure TAtlasTwinStatusTests.CancelKeepsFinishedRowsAndMarksOpenOnes;
begin
  BeginRun(1);
  FStatus.TakeProgress([TMatrixRows.Project('A.dproj', TAtlasMatrixState.Succeeded),
    TMatrixRows.Project('B.dproj', TAtlasMatrixState.Building),
    TMatrixRows.Project('C.dproj', TAtlasMatrixState.Pending)]);
  FNow := FNow + EncodeTime(0, 1, 0, 0);
  FStatus.Finish(True);
  Assert.IsFalse(FStatus.Running);
  Assert.IsTrue(FState.Cancelled);
  Assert.AreEqual(Double(FNow), Double(FState.FinishedAt));
  Assert.AreEqual(Ord(TAtlasMatrixState.Succeeded), Ord(FState.Rows[0].State));
  Assert.AreEqual(Ord(TAtlasMatrixState.Cancelled), Ord(FState.Rows[1].State));
  Assert.AreEqual(Ord(TAtlasMatrixState.Cancelled), Ord(FState.Rows[2].State));
end;

procedure TAtlasTwinStatusTests.MissingResultKeepsProgressAndNamesTheReason;
begin
  BeginRun(2);
  FStatus.TakeProgress([TMatrixRows.Project('A.dproj', TAtlasMatrixState.Succeeded),
    TMatrixRows.Project('B.dproj', TAtlasMatrixState.Building)]);
  FStatus.TakeFailure('Die Bau-IDE hat sich beendet.');
  Assert.AreEqual('Die Bau-IDE hat sich beendet.', FState.Error);
  Assert.AreEqual(Ord(TAtlasMatrixState.Succeeded), Ord(FState.Rows[0].State));
  Assert.AreEqual(Ord(TAtlasMatrixState.NotBuilt), Ord(FState.Rows[1].State));
  Assert.AreEqual('Die Bau-IDE hat sich beendet.', FState.Rows[1].Reason);
end;

procedure TAtlasTwinStatusTests.RefusedStartKeepsTheLastResult;
begin
  BeginRun(1);
  FStatus.TakeTarget([TMatrixRows.Project('A.dproj', TAtlasMatrixState.Succeeded)]);
  FStatus.Finish(False);
  FStatus.Refuse('In der eigenen IDE läuft gerade ein Build.');
  Assert.AreEqual('In der eigenen IDE läuft gerade ein Build.', FState.Error);
  Assert.AreEqual(1, Integer(Length(FState.Rows)));
  FStatus.BeginRun(cGroup, 1);
  Assert.AreEqual('', FState.Error, 'der nächste Lauf beginnt ohne den alten Grund');
  Assert.AreEqual(0, Integer(Length(FState.Rows)));
end;

procedure TAtlasTwinStatusTests.RowsOfTheCopyNameTheOriginal;
var
  mPrepared: TAtlasTwinPrepared;
begin
  FStatus.BeginRun(cGroup, 1);
  mPrepared := Default(TAtlasTwinPrepared);
  mPrepared.Root := 'original';
  mPrepared.Copy := 'kopie';
  FStatus.TakePrepared(mPrepared);
  FStatus.BeginTarget(0, 'Win64/Debug');
  FStatus.TakeProgress([TMatrixRows.Project('kopie' + PathDelim + 'A.dproj', TAtlasMatrixState.Building)]);
  Assert.AreEqual('original' + PathDelim + 'A.dproj', FState.Rows[0].Combo.Project);
end;

procedure TAtlasTwinStatusTests.WayIsReportedOnce;
var
  mBefore: Integer;
begin
  BeginRun(1);
  mBefore := FChanges;
  FStatus.TakeWay(TAtlasTwinWay.Unknown);
  Assert.AreEqual(mBefore, FChanges);
  FStatus.TakeWay(TAtlasTwinWay.Compiler);
  FStatus.TakeWay(TAtlasTwinWay.Compiler);
  FStatus.TakeWay(TAtlasTwinWay.Unknown);
  Assert.AreEqual(mBefore + 1, FChanges);
  Assert.AreEqual(Ord(TAtlasTwinWay.Compiler), Ord(FState.Way));
end;

procedure TAtlasTwinStatusTests.EveryStepIsReported;
begin
  BeginRun(1);
  Assert.AreEqual(2, FChanges, 'Beginn und erstes Ziel');
  FStatus.TakeTarget([TMatrixRows.Project('A.dproj', TAtlasMatrixState.Succeeded)]);
  FStatus.Finish(False);
  Assert.AreEqual(4, FChanges);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinStatusTests);

end.
