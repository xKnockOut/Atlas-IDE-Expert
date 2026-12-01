unit Atlas.VersionControl.GitDir.Files.Tests;

// Tests der Dateien im Git-Verzeichnis (#3092): Pfad, Lesen von der Platte mit
// Größengrenze, ohne Datei bzw. Ordner und mit ungültigem UTF-8.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasGitDirFilesTests = class
  private
    FDir: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FileLiesInGitDir;
    [Test]
    procedure ReadSkipsBomAndHonoursLimit;
    [Test]
    procedure ReadSurvivesInvalidUtf8;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.VersionControl.GitDir.Files,
  Atlas.Tests.TempFolder;

{ TAtlasGitDirFilesTests }

procedure TAtlasGitDirFilesTests.Setup;
begin
  FDir := TPath.Combine(TPath.GetTempPath, 'atlas-gitdir-' + TGUID.NewGuid.ToString.Replace('{', '').Replace('}', ''));
  TDirectory.CreateDirectory(FDir);
end;

procedure TAtlasGitDirFilesTests.TearDown;
begin
  TTestTempFolder.Remove(FDir);
end;

procedure TAtlasGitDirFilesTests.FileLiesInGitDir;
begin
  Assert.AreEqual(IncludeTrailingPathDelimiter('repo') + 'a.txt', TAtlasGitDirFiles.FileOf('repo', 'a.txt'));
end;

procedure TAtlasGitDirFilesTests.ReadSkipsBomAndHonoursLimit;
begin
  TFile.WriteAllText(TPath.Combine(FDir, 'a.txt'), 'ATL-1 ', TEncoding.UTF8);
  Assert.AreEqual('ATL-1 ', TAtlasGitDirFiles.Read(FDir, 'a.txt', 100), 'BOM übergangen, Leerzeichen bleibt');
  Assert.AreEqual('', TAtlasGitDirFiles.Read(FDir, 'a.txt', 3), 'zu groß');
  Assert.AreEqual('', TAtlasGitDirFiles.Read(FDir, 'fehlt.txt', 100));
  Assert.AreEqual('', TAtlasGitDirFiles.Read('', 'a.txt', 100));
end;

procedure TAtlasGitDirFilesTests.ReadSurvivesInvalidUtf8;
var
  mText: string;
begin
  TFile.WriteAllBytes(TPath.Combine(FDir, 'b.txt'), TBytes.Create($41, $FF, $42));
  mText := TAtlasGitDirFiles.Read(FDir, 'b.txt', 100);
  // Delphi: leer statt EEncodingError; FPC ersetzt das Byte durch ein Ersatzzeichen.
  Assert.IsTrue((mText = '') or (mText.StartsWith('A') and mText.EndsWith('B')), mText);
end;

end.
