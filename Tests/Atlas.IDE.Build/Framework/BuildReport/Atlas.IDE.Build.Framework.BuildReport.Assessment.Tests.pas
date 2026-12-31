unit Atlas.IDE.Build.Framework.BuildReport.Assessment.Tests;

// Bewertung langsamer Builds (#570): Median, Vergleichbarkeit, Schwelle, zu wenig Vergleichswerte, Balkenhöhen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasSlowBuildTests = class
  public
    [Test]
    procedure MedianOfOddAndEvenCounts;
    [Test]
    procedure TwentyBuildsOfTenSecondsThenTwentyFiveIsSlow;
    [Test]
    procedure BuildAfterMakesIsNotComparedWithThem;
    [Test]
    procedure ExactlyTheThresholdIsNotSlow;
    [Test]
    procedure TooFewSamplesGiveNoVerdict;
    [Test]
    procedure FailedBuildsAndOtherTargetsAreLeftOut;
    [Test]
    procedure OnlyTheLastTwentyCount;
    [Test]
    procedure ZeroPercentTurnsItOff;
    [Test]
    procedure BarHeightsFollowTheLongest;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.BuildReport.Contract,
  Atlas.IDE.Build.Framework.BuildReport.Assessment;

function Item(ADurationMs: Int64; AKind: TAtlasCompileKind = TAtlasCompileKind.Make): TAtlasBuildRecord;
begin
  Result := Default(TAtlasBuildRecord);
  Result.Project := 'C:\P\App.dproj';
  Result.Configuration := 'Debug';
  Result.Platform := 'Win32';
  Result.Kind := AKind;
  Result.DurationMs := ADurationMs;
  Result.Succeeded := True;
end;

function Many(ACount: Integer; ADurationMs: Int64; AKind: TAtlasCompileKind): TArray<TAtlasBuildRecord>;
var
  mIndex: Integer;
begin
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result[mIndex] := Item(ADurationMs, AKind);
  end;
end;

{ TAtlasSlowBuildTests }

procedure TAtlasSlowBuildTests.MedianOfOddAndEvenCounts;
begin
  Assert.AreEqual(Int64(3), TAtlasSlowBuild.Median([5, 1, 3]));
  Assert.AreEqual(Int64(25), TAtlasSlowBuild.Median([40, 10, 20, 30]));
  Assert.AreEqual(Int64(0), TAtlasSlowBuild.Median(nil));
end;

procedure TAtlasSlowBuildTests.TwentyBuildsOfTenSecondsThenTwentyFiveIsSlow;
var
  mVerdict: TAtlasSlowBuildVerdict;
begin
  mVerdict := TAtlasSlowBuild.Assess(Many(20, 10000, TAtlasCompileKind.Make), Item(25000), 200);
  Assert.IsTrue(mVerdict.Slow);
  Assert.AreEqual(Int64(10000), mVerdict.MedianMs);
  Assert.AreEqual(20, mVerdict.Samples);
  Assert.AreEqual(250, mVerdict.Percent);
end;

procedure TAtlasSlowBuildTests.BuildAfterMakesIsNotComparedWithThem;
var
  mVerdict: TAtlasSlowBuildVerdict;
begin
  mVerdict := TAtlasSlowBuild.Assess(Many(20, 10000, TAtlasCompileKind.Make),
    Item(60000, TAtlasCompileKind.Build), 200);
  Assert.IsFalse(mVerdict.Slow);
  Assert.AreEqual(0, mVerdict.Samples);
end;

procedure TAtlasSlowBuildTests.ExactlyTheThresholdIsNotSlow;
begin
  Assert.IsFalse(TAtlasSlowBuild.Assess(Many(10, 10000, TAtlasCompileKind.Make), Item(20000), 200).Slow);
  Assert.IsTrue(TAtlasSlowBuild.Assess(Many(10, 10000, TAtlasCompileKind.Make), Item(20001), 200).Slow);
end;

procedure TAtlasSlowBuildTests.TooFewSamplesGiveNoVerdict;
var
  mVerdict: TAtlasSlowBuildVerdict;
begin
  mVerdict := TAtlasSlowBuild.Assess(Many(4, 10000, TAtlasCompileKind.Make), Item(90000), 200);
  Assert.IsFalse(mVerdict.Slow);
  Assert.AreEqual(4, mVerdict.Samples);
  Assert.AreEqual(Int64(0), mVerdict.MedianMs);
end;

procedure TAtlasSlowBuildTests.FailedBuildsAndOtherTargetsAreLeftOut;
var
  mBuilds: TArray<TAtlasBuildRecord>;
begin
  mBuilds := Many(6, 10000, TAtlasCompileKind.Make);
  mBuilds[0].Succeeded := False;
  mBuilds[1].Platform := 'Win64';
  mBuilds[2].Configuration := 'Release';
  mBuilds[3].DurationMs := 0;
  Assert.AreEqual(2, Integer(Length(TAtlasSlowBuild.Durations(mBuilds, Item(1)))));
  mBuilds := nil;
end;

procedure TAtlasSlowBuildTests.OnlyTheLastTwentyCount;
var
  mBuilds: TArray<TAtlasBuildRecord>;
begin
  // Die jüngsten 20 sind 10 s, davor 100 s: Der Median bleibt 10 s.
  mBuilds := Many(20, 10000, TAtlasCompileKind.Make) + Many(30, 100000, TAtlasCompileKind.Make);
  Assert.AreEqual(Int64(10000), TAtlasSlowBuild.Assess(mBuilds, Item(1), 200).MedianMs);
  mBuilds := nil;
end;

procedure TAtlasSlowBuildTests.ZeroPercentTurnsItOff;
begin
  Assert.IsFalse(TAtlasSlowBuild.Assess(Many(20, 10000, TAtlasCompileKind.Make), Item(90000), 0).Slow);
end;

procedure TAtlasSlowBuildTests.BarHeightsFollowTheLongest;
var
  mHeights: TArray<Integer>;
begin
  mHeights := TAtlasSlowBuild.BarHeights([5000, 10000, 0, 1], 40);
  Assert.AreEqual(20, mHeights[0]);
  Assert.AreEqual(40, mHeights[1]);
  Assert.AreEqual(0, mHeights[2]);
  Assert.AreEqual(1, mHeights[3]);
  mHeights := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSlowBuildTests);

end.
