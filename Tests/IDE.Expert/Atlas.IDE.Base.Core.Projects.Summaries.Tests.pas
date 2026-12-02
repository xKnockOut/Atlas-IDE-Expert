unit Atlas.IDE.Base.Core.Projects.Summaries.Tests;

// Projekt-Zusammenfassungen ohne laufende IDE: Projektdatei wie in der Liste der IDE (.dproj neben .dpr/.dpk),
// keine Projektgruppe, Ablageordner und Zeitstempel in UTC.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasIdeProjectSummariesTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ProgramWithDprojBecomesDproj;
    [Test]
    procedure PackageWithDprojBecomesDproj;
    [Test]
    procedure ProgramWithoutDprojStays;
    [Test]
    procedure OtherFilesStay;
    [Test]
    procedure NoGroupWithoutIde;
    [Test]
    procedure FolderIsDefaultFolder;
    [Test]
    procedure StampIsUtc;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  Atlas.Plugin.Projects.Summary,
  Atlas.IDE.Base.Core.Projects.Summaries;

{ TAtlasIdeProjectSummariesTests }

procedure TAtlasIdeProjectSummariesTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasSummaries' + IntToStr(Random(MaxInt)));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TAtlasIdeProjectSummariesTests.TearDown;
begin
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

procedure TAtlasIdeProjectSummariesTests.ProgramWithDprojBecomesDproj;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'Demo.dproj'), '<Project/>');
  Assert.AreEqual(TPath.Combine(FFolder, 'Demo.dproj'),
    TAtlasIdeProjectSummaries.ProjectFileOf(TPath.Combine(FFolder, 'Demo.dpr')));
end;

procedure TAtlasIdeProjectSummariesTests.PackageWithDprojBecomesDproj;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'Pack.dproj'), '<Project/>');
  Assert.AreEqual(TPath.Combine(FFolder, 'Pack.dproj'),
    TAtlasIdeProjectSummaries.ProjectFileOf(TPath.Combine(FFolder, 'Pack.dpk')));
end;

procedure TAtlasIdeProjectSummariesTests.ProgramWithoutDprojStays;
begin
  Assert.AreEqual(TPath.Combine(FFolder, 'Demo.dpr'),
    TAtlasIdeProjectSummaries.ProjectFileOf(TPath.Combine(FFolder, 'Demo.dpr')));
end;

procedure TAtlasIdeProjectSummariesTests.OtherFilesStay;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'Main.dproj'), '<Project/>');
  Assert.AreEqual(TPath.Combine(FFolder, 'Main.pas'),
    TAtlasIdeProjectSummaries.ProjectFileOf(TPath.Combine(FFolder, 'Main.pas')));
end;

procedure TAtlasIdeProjectSummariesTests.NoGroupWithoutIde;
begin
  Assert.AreEqual('', TAtlasIdeProjectSummaries.GroupOf(TPath.Combine(FFolder, 'Demo.dproj')));
end;

procedure TAtlasIdeProjectSummariesTests.FolderIsDefaultFolder;
begin
  Assert.AreEqual(TAtlasProjectSummaries.DefaultFolder, TAtlasIdeProjectSummaries.Folder);
end;

procedure TAtlasIdeProjectSummariesTests.StampIsUtc;
var
  mExpected: TDateTime;
begin
  mExpected := TTimeZone.Local.ToUniversalTime(Now);
  Assert.IsTrue(Abs(SecondsBetween(TAtlasIdeProjectSummaries.StampUtc, mExpected)) <= 5, 'Abstand zu UTC jetzt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeProjectSummariesTests);

end.
