unit Atlas.Text.Encoding.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextEncodingProbeTests = class
  public
    [Test]
    procedure Utf8RejectsOverlong2Byte;
    [Test]
    procedure Utf8RejectsOverlong3Byte;
    [Test]
    procedure Utf8RejectsSurrogate;
    [Test]
    procedure Utf8RejectsAbove10FFFF;
    [Test]
    procedure Utf8RejectsTruncatedSequence;
    [Test]
    procedure IncompleteUtf8TailCountsOpenSequence;
    /// <summary>#4055: FirstInvalidUtf8 nennt das erste Byte der ersten ungültigen Folge ab AStart, -1 ohne.</summary>
    [Test]
    procedure FirstInvalidUtf8FindsOffset;
    [Test]
    procedure Utf8AcceptsValid4Byte;
    [Test]
    procedure Utf8ReportsNonAscii;
    [Test]
    procedure BomDetection;
    [Test]
    procedure DecodeUtf8SkipsBom;
    /// <summary>Zeilen in UTF-8 und Windows-1252 gemischt, wie im Unterschied mehrerer Dateien.</summary>
    [Test]
    procedure DecodeMixedLinesPerLine;
    [Test]
    procedure ParseCodePageVariants;
    [Test]
    procedure BinaryFormWithResourceHeader;
    [Test]
    procedure Cp1252RoundTrip;
    [Test]
    procedure AsciiOnly;
  end;

implementation

uses
  Atlas.Text.Encoding;

{ TTextEncodingProbeTests }

procedure TTextEncodingProbeTests.Utf8RejectsOverlong2Byte;
begin
  Assert.IsFalse(TTextEncodingProbe.IsValidUtf8(TBytes.Create($C0, $AF), 0));
end;

procedure TTextEncodingProbeTests.Utf8RejectsOverlong3Byte;
begin
  Assert.IsFalse(TTextEncodingProbe.IsValidUtf8(TBytes.Create($E0, $80, $80), 0));
end;

procedure TTextEncodingProbeTests.Utf8RejectsSurrogate;
begin
  Assert.IsFalse(TTextEncodingProbe.IsValidUtf8(TBytes.Create($ED, $A0, $80), 0));
end;

procedure TTextEncodingProbeTests.Utf8RejectsAbove10FFFF;
begin
  Assert.IsFalse(TTextEncodingProbe.IsValidUtf8(TBytes.Create($F4, $90, $80, $80), 0));
end;

procedure TTextEncodingProbeTests.Utf8RejectsTruncatedSequence;
begin
  Assert.IsFalse(TTextEncodingProbe.IsValidUtf8(TBytes.Create(Ord('a'), $C3), 0));
end;

procedure TTextEncodingProbeTests.FirstInvalidUtf8FindsOffset;
begin
  Assert.AreEqual(-1, TTextEncodingProbe.FirstInvalidUtf8(nil, 0));
  // a ü b: gültig.
  Assert.AreEqual(-1, TTextEncodingProbe.FirstInvalidUtf8(TBytes.Create(Ord('a'), $C3, $BC, Ord('b')), 0));
  // ANSI ü (FC) an Stelle 2, dahinter noch eine überlange Folge.
  Assert.AreEqual(2, TTextEncodingProbe.FirstInvalidUtf8(TBytes.Create(Ord('a'), Ord('b'), $FC, $C0, $AF), 0));
  // Abgeschnittene Folge am Ende.
  Assert.AreEqual(1, TTextEncodingProbe.FirstInvalidUtf8(TBytes.Create(Ord('a'), $C3), 0));
  // Ab AStart: davor liegende Fehler zählen nicht.
  Assert.AreEqual(-1, TTextEncodingProbe.FirstInvalidUtf8(TBytes.Create($FC, Ord('a')), 1));
end;

procedure TTextEncodingProbeTests.IncompleteUtf8TailCountsOpenSequence;
begin
  Assert.AreEqual(0, TTextEncodingProbe.IncompleteUtf8Tail(nil));
  Assert.AreEqual(0, TTextEncodingProbe.IncompleteUtf8Tail(TBytes.Create(Ord('a'))));
  // ü = C3 BC: vollständig bzw. nur das Leitbyte.
  Assert.AreEqual(0, TTextEncodingProbe.IncompleteUtf8Tail(TBytes.Create(Ord('a'), $C3, $BC)));
  Assert.AreEqual(1, TTextEncodingProbe.IncompleteUtf8Tail(TBytes.Create(Ord('a'), $C3)));
  // ✓ = E2 9C 93 und U+1F600 = F0 9F 98 80, jeweils ohne das letzte Byte.
  Assert.AreEqual(2, TTextEncodingProbe.IncompleteUtf8Tail(TBytes.Create($E2, $9C)));
  Assert.AreEqual(3, TTextEncodingProbe.IncompleteUtf8Tail(TBytes.Create($F0, $9F, $98)));
  Assert.AreEqual(0, TTextEncodingProbe.IncompleteUtf8Tail(TBytes.Create($F0, $9F, $98, $80)));
  // Kein Leitbyte (ANSI ü = FC, einzelnes Folgebyte): nichts zurückhalten.
  Assert.AreEqual(0, TTextEncodingProbe.IncompleteUtf8Tail(TBytes.Create(Ord('a'), $FC)));
  Assert.AreEqual(0, TTextEncodingProbe.IncompleteUtf8Tail(TBytes.Create(Ord('a'), $80, $80, $80, $80)));
end;

procedure TTextEncodingProbeTests.Utf8AcceptsValid4Byte;
begin
  // U+1F600 und U+10FFFF
  Assert.IsTrue(TTextEncodingProbe.IsValidUtf8(TBytes.Create($F0, $9F, $98, $80), 0));
  Assert.IsTrue(TTextEncodingProbe.IsValidUtf8(TBytes.Create($F4, $8F, $BF, $BF), 0));
  // Ab AStart: die ungültige BOM-Hälfte davor zählt nicht.
  Assert.IsTrue(TTextEncodingProbe.IsValidUtf8(TBytes.Create($FF, Ord('a')), 1));
end;

procedure TTextEncodingProbeTests.Utf8ReportsNonAscii;
var
  mHasNonAscii: Boolean;
begin
  Assert.IsTrue(TTextEncodingProbe.IsValidUtf8(TBytes.Create(Ord('a'), Ord('b')), 0, mHasNonAscii));
  Assert.IsFalse(mHasNonAscii);
  Assert.IsTrue(TTextEncodingProbe.IsValidUtf8(TBytes.Create($C3, $A4), 0, mHasNonAscii));
  Assert.IsTrue(mHasNonAscii);
end;

procedure TTextEncodingProbeTests.BomDetection;
begin
  Assert.AreEqual<TTextBom>(TTextBom.Utf8, TTextEncodingProbe.BomOf(TBytes.Create($EF, $BB, $BF, Ord('a'))));
  Assert.AreEqual<TTextBom>(TTextBom.Utf16LE, TTextEncodingProbe.BomOf(TBytes.Create($FF, $FE)));
  Assert.AreEqual<TTextBom>(TTextBom.Utf16BE, TTextEncodingProbe.BomOf(TBytes.Create($FE, $FF)));
  Assert.AreEqual<TTextBom>(TTextBom.None, TTextEncodingProbe.BomOf(TBytes.Create($EF, $BB)));
  Assert.AreEqual<TTextBom>(TTextBom.None, TTextEncodingProbe.BomOf(nil));
  Assert.AreEqual<Integer>(3, TTextEncodingProbe.BomLength(TTextBom.Utf8));
  Assert.AreEqual<Integer>(2, TTextEncodingProbe.BomLength(TTextBom.Utf16BE));
  Assert.AreEqual<Integer>(0, TTextEncodingProbe.BomLength(TTextBom.None));
end;

procedure TTextEncodingProbeTests.DecodeUtf8SkipsBom;
begin
  Assert.AreEqual('', TTextEncodingProbe.DecodeUtf8(nil));
  Assert.AreEqual('', TTextEncodingProbe.DecodeUtf8(TBytes.Create($EF, $BB, $BF)), 'nur BOM');
  Assert.AreEqual('ä ', TTextEncodingProbe.DecodeUtf8(TBytes.Create($C3, $A4, $20)), 'ohne BOM');
  Assert.AreEqual('ä ', TTextEncodingProbe.DecodeUtf8(TBytes.Create($EF, $BB, $BF, $C3, $A4, $20)), 'BOM übergangen');
end;

procedure TTextEncodingProbeTests.DecodeMixedLinesPerLine;
begin
  Assert.AreEqual('', TTextEncodingProbe.DecodeMixedLines(nil));
  Assert.AreEqual('ä'#10, TTextEncodingProbe.DecodeMixedLines(TBytes.Create($EF, $BB, $BF, $C3, $A4, $0A)),
    'nur UTF-8, BOM übergangen');
  Assert.AreEqual('ä'#10'ö'#10'ü', TTextEncodingProbe.DecodeMixedLines(TBytes.Create($C3, $A4, $0A, $F6, $0A, $FC)),
    'UTF-8, dann ANSI, letzte Zeile ohne Ende');
  Assert.AreEqual('ö'#10#10'ä', TTextEncodingProbe.DecodeMixedLines(TBytes.Create($F6, $0A, $0A, $C3, $A4)));
end;

procedure TTextEncodingProbeTests.ParseCodePageVariants;
var
  mCodePage: Integer;
begin
  Assert.IsTrue(TTextEncodingProbe.ParseCodePage(' UTF-8 ', mCodePage));
  Assert.AreEqual<Integer>(65001, mCodePage);
  Assert.IsTrue(TTextEncodingProbe.ParseCodePage('utf8', mCodePage));
  Assert.AreEqual<Integer>(65001, mCodePage);
  Assert.IsTrue(TTextEncodingProbe.ParseCodePage('65001', mCodePage));
  Assert.IsTrue(TTextEncodingProbe.ParseCodePage('windows-1250', mCodePage));
  Assert.AreEqual<Integer>(1250, mCodePage);
  Assert.IsTrue(TTextEncodingProbe.ParseCodePage('CP1251', mCodePage));
  Assert.AreEqual<Integer>(1251, mCodePage);
  Assert.IsTrue(TTextEncodingProbe.ParseCodePage('1252', mCodePage));
  Assert.IsFalse(TTextEncodingProbe.ParseCodePage('932', mCodePage));
  Assert.AreEqual<Integer>(0, mCodePage);
  Assert.IsFalse(TTextEncodingProbe.ParseCodePage('latin', mCodePage));
  Assert.AreEqual<Integer>(0, mCodePage);
end;

procedure TTextEncodingProbeTests.BinaryFormWithResourceHeader;
begin
  Assert.IsTrue(TTextEncodingProbe.IsBinaryForm(TBytes.Create(Ord('T'), Ord('P'), Ord('F'), Ord('0'), 1)));
  Assert.IsTrue(TTextEncodingProbe.IsBinaryForm(TBytes.Create($FF, $0A, $00, 1)));
  Assert.IsFalse(TTextEncodingProbe.IsBinaryForm(TEncoding.ASCII.GetBytes('object Form1: TForm1')));
  Assert.IsFalse(TTextEncodingProbe.IsBinaryForm(nil));
end;

procedure TTextEncodingProbeTests.Cp1252RoundTrip;
var
  mBytes: TBytes;
  mText: string;
begin
  mBytes := TBytes.Create($80, $E4, $9F, Ord('x'));
  mText := TTextEncodingProbe.DecodeCp1252(mBytes, 0);
  Assert.AreEqual(#$20AC#$00E4#$0178'x', mText);
  Assert.AreEqual<Integer>(4, Length(TTextEncodingProbe.EncodeCp1252(mText)));
  Assert.AreEqual<Byte>($80, TTextEncodingProbe.EncodeCp1252(mText)[0]);
  Assert.AreEqual<Byte>($9F, TTextEncodingProbe.EncodeCp1252(mText)[2]);
  Assert.AreEqual<Byte>(Ord('?'), TTextEncodingProbe.EncodeCp1252(#$0416)[0]);
  Assert.AreEqual('x', TTextEncodingProbe.DecodeCp1252(mBytes, 3));
  Assert.AreEqual('', TTextEncodingProbe.DecodeCp1252(mBytes, 4));
end;

procedure TTextEncodingProbeTests.AsciiOnly;
begin
  Assert.IsTrue(TTextEncodingProbe.IsAscii(TEncoding.ASCII.GetBytes('abc')));
  Assert.IsTrue(TTextEncodingProbe.IsAscii(nil));
  Assert.IsFalse(TTextEncodingProbe.IsAscii(TBytes.Create(Ord('a'), $C3, $A4)));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextEncodingProbeTests);

end.
