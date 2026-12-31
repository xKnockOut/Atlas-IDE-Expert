/// <summary>Zeichenklassen für Bezeichner (gemeinsam für Server und Plugin).
/// Delphi erlaubt Unicode-Bezeichner; IsIdentStart und IsIdentChar zählen
/// darum jedes Zeichen ab #128 mit. IsAsciiIdentChar ist für Stellen, die
/// bewusst nur ASCII-Namen kennen (Schlüssel, Kürzel).</summary>
unit Atlas.Text.Chars;

interface

uses
  System.SysUtils;

type
  TTextChars = class
  public
    /// <summary>A–Z, a–z, _ und jedes Zeichen ab #128.</summary>
    class function IsIdentStart(AC: Char): Boolean; static;
    /// <summary>IsIdentStart oder 0–9.</summary>
    class function IsIdentChar(AC: Char): Boolean; static;
    /// <summary>Nur ASCII: A–Z, a–z, 0–9, _.</summary>
    class function IsAsciiIdentChar(AC: Char): Boolean; static;
    /// <summary>Getipptes Zeichen für ein Suchfeld: kein Steuerzeichen, auch nicht #127 (Strg+Rücktaste).</summary>
    class function IsTyped(AC: Char): Boolean; static;
    /// <summary>Zeichen an AIndex (ab 1); #0 außerhalb von AText.</summary>
    class function CharAt(const AText: string; AIndex: Integer): Char; static;
    /// <summary>Besteht AText nur aus 0–9 und ist nicht leer?</summary>
    class function IsDigits(const AText: string): Boolean; static;
    /// <summary>Wert der Hexadezimalziffer AC (0..15, Groß- und Kleinbuchstaben); -1 bei anderem Zeichen.</summary>
    class function HexDigitValue(AC: Char): Integer; static;
    /// <summary>Position (ab 1) hinter dem ersten AChar ab AFrom; Length(AText) + 2, wenn keins folgt.</summary>
    class function PastNext(const AText: string; AFrom: Integer; AChar: Char): Integer; static;
    /// <summary>Position (ab 1) hinter der Folge von Zeichen aus AChars ab AIndex; AIndex, wenn dort keins
    /// steht.</summary>
    class function RunEnd(const AText: string; AIndex: Integer; const AChars: TSysCharSet): Integer; static;
    /// <summary>Position (ab 1) hinter den Bezeichnerzeichen (IsIdentChar) ab AIndex.</summary>
    class function IdentEnd(const AText: string; AIndex: Integer): Integer; static;
    /// <summary>Position (ab 1) hinter den ASCII-Bezeichnerzeichen (IsAsciiIdentChar) ab AIndex.</summary>
    class function AsciiIdentEnd(const AText: string; AIndex: Integer): Integer; static;
    /// <summary>Zahl der Hochkommas, die an AIndex einen mehrzeiligen String (Delphi 12) öffnen: ungerade, mindestens
    /// drei, dahinter bis zum Zeilenende nur Leerraum; sonst 0. AText darf eine Zeile oder der ganze Text
    /// sein.</summary>
    class function MultiLineQuotes(const AText: string; AIndex: Integer): Integer; static;
    /// <summary>Position (ab 1) hinter dem Ende eines mit AQuotes Hochkommas geöffneten Strings, wenn er in der Zeile
    /// ab ALineStart endet: nach Leerraum genau so viele Hochkommas; sonst 0.</summary>
    class function MultiLineEnd(const AText: string; ALineStart, AQuotes: Integer): Integer; static;
    /// <summary>Geschätzter Speicherbedarf von AValue in Byte (für Speicherbudgets); 0 für ''.</summary>
    class function StringBytes(const AValue: string): Int64; static;
    /// <summary>Position (ab 1) des ersten Zeichens hinter einer BOM (#$FEFF) am Anfang; ohne BOM 1.</summary>
    class function StartAfterBom(const AText: string): Integer; static;
    /// <summary>AText mit den Paaren aus APairs (Suchtext, Ersatz, Suchtext, Ersatz, …) ersetzt, jedes Paar
    /// überall und in der gegebenen Reihenfolge; ein Ersatz kann so von einem späteren Paar erfasst
    /// werden. Ein letzter Suchtext ohne Ersatz zählt nicht.</summary>
    class function ReplaceAll(const AText: string; const APairs: array of string): string; static;
  end;

implementation

uses
  Atlas.Text.Encoding;

const
  /// <summary>Kopf eines Delphi-string: Referenzzähler, Länge, Codepage und Elementgröße.</summary>
  cStringHeaderBytes = 12;

{ TTextChars }

class function TTextChars.IsTyped(AC: Char): Boolean;
begin
  Result := (AC >= ' ') and (AC <> #127);
end;

class function TTextChars.ReplaceAll(const AText: string; const APairs: array of string): string;
var
  mIndex: Integer;
begin
  Result := AText;
  mIndex := Low(APairs);
  while mIndex < High(APairs) do
  begin
    Result := StringReplace(Result, APairs[mIndex], APairs[mIndex + 1], [rfReplaceAll]);
    Inc(mIndex, 2);
  end;
end;

class function TTextChars.IsIdentStart(AC: Char): Boolean;
begin
  Result := ((AC >= 'A') and (AC <= 'Z')) or ((AC >= 'a') and (AC <= 'z')) or (AC = '_') or
    (Ord(AC) >= TTextEncodingProbe.cFirstNonAscii);
end;

class function TTextChars.IsIdentChar(AC: Char): Boolean;
begin
  Result := IsIdentStart(AC) or ((AC >= '0') and (AC <= '9'));
end;

class function TTextChars.IsAsciiIdentChar(AC: Char): Boolean;
begin
  Result := ((AC >= 'A') and (AC <= 'Z')) or ((AC >= 'a') and (AC <= 'z')) or ((AC >= '0') and (AC <= '9')) or
    (AC = '_');
end;

class function TTextChars.CharAt(const AText: string; AIndex: Integer): Char;
begin
  Result := #0;
  if (AIndex >= 1) and (AIndex <= Length(AText)) then
  begin
    Result := AText[AIndex];
  end;
end;

class function TTextChars.HexDigitValue(AC: Char): Integer;
begin
  case AC of
    '0'..'9':
      Result := Ord(AC) - Ord('0');
    'a'..'f':
      Result := Ord(AC) - Ord('a') + 10;
    'A'..'F':
      Result := Ord(AC) - Ord('A') + 10;
  else
    Result := -1;
  end;
end;

class function TTextChars.IsDigits(const AText: string): Boolean;
var
  mChar: Char;
begin
  Result := AText <> '';
  for mChar in AText do
  begin
    if (mChar < '0') or (mChar > '9') then
    begin
      Exit(False);
    end;
  end;
end;

class function TTextChars.PastNext(const AText: string; AFrom: Integer; AChar: Char): Integer;
begin
  Result := AFrom;
  while (Result <= Length(AText)) and (AText[Result] <> AChar) do
  begin
    Inc(Result);
  end;
  Inc(Result);
end;

class function TTextChars.RunEnd(const AText: string; AIndex: Integer; const AChars: TSysCharSet): Integer;
begin
  Result := AIndex;
  while (Result <= Length(AText)) and CharInSet(AText[Result], AChars) do
  begin
    Inc(Result);
  end;
end;

class function TTextChars.IdentEnd(const AText: string; AIndex: Integer): Integer;
begin
  Result := AIndex;
  while (Result <= Length(AText)) and IsIdentChar(AText[Result]) do
  begin
    Inc(Result);
  end;
end;

class function TTextChars.AsciiIdentEnd(const AText: string; AIndex: Integer): Integer;
begin
  Result := AIndex;
  while (Result <= Length(AText)) and IsAsciiIdentChar(AText[Result]) do
  begin
    Inc(Result);
  end;
end;

class function TTextChars.MultiLineQuotes(const AText: string; AIndex: Integer): Integer;
const
  cFewestQuotes = 3;
begin
  Result := RunEnd(AText, AIndex, ['''']) - AIndex;
  if (Result < cFewestQuotes) or not Odd(Result) or
    not CharInSet(CharAt(AText, RunEnd(AText, AIndex + Result, [' ', #9])), [#0, #10, #13]) then
  begin
    Result := 0;
  end;
end;

class function TTextChars.MultiLineEnd(const AText: string; ALineStart, AQuotes: Integer): Integer;
var
  mStart: Integer;
begin
  mStart := RunEnd(AText, ALineStart, [' ', #9]);
  Result := RunEnd(AText, mStart, ['''']);
  if Result - mStart <> AQuotes then
  begin
    Result := 0;
  end;
end;

class function TTextChars.StringBytes(const AValue: string): Int64;
begin
  if AValue = '' then
  begin
    Result := 0;
  end
  else
  begin
    Result := cStringHeaderBytes + (Length(AValue) + 1) * SizeOf(Char);
  end;
end;

class function TTextChars.StartAfterBom(const AText: string): Integer;
begin
  Result := 1;
  if (AText <> '') and (AText[1] = #$FEFF) then
  begin
    Result := 2;
  end;
end;

end.
