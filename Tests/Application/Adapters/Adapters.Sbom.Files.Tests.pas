unit Adapters.Sbom.Files.Tests;

// Tests des Dateizugriffs der Stückliste (#3613) auf der Platte: Auflisten mit Maske, Lesen von Bytes, Text und
// Zeilen, SHA-256 und Zeitstempel; was sich nicht lesen lässt, trägt nichts bei und löst keine Ausnahme aus.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Sbom.Contract;

type
  [TestFixture]
  TSbomDiskFilesTests = class
  private
    FFolder: string;
    FFiles: ISbomFiles;
    function Path(const AName: string): string;
    procedure Write(const AName: string; const ABytes: TBytes);
    function Lines(const AName: string; AStopAfter: Integer = MaxInt): TArray<string>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Datei und Ordner: vorhanden oder nicht, leerer Name nie.</summary>
    [Test]
    procedure ExistenceOfFilesAndFolders;
    /// <summary>Maske ohne Rücksicht auf Groß- und Kleinschreibung, nach Namen sortiert, nur Dateien des Ordners.
    /// </summary>
    [Test]
    procedure ListsFilesByMaskSortedByName;
    /// <summary>Ein Ordner, den es nicht gibt, hat keine Dateien.</summary>
    [Test]
    procedure ListsNothingForMissingFolder;
    /// <summary>Bytes unverändert; eine fehlende Datei gibt False und kein Array.</summary>
    [Test]
    procedure ReadsBytes;
    /// <summary>SHA-256 von "abc" in Kleinbuchstaben; '' für eine fehlende Datei.</summary>
    [Test]
    procedure HashesFileContent;
    /// <summary>Text mit Kodierung der Datei (UTF-8 mit BOM, ANSI); eine fehlende Datei gibt False.</summary>
    [Test]
    procedure ReadsTextWithItsEncoding;
    /// <summary>Zeilen mit LF und CRLF, die letzte auch ohne Zeilenende.</summary>
    [Test]
    procedure ReadsLinesOfBothLineEnds;
    /// <summary>Eine Zeile über der Blockgröße des Puffers bleibt ganz.</summary>
    [Test]
    procedure ReadsVeryLongLines;
    /// <summary>False vom Besucher beendet das Lesen; die Datei gilt trotzdem als gelesen.</summary>
    [Test]
    procedure StopsWhenVisitorSaysSo;
    /// <summary>Eine fehlende Datei gibt False, ohne den Besucher aufzurufen.</summary>
    [Test]
    procedure ReadingLinesOfMissingFileFails;
    /// <summary>Zeitpunkt der letzten Änderung in UTC, kurz nach jetzt; fehlende Datei False.</summary>
    [Test]
    procedure ReportsFileStamp;
  end;

implementation

uses
  System.IOUtils,
  System.DateUtils,
  Atlas.Tests.TempFolder,
  Adapters.Sbom.Files;

procedure TSbomDiskFilesTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasSbomFiles' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  FFiles := TSbomDiskFiles.New(nil);
end;

procedure TSbomDiskFilesTests.TearDown;
begin
  FFiles := nil;
  TTestTempFolder.Remove(FFolder);
end;

function TSbomDiskFilesTests.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName);
end;

procedure TSbomDiskFilesTests.Write(const AName: string; const ABytes: TBytes);
begin
  TDirectory.CreateDirectory(ExtractFilePath(Path(AName)));
  TFile.WriteAllBytes(Path(AName), ABytes);
end;

function TSbomDiskFilesTests.Lines(const AName: string; AStopAfter: Integer): TArray<string>;
var
  mLines: TArray<string>;
  mStop: Integer;
begin
  mLines := nil;
  mStop := AStopAfter;
  Assert.IsTrue(FFiles.ReadLines(Path(AName),
    function(const ALine: string): Boolean
    begin
      mLines := mLines + [ALine];
      Dec(mStop);
      Result := mStop > 0;
    end));
  Result := mLines;
end;

procedure TSbomDiskFilesTests.ExistenceOfFilesAndFolders;
begin
  Write('a.txt', TEncoding.ASCII.GetBytes('x'));
  Assert.IsTrue(FFiles.FileExists(Path('a.txt')));
  Assert.IsFalse(FFiles.FileExists(Path('b.txt')));
  Assert.IsFalse(FFiles.FileExists(''));
  Assert.IsFalse(FFiles.FileExists(FFolder), 'Ordner ist keine Datei');
  Assert.IsTrue(FFiles.FolderExists(FFolder));
  Assert.IsFalse(FFiles.FolderExists(Path('a.txt')), 'Datei ist kein Ordner');
  Assert.IsFalse(FFiles.FolderExists(''));
end;

procedure TSbomDiskFilesTests.ListsFilesByMaskSortedByName;
var
  mFiles: TArray<string>;
begin
  Write('b.DLL', TEncoding.ASCII.GetBytes('1'));
  Write('A.dll', TEncoding.ASCII.GetBytes('2'));
  Write('c.bpl', TEncoding.ASCII.GetBytes('3'));
  Write('sub' + PathDelim + 'd.dll', TEncoding.ASCII.GetBytes('4'));
  mFiles := FFiles.ListFiles(FFolder, '*.dll');
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual('A.dll', ExtractFileName(mFiles[0]));
  Assert.AreEqual('b.DLL', ExtractFileName(mFiles[1]));
  Assert.AreEqual(3, Integer(Length(FFiles.ListFiles(FFolder, '*.*'))));
  Assert.AreEqual(1, Integer(Length(FFiles.ListFiles(FFolder, 'c.bpl'))));
  Assert.AreEqual(0, Integer(Length(FFiles.ListFiles(FFolder, '*.exe'))));
  mFiles := nil;
end;

procedure TSbomDiskFilesTests.ListsNothingForMissingFolder;
begin
  Assert.AreEqual(0, Integer(Length(FFiles.ListFiles(Path('gibt-es-nicht'), '*.*'))));
  Assert.AreEqual(0, Integer(Length(FFiles.ListFiles('', '*.*'))));
end;

procedure TSbomDiskFilesTests.ReadsBytes;
var
  mBytes: TBytes;
begin
  Write('x.bin', TBytes.Create(0, 1, 2, 255));
  Assert.IsTrue(FFiles.ReadBytes(Path('x.bin'), mBytes));
  Assert.AreEqual(4, Integer(Length(mBytes)));
  Assert.AreEqual(255, Integer(mBytes[3]));
  Assert.IsFalse(FFiles.ReadBytes(Path('fehlt.bin'), mBytes));
  Assert.AreEqual(0, Integer(Length(mBytes)));
  mBytes := nil;
end;

procedure TSbomDiskFilesTests.HashesFileContent;
begin
  Write('abc.txt', TEncoding.ASCII.GetBytes('abc'));
  Assert.AreEqual('ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    FFiles.Sha256(Path('abc.txt')));
  Assert.AreEqual('', FFiles.Sha256(Path('fehlt.txt')));
end;

procedure TSbomDiskFilesTests.ReadsTextWithItsEncoding;
var
  mText: string;
begin
  Write('utf8.pas', TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes('unit Größe;'));
  Assert.IsTrue(FFiles.ReadText(Path('utf8.pas'), mText));
  Assert.AreEqual('unit Größe;', mText);
  Write('ansi.pas', TBytes.Create(Ord('u'), Ord(' '), $E4));
  Assert.IsTrue(FFiles.ReadText(Path('ansi.pas'), mText));
  Assert.AreEqual(3, Integer(Length(mText)));
  Assert.IsFalse(FFiles.ReadText(Path('fehlt.pas'), mText));
  Assert.AreEqual('', mText);
end;

procedure TSbomDiskFilesTests.ReadsLinesOfBothLineEnds;
var
  mLines: TArray<string>;
begin
  Write('map.txt', TEncoding.ASCII.GetBytes('eins'#13#10'zwei'#10#10'drei'));
  mLines := Lines('map.txt');
  Assert.AreEqual(4, Integer(Length(mLines)));
  Assert.AreEqual('eins', mLines[0]);
  Assert.AreEqual('zwei', mLines[1]);
  Assert.AreEqual('', mLines[2]);
  Assert.AreEqual('drei', mLines[3], 'letzte Zeile ohne Zeilenende');
  mLines := nil;
end;

procedure TSbomDiskFilesTests.ReadsVeryLongLines;
var
  mLines: TArray<string>;
  mLong: string;
begin
  mLong := StringOfChar('x', 200000);
  Write('lang.txt', TEncoding.ASCII.GetBytes(mLong + #10 + 'kurz'));
  mLines := Lines('lang.txt');
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.AreEqual(200000, Integer(Length(mLines[0])));
  Assert.AreEqual('kurz', mLines[1]);
  mLines := nil;
  mLong := '';
end;

procedure TSbomDiskFilesTests.StopsWhenVisitorSaysSo;
var
  mLines: TArray<string>;
begin
  Write('viele.txt', TEncoding.ASCII.GetBytes('a'#10'b'#10'c'#10'd'#10));
  mLines := Lines('viele.txt', 2);
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.AreEqual('b', mLines[1]);
  mLines := nil;
end;

procedure TSbomDiskFilesTests.ReadingLinesOfMissingFileFails;
var
  mCalled: Boolean;
begin
  mCalled := False;
  Assert.IsFalse(FFiles.ReadLines(Path('fehlt.txt'),
    function(const ALine: string): Boolean
    begin
      mCalled := True;
      Result := True;
    end));
  Assert.IsFalse(mCalled);
end;

procedure TSbomDiskFilesTests.ReportsFileStamp;
var
  mStamp: TDateTime;
begin
  Write('s.txt', TEncoding.ASCII.GetBytes('x'));
  Assert.IsTrue(FFiles.FileStamp(Path('s.txt'), mStamp));
  Assert.IsTrue(Abs(MinutesBetween(mStamp, TTimeZone.Local.ToUniversalTime(Now))) < 60, 'UTC, kurz her');
  Assert.IsFalse(FFiles.FileStamp(Path('fehlt.txt'), mStamp));
  Assert.AreEqual(0.0, Double(mStamp), 0.0001);
end;

initialization
  TDUnitX.RegisterTestFixture(TSbomDiskFilesTests);

end.
