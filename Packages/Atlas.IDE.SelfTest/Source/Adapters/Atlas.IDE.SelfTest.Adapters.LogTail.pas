/// <summary>Protokoll atlas.log für den Selbsttest: Marke vor dem Szenario setzen und danach nur die neuen Zeilen
/// lesen.</summary>
/// <remarks>
/// Protokoll atlas.log für den Selbsttest (#3638): Ein Szenario scheitert, wenn während seines Laufs eine Ausnahme im
/// Protokoll steht. Dazu merkt sich der Lauf die Größe der Datei vor dem Szenario (Marke) und liest danach nur, was
/// dazukam. Ist die Datei inzwischen kleiner (Atlas hat sie rotiert), zählt sie von vorn. Ohne VCL und ohne IDE.
/// </remarks>
unit Atlas.IDE.SelfTest.Adapters.LogTail;

interface

type
  TAtlasSelfTestLogTail = class
  public const
    /// <summary>So viele Bytes liest LinesSince höchstens, vom Ende der Datei her.</summary>
    cMaxBytes = 4 * 1024 * 1024;
  public
    /// <summary>Stand der Datei AFileName: ihre Größe in Bytes; 0, wenn es sie nicht gibt oder sie nicht zu lesen
    /// ist.</summary>
    class function Mark(const AFileName: string): Int64; static;
    /// <summary>Zeilen, die seit AMark (Mark) in AFileName dazukamen, ohne leere; höchstens die letzten
    /// cMaxBytes Bytes. Leer ohne Datei.</summary>
    class function LinesSince(const AFileName: string; AMark: Int64): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Text.Encoding;

{ TAtlasSelfTestLogTail }

class function TAtlasSelfTestLogTail.Mark(const AFileName: string): Int64;
var
  mStream: TFileStream;
begin
  Result := 0;
  if not FileExists(AFileName) then
  begin
    Exit;
  end;
  try
    mStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    try
      Result := mStream.Size;
    finally
      mStream.Free;
    end;
  except
    on EFOpenError do
    begin
      Result := 0;
    end;
  end;
end;

/// <summary>Bytes von AFrom bis zum Ende der Datei, höchstens cMaxBytes vom Ende her.</summary>
function ReadFrom(const AFileName: string; AFrom: Int64): TBytes;
var
  mStream: TFileStream;
  mStart: Int64;
  mCount: Int64;
begin
  mStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  try
    mStart := AFrom;
    if (mStart < 0) or (mStart > mStream.Size) then
    begin
      mStart := 0;
    end;
    mCount := mStream.Size - mStart;
    if mCount > TAtlasSelfTestLogTail.cMaxBytes then
    begin
      mStart := mStream.Size - TAtlasSelfTestLogTail.cMaxBytes;
      mCount := TAtlasSelfTestLogTail.cMaxBytes;
    end;
    Result := nil;
    SetLength(Result, mCount);
    mStream.Position := mStart;
    if mCount > 0 then
    begin
      mStream.ReadBuffer(Result[0], mCount);
    end;
  finally
    mStream.Free;
  end;
end;

class function TAtlasSelfTestLogTail.LinesSince(const AFileName: string; AMark: Int64): TArray<string>;
var
  mBytes: TBytes;
  mText: string;
  mLine: string;
  mLines: TArray<string>;
  mList: TArray<string>;
  mCount: Integer;
begin
  Result := nil;
  if not FileExists(AFileName) then
  begin
    Exit;
  end;
  try
    mBytes := ReadFrom(AFileName, AMark);
  except
    on EFOpenError do
    begin
      Exit;
    end;
  end;
  // Ein abgeschnittener Anfang (Lesen mitten in einer Mehrbytefolge) ist kein UTF-8: dann die Codepage des Systems.
  if TTextEncodingProbe.IsValidUtf8(mBytes, 0) then
  begin
    mText := TEncoding.UTF8.GetString(mBytes);
  end
  else
  begin
    mText := TEncoding.ANSI.GetString(mBytes);
  end;
  mLines := mText.Replace(#13, '').Split([#10]);
  mList := nil;
  SetLength(mList, Length(mLines));
  mCount := 0;
  for mLine in mLines do
  begin
    if mLine <> '' then
    begin
      mList[mCount] := mLine;
      Inc(mCount);
    end;
  end;
  SetLength(mList, mCount);
  Result := mList;
end;

end.
