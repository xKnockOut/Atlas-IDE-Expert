unit Atlas.ToolsApi.Files.Service.Tests;

// Dateien aus Sicht der IDE (Atlas.ToolsApi.Files.Service, #3536): Das Testprogramm läuft außerhalb der IDE
// (BorlandIDEServices = nil). Geprüft werden die Dateiarten nach Endung, die Antworten ohne IDE (kein Puffer, kein
// Projekt, keine Gruppe) und das Lesen von der Platte mit Kodierung, wenn eine Datei nicht offen ist.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TIdeFilesTests = class
  private
    FFolder: string;
    function Put(const AName: string; const ABytes: TBytes): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ProjectFilesAreDprojAndGroupproj;
    [Test]
    procedure ProjectSourcesAreDprAndDpk;
    [Test]
    procedure FormFilesAreDfmAndFmx;
    [Test]
    procedure KindsIgnoreCase;
    [Test]
    procedure WithoutIdeThereIsNoModuleBufferProjectOrGroup;
    [Test]
    procedure WithoutIdeThereIsNoActiveProject;
    [Test]
    procedure ActiveProjectUriIsFalseAndEmptyWithoutProject;
    [Test]
    procedure ProjectForNewFileNeedsAPasFileAndAProject;
    [Test]
    procedure DiskEncodingOfAMissingFileIsUtf8WithBom;
    [Test]
    procedure DiskEncodingKeepsTheBomOfTheFile;
    [Test]
    procedure DiskEncodingOfUtf8WithoutBom;
    [Test]
    procedure DiskEncodingOfAnsiBytes;
    [Test]
    procedure DiskEncodingLeavesTheTextEmpty;
    [Test]
    procedure SourceTextReadsTheFileFromDisk;
    [Test]
    procedure SourceTextOfAMissingFileIsFalseAndEmpty;
    [Test]
    procedure ReadLinesSplitsTheFile;
    [Test]
    procedure ReadLinesOfAMissingFileIsFalseAndEmpty;
    [Test]
    procedure LineReaderReadsLikeReadLines;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Text.Lines,
  Atlas.Tests.TempFolder,
  Atlas.Plugin.Files.TextFile,
  Atlas.ToolsApi.Files.Service;

const
  cBom: array[0..2] of Byte = ($EF, $BB, $BF);

{ TIdeFilesTests }

function TIdeFilesTests.Put(const AName: string; const ABytes: TBytes): string;
begin
  Result := TPath.Combine(FFolder, AName);
  TFile.WriteAllBytes(Result, ABytes);
end;

procedure TIdeFilesTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasPluginTests_' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
end;

procedure TIdeFilesTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

procedure TIdeFilesTests.ProjectFilesAreDprojAndGroupproj;
begin
  Assert.IsTrue(TAtlasIdeFiles.IsProjectFile('C:\p\App.dproj'));
  Assert.IsTrue(TAtlasIdeFiles.IsProjectFile('C:\p\All.groupproj'));
  Assert.IsFalse(TAtlasIdeFiles.IsProjectFile('C:\p\App.dpr'));
  Assert.IsFalse(TAtlasIdeFiles.IsProjectFile('C:\p\Unit1.pas'));
  Assert.IsFalse(TAtlasIdeFiles.IsProjectFile(''));
end;

procedure TIdeFilesTests.ProjectSourcesAreDprAndDpk;
begin
  Assert.IsTrue(TAtlasIdeFiles.IsProjectSource('C:\p\App.dpr'));
  Assert.IsTrue(TAtlasIdeFiles.IsProjectSource('C:\p\Pack.dpk'));
  Assert.IsFalse(TAtlasIdeFiles.IsProjectSource('C:\p\App.dproj'));
  Assert.IsFalse(TAtlasIdeFiles.IsProjectSource('C:\p\Unit1.pas'));
end;

procedure TIdeFilesTests.FormFilesAreDfmAndFmx;
begin
  Assert.IsTrue(TAtlasIdeFiles.IsFormFile('C:\p\Main.dfm'));
  Assert.IsTrue(TAtlasIdeFiles.IsFormFile('C:\p\Main.fmx'));
  Assert.IsFalse(TAtlasIdeFiles.IsFormFile('C:\p\Main.pas'));
  Assert.IsFalse(TAtlasIdeFiles.IsFormFile('dfm'));
end;

procedure TIdeFilesTests.KindsIgnoreCase;
begin
  Assert.IsTrue(TAtlasIdeFiles.IsProjectFile('C:\P\APP.DPROJ'));
  Assert.IsTrue(TAtlasIdeFiles.IsProjectSource('C:\P\APP.DPR'));
  Assert.IsTrue(TAtlasIdeFiles.IsFormFile('C:\P\MAIN.DFM'));
end;

procedure TIdeFilesTests.WithoutIdeThereIsNoModuleBufferProjectOrGroup;
begin
  Assert.IsTrue(TAtlasIdeFiles.ProjectModule('C:\p\App.dproj') = nil, 'Modul');
  Assert.IsTrue(TAtlasIdeFiles.BufferOf('C:\p\Unit1.pas') = nil, 'Puffer');
  Assert.IsTrue(TAtlasIdeFiles.GroupProject('C:\p\App.dproj') = nil, 'Projekt der Gruppe');
  Assert.IsTrue(TAtlasIdeFiles.GroupProject('') = nil, 'ohne Namen');
  Assert.AreEqual('', TAtlasIdeFiles.ProjectOfFile('C:\p\Unit1.pas'));
  Assert.AreEqual('', TAtlasIdeFiles.GroupOfProject('C:\p\App.dproj'));
  Assert.AreEqual('', TAtlasIdeFiles.GroupFile);
end;

procedure TIdeFilesTests.WithoutIdeThereIsNoActiveProject;
begin
  Assert.AreEqual('', TAtlasIdeFiles.ActiveProjectFile);
end;

procedure TIdeFilesTests.ActiveProjectUriIsFalseAndEmptyWithoutProject;
var
  mUri: string;
begin
  mUri := 'file:///x';
  Assert.IsFalse(TAtlasIdeFiles.ActiveProjectUri(mUri));
  Assert.AreEqual('', mUri);
end;

procedure TIdeFilesTests.ProjectForNewFileNeedsAPasFileAndAProject;
begin
  Assert.AreEqual('', TAtlasIdeFiles.ProjectForNewFile('C:\p\Unit1.pas'), 'ohne Projekt');
  Assert.AreEqual('', TAtlasIdeFiles.ProjectForNewFile('C:\p\Main.dfm'), 'keine .pas');
end;

procedure TIdeFilesTests.DiskEncodingOfAMissingFileIsUtf8WithBom;
var
  mContent: TAtlasTextFileContent;
begin
  mContent := TAtlasIdeFiles.DiskEncoding(TPath.Combine(FFolder, 'fehlt.pas'));
  Assert.AreEqual(Ord(TAtlasTextEncoding.Utf8Bom), Ord(mContent.Encoding));
  Assert.AreEqual('', mContent.Text);
end;

procedure TIdeFilesTests.DiskEncodingKeepsTheBomOfTheFile;
var
  mBytes: TBytes;
  mContent: TAtlasTextFileContent;
begin
  mBytes := TBytes.Create(cBom[0], cBom[1], cBom[2], Ord('a'));
  mContent := TAtlasIdeFiles.DiskEncoding(Put('bom.pas', mBytes));
  Assert.AreEqual(Ord(TAtlasTextEncoding.Utf8Bom), Ord(mContent.Encoding));
end;

procedure TIdeFilesTests.DiskEncodingOfUtf8WithoutBom;
var
  mContent: TAtlasTextFileContent;
begin
  // „ä“ als UTF-8 ohne BOM: gültig, also UTF-8.
  mContent := TAtlasIdeFiles.DiskEncoding(Put('utf8.pas', TBytes.Create(Ord('x'), $C3, $A4)));
  Assert.AreEqual(Ord(TAtlasTextEncoding.Utf8), Ord(mContent.Encoding));
end;

procedure TIdeFilesTests.DiskEncodingOfAnsiBytes;
var
  mContent: TAtlasTextFileContent;
begin
  // $E4 allein ist kein gültiges UTF-8: ANSI.
  mContent := TAtlasIdeFiles.DiskEncoding(Put('ansi.pas', TBytes.Create(Ord('x'), $E4)));
  Assert.AreEqual(Ord(TAtlasTextEncoding.Ansi), Ord(mContent.Encoding));
end;

procedure TIdeFilesTests.DiskEncodingLeavesTheTextEmpty;
var
  mContent: TAtlasTextFileContent;
begin
  mContent := TAtlasIdeFiles.DiskEncoding(Put('text.pas', TEncoding.UTF8.GetBytes('unit A;')));
  Assert.AreEqual('', mContent.Text, 'nur die Kodierung, nie der Text');
end;

procedure TIdeFilesTests.SourceTextReadsTheFileFromDisk;
var
  mText: string;
  mFile: string;
begin
  mFile := Put('a.pas', TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes('unit A; // Größe'));
  Assert.IsTrue(TAtlasIdeFiles.SourceText(mFile, mText));
  Assert.AreEqual('unit A; // Größe', mText);
end;

procedure TIdeFilesTests.SourceTextOfAMissingFileIsFalseAndEmpty;
var
  mText: string;
begin
  mText := 'alt';
  Assert.IsFalse(TAtlasIdeFiles.SourceText(TPath.Combine(FFolder, 'fehlt.pas'), mText));
  Assert.AreEqual('', mText);
end;

procedure TIdeFilesTests.ReadLinesSplitsTheFile;
var
  mLines: TArray<string>;
  mFile: string;
begin
  mFile := Put('b.pas', TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes('eins'#13#10'zwei'#13#10'drei'));
  Assert.IsTrue(TAtlasIdeFiles.ReadLines(mFile, mLines));
  Assert.AreEqual(3, Integer(Length(mLines)));
  Assert.AreEqual('eins', mLines[0]);
  Assert.AreEqual('drei', mLines[2]);
end;

procedure TIdeFilesTests.ReadLinesOfAMissingFileIsFalseAndEmpty;
var
  mLines: TArray<string>;
begin
  SetLength(mLines, 2);
  Assert.IsFalse(TAtlasIdeFiles.ReadLines(TPath.Combine(FFolder, 'fehlt.pas'), mLines));
  Assert.AreEqual(0, Integer(Length(mLines)));
end;

procedure TIdeFilesTests.LineReaderReadsLikeReadLines;
var
  mReader: TTextReadLines;
  mLines: TArray<string>;
  mFile: string;
begin
  mFile := Put('c.pas', TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes('a'#10'b'));
  mReader := TAtlasIdeFiles.LineReader;
  Assert.IsTrue(Assigned(mReader));
  Assert.IsTrue(mReader(mFile, mLines));
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.IsFalse(mReader(TPath.Combine(FFolder, 'fehlt.pas'), mLines));
end;

end.
