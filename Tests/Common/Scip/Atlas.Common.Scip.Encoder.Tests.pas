unit Atlas.Common.Scip.Encoder.Tests;

// Tests von TScipEncoder (#3959): Metadaten, Dokument und externes Symbol als Felder der Nachricht Index von
// scip.proto mit bekannten Bytefolgen (nachgerechnet mit einem unabhängigen Schreiber und mit scip lint geprüft).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TScipEncoderTests = class
  public
    /// <summary>Metadaten: Werkzeug mit Version und Argument, Wurzel, Textkodierung UTF-8.</summary>
    [Test]
    procedure EncodesMetadata;
    /// <summary>Dokument: einzeiliges Vorkommen mit drei, mehrzeiliges mit vier Zahlen; Symbol mit Doku, Beziehung,
    /// Art und Anzeigename; Sprache pascal, Positionen in UTF-16.</summary>
    [Test]
    procedure EncodesDocument;
    /// <summary>Externes Symbol als Feld 3 des Index.</summary>
    [Test]
    procedure EncodesExternalSymbol;
  end;

implementation

uses
  Atlas.Tests.Files,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Protobuf.Writer,
  Atlas.Common.Scip.Contract,
  Atlas.Common.Scip.Encoder;

/// <summary>Bytes von AWriter als Hex mit Leerzeichen.</summary>
function HexOf(AWriter: TProtobufWriter): string;
begin
  Result := TTestData.Hex(AWriter.ToBytes);
end;

procedure TScipEncoderTests.EncodesMetadata;
var
  mWriter: TProtobufWriter;
  mMetadata: TScipMetadata;
begin
  mMetadata := Default(TScipMetadata);
  mMetadata.ToolName := 'Atlas';
  mMetadata.ToolVersion := '2.6';
  mMetadata.Arguments := ['--x'];
  mMetadata.ProjectRoot := 'file:///p';
  mWriter := TProtobufWriter.Create;
  try
    TScipEncoder.AddMetadata(mWriter, mMetadata);
    Assert.AreEqual('0A 20 12 11 0A 05 41 74 6C 61 73 12 03 32 2E 36 1A 03 2D 2D 78 1A 09 66 69 6C 65 3A 2F 2F 2F ' +
      '70 20 01', HexOf(mWriter));
  finally
    mWriter.Free;
  end;
end;

procedure TScipEncoderTests.EncodesDocument;
var
  mWriter: TProtobufWriter;
  mDocument: TScipDocument;
  mOccurrence: TScipOccurrence;
  mInfo: TScipSymbolInformation;
  mRelationship: TScipRelationship;
begin
  mDocument := Default(TScipDocument);
  mDocument.RelativePath := 'A.pas';
  mOccurrence.Range := TTextRange.Create(TTextPosition.Create(1, 2), TTextPosition.Create(1, 5));
  mOccurrence.Symbol := 's';
  mOccurrence.Roles := cScipRoleDefinition;
  mDocument.Occurrences := [mOccurrence];
  mOccurrence.Range := TTextRange.Create(TTextPosition.Create(1, 2), TTextPosition.Create(3, 4));
  mOccurrence.Symbol := 'local 0';
  mOccurrence.Roles := 0;
  mDocument.Occurrences := mDocument.Occurrences + [mOccurrence];
  mRelationship := Default(TScipRelationship);
  mRelationship.Symbol := 'b';
  mRelationship.IsImplementation := True;
  mInfo := Default(TScipSymbolInformation);
  mInfo.Symbol := 's';
  mInfo.Documentation := ['d'];
  mInfo.Relationships := [mRelationship];
  mInfo.Kind := 7;
  mInfo.DisplayName := 'T';
  mDocument.Symbols := [mInfo];
  mWriter := TProtobufWriter.Create;
  try
    TScipEncoder.AddDocument(mWriter, mDocument);
    Assert.AreEqual('12 42 0A 05 41 2E 70 61 73 12 0A 0A 03 01 02 05 12 01 73 18 01 12 0F 0A 04 01 02 03 04 12 07 ' +
      '6C 6F 63 61 6C 20 30 1A 12 0A 01 73 1A 01 64 22 05 0A 01 62 18 01 28 07 32 01 54 22 06 70 61 73 63 61 6C 30 ' +
      '02', HexOf(mWriter));
  finally
    mWriter.Free;
  end;
end;

procedure TScipEncoderTests.EncodesExternalSymbol;
var
  mWriter: TProtobufWriter;
  mInfo: TScipSymbolInformation;
begin
  mInfo := Default(TScipSymbolInformation);
  mInfo.Symbol := 'e';
  mInfo.Kind := 26;
  mInfo.DisplayName := 'M';
  mWriter := TProtobufWriter.Create;
  try
    TScipEncoder.AddExternalSymbol(mWriter, mInfo);
    Assert.AreEqual('1A 08 0A 01 65 28 1A 32 01 4D', HexOf(mWriter));
  finally
    mWriter.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TScipEncoderTests);

end.
