/// <summary>SCIP-Nachrichten als Protobuf-Bytes.</summary>
/// <remarks>
/// Framework-Feature Scip (#3959): schreibt Metadaten, Dokumente und externe Symbole als Felder der Nachricht Index
/// aus scip.proto in einen TProtobufWriter. Hintereinander geschrieben ergeben sie eine gültige .scip-Datei; so
/// muss der ganze Index nie als ein Record im Speicher stehen. Vorkommen tragen den Bereich im Feld range (drei
/// Zahlen in einer Zeile, sonst vier), das alle Leser von SCIP verstehen.</remarks>
unit Atlas.Common.Scip.Encoder;

interface

uses
  Atlas.Common.Protobuf.Writer,
  Atlas.Common.Scip.Contract;

type
  TScipEncoder = class
  public
    /// <summary>Metadaten als Feld 1 des Index an AIndex.</summary>
    class procedure AddMetadata(AIndex: TProtobufWriter; const AMetadata: TScipMetadata); static;
    /// <summary>Dokument als Feld 2 des Index an AIndex.</summary>
    class procedure AddDocument(AIndex: TProtobufWriter; const ADocument: TScipDocument); static;
    /// <summary>Symbol ohne Dokument in diesem Index (Bibliothek) als Feld 3 an AIndex.</summary>
    class procedure AddExternalSymbol(AIndex: TProtobufWriter; const AInfo: TScipSymbolInformation); static;
  end;

implementation

uses
  Atlas.Common.Documents.Contract;

const
  /// <summary>Document.language für Object Pascal.</summary>
  cLanguage = 'pascal';
  /// <summary>Document.position_encoding: Spalten in UTF-16-Einheiten wie im Index.</summary>
  cUtf16Positions = 2;
  /// <summary>Metadata.text_document_encoding: Quelltexte in UTF-8.</summary>
  cUtf8Text = 1;

/// <summary>Bereich als range: [Zeile, Anfang, Ende] in einer Zeile, sonst [Zeile, Anfang, Endzeile, Ende].
/// </summary>
function RangeOf(const ARange: TTextRange): TArray<Integer>;
begin
  if ARange.StartPos.Line = ARange.EndPos.Line then
  begin
    Result := [ARange.StartPos.Line, ARange.StartPos.Character, ARange.EndPos.Character];
  end
  else
  begin
    Result := [ARange.StartPos.Line, ARange.StartPos.Character, ARange.EndPos.Line, ARange.EndPos.Character];
  end;
end;

/// <summary>Schreibt AInner als Nachricht AField an AWriter und leert AInner für die nächste.</summary>
procedure Embed(AWriter: TProtobufWriter; AField: Integer; AInner: TProtobufWriter);
begin
  AWriter.WriteEmbedded(AField, AInner);
  AInner.Clear;
end;

procedure WriteRelationship(AWriter: TProtobufWriter; const ARelationship: TScipRelationship);
begin
  AWriter.WriteText(1, ARelationship.Symbol);
  AWriter.WriteBool(2, ARelationship.IsReference);
  AWriter.WriteBool(3, ARelationship.IsImplementation);
  AWriter.WriteBool(4, ARelationship.IsTypeDefinition);
  AWriter.WriteBool(5, ARelationship.IsDefinition);
end;

procedure WriteInformation(AWriter: TProtobufWriter; const AInfo: TScipSymbolInformation);
var
  mText: string;
  mRelationship: TScipRelationship;
  mInner: TProtobufWriter;
begin
  AWriter.WriteText(1, AInfo.Symbol);
  for mText in AInfo.Documentation do
  begin
    AWriter.WriteText(3, mText);
  end;
  mInner := TProtobufWriter.Create;
  try
    for mRelationship in AInfo.Relationships do
    begin
      WriteRelationship(mInner, mRelationship);
      Embed(AWriter, 4, mInner);
    end;
  finally
    mInner.Free;
  end;
  AWriter.WriteSigned(5, AInfo.Kind);
  AWriter.WriteText(6, AInfo.DisplayName);
end;

procedure WriteOccurrence(AWriter: TProtobufWriter; const AOccurrence: TScipOccurrence);
begin
  AWriter.WritePacked(1, RangeOf(AOccurrence.Range));
  AWriter.WriteText(2, AOccurrence.Symbol);
  AWriter.WriteSigned(3, AOccurrence.Roles);
end;

procedure WriteDocument(AWriter: TProtobufWriter; const ADocument: TScipDocument);
var
  mOccurrence: TScipOccurrence;
  mInfo: TScipSymbolInformation;
  mInner: TProtobufWriter;
begin
  AWriter.WriteText(1, ADocument.RelativePath);
  mInner := TProtobufWriter.Create;
  try
    for mOccurrence in ADocument.Occurrences do
    begin
      WriteOccurrence(mInner, mOccurrence);
      Embed(AWriter, 2, mInner);
    end;
    for mInfo in ADocument.Symbols do
    begin
      WriteInformation(mInner, mInfo);
      Embed(AWriter, 3, mInner);
    end;
  finally
    mInner.Free;
  end;
  AWriter.WriteText(4, cLanguage);
  AWriter.WriteSigned(6, cUtf16Positions);
end;

procedure WriteMetadata(AWriter: TProtobufWriter; const AMetadata: TScipMetadata);
var
  mTool: TProtobufWriter;
  mArgument: string;
begin
  // version 0 (UnspecifiedProtocolVersion) entfällt als Standardwert.
  mTool := TProtobufWriter.Create;
  try
    mTool.WriteText(1, AMetadata.ToolName);
    mTool.WriteText(2, AMetadata.ToolVersion);
    for mArgument in AMetadata.Arguments do
    begin
      mTool.WriteText(3, mArgument);
    end;
    AWriter.WriteEmbedded(2, mTool);
  finally
    mTool.Free;
  end;
  AWriter.WriteText(3, AMetadata.ProjectRoot);
  AWriter.WriteSigned(4, cUtf8Text);
end;

class procedure TScipEncoder.AddMetadata(AIndex: TProtobufWriter; const AMetadata: TScipMetadata);
var
  mInner: TProtobufWriter;
begin
  mInner := TProtobufWriter.Create;
  try
    WriteMetadata(mInner, AMetadata);
    AIndex.WriteEmbedded(1, mInner);
  finally
    mInner.Free;
  end;
end;

class procedure TScipEncoder.AddDocument(AIndex: TProtobufWriter; const ADocument: TScipDocument);
var
  mInner: TProtobufWriter;
begin
  mInner := TProtobufWriter.Create;
  try
    WriteDocument(mInner, ADocument);
    AIndex.WriteEmbedded(2, mInner);
  finally
    mInner.Free;
  end;
end;

class procedure TScipEncoder.AddExternalSymbol(AIndex: TProtobufWriter; const AInfo: TScipSymbolInformation);
var
  mInner: TProtobufWriter;
begin
  mInner := TProtobufWriter.Create;
  try
    WriteInformation(mInner, AInfo);
    AIndex.WriteEmbedded(3, mInner);
  finally
    mInner.Free;
  end;
end;

end.
