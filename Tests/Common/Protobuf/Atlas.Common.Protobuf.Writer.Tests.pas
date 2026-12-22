unit Atlas.Common.Protobuf.Writer.Tests;

// Tests von TProtobufWriter (#3959): bekannte Bytefolgen aus der Protobuf-Dokumentation für Varint, Text,
// eingebettete Nachrichten und gepackte Felder; Standardwerte entfallen wie in proto3.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProtobufWriterTests = class
  public
    /// <summary>Feld 1 mit 150: 08 96 01; Feldnummer 16 braucht zwei Byte für den Schlüssel.</summary>
    [Test]
    procedure WritesVarint;
    /// <summary>Negative Zahl als int32: zehn Byte (Vorzeichen auf 64 Bit erweitert).</summary>
    [Test]
    procedure WritesNegativeSigned;
    /// <summary>Text als UTF-8 mit Länge: "testing" und ein Umlaut.</summary>
    [Test]
    procedure WritesTextAsUtf8;
    /// <summary>Eingebettete Nachricht mit Länge, auch leer.</summary>
    [Test]
    procedure WritesEmbeddedMessage;
    /// <summary>Gepackte Zahlen: 22 06 03 8E 02 9E A7 05.</summary>
    [Test]
    procedure WritesPackedNumbers;
    /// <summary>Felder eines anderen Puffers folgen unverändert, ohne Schlüssel und Länge; leer ändert nichts.
    /// </summary>
    [Test]
    procedure AppendsFieldsOfOtherWriter;
    /// <summary>0, '', False und leere Listen entfallen.</summary>
    [Test]
    procedure SkipsDefaults;
  end;

implementation

uses
  Atlas.Tests.Files,
  Atlas.Common.Protobuf.Writer;

/// <summary>Bytes von AWriter als Hex mit Leerzeichen.</summary>
function HexOf(AWriter: TProtobufWriter): string;
begin
  Result := TTestData.Hex(AWriter.ToBytes);
end;

procedure TProtobufWriterTests.WritesVarint;
var
  mWriter: TProtobufWriter;
begin
  mWriter := TProtobufWriter.Create;
  try
    mWriter.WriteVarint(1, 150);
    mWriter.WriteVarint(16, 1);
    mWriter.WriteBool(5, True);
    Assert.AreEqual('08 96 01 80 01 01 28 01', HexOf(mWriter));
  finally
    mWriter.Free;
  end;
end;

procedure TProtobufWriterTests.WritesNegativeSigned;
var
  mWriter: TProtobufWriter;
begin
  mWriter := TProtobufWriter.Create;
  try
    mWriter.WriteSigned(1, -1);
    mWriter.WriteSigned(2, 300);
    Assert.AreEqual('08 FF FF FF FF FF FF FF FF FF 01 10 AC 02', HexOf(mWriter));
  finally
    mWriter.Free;
  end;
end;

procedure TProtobufWriterTests.WritesTextAsUtf8;
var
  mWriter: TProtobufWriter;
begin
  mWriter := TProtobufWriter.Create;
  try
    mWriter.WriteText(2, 'testing');
    mWriter.WriteText(1, #$00E4);
    Assert.AreEqual('12 07 74 65 73 74 69 6E 67 0A 02 C3 A4', HexOf(mWriter));
  finally
    mWriter.Free;
  end;
end;

procedure TProtobufWriterTests.WritesEmbeddedMessage;
var
  mWriter, mInner: TProtobufWriter;
begin
  mWriter := TProtobufWriter.Create;
  mInner := TProtobufWriter.Create;
  try
    mInner.WriteVarint(1, 150);
    mWriter.WriteEmbedded(3, mInner);
    mInner.Clear;
    mWriter.WriteEmbedded(4, mInner);
    Assert.AreEqual('1A 03 08 96 01 22 00', HexOf(mWriter));
  finally
    mInner.Free;
    mWriter.Free;
  end;
end;

procedure TProtobufWriterTests.WritesPackedNumbers;
var
  mWriter: TProtobufWriter;
begin
  mWriter := TProtobufWriter.Create;
  try
    mWriter.WritePacked(4, [3, 270, 86942]);
    Assert.AreEqual('22 06 03 8E 02 9E A7 05', HexOf(mWriter));
  finally
    mWriter.Free;
  end;
end;

procedure TProtobufWriterTests.AppendsFieldsOfOtherWriter;
var
  mWriter, mFields: TProtobufWriter;
begin
  mWriter := TProtobufWriter.Create;
  mFields := TProtobufWriter.Create;
  try
    mWriter.WriteVarint(1, 150);
    mWriter.WriteFields(mFields);
    Assert.AreEqual('08 96 01', HexOf(mWriter));
    mFields.WriteBool(5, True);
    mWriter.WriteFields(mFields);
    mFields.Clear;
    Assert.AreEqual('08 96 01 28 01', HexOf(mWriter));
  finally
    mFields.Free;
    mWriter.Free;
  end;
end;

procedure TProtobufWriterTests.SkipsDefaults;
var
  mWriter: TProtobufWriter;
begin
  mWriter := TProtobufWriter.Create;
  try
    mWriter.WriteVarint(1, 0);
    mWriter.WriteSigned(2, 0);
    mWriter.WriteBool(3, False);
    mWriter.WriteText(4, '');
    mWriter.WritePacked(5, []);
    Assert.AreEqual('', HexOf(mWriter));
    Assert.AreEqual(0, mWriter.Size);
  finally
    mWriter.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TProtobufWriterTests);

end.
