/// <summary>Kodierung und Zeilenende einer Datei: erkennen, als Text anzeigen und in ein anderes Format
/// umwandeln.</summary>
/// <remarks>
/// Kodierung und Zeilenende einer Datei (#591, Daten wie #121), ohne Open
/// Tools API: Erkennen aus den Bytes auf der Platte, Text für die Zeile
/// „Datei“ des Atlas-Statusfelds und Umwandeln in ein anderes Format
/// (UTF-8 mit/ohne BOM, ANSI; CRLF/LF).
/// Erkennung: BOM zuerst (UTF-8, UTF-16 LE/BE); ohne BOM gültiges UTF-8 als
/// UTF-8 ohne BOM (reines ASCII ebenso), sonst ANSI. Zeilenenden: nur CRLF,
/// nur LF, nur CR, gemischt oder keine. ANSI meint die Codepage aus atlas.json
/// (TAtlasEncodingDefault), die der Aufrufer nennt; 0 oder 65001 = die des Systems. Die Prüfungen kommen aus
/// Atlas.Text.Encoding und Atlas.Text.Lines.
/// </remarks>
unit Atlas.Plugin.Files.Format;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  TAtlasFileEncoding = (Utf8, Utf8Bom, Ansi, Utf16LE, Utf16BE);
  TAtlasLineBreak = (None, CRLF, LF, CR, Mixed);
{$SCOPEDENUMS OFF}

  TAtlasFileFormat = record
    Encoding: TAtlasFileEncoding;
    LineBreak: TAtlasLineBreak;
    /// <summary>Format aus Kodierung AEncoding und Zeilenende ALineBreak.</summary>
    class function Create(AEncoding: TAtlasFileEncoding; ALineBreak: TAtlasLineBreak): TAtlasFileFormat; static;
    /// <summary>„UTF-8 ohne BOM, LF“.</summary>
    function Text: string;
    /// <summary>Gleiche Kodierung und gleiches Zeilenende wie AOther?</summary>
    function Equals(const AOther: TAtlasFileFormat): Boolean;
  end;

  TAtlasFileFormats = class
  public
    /// <summary>Format der Bytes einer Datei.</summary>
    class function Detect(const ABytes: TBytes): TAtlasFileFormat; static;
    /// <summary>Zeilenenden eines Texts.</summary>
    class function LineBreakOf(const AText: string): TAtlasLineBreak; static;
    /// <summary>True, wenn ABytes ab AStart gültiges UTF-8 sind.</summary>
    class function IsUtf8(const ABytes: TBytes; AStart: Integer): Boolean; static;
    /// <summary>Text der Bytes nach AEncoding, ohne BOM; ANSI in ACodePage.</summary>
    class function Decode(const ABytes: TBytes; AEncoding: TAtlasFileEncoding; ACodePage: Integer): string; static;
    /// <summary>Bytes für AText im Format ATarget: Zeilenenden vereinheitlicht (None, Mixed: unverändert),
    /// BOM nach Kodierung, ANSI in ACodePage.</summary>
    class function Encode(const AText: string; const ATarget: TAtlasFileFormat; ACodePage: Integer): TBytes; static;
    /// <summary>ABytes in ATarget umwandeln; Kodierung und Zeilenenden der Quelle werden erkannt, ANSI ist beide
    /// Male ACodePage.</summary>
    class function Convert(const ABytes: TBytes; const ATarget: TAtlasFileFormat; ACodePage: Integer): TBytes; static;
    /// <summary>True, wenn ABytes schon ATarget entsprechen. Reines ASCII ohne BOM gilt als UTF-8 ohne BOM
    /// und als ANSI; eine Datei ohne Zeilenende passt zu jedem Zeilenende.</summary>
    class function Satisfies(const ABytes: TBytes; const ATarget: TAtlasFileFormat): Boolean; static;
    /// <summary>True, wenn ABytes nur 7-Bit-Zeichen enthalten.</summary>
    class function IsAscii(const ABytes: TBytes): Boolean; static;
    /// <summary>Zeichen von AText, die ANSI in ACodePage nicht darstellen kann.</summary>
    class function AnsiLosses(const AText: string; ACodePage: Integer): Integer; static;
    /// <summary>Zeilenenden auf ABreak vereinheitlichen (CRLF, LF oder CR; sonst unverändert).</summary>
    class function NormalizeLineBreaks(const AText: string; ABreak: TAtlasLineBreak): string; static;
    /// <summary>Wählbare Ziele im Fenster: UTF-8 mit BOM, UTF-8 ohne BOM und ANSI, je mit CRLF und LF.</summary>
    class function Targets: TArray<TAtlasFileFormat>; static;
    /// <summary>Name der Kodierung AEncoding in der Sprache der Oberfläche, z. B. „UTF-8 ohne BOM“.</summary>
    class function EncodingText(AEncoding: TAtlasFileEncoding): string; static;
    /// <summary>Name des Zeilenendes ALineBreak in der Sprache der Oberfläche, z. B. „CRLF“ oder „gemischte
    /// Zeilenenden“.</summary>
    class function LineBreakText(ALineBreak: TAtlasLineBreak): string; static;
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.Text.Encoding,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Localization.Language;

const
  cEncodingNames: array[TAtlasFileEncoding] of TAtlasUiText = (
    (De: 'UTF-8 ohne BOM'; En: 'UTF-8 without BOM'),
    (De: 'UTF-8 mit BOM'; En: 'UTF-8 with BOM'),
    (De: 'ANSI'; En: 'ANSI'),
    (De: 'UTF-16 LE'; En: 'UTF-16 LE'),
    (De: 'UTF-16 BE'; En: 'UTF-16 BE'));
  cLineBreakNames: array[TAtlasLineBreak] of TAtlasUiText = (
    (De: 'ohne Zeilenende'; En: 'no line break'),
    (De: 'CRLF'; En: 'CRLF'),
    (De: 'LF'; En: 'LF'),
    (De: 'CR'; En: 'CR'),
    (De: 'gemischte Zeilenenden'; En: 'mixed line breaks'));

{ TAtlasFileFormat }

class function TAtlasFileFormat.Create(AEncoding: TAtlasFileEncoding; ALineBreak: TAtlasLineBreak): TAtlasFileFormat;
begin
  Result.Encoding := AEncoding;
  Result.LineBreak := ALineBreak;
end;

function TAtlasFileFormat.Text: string;
begin
  Result := TAtlasFileFormats.EncodingText(Encoding) + ', ' + TAtlasFileFormats.LineBreakText(LineBreak);
end;

function TAtlasFileFormat.Equals(const AOther: TAtlasFileFormat): Boolean;
begin
  Result := (Encoding = AOther.Encoding) and (LineBreak = AOther.LineBreak);
end;

{ TAtlasFileFormats }

class function TAtlasFileFormats.Detect(const ABytes: TBytes): TAtlasFileFormat;
begin
  case TTextEncodingProbe.BomOf(ABytes) of
    TTextBom.Utf8:
      Result.Encoding := TAtlasFileEncoding.Utf8Bom;
    TTextBom.Utf16LE:
      Result.Encoding := TAtlasFileEncoding.Utf16LE;
    TTextBom.Utf16BE:
      Result.Encoding := TAtlasFileEncoding.Utf16BE;
  else
    Result.Encoding := TAtlasFileEncoding.Ansi;
  end;
  if (Result.Encoding = TAtlasFileEncoding.Ansi) and IsUtf8(ABytes, 0) then
  begin
    Result.Encoding := TAtlasFileEncoding.Utf8;
  end;
  // Welche ANSI-Codepage gilt, spielt für Zeilenenden keine Rolle.
  Result.LineBreak := LineBreakOf(Decode(ABytes, Result.Encoding, 0));
end;

class function TAtlasFileFormats.LineBreakOf(const AText: string): TAtlasLineBreak;
begin
  case TTextLines.KindOf(AText) of
    TTextLineBreak.CRLF:
      Result := TAtlasLineBreak.CRLF;
    TTextLineBreak.LF:
      Result := TAtlasLineBreak.LF;
    TTextLineBreak.CR:
      Result := TAtlasLineBreak.CR;
    TTextLineBreak.Mixed:
      Result := TAtlasLineBreak.Mixed;
  else
    Result := TAtlasLineBreak.None;
  end;
end;

class function TAtlasFileFormats.IsUtf8(const ABytes: TBytes; AStart: Integer): Boolean;
begin
  Result := TTextEncodingProbe.IsValidUtf8(ABytes, AStart);
end;

class function TAtlasFileFormats.Decode(const ABytes: TBytes; AEncoding: TAtlasFileEncoding;
  ACodePage: Integer): string;
var
  mBomLength: Integer;
begin
  mBomLength := TTextEncodingProbe.BomLength(TTextBom.Utf8);
  case AEncoding of
    TAtlasFileEncoding.Utf8Bom:
      if Length(ABytes) >= mBomLength then
      begin
        Result := TEncoding.UTF8.GetString(ABytes, mBomLength, Length(ABytes) - mBomLength);
      end
      else
      begin
        Result := '';
      end;
    TAtlasFileEncoding.Utf16LE:
      if Length(ABytes) >= 2 then
      begin
        Result := TEncoding.Unicode.GetString(ABytes, 2, Length(ABytes) - 2);
      end
      else
      begin
        Result := '';
      end;
    TAtlasFileEncoding.Utf16BE:
      if Length(ABytes) >= 2 then
      begin
        Result := TEncoding.BigEndianUnicode.GetString(ABytes, 2, Length(ABytes) - 2);
      end
      else
      begin
        Result := '';
      end;
    TAtlasFileEncoding.Ansi:
      Result := TAtlasTextFile.AnsiText(ABytes, ACodePage);
  else
    Result := TEncoding.UTF8.GetString(ABytes);
  end;
end;

class function TAtlasFileFormats.Encode(const AText: string; const ATarget: TAtlasFileFormat;
  ACodePage: Integer): TBytes;
var
  mText: string;
begin
  mText := NormalizeLineBreaks(AText, ATarget.LineBreak);
  case ATarget.Encoding of
    TAtlasFileEncoding.Utf8Bom:
      Result := TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(mText);
    TAtlasFileEncoding.Ansi:
      Result := TAtlasTextFile.AnsiBytes(mText, ACodePage);
    TAtlasFileEncoding.Utf16LE:
      Result := TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes(mText);
    TAtlasFileEncoding.Utf16BE:
      Result := TEncoding.BigEndianUnicode.GetPreamble + TEncoding.BigEndianUnicode.GetBytes(mText);
  else
    Result := TEncoding.UTF8.GetBytes(mText);
  end;
end;

class function TAtlasFileFormats.Convert(const ABytes: TBytes; const ATarget: TAtlasFileFormat;
  ACodePage: Integer): TBytes;
begin
  Result := Encode(Decode(ABytes, Detect(ABytes).Encoding, ACodePage), ATarget, ACodePage);
end;

class function TAtlasFileFormats.Satisfies(const ABytes: TBytes; const ATarget: TAtlasFileFormat): Boolean;
var
  mActual: TAtlasFileFormat;
  mSameEncoding: Boolean;
begin
  mActual := Detect(ABytes);
  mSameEncoding := mActual.Encoding = ATarget.Encoding;
  if not mSameEncoding and (mActual.Encoding = TAtlasFileEncoding.Utf8) and
    (ATarget.Encoding = TAtlasFileEncoding.Ansi) then
  begin
    mSameEncoding := IsAscii(ABytes);
  end;
  Result := mSameEncoding and ((mActual.LineBreak = ATarget.LineBreak) or (mActual.LineBreak = TAtlasLineBreak.None));
end;

class function TAtlasFileFormats.IsAscii(const ABytes: TBytes): Boolean;
begin
  Result := TTextEncodingProbe.IsAscii(ABytes);
end;

class function TAtlasFileFormats.AnsiLosses(const AText: string; ACodePage: Integer): Integer;
var
  mBack: string;
  mIndex: Integer;
begin
  mBack := TAtlasTextFile.AnsiText(TAtlasTextFile.AnsiBytes(AText, ACodePage), ACodePage);
  Result := Abs(Length(mBack) - Length(AText));
  for mIndex := 1 to Length(AText) do
  begin
    if (mIndex <= Length(mBack)) and (mBack[mIndex] <> AText[mIndex]) then
    begin
      Inc(Result);
    end;
  end;
end;

class function TAtlasFileFormats.NormalizeLineBreaks(const AText: string; ABreak: TAtlasLineBreak): string;
begin
  case ABreak of
    TAtlasLineBreak.CRLF:
      Result := TTextLines.NormalizeLineBreaks(AText, #13#10);
    TAtlasLineBreak.LF:
      Result := TTextLines.NormalizeLineBreaks(AText, #10);
    TAtlasLineBreak.CR:
      Result := TTextLines.NormalizeLineBreaks(AText, #13);
  else
    Result := AText;
  end;
end;

class function TAtlasFileFormats.Targets: TArray<TAtlasFileFormat>;
begin
  Result := [TAtlasFileFormat.Create(TAtlasFileEncoding.Utf8Bom, TAtlasLineBreak.CRLF),
    TAtlasFileFormat.Create(TAtlasFileEncoding.Utf8Bom, TAtlasLineBreak.LF),
    TAtlasFileFormat.Create(TAtlasFileEncoding.Utf8, TAtlasLineBreak.CRLF),
    TAtlasFileFormat.Create(TAtlasFileEncoding.Utf8, TAtlasLineBreak.LF),
    TAtlasFileFormat.Create(TAtlasFileEncoding.Ansi, TAtlasLineBreak.CRLF),
    TAtlasFileFormat.Create(TAtlasFileEncoding.Ansi, TAtlasLineBreak.LF)];
end;

class function TAtlasFileFormats.EncodingText(AEncoding: TAtlasFileEncoding): string;
begin
  Result := cEncodingNames[AEncoding].Text;
end;

class function TAtlasFileFormats.LineBreakText(ALineBreak: TAtlasLineBreak): string;
begin
  Result := cLineBreakNames[ALineBreak].Text;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Files.Format.Encodings', cEncodingNames);
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Files.Format.LineBreaks', cLineBreakNames);

end.
