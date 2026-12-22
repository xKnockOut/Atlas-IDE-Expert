/// <summary>Erkennt Textkodierungen (BOM, strikte UTF-8-Prüfung, Codepages aus atlas.json, binäre Formulare), damit
/// Server und Plugin gleich entscheiden.</summary>
/// <remarks>
/// Erkennung von Textkodierungen (gemeinsam für Server und Plugin):
/// BOM, strikte UTF-8-Prüfung, Codepage-Angaben aus atlas.json und binäre
/// Formulare. Server und Plugin entscheiden damit gleich, ob eine Datei ohne
/// BOM UTF-8 oder ANSI ist.
/// Das Dekodieren von ANSI bleibt Sache der Seite: Der Server liest
/// Windows-1252 über die Tabelle hier (DecodeCp1252), damit das Ergebnis nicht
/// vom Rechner abhängt; das Plugin nimmt die Codepage des Systems wie die IDE.</remarks>
unit Atlas.Text.Encoding;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  /// <summary>Byte-Order-Mark am Anfang der Bytes.</summary>
  TTextBom = (None, Utf8, Utf16LE, Utf16BE);
{$SCOPEDENUMS OFF}

  TTextEncodingProbe = class
  public const
    cUtf8CodePage = 65001;
    /// <summary>Größter Unicode-Codepunkt.</summary>
    cMaxCodePoint = $10FFFF;
    /// <summary>Erster Codepunkt außerhalb der Basisebene (braucht in UTF-16 ein Surrogatpaar).</summary>
    cFirstSupplementary = $10000;
    /// <summary>Bereich der UTF-16-Surrogate: hohe ab $D800, niedrige ab $DC00 bis $DFFF.</summary>
    cHighSurrogateFirst = $D800;
    cLowSurrogateFirst = $DC00;
    cSurrogateLast = $DFFF;
    /// <summary>Bits je Surrogathälfte und die Maske dazu.</summary>
    cSurrogateBits = 10;
    cSurrogateMask = $3FF;
    /// <summary>Erstes Byte bzw. Zeichen außerhalb von 7-Bit-ASCII.</summary>
    cFirstNonAscii = $80;
  public
    /// <summary>BOM am Anfang von ABytes; UTF-8 vor UTF-16.</summary>
    class function BomOf(const ABytes: TBytes): TTextBom; static;
    /// <summary>Länge der BOM in Bytes (0, 2 oder 3).</summary>
    class function BomLength(ABom: TTextBom): Integer; static;
    /// <summary>Gültiges UTF-8 ab AStart, strikt: keine überlangen Formen, keine Surrogate, nichts über
    /// U+10FFFF. AHasNonAscii: mindestens ein Byte ab $80.</summary>
    class function IsValidUtf8(const ABytes: TBytes; AStart: Integer; out AHasNonAscii: Boolean): Boolean;
      overload; static;
    /// <summary>Wie die Überladung mit AHasNonAscii, wenn nur die Gültigkeit zählt.</summary>
    class function IsValidUtf8(const ABytes: TBytes; AStart: Integer): Boolean; overload; static;
    /// <summary>Stelle (ab 0) des ersten Bytes der ersten ungültigen UTF-8-Folge ab AStart, strikt wie IsValidUtf8;
    /// -1, wenn alles gültig ist (#4055).</summary>
    class function FirstInvalidUtf8(const ABytes: TBytes; AStart: Integer): Integer; static;
    /// <summary>Zahl der Bytes am Ende von ABytes, die eine angefangene UTF-8-Folge bilden (Leitbyte mit zu wenigen
    /// Folgebytes, 0 bis 3); 0, wenn das Ende vollständig oder kein UTF-8 ist. Für Text, der stückweise ankommt.
    /// </summary>
    class function IncompleteUtf8Tail(const ABytes: TBytes): Integer; static;
    /// <summary>Nur 7-Bit-Zeichen.</summary>
    class function IsAscii(const ABytes: TBytes): Boolean; static;
    /// <summary>Beginnt ABytes mit genau den Bytes APrefix? False, wenn ABytes kürzer ist.</summary>
    class function HasPrefix(const ABytes: TBytes; const APrefix: array of Byte): Boolean; static;
    /// <summary>Binär gespeichertes Formular (TPF0, auch mit Ressourcenkopf $FF $0A $00).</summary>
    class function IsBinaryForm(const ABytes: TBytes): Boolean; static;
    /// <summary>"utf-8"/"utf8"/"65001" → 65001; "1250"/"cp1250"/"windows-1250" → 1250, sofern die
    /// Codepage ein Byte je Zeichen hat und bekannt ist. False sonst (ACodePage = 0).</summary>
    class function ParseCodePage(const AText: string; out ACodePage: Integer): Boolean; static;
    /// <summary>Bekannte Codepage mit einem Byte je Zeichen, als Vorgabe erlaubt.</summary>
    class function IsSingleByteCodePage(ACodePage: Integer): Boolean; static;
    /// <summary>Bytes als UTF-8; ein UTF-8-BOM am Anfang wird übergangen.</summary>
    class function DecodeUtf8(const ABytes: TBytes): string; static;
    /// <summary>Text aus mehreren Quellen, etwa die Unterschiede von UTF-8- und ANSI-Dateien in einer Ausgabe von
    /// git: jede Zeile für sich, gültiges UTF-8 als UTF-8, sonst als Windows-1252. Wirft nie; ein UTF-8-BOM am
    /// Anfang wird übergangen.</summary>
    class function DecodeMixedLines(const ABytes: TBytes): string; static;
    /// <summary>Windows-1252 ab AStart ohne Systemabhängigkeit.</summary>
    class function DecodeCp1252(const ABytes: TBytes; AStart: Integer): string; static;
    /// <summary>Windows-1252; unbekannte Zeichen werden zu '?'.</summary>
    class function EncodeCp1252(const AText: string): TBytes; static;
  end;

implementation

const
  cUtf8Bom: array[0..2] of Byte = ($EF, $BB, $BF);
  cUtf16LEBom: array[0..1] of Byte = ($FF, $FE);
  cUtf16BEBom: array[0..1] of Byte = ($FE, $FF);
  cUtf8BomLength = Length(cUtf8Bom);
  cUtf16BomLength = Length(cUtf16LEBom);
  /// <summary>Zeilenende #10.</summary>
  cLineFeed = $0A;
  /// <summary>Binäres Formular mit Ressourcenkopf.</summary>
  cResourceFormPrefix: array[0..2] of Byte = ($FF, $0A, $00);

  // Leitbytes von UTF-8-Mehrbytefolgen (ohne überlange $C0/$C1 und ohne Werte über U+10FFFF) und die
  // Nutzbits des Leitbytes.
  cLead2First = $C2;
  cLead2Last = $DF;
  cLead2Bits = $1F;
  cLead3First = $E0;
  cLead3Last = $EF;
  cLead3Bits = $0F;
  cLead4First = $F0;
  cLead4Last = $F4;
  cLead4Bits = $07;
  /// <summary>Zahl der Folgebytes hinter einem Leitbyte einer Vierbytefolge.</summary>
  cLead4Followers = 3;
  /// <summary>Folgebyte: obere zwei Bits 10, sechs Nutzbits.</summary>
  cContinuationMask = $C0;
  cContinuationTag = $80;
  cContinuationBits = 6;
  cContinuationPayload = $3F;
  /// <summary>Kleinster Wert, der drei Bytes braucht.</summary>
  cMinThreeByteValue = $800;

  // Windows-1252: $80..$9F sind eigene Zeichen, ab $A0 gleich Latin-1.
  cCp1252SpecialFirst = $80;
  cCp1252SpecialLast = $9F;
  cLatin1First = $A0;
  cLatin1Last = $FF;

  // Vorsilben einer Codepage-Angabe ("windows-1250", "cp1250").
  cWindowsPrefix = 'windows-';
  cCpPrefix = 'cp';

  /// <summary>Codepages mit einem Byte je Zeichen, die als Vorgabe erlaubt sind.</summary>
  cSingleByteCodePages: array[0..33] of Integer = (437, 737, 775, 850, 852, 855, 857, 858, 860, 861, 862, 863, 864,
    865, 866, 869, 874, 1250, 1251, 1252, 1253, 1254, 1255, 1256, 1257, 1258, 20866, 21866, 28591, 28592, 28595,
    28597, 28605, 28603);

  // Zeichen 0x80..0x9F in Windows-1252; nicht belegte Werte bleiben gleich.
  cCp1252High: array[$80..$9F] of Word = (
    $20AC, $0081, $201A, $0192, $201E, $2026, $2020, $2021,
    $02C6, $2030, $0160, $2039, $0152, $008D, $017D, $008F,
    $0090, $2018, $2019, $201C, $201D, $2022, $2013, $2014,
    $02DC, $2122, $0161, $203A, $0153, $009D, $017E, $0178);

{ TTextEncodingProbe }

class function TTextEncodingProbe.BomOf(const ABytes: TBytes): TTextBom;
begin
  if HasPrefix(ABytes, cUtf8Bom) then
  begin
    Result := TTextBom.Utf8;
  end
  else if HasPrefix(ABytes, cUtf16LEBom) then
  begin
    Result := TTextBom.Utf16LE;
  end
  else if HasPrefix(ABytes, cUtf16BEBom) then
  begin
    Result := TTextBom.Utf16BE;
  end
  else
  begin
    Result := TTextBom.None;
  end;
end;

class function TTextEncodingProbe.BomLength(ABom: TTextBom): Integer;
begin
  case ABom of
    TTextBom.Utf8:
      Result := cUtf8BomLength;
    TTextBom.Utf16LE, TTextBom.Utf16BE:
      Result := cUtf16BomLength;
  else
    Result := 0;
  end;
end;

class function TTextEncodingProbe.IsValidUtf8(const ABytes: TBytes; AStart: Integer): Boolean;
var
  mHasNonAscii: Boolean;
begin
  Result := IsValidUtf8(ABytes, AStart, mHasNonAscii);
end;

// Leitbyte einer Mehrbytefolge: Zahl der Folgebytes und Startwert; False bei ungültigem Leitbyte.
function Utf8Lead(ALead: Byte; out ACount: Integer; out ACodePoint: Cardinal): Boolean;
begin
  Result := True;
  case ALead of
    cLead2First..cLead2Last:
      begin
        ACount := 1;
        ACodePoint := ALead and cLead2Bits;
      end;
    cLead3First..cLead3Last:
      begin
        ACount := 2;
        ACodePoint := ALead and cLead3Bits;
      end;
    cLead4First..cLead4Last:
      begin
        ACount := cLead4Followers;
        ACodePoint := ALead and cLead4Bits;
      end;
  else
    ACount := 0;
    ACodePoint := 0;
    Result := False;
  end;
end;

// Überlange Form: Der Wert hätte in weniger Bytes gepasst.
function IsOverlong(ACount: Integer; ACodePoint: Cardinal): Boolean;
begin
  Result := ((ACount = 2) and (ACodePoint < cMinThreeByteValue)) or
    ((ACount = cLead4Followers) and (ACodePoint < TTextEncodingProbe.cFirstSupplementary));
end;

// Surrogate und Werte über U+10FFFF sind kein gültiges UTF-8.
function IsAllowedCodePoint(ACount: Integer; ACodePoint: Cardinal): Boolean;
begin
  Result := not IsOverlong(ACount, ACodePoint) and (ACodePoint <= TTextEncodingProbe.cMaxCodePoint) and
    not ((ACodePoint >= TTextEncodingProbe.cHighSurrogateFirst) and
    (ACodePoint <= TTextEncodingProbe.cSurrogateLast));
end;

// Gültige Mehrbytefolge ab AIndex? ACount ist die Zahl der Folgebytes.
function IsUtf8Sequence(const ABytes: TBytes; AIndex: Integer; out ACount: Integer): Boolean;
var
  mNext: Integer;
  mCodePoint: Cardinal;
begin
  if not Utf8Lead(ABytes[AIndex], ACount, mCodePoint) or (AIndex + ACount > High(ABytes)) then
  begin
    Exit(False);
  end;
  for mNext := AIndex + 1 to AIndex + ACount do
  begin
    if (ABytes[mNext] and cContinuationMask) <> cContinuationTag then
    begin
      Exit(False);
    end;
    mCodePoint := (mCodePoint shl cContinuationBits) or (ABytes[mNext] and cContinuationPayload);
  end;
  Result := IsAllowedCodePoint(ACount, mCodePoint);
end;

/// <summary>Erste ungültige Folge ab AStart, -1 ohne; AHasNonAscii: bis dahin ein Byte ab $80.</summary>
function ScanUtf8(const ABytes: TBytes; AStart: Integer; out AHasNonAscii: Boolean): Integer;
var
  mIndex, mCount: Integer;
begin
  AHasNonAscii := False;
  mIndex := AStart;
  while mIndex < Length(ABytes) do
  begin
    if ABytes[mIndex] < TTextEncodingProbe.cFirstNonAscii then
    begin
      Inc(mIndex);
      Continue;
    end;
    AHasNonAscii := True;
    if not IsUtf8Sequence(ABytes, mIndex, mCount) then
    begin
      Exit(mIndex);
    end;
    Inc(mIndex, mCount + 1);
  end;
  Result := -1;
end;

class function TTextEncodingProbe.IsValidUtf8(const ABytes: TBytes; AStart: Integer;
  out AHasNonAscii: Boolean): Boolean;
begin
  Result := ScanUtf8(ABytes, AStart, AHasNonAscii) < 0;
end;

class function TTextEncodingProbe.FirstInvalidUtf8(const ABytes: TBytes; AStart: Integer): Integer;
var
  mHasNonAscii: Boolean;
begin
  Result := ScanUtf8(ABytes, AStart, mHasNonAscii);
end;

class function TTextEncodingProbe.IncompleteUtf8Tail(const ABytes: TBytes): Integer;
var
  mIndex, mCount: Integer;
  mCodePoint: Cardinal;
begin
  Result := 0;
  // Vom Ende zurück über höchstens drei Folgebytes bis zum Leitbyte.
  mIndex := High(ABytes);
  while (mIndex >= 0) and (High(ABytes) - mIndex < cLead4Followers) and
    ((ABytes[mIndex] and cContinuationMask) = cContinuationTag) do
  begin
    Dec(mIndex);
  end;
  if (mIndex < 0) or not Utf8Lead(ABytes[mIndex], mCount, mCodePoint) then
  begin
    Exit;
  end;
  if High(ABytes) - mIndex < mCount then
  begin
    Result := Length(ABytes) - mIndex;
  end;
end;

class function TTextEncodingProbe.IsAscii(const ABytes: TBytes): Boolean;
var
  mValue: Byte;
begin
  for mValue in ABytes do
  begin
    if mValue >= cFirstNonAscii then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

class function TTextEncodingProbe.HasPrefix(const ABytes: TBytes; const APrefix: array of Byte): Boolean;
var
  mIndex: Integer;
begin
  if Length(ABytes) < Length(APrefix) then
  begin
    Exit(False);
  end;
  for mIndex := 0 to High(APrefix) do
  begin
    if ABytes[mIndex] <> APrefix[mIndex] then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

class function TTextEncodingProbe.IsBinaryForm(const ABytes: TBytes): Boolean;
begin
  Result := HasPrefix(ABytes, [Ord('T'), Ord('P'), Ord('F'), Ord('0')]) or HasPrefix(ABytes, cResourceFormPrefix);
end;

class function TTextEncodingProbe.ParseCodePage(const AText: string; out ACodePage: Integer): Boolean;
var
  mText: string;
begin
  Result := False;
  ACodePage := 0;
  mText := LowerCase(Trim(AText));
  if (mText = 'utf-8') or (mText = 'utf8') then
  begin
    ACodePage := cUtf8CodePage;
    Exit(True);
  end;
  if mText.StartsWith(cWindowsPrefix) then
  begin
    Delete(mText, 1, Length(cWindowsPrefix));
  end
  else if mText.StartsWith(cCpPrefix) then
  begin
    Delete(mText, 1, Length(cCpPrefix));
  end;
  if not TryStrToInt(mText, ACodePage) then
  begin
    ACodePage := 0;
    Exit;
  end;
  if (ACodePage = cUtf8CodePage) or IsSingleByteCodePage(ACodePage) then
  begin
    Exit(True);
  end;
  ACodePage := 0;
end;

class function TTextEncodingProbe.IsSingleByteCodePage(ACodePage: Integer): Boolean;
var
  mKnown: Integer;
begin
  for mKnown in cSingleByteCodePages do
  begin
    if mKnown = ACodePage then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TTextEncodingProbe.DecodeUtf8(const ABytes: TBytes): string;
var
  mStart: Integer;
begin
  mStart := 0;
  if BomOf(ABytes) = TTextBom.Utf8 then
  begin
    mStart := BomLength(TTextBom.Utf8);
  end;
  if Length(ABytes) <= mStart then
  begin
    Exit('');
  end;
  Result := TEncoding.UTF8.GetString(ABytes, mStart, Length(ABytes) - mStart);
end;

class function TTextEncodingProbe.DecodeMixedLines(const ABytes: TBytes): string;
var
  mText: TStringBuilder;
  mStart, mEnd: Integer;
  mLine: TBytes;
begin
  if IsValidUtf8(ABytes, 0) then
  begin
    Exit(DecodeUtf8(ABytes));
  end;
  mText := TStringBuilder.Create(Length(ABytes));
  try
    mStart := 0;
    while mStart < Length(ABytes) do
    begin
      mEnd := mStart;
      while (mEnd < High(ABytes)) and (ABytes[mEnd] <> cLineFeed) do
      begin
        Inc(mEnd);
      end;
      mLine := Copy(ABytes, mStart, mEnd - mStart + 1);
      if IsValidUtf8(mLine, 0) then
      begin
        mText.Append(DecodeUtf8(mLine));
      end
      else
      begin
        mText.Append(DecodeCp1252(mLine, 0));
      end;
      mStart := mEnd + 1;
    end;
    Result := mText.ToString;
  finally
    mText.Free;
  end;
end;

class function TTextEncodingProbe.DecodeCp1252(const ABytes: TBytes; AStart: Integer): string;
var
  mIndex: Integer;
  mValue: Byte;
begin
  if AStart < 0 then
  begin
    AStart := 0;
  end;
  if AStart >= Length(ABytes) then
  begin
    Exit('');
  end;
  SetLength(Result, Length(ABytes) - AStart);
  for mIndex := AStart to High(ABytes) do
  begin
    mValue := ABytes[mIndex];
    if (mValue >= cCp1252SpecialFirst) and (mValue <= cCp1252SpecialLast) then
    begin
      Result[mIndex - AStart + 1] := Char(cCp1252High[mValue]);
    end
    else
    begin
      Result[mIndex - AStart + 1] := Char(mValue);
    end;
  end;
end;

class function TTextEncodingProbe.EncodeCp1252(const AText: string): TBytes;
var
  mIndex, mHigh1252: Integer;
  mCode: Word;
  mValue: Byte;
begin
  Result := nil;
  SetLength(Result, Length(AText));
  for mIndex := 1 to Length(AText) do
  begin
    mCode := Ord(AText[mIndex]);
    mValue := Ord('?');
    if (mCode < cFirstNonAscii) or ((mCode >= cLatin1First) and (mCode <= cLatin1Last)) then
    begin
      mValue := mCode;
    end
    else
    begin
      for mHigh1252 := Low(cCp1252High) to High(cCp1252High) do
      begin
        if cCp1252High[mHigh1252] = mCode then
        begin
          mValue := mHigh1252;
          Break;
        end;
      end;
    end;
    Result[mIndex - 1] := mValue;
  end;
end;

end.
