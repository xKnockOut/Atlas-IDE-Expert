unit Atlas.Text.Zip.Reader.Tests;

// Tests für Atlas.Text.Zip.Inflate und Atlas.Text.Zip.Reader (#3636): Deflate-Ströme und ZIP-Dateien, die Python (zlib,
// zipfile) erzeugt hat, als Hexfolgen; dazu kaputte, abgeschnittene und zu große Eingaben, die False statt einer
// Ausnahme ergeben müssen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.Text')]
  TInflateTests = class
  public
    [Test]
    procedure FixedBlock;
    [Test]
    procedure RepeatedMatches;
    [Test]
    procedure DynamicBlock;
    [Test]
    procedure StoredBlock;
    [Test]
    procedure EmptyStream;
    [Test]
    procedure TruncatedStreamFails;
    [Test]
    procedure GarbageFails;
    [Test]
    procedure LimitStopsOutput;
    [Test]
    procedure BadStoredComplementFails;
    [Test]
    procedure RangeOutsideSourceFails;
  end;

  [TestFixture]
  [Category('Atlas.Text')]
  TZipReadTests = class
  public
    [Test]
    procedure RecognizesZip;
    [Test]
    procedure ListsEntries;
    [Test]
    procedure ReadsStoredEntry;
    [Test]
    procedure ReadsDeflatedEntry;
    [Test]
    procedure FolderEntryIsFolder;
    [Test]
    procedure OtherDataIsNoZip;
    [Test]
    procedure TruncatedZipFails;
    [Test]
    procedure CorruptedDirectoryFails;
    [Test]
    procedure EntryOverLimitFails;
    [Test]
    procedure CorruptedDataFails;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Zip.Inflate,
  Atlas.Text.Zip.Reader;

const
  cFixed =
    'F348CDC9C9D751702CC9492C560400';
  cRepeat =
    'EDC2411100000C02A0AC6AFF0EABB1071CE9A2AAAAFE7E';
  cDynamic =
    '5DD23B6A43410C85E13EE03D78091E3DE6B11C1729029774C9FA1383FE8351657498D17C92EFF5F5FD797FDC7F9FD7CF' +
    'FFEFEDE37AD5A3EA51B5551D557BD5A7EAE0FCAC202BB0AC6056E09C58B4A4C7AE60F2C8A960A318309D00A7716748BA' +
    '48B02E2341AB00ADEB25B85367F01E261A805D1CC48B3D1AE2411F839CDC32C887D518E4602C837CF48F600EF5C17C74' +
    '0B73CA837913409E8CE5908D0D3AE4CD2D879CFA20201B833AE4CD1FEC902743B8BE0ABD0E79E88CC8ACC7652609CC81' +
    '30303B9EC03C7406B3DA68CBEC34206F800179E9DB87BC7406F2529FD3937CF45B397AE7B4FE7A7A1766B42132FB9C39' +
    'FB2E72F57DE5EE3BCDF3B6F73F';
  cStored =
    '010F00F0FF73746F726564206461746120313233';
  cEmpty =
    '0300';
  cZip =
    '504B0304140000000000251A895D248E79992A0000002A0000000E00000061746C61732D696E666F2E74787441746C61' +
    '7320322E342E300D0A5241442053747564696F2044656C706869203133202833372E30290D0A504B0304140000000800' +
    '251A895DB893F962FD0000002504000010000000706C7567696E2F61746C61732E6C6F675DD23B6A43410C85E13EE03D' +
    '78091E3DE6B11C1729029774C9FA1383FE8351657498D17C92EFF5F5FD797FDC7F9FD7CFFFEFEDE37AD5A3EA51B5551D' +
    '557BD5A7EAE0FCAC202BB0AC6056E09C58B4A4C7AE60F2C8A960A318309D00A7716748BA48B02E2341AB00ADEB25B853' +
    '67F01E261A805D1CC48B3D1AE2411F839CDC32C887D518E4602C837CF48F600EF5C17C740B73CA837913409E8CE5908D' +
    '0D3AE4CD2D879CFA20201B833AE4CD1FEC902743B8BE0ABD0E79E88CC8ACC7652609CC8130303B9EC03C7406B3DA68CB' +
    'EC34206F800179E9DB87BC7406F2529FD3937CF45B397AE7B4FE7A7A1766B42132FB9C39FB2E72F57DE5EE3BCDF3B6F7' +
    '3F504B0304140000000000251A895D000000000000000000000000070000007365727665722F504B0102140314000000' +
    '0000251A895D248E79992A0000002A0000000E000000000000000000000080010000000061746C61732D696E666F2E74' +
    '7874504B01021403140000000800251A895DB893F962FD00000025040000100000000000000000000000800156000000' +
    '706C7567696E2F61746C61732E6C6F67504B01021403140000000000251A895D00000000000000000000000007000000' +
    '0000000000001000FD41810100007365727665722F504B05060000000003000300AF000000A60100000000';

/// <summary>Bytes aus einer Hexfolge.</summary>
function HexBytes(const AHex: string): TBytes;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AHex) div 2);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := Byte(StrToInt('$' + Copy(AHex, mIndex * 2 + 1, 2)));
  end;
end;

function Unpack(const AHex: string; AMaxSize: Integer; out AOutput: TBytes): Boolean;
var
  mSource: TBytes;
begin
  mSource := HexBytes(AHex);
  Result := TInflate.TryRun(mSource, 0, Length(mSource), AMaxSize, AOutput);
end;

function Text(const ABytes: TBytes): string;
begin
  Result := TEncoding.UTF8.GetString(ABytes);
end;

/// <summary>Der Text, den die Python-Vorlage für cDynamic gepackt hat.</summary>
function DynamicText: string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to 59 do
  begin
    Result := Result + 'line ' + IntToStr(mIndex) + ' value ' + IntToStr(mIndex * mIndex mod 97) + #13#10;
  end;
end;

function FindEntry(const AEntries: TArray<TZipEntry>; const AName: string): TZipEntry;
var
  mEntry: TZipEntry;
begin
  Result := Default(TZipEntry);
  for mEntry in AEntries do
  begin
    if mEntry.Name = AName then
    begin
      Result := mEntry;
    end;
  end;
end;

{ TInflateTests }

procedure TInflateTests.FixedBlock;
var
  mOutput: TBytes;
begin
  Assert.IsTrue(Unpack(cFixed, 1000, mOutput));
  Assert.AreEqual('Hello, Atlas!', Text(mOutput));
end;

procedure TInflateTests.RepeatedMatches;
var
  mOutput: TBytes;
  mExpected: string;
  mIndex: Integer;
begin
  mExpected := '';
  for mIndex := 1 to 1000 do
  begin
    mExpected := mExpected + 'abc';
  end;
  Assert.IsTrue(Unpack(cRepeat, 10000, mOutput));
  Assert.AreEqual(mExpected, Text(mOutput));
end;

procedure TInflateTests.DynamicBlock;
var
  mOutput: TBytes;
begin
  Assert.IsTrue(Unpack(cDynamic, 100000, mOutput));
  Assert.AreEqual(DynamicText, Text(mOutput));
end;

procedure TInflateTests.StoredBlock;
var
  mOutput: TBytes;
begin
  Assert.IsTrue(Unpack(cStored, 1000, mOutput));
  Assert.AreEqual('stored data 123', Text(mOutput));
end;

procedure TInflateTests.EmptyStream;
var
  mOutput: TBytes;
begin
  Assert.IsTrue(Unpack(cEmpty, 1000, mOutput));
  Assert.AreEqual(0, Integer(Length(mOutput)));
end;

procedure TInflateTests.TruncatedStreamFails;
var
  mOutput: TBytes;
  mSource: TBytes;
begin
  mSource := HexBytes(cDynamic);
  Assert.IsFalse(TInflate.TryRun(mSource, 0, Length(mSource) div 2, 100000, mOutput));
  Assert.AreEqual(0, Integer(Length(mOutput)));
end;

procedure TInflateTests.GarbageFails;
var
  mOutput: TBytes;
begin
  // Blocktyp 3 gibt es nicht.
  Assert.IsFalse(Unpack('FFFFFFFFFFFFFFFF', 1000, mOutput));
end;

procedure TInflateTests.LimitStopsOutput;
var
  mOutput: TBytes;
begin
  Assert.IsFalse(Unpack(cRepeat, 100, mOutput), 'die Bombe darf nicht über das Limit wachsen');
  Assert.IsTrue(Unpack(cRepeat, 3000, mOutput));
  Assert.AreEqual(3000, Integer(Length(mOutput)));
end;

procedure TInflateTests.BadStoredComplementFails;
var
  mOutput: TBytes;
begin
  // Wie cStored, aber NLEN ist nicht das Komplement von LEN.
  Assert.IsFalse(Unpack('010F00F1FF73746F7265642064617461203132' + '33', 1000, mOutput));
end;

procedure TInflateTests.RangeOutsideSourceFails;
var
  mOutput: TBytes;
  mSource: TBytes;
begin
  mSource := HexBytes(cFixed);
  Assert.IsFalse(TInflate.TryRun(mSource, 2, Length(mSource), 1000, mOutput));
  Assert.IsFalse(TInflate.TryRun(mSource, -1, 1, 1000, mOutput));
  Assert.IsFalse(TInflate.TryRun(mSource, 0, 1, -1, mOutput));
end;

{ TZipReadTests }

procedure TZipReadTests.RecognizesZip;
begin
  Assert.IsTrue(TZipReader.IsZip(HexBytes(cZip)));
  Assert.IsFalse(TZipReader.IsZip(nil));
  Assert.IsFalse(TZipReader.IsZip(TEncoding.UTF8.GetBytes('2026-12-09 03:00:00.000 Atlas gestartet')));
end;

procedure TZipReadTests.ListsEntries;
var
  mEntries: TArray<TZipEntry>;
begin
  Assert.IsTrue(TZipReader.TryList(HexBytes(cZip), mEntries));
  Assert.AreEqual(3, Integer(Length(mEntries)));
  Assert.AreEqual('atlas-info.txt', mEntries[0].Name);
  Assert.AreEqual(0, mEntries[0].Method);
  Assert.AreEqual('plugin/atlas.log', mEntries[1].Name);
  Assert.AreEqual(8, mEntries[1].Method);
  Assert.AreEqual(Int64(Length(DynamicText)), mEntries[1].Size);
end;

procedure TZipReadTests.ReadsStoredEntry;
var
  mZip, mContent: TBytes;
  mEntries: TArray<TZipEntry>;
begin
  mZip := HexBytes(cZip);
  Assert.IsTrue(TZipReader.TryList(mZip, mEntries));
  Assert.IsTrue(TZipReader.TryReadDefault(mZip, FindEntry(mEntries, 'atlas-info.txt'), mContent));
  Assert.AreEqual('Atlas 2.4.0'#13#10'RAD Studio Delphi 13 (37.0)'#13#10, Text(mContent));
end;

procedure TZipReadTests.ReadsDeflatedEntry;
var
  mZip, mContent: TBytes;
  mEntries: TArray<TZipEntry>;
begin
  mZip := HexBytes(cZip);
  Assert.IsTrue(TZipReader.TryList(mZip, mEntries));
  Assert.IsTrue(TZipReader.TryReadDefault(mZip, FindEntry(mEntries, 'plugin/atlas.log'), mContent));
  Assert.AreEqual(DynamicText, Text(mContent));
end;

procedure TZipReadTests.FolderEntryIsFolder;
var
  mEntries: TArray<TZipEntry>;
  mContent: TBytes;
begin
  Assert.IsTrue(TZipReader.TryList(HexBytes(cZip), mEntries));
  Assert.IsTrue(FindEntry(mEntries, 'server/').IsFolder);
  Assert.IsFalse(FindEntry(mEntries, 'plugin/atlas.log').IsFolder);
  Assert.IsTrue(TZipReader.TryReadDefault(HexBytes(cZip), FindEntry(mEntries, 'server/'), mContent));
  Assert.AreEqual(0, Integer(Length(mContent)));
end;

procedure TZipReadTests.OtherDataIsNoZip;
var
  mEntries: TArray<TZipEntry>;
begin
  Assert.IsFalse(TZipReader.TryList(TEncoding.UTF8.GetBytes('kein Archiv, nur Text, der lang genug ist'), mEntries));
  Assert.AreEqual(0, Integer(Length(mEntries)));
  Assert.IsFalse(TZipReader.TryList(nil, mEntries));
end;

procedure TZipReadTests.TruncatedZipFails;
var
  mZip: TBytes;
  mEntries: TArray<TZipEntry>;
begin
  mZip := HexBytes(cZip);
  SetLength(mZip, Length(mZip) - 10);
  Assert.IsFalse(TZipReader.TryList(mZip, mEntries));
end;

procedure TZipReadTests.CorruptedDirectoryFails;
var
  mZip: TBytes;
  mEntries: TArray<TZipEntry>;
  mEnd: Integer;
begin
  mZip := HexBytes(cZip);
  // Das Verzeichnis beginnt hinter dem Dateiende.
  mEnd := Length(mZip) - 22;
  mZip[mEnd + 16] := $FF;
  mZip[mEnd + 17] := $FF;
  mZip[mEnd + 18] := $00;
  mZip[mEnd + 19] := $00;
  Assert.IsFalse(TZipReader.TryList(mZip, mEntries));
end;

procedure TZipReadTests.EntryOverLimitFails;
var
  mZip, mContent: TBytes;
  mEntries: TArray<TZipEntry>;
begin
  mZip := HexBytes(cZip);
  Assert.IsTrue(TZipReader.TryList(mZip, mEntries));
  Assert.IsFalse(TZipReader.TryRead(mZip, FindEntry(mEntries, 'plugin/atlas.log'), 100, mContent));
  Assert.AreEqual(0, Integer(Length(mContent)));
end;

procedure TZipReadTests.CorruptedDataFails;
var
  mZip, mContent: TBytes;
  mEntries: TArray<TZipEntry>;
  mEntry: TZipEntry;
begin
  mZip := HexBytes(cZip);
  Assert.IsTrue(TZipReader.TryList(mZip, mEntries));
  mEntry := FindEntry(mEntries, 'plugin/atlas.log');
  // Lokaler Dateikopf zerstört.
  mZip[Integer(mEntry.HeaderOffset)] := 0;
  Assert.IsFalse(TZipReader.TryReadDefault(mZip, mEntry, mContent));
  // Eintrag zeigt hinter das Dateiende.
  mEntry.HeaderOffset := Length(mZip) + 100;
  Assert.IsFalse(TZipReader.TryReadDefault(mZip, mEntry, mContent));
end;

end.
