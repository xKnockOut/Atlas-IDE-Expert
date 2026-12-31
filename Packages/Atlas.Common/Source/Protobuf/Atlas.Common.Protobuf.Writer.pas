/// <summary>Schreiber für das Protobuf-Wire-Format ohne fremde Bibliothek.</summary>
/// <remarks>
/// Framework-Feature Protobuf (#3959): schreibt Felder im Wire-Format von Protocol Buffers (Varint, Text mit
/// Länge, eingebettete Nachrichten, gepackte Zahlen) in einen Puffer. Genug für den SCIP-Export; Lesen, feste
/// Breiten (fixed32/64, double) und Gruppen gibt es nicht. Standardwerte (0, '', False, leere Listen) entfallen wie
/// in proto3; eingebettete Nachrichten stehen immer da, auch leer.</remarks>
unit Atlas.Common.Protobuf.Writer;

interface

uses
  System.SysUtils;

type
  /// <summary>Puffer, in den Felder einer Protobuf-Nachricht der Reihe nach geschrieben werden.</summary>
  TProtobufWriter = class
  private
    FBuffer: TBytes;
    FSize: Integer;
  public
    /// <summary>Feld AField als Varint mit AValue; 0 entfällt.</summary>
    procedure WriteVarint(AField: Integer; AValue: UInt64);
    /// <summary>Feld AField als int32; negative Werte auf 64 Bit erweitert (zehn Byte), 0 entfällt.</summary>
    procedure WriteSigned(AField: Integer; AValue: Integer);
    /// <summary>Feld AField als bool; False entfällt.</summary>
    procedure WriteBool(AField: Integer; AValue: Boolean);
    /// <summary>Feld AField als string in UTF-8; '' entfällt.</summary>
    procedure WriteText(AField: Integer; const AValue: string);
    /// <summary>Feld AField mit dem Inhalt von AMessage als eingebettete Nachricht, auch leer.</summary>
    procedure WriteEmbedded(AField: Integer; AMessage: TProtobufWriter);
    /// <summary>Feld AField als gepackte Liste von int32 (alle nicht negativ); leer entfällt.</summary>
    procedure WritePacked(AField: Integer; const AValues: TArray<Integer>);
    /// <summary>Hängt die Felder aus AFields unverändert an, ohne eigenes Feld darum.</summary>
    procedure WriteFields(AFields: TProtobufWriter);
    /// <summary>Leert den Puffer.</summary>
    procedure Clear;
    /// <summary>Geschriebene Bytes.</summary>
    function ToBytes: TBytes;
    /// <summary>Anzahl der geschriebenen Bytes.</summary>
    property Size: Integer read FSize;
  end;

implementation

const
  /// <summary>Drahtarten der Schlüssel: Varint und Länge mit Inhalt.</summary>
  cWireVarint = 0;
  cWireLength = 2;

/// <summary>Hängt AValue als Varint an ABuffer ab ASize an; vergrößert den Puffer bei Bedarf.</summary>
procedure AppendVarint(var ABuffer: TBytes; var ASize: Integer; AValue: UInt64);
const
  cMaxVarintBytes = 10;
begin
  if ASize + cMaxVarintBytes > Length(ABuffer) then
  begin
    SetLength(ABuffer, 2 * Length(ABuffer) + 64);
  end;
  while AValue >= $80 do
  begin
    ABuffer[ASize] := Byte(AValue and $7F) or $80;
    Inc(ASize);
    AValue := AValue shr 7;
  end;
  ABuffer[ASize] := Byte(AValue);
  Inc(ASize);
end;

/// <summary>Hängt ACount Bytes ab ASource an ABuffer ab ASize an.</summary>
procedure AppendBytes(var ABuffer: TBytes; var ASize: Integer; const ASource: TBytes; ACount: Integer);
begin
  if ACount = 0 then
  begin
    Exit;
  end;
  if ASize + ACount > Length(ABuffer) then
  begin
    SetLength(ABuffer, 2 * Length(ABuffer) + ACount);
  end;
  Move(ASource[0], ABuffer[ASize], ACount);
  Inc(ASize, ACount);
end;

/// <summary>Schlüssel aus Feldnummer und Drahtart.</summary>
function KeyOf(AField, AWire: Integer): UInt64;
begin
  Result := (UInt64(AField) shl 3) or UInt64(AWire);
end;

procedure TProtobufWriter.WriteVarint(AField: Integer; AValue: UInt64);
begin
  if AValue = 0 then
  begin
    Exit;
  end;
  AppendVarint(FBuffer, FSize, KeyOf(AField, cWireVarint));
  AppendVarint(FBuffer, FSize, AValue);
end;

procedure TProtobufWriter.WriteSigned(AField: Integer; AValue: Integer);
begin
  // int32 erweitert negative Werte auf 64 Bit (Zweierkomplement).
  WriteVarint(AField, UInt64(Int64(AValue)));
end;

procedure TProtobufWriter.WriteBool(AField: Integer; AValue: Boolean);
begin
  WriteVarint(AField, Ord(AValue));
end;

procedure TProtobufWriter.WriteText(AField: Integer; const AValue: string);
var
  mBytes: TBytes;
begin
  if AValue = '' then
  begin
    Exit;
  end;
  mBytes := TEncoding.UTF8.GetBytes(AValue);
  AppendVarint(FBuffer, FSize, KeyOf(AField, cWireLength));
  AppendVarint(FBuffer, FSize, UInt64(Length(mBytes)));
  AppendBytes(FBuffer, FSize, mBytes, Length(mBytes));
end;

procedure TProtobufWriter.WriteEmbedded(AField: Integer; AMessage: TProtobufWriter);
begin
  AppendVarint(FBuffer, FSize, KeyOf(AField, cWireLength));
  AppendVarint(FBuffer, FSize, UInt64(AMessage.Size));
  AppendBytes(FBuffer, FSize, AMessage.FBuffer, AMessage.Size);
end;

procedure TProtobufWriter.WritePacked(AField: Integer; const AValues: TArray<Integer>);
var
  mPacked: TBytes;
  mSize: Integer;
  mValue: Integer;
begin
  if Length(AValues) = 0 then
  begin
    Exit;
  end;
  mPacked := nil;
  mSize := 0;
  for mValue in AValues do
  begin
    AppendVarint(mPacked, mSize, UInt64(Int64(mValue)));
  end;
  AppendVarint(FBuffer, FSize, KeyOf(AField, cWireLength));
  AppendVarint(FBuffer, FSize, UInt64(mSize));
  AppendBytes(FBuffer, FSize, mPacked, mSize);
end;

procedure TProtobufWriter.WriteFields(AFields: TProtobufWriter);
begin
  AppendBytes(FBuffer, FSize, AFields.FBuffer, AFields.Size);
end;

procedure TProtobufWriter.Clear;
begin
  FSize := 0;
end;

function TProtobufWriter.ToBytes: TBytes;
begin
  Result := Copy(FBuffer, 0, FSize);
end;

end.
