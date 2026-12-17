/// <summary>Text, Tabulatorweite und Einrückung aus dem Editorpuffer der IDE, ohne Open Tools API.</summary>
/// <remarks>
/// Text und Einstellungen aus dem Editorpuffer der IDE, ohne Open Tools API (#3536): Der Puffer liefert UTF-8-Bytes in
/// Stücken (IOTAEditReader.GetText), die Tabulatorweite steht als Text der Pufferoptionen, die Einrückung als
/// Zahl der Editoroptionen. Atlas.ToolsApi.Editor.Buffer reicht Leser und Werte hierher; die Regeln dazu (Stücke,
/// Zeilenende, Vorgaben bei fehlenden oder unsinnigen Werten) lassen sich so ohne IDE prüfen.
/// </remarks>
unit Atlas.Plugin.Editor.BufferText;

interface

type
  /// <summary>Liest bis zu ACount Bytes ab Byte-Offset APosition in ATarget; Ergebnis: die gelesene Anzahl, weniger
  /// als ACount erst am Ende des Puffers (wie IOTAEditReader.GetText).</summary>
  TAtlasBufferRead = reference to function(APosition: Integer; ATarget: PAnsiChar; ACount: Integer): Integer;

  TAtlasBufferText = record
  public const
    /// <summary>So viele Bytes holt ReadAll je Aufruf des Lesers.</summary>
    cChunkSize = 65536;
    /// <summary>Tabulatorweite, wenn die Pufferoptionen keine sinnvolle nennen.</summary>
    cDefaultTabWidth = 8;
    /// <summary>Einrückung je Ebene, wenn die Editoroptionen keine sinnvolle nennen.</summary>
    cDefaultBlockIndent = 2;
  public
    /// <summary>Ganzer Puffer als Text: der Leser wird in Stücken von cChunkSize bis zum Ende gerufen, die Bytes
    /// danach als UTF-8 gelesen (ein Zeichen darf an einer Stückgrenze liegen).</summary>
    class function ReadAll(const ARead: TAtlasBufferRead): string; static;
    /// <summary>Erste Zeile der ersten ACount Bytes von AChunk (UTF-8) ohne Zeilenende (#13 oder #10).</summary>
    class function FirstLine(const AChunk: AnsiString; ACount: Integer): string; static;
    /// <summary>Erste Tabulatorweite aus ATabStops (Zahlen mit Leerzeichen getrennt), sonst cDefaultTabWidth.</summary>
    class function TabWidth(const ATabStops: string): Integer; static;
    /// <summary>AValue als Einrückung je Ebene; unter 1 gilt cDefaultBlockIndent.</summary>
    class function BlockIndent(AValue: Integer): Integer; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasBufferText }

class function TAtlasBufferText.ReadAll(const ARead: TAtlasBufferRead): string;
var
  mBytes: TBytes;
  mPosition, mCount, mUsed, mCapacity: Integer;
begin
  mPosition := 0;
  // Direkt in den Puffer lesen, Kapazität verdoppeln: kein Zwischenstück und kein Umkopieren je Stück.
  mCapacity := cChunkSize;
  mBytes := nil;
  SetLength(mBytes, mCapacity);
  mUsed := 0;
  repeat
    if mUsed + cChunkSize > mCapacity then
    begin
      mCapacity := mCapacity * 2;
      SetLength(mBytes, mCapacity);
    end;
    mCount := ARead(mPosition, PAnsiChar(@mBytes[mUsed]), cChunkSize);
    if mCount > 0 then
    begin
      Inc(mUsed, mCount);
      Inc(mPosition, mCount);
    end;
  until mCount < cChunkSize;
  Result := TEncoding.UTF8.GetString(mBytes, 0, mUsed);
end;

class function TAtlasBufferText.FirstLine(const AChunk: AnsiString; ACount: Integer): string;
var
  mStop: Integer;
begin
  mStop := 1;
  while (mStop <= ACount) and not (AChunk[mStop] in [#13, #10]) do
  begin
    Inc(mStop);
  end;
  Result := UTF8ToString(Copy(AChunk, 1, mStop - 1));
end;

class function TAtlasBufferText.TabWidth(const ATabStops: string): Integer;
var
  mStops: string;
begin
  Result := cDefaultTabWidth;
  mStops := Trim(ATabStops);
  if mStops <> '' then
  begin
    Result := StrToIntDef(mStops.Split([' '])[0], cDefaultTabWidth);
  end;
  if Result < 1 then
  begin
    Result := cDefaultTabWidth;
  end;
end;

class function TAtlasBufferText.BlockIndent(AValue: Integer): Integer;
begin
  Result := AValue;
  if Result < 1 then
  begin
    Result := cDefaultBlockIndent;
  end;
end;

end.
