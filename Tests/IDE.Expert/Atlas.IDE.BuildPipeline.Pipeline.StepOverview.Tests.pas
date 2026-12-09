unit Atlas.IDE.BuildPipeline.Pipeline.StepOverview.Tests;

// Tests für die Zeilen der Schrittübersicht (#2302): Zeichen, nicht gelaufene Schritte in einer Zeile, Beschriftung des
// Abbruchs, Dauer, wann der Ablauf gezeigt wird; ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasStepOverviewTests = class
  public
    /// <summary>Erfolg: je Schritt eine Zeile in der Reihenfolge des Ablaufs, Zeichen nach Ergebnis.</summary>
    [Test]
    procedure RowsFollowTheRun;
    /// <summary>Nach einem Abbruch stehen alle nicht gelaufenen Schritte in einer Zeile mit ihren Namen.</summary>
    [Test]
    procedure SkippedStepsShareOneRow;
    /// <summary>Ohne Schritte keine Zeilen; ein einzelner nicht gelaufener Schritt behält seinen Namen.</summary>
    [Test]
    procedure EmptyAndSingleSkipped;
    /// <summary>Dauer mit einer Nachkommastelle, Komma oder Punkt, gerundet.</summary>
    [Test]
    procedure SecondsRoundToTenths;
    /// <summary>Gezeigt wird der Ablauf mit build.summary, bei Atlas' Ablehnung und bei Befund oder Abbruch eines
    /// Teilnehmers; offen bei jedem Befund, auch des Compiles, sonst eingeklappt.</summary>
    [Test]
    procedure ShownAndOpenByOutcome;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Steps,
  Atlas.IDE.BuildPipeline.Pipeline.StepOverview;

function Step(const AId: string; AResult: TAtlasBuildStepResult): TAtlasBuildStep;
begin
  Result := TAtlasBuildStep.Make(AId, 'Name ' + AId, AResult, 'Text ' + AId);
end;

procedure TAtlasStepOverviewTests.RowsFollowTheRun;
var
  mRows: TAtlasStepRows;
begin
  mRows := TAtlasStepOverview.Rows(TAtlasBuildSteps.Create(Step('a', TAtlasBuildStepResult.Passed),
    Step('b', TAtlasBuildStepResult.Finding), Step('c', TAtlasBuildStepResult.Cancelled)));
  Assert.AreEqual(3, Integer(Length(mRows)));
  Assert.AreEqual(Ord(TAtlasStepMark.Passed), Ord(mRows[0].Mark));
  Assert.AreEqual(Ord(TAtlasStepMark.Finding), Ord(mRows[1].Mark));
  Assert.AreEqual(Ord(TAtlasStepMark.Failed), Ord(mRows[2].Mark));
  Assert.AreEqual('b', mRows[1].Step.Id);
end;

procedure TAtlasStepOverviewTests.SkippedStepsShareOneRow;
var
  mRows: TAtlasStepRows;
begin
  mRows := TAtlasStepOverview.Rows(TAtlasBuildSteps.Create(Step('a', TAtlasBuildStepResult.Passed),
    Step('gate', TAtlasBuildStepResult.Cancelled), Step('guard', TAtlasBuildStepResult.Skipped),
    Step('compile', TAtlasBuildStepResult.Skipped)));
  Assert.AreEqual(3, Integer(Length(mRows)));
  Assert.AreEqual(Ord(TAtlasStepMark.NotRun), Ord(mRows[2].Mark));
  Assert.AreEqual('Name guard, Name compile', mRows[2].Names);
end;

procedure TAtlasStepOverviewTests.EmptyAndSingleSkipped;
var
  mRows: TAtlasStepRows;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasStepOverview.Rows(nil))));
  mRows := TAtlasStepOverview.Rows(TAtlasBuildSteps.Create(Step('x', TAtlasBuildStepResult.Skipped)));
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('Name x', mRows[0].Names);
end;

procedure TAtlasStepOverviewTests.SecondsRoundToTenths;
begin
  Assert.AreEqual('0,6 s', TAtlasStepOverview.Seconds(600, True));
  Assert.AreEqual('41,2 s', TAtlasStepOverview.Seconds(41200, True));
  Assert.AreEqual('3.1 s', TAtlasStepOverview.Seconds(3140, False));
  Assert.AreEqual('3,2 s', TAtlasStepOverview.Seconds(3150, True), 'aufgerundet');
  Assert.AreEqual('0,0 s', TAtlasStepOverview.Seconds(40, True));
  Assert.AreEqual('125,0 s', TAtlasStepOverview.Seconds(125000, True));
end;

procedure TAtlasStepOverviewTests.ShownAndOpenByOutcome;
var
  mPassed, mFinding, mCompile: TAtlasBuildSteps;
begin
  mPassed := TAtlasBuildSteps.Create(Step('a', TAtlasBuildStepResult.Passed));
  mFinding := TAtlasBuildSteps.Create(Step('a', TAtlasBuildStepResult.Finding));
  Assert.IsTrue(TAtlasStepOverview.Shown(mPassed, True, False), 'build.summary an');
  Assert.IsFalse(TAtlasStepOverview.Shown(mPassed, False, False), 'build.summary aus, nichts Auffälliges');
  Assert.IsTrue(TAtlasStepOverview.Shown(mPassed, False, True), 'Atlas lehnt den Build ab');
  Assert.IsTrue(TAtlasStepOverview.Shown(mFinding, False, False), 'Befund');
  Assert.IsFalse(TAtlasStepOverview.Shown(nil, True, True), 'ohne Schritte nichts');
  mCompile := TAtlasBuildSteps.Create(Step('gate', TAtlasBuildStepResult.Passed),
    Step(TAtlasBuildStepList.cCompileId, TAtlasBuildStepResult.Finding));
  Assert.IsFalse(TAtlasStepOverview.Shown(mCompile, False, False), 'Fehler des Compiles stehen schon im Fenster');
  Assert.IsTrue(TAtlasStepOverview.Open(mCompile), 'mit build.summary offen, wenn der Compile scheitert');
  Assert.IsFalse(TAtlasStepOverview.Open(mPassed), 'bei Erfolg eingeklappt');
  Assert.IsTrue(TAtlasStepOverview.Open(mFinding), 'bei Befund offen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStepOverviewTests);

end.
