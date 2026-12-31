unit Atlas.IDE.Build.ChangeCost.Providers.Runs.Tests;

// Kosten einer Änderung (#2636), Auswertung der Compilerläufe: welche Dateien und Läufe zählen, Dauer des Laufs und die
// Zahl der .dcu-Dateien, die er geschrieben hat (echte Dateien mit gesetzter Änderungszeit).

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.ChangeCost.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasChangeCostRunsTests = class
  private
    FFolder: string;
    FRuns: IAtlasChangeCostRuns;
    /// <summary>Legt AName im Testordner an, zuletzt geschrieben vor AAgeMs.</summary>
    procedure AddDcu(const AName: string; AAgeMs: Int64);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OnlySourcesCount;
    [Test]
    procedure MakeAndBuildCount;
    [Test]
    procedure BackgroundCleanAndLinkDoNotCount;
    [Test]
    procedure CountsFilesWrittenDuringTheRun;
    [Test]
    procedure SlackCoversTheStartOfTheRun;
    [Test]
    procedure GroupDurationReplacesTheMissingOne;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.ChangeCost.Providers.Runs;

function Project(AKind: TAtlasCompileKind): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := 'App.dproj';
  Result.Kind := AKind;
end;

{ TAtlasChangeCostRunsTests }

procedure TAtlasChangeCostRunsTests.SetUp;
var
  mFolder: string;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasChangeCostRuns' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  mFolder := FFolder;
  FRuns := TAtlasChangeCostRuns.Create(
    function(const AProject: TAtlasCompileProject): TArray<string>
    begin
      Result := TDirectory.GetFiles(mFolder, '*.dcu');
    end);
end;

procedure TAtlasChangeCostRunsTests.TearDown;
begin
  FRuns := nil;
  if DirectoryExists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

procedure TAtlasChangeCostRunsTests.AddDcu(const AName: string; AAgeMs: Int64);
var
  mFile: string;
begin
  mFile := TPath.Combine(FFolder, AName);
  TFile.WriteAllText(mFile, 'x');
  TFile.SetLastWriteTime(mFile, IncMilliSecond(Now, -AAgeMs));
end;

procedure TAtlasChangeCostRunsTests.OnlySourcesCount;
begin
  Assert.IsTrue(FRuns.IsSource('C:\P\Main.pas'));
  Assert.IsTrue(FRuns.IsSource('App.DPR'));
  Assert.IsTrue(FRuns.IsSource('Lib.dpk'));
  Assert.IsFalse(FRuns.IsSource('Main.dfm'));
  Assert.IsFalse(FRuns.IsSource('Main'));
end;

procedure TAtlasChangeCostRunsTests.MakeAndBuildCount;
begin
  Assert.IsTrue(FRuns.CountsAsBuild(Project(TAtlasCompileKind.Make)));
  Assert.IsTrue(FRuns.CountsAsBuild(Project(TAtlasCompileKind.Build)));
end;

procedure TAtlasChangeCostRunsTests.BackgroundCleanAndLinkDoNotCount;
var
  mProject: TAtlasCompileProject;
begin
  mProject := Project(TAtlasCompileKind.Make);
  mProject.Background := True;
  Assert.IsFalse(FRuns.CountsAsBuild(mProject), 'Hintergrundprüfung');
  Assert.IsFalse(FRuns.CountsAsBuild(Project(TAtlasCompileKind.Clean)), 'Bereinigen');
  Assert.IsFalse(FRuns.CountsAsBuild(Project(TAtlasCompileKind.Link)), 'Linken');
end;

procedure TAtlasChangeCostRunsTests.CountsFilesWrittenDuringTheRun;
var
  mProject: TAtlasCompileProject;
  mMeasure: TAtlasChangeMeasure;
begin
  AddDcu('Neu.dcu', 0);
  AddDcu('Mitte.dcu', 40000);
  AddDcu('Alt.dcu', 600000);
  mProject := Project(TAtlasCompileKind.Make);
  mProject.DurationMs := 60000;
  mMeasure := FRuns.Measure(mProject);
  Assert.AreEqual(Int64(60000), mMeasure.DurationMs);
  Assert.AreEqual(2, mMeasure.Units);
end;

procedure TAtlasChangeCostRunsTests.SlackCoversTheStartOfTheRun;
var
  mProject: TAtlasCompileProject;
begin
  // 20,5 s alt bei 20 s Dauer: noch im Spielraum von 3 s; 30 s alt liegt davor.
  AddDcu('Anfang.dcu', 20500);
  AddDcu('Davor.dcu', 30000);
  mProject := Project(TAtlasCompileKind.Build);
  mProject.DurationMs := 20000;
  Assert.AreEqual(1, FRuns.Measure(mProject).Units);
end;

procedure TAtlasChangeCostRunsTests.GroupDurationReplacesTheMissingOne;
var
  mProject: TAtlasCompileProject;
begin
  AddDcu('Neu.dcu', 40000);
  mProject := Project(TAtlasCompileKind.Make);
  mProject.GroupDurationMs := 60000;
  Assert.AreEqual(Int64(60000), FRuns.Measure(mProject).DurationMs);
  Assert.AreEqual(1, FRuns.Measure(mProject).Units);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasChangeCostRunsTests);

end.
