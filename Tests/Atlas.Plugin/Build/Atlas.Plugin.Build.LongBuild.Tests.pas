unit Atlas.Plugin.Build.LongBuild.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasLongBuildTests = class
  public
    [Test]
    procedure AlertsLongBuildInBackground;
    [Test]
    procedure NoAlertWhenIdeIsInForeground;
    [Test]
    procedure NoAlertBelowThreshold;
    [Test]
    procedure ThresholdZeroSwitchesOff;
    [Test]
    procedure BackgroundCheckNeverAlerts;
    [Test]
    procedure GroupDurationWinsOverProject;
    [Test]
    procedure ProjectDurationWithoutGroup;
    [Test]
    procedure FormatsDurations;
  end;

implementation

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.LongBuild;

function Project(AProjectMs, AGroupMs: Int64; ABackground: Boolean): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.DurationMs := AProjectMs;
  Result.GroupDurationMs := AGroupMs;
  Result.Background := ABackground;
end;

procedure TAtlasLongBuildTests.AlertsLongBuildInBackground;
begin
  Assert.IsTrue(TAtlasLongBuild.ShouldAlert(Project(30000, 0, False), 20, False));
end;

procedure TAtlasLongBuildTests.NoAlertWhenIdeIsInForeground;
begin
  Assert.IsFalse(TAtlasLongBuild.ShouldAlert(Project(30000, 0, False), 20, True));
end;

procedure TAtlasLongBuildTests.NoAlertBelowThreshold;
begin
  Assert.IsFalse(TAtlasLongBuild.ShouldAlert(Project(19999, 0, False), 20, False));
  Assert.IsTrue(TAtlasLongBuild.ShouldAlert(Project(20000, 0, False), 20, False));
end;

procedure TAtlasLongBuildTests.ThresholdZeroSwitchesOff;
begin
  Assert.IsFalse(TAtlasLongBuild.ShouldAlert(Project(600000, 0, False), 0, False));
end;

procedure TAtlasLongBuildTests.BackgroundCheckNeverAlerts;
begin
  Assert.IsFalse(TAtlasLongBuild.ShouldAlert(Project(600000, 0, True), 20, False));
end;

procedure TAtlasLongBuildTests.GroupDurationWinsOverProject;
begin
  Assert.AreEqual(Int64(90000), TAtlasLongBuild.DurationMs(Project(5000, 90000, False)));
  Assert.IsTrue(TAtlasLongBuild.ShouldAlert(Project(5000, 90000, False), 20, False));
end;

procedure TAtlasLongBuildTests.ProjectDurationWithoutGroup;
begin
  Assert.AreEqual(Int64(5000), TAtlasLongBuild.DurationMs(Project(5000, 0, False)));
  Assert.AreEqual(Int64(0), TAtlasLongBuild.DurationMs(Project(-1, 0, False)));
end;

procedure TAtlasLongBuildTests.FormatsDurations;
begin
  Assert.AreEqual('34 s', TAtlasLongBuild.FormatDuration(34000));
  Assert.AreEqual('2 min 05 s', TAtlasLongBuild.FormatDuration(125000));
  Assert.AreEqual('1 h 03 min', TAtlasLongBuild.FormatDuration(3780000));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLongBuildTests);

end.
