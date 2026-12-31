unit Atlas.IDE.Build.InternalErrors.Providers.Files.Tests;

// Hilfe bei internen Compilerfehlern (#566), Dateien: Fehlerbericht mit Projektdatei, Bericht ohne Projektdatei, Fehler
// beim Anlegen und Gedächtnis der Schritte.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.InternalErrors.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasInternalFilesTests = class
  private
    FFolder: string;
    FOpened: TArray<string>;
    FFiles: IAtlasInternalFiles;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReportHoldsTextAndProjectFile;
    [Test]
    procedure MissingProjectFileIsLeftOut;
    [Test]
    procedure BlockedFolderGivesNoReport;
    [Test]
    procedure MemoryIsEmptyAtFirst;
    [Test]
    procedure MemoryIsWrittenAndRead;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Build.InternalErrors.Providers.Files;

{ TAtlasInternalFilesTests }

procedure TAtlasInternalFilesTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasInternalFiles' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  FOpened := nil;
  FFiles := TAtlasInternalFiles.Create(FFolder,
    procedure(const AFolder: string)
    begin
      FOpened := FOpened + [AFolder];
    end);
end;

procedure TAtlasInternalFilesTests.TearDown;
begin
  FFiles := nil;
  FOpened := nil;
  if DirectoryExists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

procedure TAtlasInternalFilesTests.ReportHoldsTextAndProjectFile;
var
  mProject, mReport: string;
begin
  mProject := TPath.Combine(FFolder, 'App.dproj');
  TFile.WriteAllText(mProject, '<Project/>');
  mReport := FFiles.MakeReport('Main-1', 'Größe', mProject);
  Assert.AreEqual(TPath.Combine(TPath.Combine(FFolder, 'reports'), 'Main-1'), mReport);
  Assert.AreEqual('Größe', TFile.ReadAllText(TPath.Combine(mReport, 'report.txt'), TEncoding.UTF8));
  Assert.AreEqual('<Project/>', TFile.ReadAllText(TPath.Combine(mReport, 'App.dproj')));
  Assert.AreEqual(1, Integer(Length(FOpened)));
  Assert.AreEqual(mReport, FOpened[0]);
end;

procedure TAtlasInternalFilesTests.MissingProjectFileIsLeftOut;
var
  mReport: string;
begin
  mReport := FFiles.MakeReport('Main-2', 'Text', TPath.Combine(FFolder, 'Fehlt.dproj'));
  Assert.AreEqual(1, Integer(Length(TDirectory.GetFiles(mReport))));
end;

procedure TAtlasInternalFilesTests.BlockedFolderGivesNoReport;
begin
  // Eine Datei steht dort, wo der Ordner der Berichte hin müsste.
  TFile.WriteAllText(TPath.Combine(FFolder, 'reports'), 'x');
  Assert.AreEqual('', FFiles.MakeReport('Main-3', 'Text', ''));
  Assert.AreEqual(0, Integer(Length(FOpened)));
end;

procedure TAtlasInternalFilesTests.MemoryIsEmptyAtFirst;
begin
  Assert.AreEqual('', FFiles.LoadMemory);
end;

procedure TAtlasInternalFilesTests.MemoryIsWrittenAndRead;
begin
  FFiles.SaveMemory('C:\P\App.dproj=clean');
  Assert.AreEqual('C:\P\App.dproj=clean', FFiles.LoadMemory);
  Assert.IsTrue(TFile.Exists(TPath.Combine(FFolder, 'internal-fixes.txt')));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInternalFilesTests);

end.
