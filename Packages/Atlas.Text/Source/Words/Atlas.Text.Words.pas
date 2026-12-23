/// <summary>Wörter, Füllwörter und leichte Stammbildung für Deutsch und Englisch, gemeinsam für Server und Plugin.
/// </summary>
/// <remarks>
/// - Words zerlegt Text und Bezeichner in Wörter: an allem, was kein Buchstabe und keine Ziffer ist, an
///   CamelCase (NachlassAnwenden → nachlass, anwenden; HTTPServer → http, server) und am Wechsel zu Ziffern.
///   Kleinschreibung; Umlaute und ß werden umschrieben (Größe = groesse), damit Bezeichner ohne Umlaute
///   passen.
/// - Folded schreibt nur um und zerlegt nicht: für ein Wort, das der Aufrufer selbst abgetrennt hat.
/// - Stem ist eine leichte Stammbildung für beide Sprachen zugleich: häufige Endungen weg
///   (-ungen, -ung, -heit, -keit, -lich, -isch, -ing, -ed, -et, -ies → -y, -en, -er, -es, -e, -s), bis zu dreimal
///   nacheinander, der Stamm bleibt mindestens drei Zeichen lang. Kein Snowball: genug, damit Plural und Verbformen
///   zusammenfallen (prüfen/prüft/prüfung, load/loads/loading).
/// - Terms = Words ohne Füllwörter (der, die, wo, wird, the, is, of …), dann Stem.
///
/// Die Füllwörter bestimmen den Suchindex des Servers: Eine Änderung hier ändert dessen Einträge. Wörter, die nur für
/// einen Anwendungsfall nichts aussagen, hält der Aufrufer selbst.</remarks>
unit Atlas.Text.Words;

interface

type
  /// <summary>Wörter, Füllwörter und leichte Stammbildung für Deutsch und Englisch.</summary>
  TTextWords = class
  public
    /// <summary>AWord klein, Umlaute und ß umschrieben (Größe = groesse), nicht zerlegt.</summary>
    class function Folded(const AWord: string): string; static;
    /// <summary>Wörter von AText in Kleinschreibung, Umlaute umschrieben, in Reihenfolge (auch doppelte).
    /// </summary>
    class function Words(const AText: string): TArray<string>; static;
    /// <summary>Leichter Stamm eines Worts (schon klein und umschrieben).</summary>
    class function Stem(const AWord: string): string; static;
    /// <summary>Füllwort, das keinen Inhalt trägt? AWord klein und umschrieben.</summary>
    class function IsStopWord(const AWord: string): Boolean; static;
    /// <summary>Terme von AText: Wörter ohne Füllwörter, gestemmt, in Reihenfolge.</summary>
    class function Terms(const AText: string): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Character;

const
  cStopWords: array[0..80] of string = (
    'der', 'die', 'das', 'den', 'dem', 'des', 'ein', 'eine', 'einen', 'einem', 'einer', 'und', 'oder', 'wo', 'wie',
    'was', 'wer', 'wird', 'werden', 'wurde', 'ist', 'sind', 'im', 'in', 'am', 'an', 'auf', 'aus', 'bei', 'mit', 'von',
    'vom', 'zu', 'zum', 'zur', 'fuer', 'ob', 'es', 'sich', 'nicht', 'dass', 'man', 'hier', 'nach', 'beim', 'vor',
    'ueber', 'unter', 'durch', 'the', 'a', 'an', 'of',
    'to', 'is', 'are', 'be', 'and', 'or', 'for', 'on', 'at', 'by', 'with', 'from', 'where', 'how', 'what', 'which',
    'does', 'do', 'it', 'this', 'that',
    // Marken der XML-Doku.
    'summary', 'param', 'returns', 'remarks', 'cref', 'para', 'seealso');

  // Endungen in Prüfreihenfolge (längste zuerst).
  cSuffixes: array[0..14] of string = ('ungen', 'ung', 'heit', 'keit', 'lich', 'isch', 'ing', 'ies', 'ed', 'et',
    'en', 'er', 'es', 'e', 's');
  // Höchstens so viele Endungen nacheinander (strings → string → str, string → str).
  cMaxStrips = 3;
  // So viele Zeichen bleiben mindestens stehen.
  cMinStemLength = 3;

/// <summary>Umlaute und ß umschreiben, sonst klein.</summary>
function FoldedChar(AChar: Char): string;
begin
  case AChar of
    #$00E4, #$00C4: // ä, Ä
      Result := 'ae';
    #$00F6, #$00D6: // ö, Ö
      Result := 'oe';
    #$00FC, #$00DC: // ü, Ü
      Result := 'ue';
    #$00DF: // ß
      Result := 'ss';
  else
    Result := AChar.ToLower;
  end;
end;

/// <summary>Beginnt an AIndex ein neues Wort innerhalb eines Bezeichners (CamelCase, Ziffern)?</summary>
function IsBreak(const AText: string; AIndex: Integer): Boolean;
var
  mPrev, mChar: Char;
begin
  mPrev := AText[AIndex - 1];
  mChar := AText[AIndex];
  Result := (mChar.IsUpper and mPrev.IsLower) or (mChar.IsDigit <> mPrev.IsDigit) or
    // HTTPServer: das S vor "erver" beginnt ein neues Wort.
    (mChar.IsUpper and mPrev.IsUpper and (AIndex < Length(AText)) and AText[AIndex + 1].IsLower);
end;

class function TTextWords.Folded(const AWord: string): string;
var
  mChar: Char;
begin
  Result := '';
  for mChar in AWord do
  begin
    Result := Result + FoldedChar(mChar);
  end;
end;

class function TTextWords.Words(const AText: string): TArray<string>;
const
  cFirstBlock = 8;
var
  mIndex, mCount, mStart: Integer;

  // Das offene Wort endet vor AEnd.
  procedure Flush(AEnd: Integer);
  begin
    if mStart > 0 then
    begin
      if mCount = Length(Result) then
      begin
        SetLength(Result, 2 * mCount + cFirstBlock);
      end;
      Result[mCount] := Folded(Copy(AText, mStart, AEnd - mStart));
      Inc(mCount);
      mStart := 0;
    end;
  end;

begin
  Result := nil;
  mCount := 0;
  // Anfang des offenen Worts, 0 = keins.
  mStart := 0;
  for mIndex := 1 to Length(AText) do
  begin
    if not AText[mIndex].IsLetterOrDigit then
    begin
      Flush(mIndex);
      Continue;
    end;
    if (mStart > 0) and IsBreak(AText, mIndex) then
    begin
      Flush(mIndex);
    end;
    if mStart = 0 then
    begin
      mStart := mIndex;
    end;
  end;
  Flush(Length(AText) + 1);
  SetLength(Result, mCount);
end;

/// <summary>Eine Endung von AWord abnehmen; False ohne passende Endung. „s“ nach „s“ bleibt (class, process).
/// </summary>
function StripSuffix(var AWord: string): Boolean;
var
  mSuffix, mStem: string;
begin
  for mSuffix in cSuffixes do
  begin
    if (Length(AWord) - Length(mSuffix) >= cMinStemLength) and AWord.EndsWith(mSuffix) and
      not ((mSuffix = 's') and AWord.EndsWith('ss')) then
    begin
      mStem := Copy(AWord, 1, Length(AWord) - Length(mSuffix));
      if mSuffix = 'ies' then
      begin
        mStem := mStem + 'y';
      end;
      AWord := mStem;
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TTextWords.Stem(const AWord: string): string;
var
  mStep: Integer;
begin
  Result := AWord;
  for mStep := 1 to cMaxStrips do
  begin
    if not StripSuffix(Result) then
    begin
      Break;
    end;
  end;
end;

class function TTextWords.IsStopWord(const AWord: string): Boolean;
var
  mStop: string;
begin
  for mStop in cStopWords do
  begin
    if mStop = AWord then
    begin
      Exit(True);
    end;
  end;
  Result := Length(AWord) < 2;
end;

class function TTextWords.Terms(const AText: string): TArray<string>;
var
  mWord: string;
  mCount: Integer;
begin
  Result := nil;
  mCount := 0;
  for mWord in Words(AText) do
  begin
    if IsStopWord(mWord) then
    begin
      Continue;
    end;
    SetLength(Result, mCount + 1);
    Result[mCount] := Stem(mWord);
    Inc(mCount);
  end;
end;

end.
