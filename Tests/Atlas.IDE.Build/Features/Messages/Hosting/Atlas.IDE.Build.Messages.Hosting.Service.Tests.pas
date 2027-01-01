unit Atlas.IDE.Build.Messages.Hosting.Service.Tests;

// Verlauf der Builds (#518) und Hinweis auf langsame Builds (#570): Remember beurteilt jeden Build gegen den Verlauf
// vor ihm und meldet nur einen langsamen; ohne Schwelle oder Hörer bleibt es still.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Build.Messages.Hosting.Service,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.BuildReport.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasBuildMessagesSlowTests = class
  private
    FService: IAtlasBuildMessagesService;
    FPercent: Integer;
    FHints: Integer;
    FLast: TAtlasSlowBuildVerdict;
    procedure Install(AWithHint: Boolean);
    procedure Remember(ADurationMs: Int64; AKind: TAtlasCompileKind);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SlowBuildAfterTwentyNormalOnesIsReported;
    [Test]
    procedure BuildAfterMakesIsNotReported;
    [Test]
    procedure ZeroPercentReportsNothing;
    [Test]
    procedure WithoutListenerNothingHappens;
  end;

implementation

uses
  Atlas.IDE.Build.Messages.Contract;

procedure TAtlasBuildMessagesSlowTests.SetUp;
begin
  FPercent := 200;
  FHints := 0;
  FLast := Default(TAtlasSlowBuildVerdict);
end;

procedure TAtlasBuildMessagesSlowTests.TearDown;
begin
  FService.Close;
  FService := nil;
end;

procedure TAtlasBuildMessagesSlowTests.Install(AWithHint: Boolean);
var
  mServices: TAtlasBuildMessagesServices;
begin
  mServices := Default(TAtlasBuildMessagesServices);
  mServices.SlowPercent :=
    function: Integer
    begin
      Result := FPercent;
    end;
  if AWithHint then
  begin
    mServices.SlowHint :=
      procedure(const ABuild: TAtlasBuildRecord; const AVerdict: TAtlasSlowBuildVerdict)
      begin
        Inc(FHints);
        FLast := AVerdict;
      end;
  end;
  FService := TAtlasBuildMessagesService.Create(mServices);
end;

procedure TAtlasBuildMessagesSlowTests.Remember(ADurationMs: Int64; AKind: TAtlasCompileKind);
var
  mProject: TAtlasCompileProject;
  mVerdict: TAtlasBuildVerdict;
begin
  mProject := Default(TAtlasCompileProject);
  mProject.FileName := 'C:\P\App.dproj';
  mProject.Configuration := 'Debug';
  mProject.Platform := 'Win32';
  mProject.Kind := AKind;
  mProject.DurationMs := ADurationMs;
  mVerdict := Default(TAtlasBuildVerdict);
  mVerdict.Succeeded := True;
  FService.Remember(nil, mProject, mVerdict);
end;

procedure TAtlasBuildMessagesSlowTests.SlowBuildAfterTwentyNormalOnesIsReported;
var
  mIndex: Integer;
begin
  Install(True);
  for mIndex := 1 to 20 do
  begin
    Remember(10000, TAtlasCompileKind.Make);
  end;
  Assert.AreEqual(0, FHints);
  Remember(25000, TAtlasCompileKind.Make);
  Assert.AreEqual(1, FHints);
  Assert.AreEqual(250, FLast.Percent);
end;

procedure TAtlasBuildMessagesSlowTests.BuildAfterMakesIsNotReported;
var
  mIndex: Integer;
begin
  Install(True);
  for mIndex := 1 to 20 do
  begin
    Remember(10000, TAtlasCompileKind.Make);
  end;
  Remember(60000, TAtlasCompileKind.Build);
  Assert.AreEqual(0, FHints);
end;

procedure TAtlasBuildMessagesSlowTests.ZeroPercentReportsNothing;
var
  mIndex: Integer;
begin
  FPercent := 0;
  Install(True);
  for mIndex := 1 to 10 do
  begin
    Remember(10000, TAtlasCompileKind.Make);
  end;
  Remember(90000, TAtlasCompileKind.Make);
  Assert.AreEqual(0, FHints);
end;

procedure TAtlasBuildMessagesSlowTests.WithoutListenerNothingHappens;
var
  mIndex: Integer;
begin
  Install(False);
  for mIndex := 1 to 10 do
  begin
    Remember(10000, TAtlasCompileKind.Make);
  end;
  Remember(90000, TAtlasCompileKind.Make);
  Assert.AreEqual(0, FHints);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuildMessagesSlowTests);

end.
