unit Atlas.IDE.SelfTest.Adapters.LogTail.Tests;

// Tests für das Lesen des Protokolls im Selbsttest (#3638): Marke ohne Datei, nur neue Zeilen, rotierte Datei,
// Umlaute und leere Zeilen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasSelfTestLogTailTests = class
  private
    FFolder: string;
    FFile: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Datei ist die Marke 0 und es gibt keine Zeilen.</summary>
    [Test]
    procedure MissingFileHasNoMarkAndNoLines;
    /// <summary>Nach der Marke dazugekommene Zeilen kommen zurück, die davor nicht; leere Zeilen und Zeilenende
    /// (CRLF) fallen weg.</summary>
    [Test]
    procedure ReturnsOnlyLinesAddedSinceMark;
    /// <summary>Ist die Datei kleiner als die Marke (rotiert), zählt sie von vorn.</summary>
    [Test]
    procedure RotatedFileCountsFromStart;
    /// <summary>Umlaute in UTF-8 bleiben erhalten.</summary>
    [Test]
    procedure KeepsUmlautsOfUtf8;
    /// <summary>Marke und Zeilen einer Datei, die ein anderer Prozess offen hat und schreibt.</summary>
    [Test]
    procedure ReadsWhileAnotherHandleIsOpen;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.IDE.SelfTest.Adapters.LogTail;

/// <summary>Hängt AText an AFileName an (legt die Datei bei Bedarf an).</summary>
procedure Append(const AFileName, AText: string);
var
  mStream: TFileStream;
  mBytes: TBytes;
begin
  mBytes := TEncoding.UTF8.GetBytes(AText);
  if FileExists(AFileName) then
  begin
    mStream := TFileStream.Create(AFileName, fmOpenReadWrite or fmShareDenyNone);
  end
  else
  begin
    mStream := TFileStream.Create(AFileName, fmCreate or fmShareDenyNone);
  end;
  try
    mStream.Seek(0, soEnd);
    mStream.WriteBuffer(mBytes[0], Length(mBytes));
  finally
    mStream.Free;
  end;
end;

{ TAtlasSelfTestLogTailTests }

procedure TAtlasSelfTestLogTailTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-LogTail-' + IntToStr(Random(MaxInt)));
  TDirectory.CreateDirectory(FFolder);
  FFile := TPath.Combine(FFolder, 'atlas.log');
end;

procedure TAtlasSelfTestLogTailTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
  FFile := '';
end;

procedure TAtlasSelfTestLogTailTests.MissingFileHasNoMarkAndNoLines;
begin
  Assert.AreEqual(Int64(0), TAtlasSelfTestLogTail.Mark(FFile));
  Assert.AreEqual(0, Integer(Length(TAtlasSelfTestLogTail.LinesSince(FFile, 0))));
end;

procedure TAtlasSelfTestLogTailTests.ReturnsOnlyLinesAddedSinceMark;
var
  mMark: Int64;
  mLines: TArray<string>;
begin
  Append(FFile, 'old one'#13#10'old two'#13#10);
  mMark := TAtlasSelfTestLogTail.Mark(FFile);
  Assert.IsTrue(mMark > 0);
  Append(FFile, 'new one'#13#10#13#10'new two'#10);
  mLines := TAtlasSelfTestLogTail.LinesSince(FFile, mMark);
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.AreEqual('new one', mLines[0]);
  Assert.AreEqual('new two', mLines[1]);
  Assert.AreEqual(0, Integer(Length(TAtlasSelfTestLogTail.LinesSince(FFile, TAtlasSelfTestLogTail.Mark(FFile)))));
end;

procedure TAtlasSelfTestLogTailTests.RotatedFileCountsFromStart;
var
  mMark: Int64;
  mLines: TArray<string>;
begin
  Append(FFile, 'a long line that was written before the rotation'#13#10);
  mMark := TAtlasSelfTestLogTail.Mark(FFile);
  TFile.Delete(FFile);
  Append(FFile, 'fresh'#13#10);
  mLines := TAtlasSelfTestLogTail.LinesSince(FFile, mMark);
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.AreEqual('fresh', mLines[0]);
end;

procedure TAtlasSelfTestLogTailTests.KeepsUmlautsOfUtf8;
var
  mMark: Int64;
  mLines: TArray<string>;
begin
  mMark := TAtlasSelfTestLogTail.Mark(FFile);
  Append(FFile, 'Fehler in Größe: ü ß'#13#10);
  mLines := TAtlasSelfTestLogTail.LinesSince(FFile, mMark);
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.AreEqual('Fehler in Größe: ü ß', mLines[0]);
end;

procedure TAtlasSelfTestLogTailTests.ReadsWhileAnotherHandleIsOpen;
var
  mWriter: TFileStream;
  mBytes: TBytes;
  mMark: Int64;
begin
  Append(FFile, 'first'#13#10);
  mWriter := TFileStream.Create(FFile, fmOpenReadWrite or fmShareDenyNone);
  try
    mWriter.Seek(0, soEnd);
    mMark := TAtlasSelfTestLogTail.Mark(FFile);
    mBytes := TEncoding.UTF8.GetBytes('second'#13#10);
    mWriter.WriteBuffer(mBytes[0], Length(mBytes));
    Assert.AreEqual(1, Integer(Length(TAtlasSelfTestLogTail.LinesSince(FFile, mMark))));
  finally
    mWriter.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelfTestLogTailTests);

end.
