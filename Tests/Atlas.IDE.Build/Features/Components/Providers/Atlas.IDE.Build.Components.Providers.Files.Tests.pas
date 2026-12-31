unit Atlas.IDE.Build.Components.Providers.Files.Tests;

// Fenster „Atlas Components“ (#3618), Dateien: Ort der Einstellungsdateien, Lesen und Schreiben mit und ohne BOM, neuer
// Ordner, CSV-Datei (#3886) und Fehler ohne Ausnahme.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Components.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasComponentsFilesTests = class
  private
    FFolder: string;
    FFiles: IAtlasComponentsFiles;
    /// <summary>Text der Datei AFileName; das Lesen muss gelingen.</summary>
    function TextOf(const AFileName: string): string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SettingsFileOfProjectAndGlobal;
    [Test]
    procedure MissingFileReadsEmpty;
    /// <summary>Eine gesperrte Datei gilt nicht als leer: Sonst schriebe das Fenster sie nur mit der neuen Angabe
    /// zurück (#4554).</summary>
    [Test]
    procedure LockedFileIsNotReadAsEmpty;
    [Test]
    procedure WritesIntoANewFolderWithoutBom;
    [Test]
    procedure ExistingBomIsKept;
    [Test]
    procedure EmptyNameWritesNothing;
    [Test]
    procedure CsvBytesAreWrittenAsTheyAre;
    [Test]
    procedure CsvFailureNamesTheReason;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.IDE.Build.Components.Providers.Files;

{ TAtlasComponentsFilesTests }

procedure TAtlasComponentsFilesTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasComponentsFiles' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  FFiles := TAtlasComponentsFiles.Create(FFolder);
end;

procedure TAtlasComponentsFilesTests.TearDown;
begin
  FFiles := nil;
  if DirectoryExists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

function TAtlasComponentsFilesTests.TextOf(const AFileName: string): string;
begin
  Assert.IsTrue(FFiles.ReadText(AFileName, Result), 'lesbar: ' + AFileName);
end;

procedure TAtlasComponentsFilesTests.SettingsFileOfProjectAndGlobal;
var
  mProject, mGlobal: string;
begin
  mProject := FFiles.SettingsFile(TPath.Combine(FFolder, 'App.dproj'), False);
  Assert.AreEqual(TPath.Combine(FFolder, 'atlas.json'), mProject);
  mGlobal := FFiles.SettingsFile(TPath.Combine(FFolder, 'App.dproj'), True);
  Assert.IsTrue(mGlobal.StartsWith(FFolder), mGlobal);
  Assert.AreNotEqual(mProject, mGlobal);
end;

procedure TAtlasComponentsFilesTests.MissingFileReadsEmpty;
begin
  Assert.AreEqual('', TextOf(TPath.Combine(FFolder, 'fehlt.json')));
end;

procedure TAtlasComponentsFilesTests.LockedFileIsNotReadAsEmpty;
var
  mFile, mText: string;
  mLock: TFileStream;
begin
  mFile := TPath.Combine(FFolder, 'atlas.json');
  Assert.IsTrue(FFiles.WriteText(mFile, '{"a":1}'));
  mLock := TFileStream.Create(mFile, fmOpenRead or fmShareExclusive);
  try
    Assert.IsFalse(FFiles.ReadText(mFile, mText), 'Inhalt unbekannt');
  finally
    mLock.Free;
  end;
  Assert.AreEqual('{"a":1}', TextOf(mFile), 'nach der Sperre wieder lesbar');
end;

procedure TAtlasComponentsFilesTests.WritesIntoANewFolderWithoutBom;
var
  mFile: string;
  mBytes: TBytes;
begin
  mFile := TPath.Combine(TPath.Combine(FFolder, 'neu'), 'atlas.json');
  Assert.IsTrue(FFiles.WriteText(mFile, '{"a":"ä"}'));
  Assert.AreEqual('{"a":"ä"}', TextOf(mFile));
  mBytes := TFile.ReadAllBytes(mFile);
  Assert.AreEqual(Ord('{'), Integer(mBytes[0]));
end;

procedure TAtlasComponentsFilesTests.ExistingBomIsKept;
var
  mFile: string;
  mBytes: TBytes;
begin
  mFile := TPath.Combine(FFolder, 'atlas.json');
  TFile.WriteAllBytes(mFile, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes('{}'));
  Assert.IsTrue(FFiles.WriteText(mFile, '{"b":1}'));
  mBytes := TFile.ReadAllBytes(mFile);
  Assert.AreEqual(10, Integer(Length(mBytes)), 'BOM und 7 Zeichen');
  Assert.AreEqual($EF, Integer(mBytes[0]));
  Assert.AreEqual('{"b":1}', TextOf(mFile));
end;

procedure TAtlasComponentsFilesTests.EmptyNameWritesNothing;
begin
  Assert.IsFalse(FFiles.WriteText('', '{}'));
end;

procedure TAtlasComponentsFilesTests.CsvBytesAreWrittenAsTheyAre;
var
  mFile, mError: string;
begin
  mFile := TPath.Combine(FFolder, 'liste.csv');
  Assert.IsTrue(FFiles.WriteFile(mFile, TBytes.Create(65, 59, 66), mError));
  Assert.AreEqual('', mError);
  Assert.AreEqual('A;B', TFile.ReadAllText(mFile));
end;

procedure TAtlasComponentsFilesTests.CsvFailureNamesTheReason;
var
  mError: string;
begin
  Assert.IsFalse(FFiles.WriteFile(TPath.Combine(TPath.Combine(FFolder, 'fehlt'), 'liste.csv'),
    TBytes.Create(65), mError));
  Assert.AreNotEqual('', mError);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasComponentsFilesTests);

end.
