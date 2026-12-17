/// <summary>Erkennt die SPDX-Kennung eines Lizenztexts über Fingerabdrücke, ohne zu raten (#3614).</summary>
/// <remarks>
/// Erkennt die SPDX-Kennung eines Lizenztexts (#3614), ohne zu raten. Der Text wird normalisiert (Wörter aus a-z und
/// 0-9 in Kleinschreibung; Zeilen mit dem Copyright-Vermerk entfallen) und mit den Fingerabdrücken der bekannten
/// Lizenzen verglichen (Atlas.Common.Licenses.TextSamples, erzeugt von Tools/Update-LicenseData.ps1 aus
/// Tests/Data/Licenses):
///   - Fingerabdruck: Zahl der Wörter und Hashes von 5-Wort-Folgen, an gleichmäßig verteilten Stellen genommen (bei
///     Texten unter 300 Wörtern alle Folgen).
///   - Treffer: mindestens 90 % der Stichproben kommen im Text vor und der Text ist höchstens 12 % kürzer (Anhang oder
///     Vorspann fehlen) und höchstens 2 % (mindestens 6 Wörter) länger als die Lizenz (ein Zusatz wie eine Ausnahme
///     fällt auf). Bei den
///     kurzen Lizenzen (alle Folgen als Stichprobe) darf außerdem höchstens jede zwölfte Folge des Textes
///     fremd sein. Das fängt andere Zeilenumbrüche, Copyright-Zeilen und Kopfzeilen ab, aber keinen Text mit
///     zusätzlichen Bedingungen oder eine andere Lizenz mit ähnlichem Anfang: Dann gibt es keine Kennung.
/// Ein Lizenztext sagt nicht, ob "or later" gilt; die Kennungen der GNU-Lizenzen sind deshalb die
/// -only-Fassungen.</remarks>
unit Atlas.Common.Licenses.TextMatch;

interface

uses
  System.SysUtils;

type
  TLicenseTextMatch = class
  public const
    /// <summary>Wörter je Hash.</summary>
    cShingleWords = 5;
    /// <summary>Stichproben je Lizenz höchstens.</summary>
    cMaxSamples = 48;
    /// <summary>Texte mit weniger Wörtern: alle Folgen als Stichprobe.</summary>
    cCompleteBelowWords = 300;
    /// <summary>Weniger Wörter sind kein Lizenztext.</summary>
    cMinWords = 50;
    /// <summary>Gelesen werden höchstens so viele Zeichen eines Textes.</summary>
    cMaxChars = 262144;
  public
    /// <summary>Wörter des Textes in der Zerlegung der Fingerabdrücke (Kleinschreibung, a-z und 0-9; Zeilen mit
    /// Copyright-Vermerk entfallen).</summary>
    class function Words(const AText: string): TArray<string>; static;
    /// <summary>Hashes aller 5-Wort-Folgen von AWords (FNV-1a, 32 Bit).</summary>
    class function Shingles(const AWords: TArray<string>): TArray<Cardinal>; static;
    /// <summary>Stichproben aus AShingles: gleichmäßig verteilt, höchstens cMaxSamples, bei AWordCount unter
    /// cCompleteBelowWords alle.</summary>
    class function Samples(const AShingles: TArray<Cardinal>; AWordCount: Integer): TArray<Cardinal>; static;
    /// <summary>SPDX-Kennung der Lizenz, die AText ist; False, wenn keine bekannte Lizenz passt.</summary>
    class function Identify(const AText: string; out AId: string): Boolean; static;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Licenses.TextSamples;

const
  cFnvBasis = 2166136261;
  cFnvPrime = 16777619;
  cMask32 = $FFFFFFFF;
  /// <summary>So viele Wörter mehr sind immer erlaubt (Titel wie "The MIT License (MIT)").</summary>
  cTitleWords = 6;

/// <summary>Kleinschreibung nur für A-Z, alles andere bleibt: wie in Tools/Update-LicenseData.ps1.</summary>
function LowerAscii(const AText: string): string;
var
  mIndex: Integer;
begin
  Result := AText;
  for mIndex := 1 to Length(Result) do
  begin
    if CharInSet(Result[mIndex], ['A'..'Z']) then
    begin
      Result[mIndex] := Chr(Ord(Result[mIndex]) + 32);
    end;
  end;
end;

/// <summary>Zeile mit Copyright-Vermerk ("Copyright (c) 2020 Name"): beginnt mit copyright und enthält eine Ziffer,
/// (c), © oder &lt;.</summary>
function IsCopyrightLine(const ALower: string): Boolean;
var
  mChar: Char;
begin
  Result := False;
  if not StartsStr('copyright', ALower) then
  begin
    Exit;
  end;
  if (Pos('(c)', ALower) > 0) or (Pos(#$00A9, ALower) > 0) or (Pos('<', ALower) > 0) then
  begin
    Exit(True);
  end;
  for mChar in ALower do
  begin
    if CharInSet(mChar, ['0'..'9']) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Hängt die Wörter der Zeile ALower an AWords.</summary>
procedure AddWordsOf(const ALower: string; var AWords: TArray<string>);
var
  mIndex, mStart: Integer;
begin
  mStart := 0;
  for mIndex := 1 to Length(ALower) + 1 do
  begin
    if (mIndex <= Length(ALower)) and CharInSet(ALower[mIndex], ['a'..'z', '0'..'9']) then
    begin
      if mStart = 0 then
      begin
        mStart := mIndex;
      end;
    end
    else if mStart > 0 then
    begin
      AWords := AWords + [Copy(ALower, mStart, mIndex - mStart)];
      mStart := 0;
    end;
  end;
end;

/// <summary>FNV-1a über die ASCII-Zeichen von AText.</summary>
function Fnv(const AText: string): Cardinal;
var
  mHash: UInt64;
  mIndex: Integer;
begin
  mHash := cFnvBasis;
  for mIndex := 1 to Length(AText) do
  begin
    mHash := ((mHash xor Ord(AText[mIndex])) * cFnvPrime) and cMask32;
  end;
  Result := Cardinal(mHash);
end;

{ TLicenseTextMatch }

class function TLicenseTextMatch.Words(const AText: string): TArray<string>;
var
  mLine, mLower: string;
begin
  Result := nil;
  for mLine in Copy(AText, 1, cMaxChars).Split([#10]) do
  begin
    mLower := LowerAscii(Trim(mLine));
    if not IsCopyrightLine(mLower) then
    begin
      AddWordsOf(mLower, Result);
    end;
  end;
end;

class function TLicenseTextMatch.Shingles(const AWords: TArray<string>): TArray<Cardinal>;
var
  mIndex, mOffset: Integer;
  mText: string;
begin
  Result := nil;
  SetLength(Result, Max(Length(AWords) - cShingleWords + 1, 0));
  for mIndex := 0 to High(Result) do
  begin
    mText := AWords[mIndex];
    for mOffset := 1 to cShingleWords - 1 do
    begin
      mText := mText + ' ' + AWords[mIndex + mOffset];
    end;
    Result[mIndex] := Fnv(mText);
  end;
end;

class function TLicenseTextMatch.Samples(const AShingles: TArray<Cardinal>; AWordCount: Integer): TArray<Cardinal>;
var
  mCount, mIndex: Integer;
begin
  Result := nil;
  mCount := Length(AShingles);
  if (AWordCount < cCompleteBelowWords) or (mCount < cMaxSamples) then
  begin
    Exit(Copy(AShingles));
  end;
  SetLength(Result, cMaxSamples);
  for mIndex := 0 to cMaxSamples - 1 do
  begin
    Result[mIndex] := AShingles[((2 * mIndex + 1) * mCount) div (2 * cMaxSamples)];
  end;
end;

/// <summary>Anteil der Stichproben von AEntry in ASet, in Hundertsteln gemessen als Zahl der Treffer.</summary>
function HitsOf(const AEntry: TLicenseSample; ASet: TDictionary<Cardinal, Boolean>): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := AEntry.First to AEntry.First + AEntry.Count - 1 do
  begin
    if ASet.ContainsKey(cLicenseSamples[mIndex]) then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Folgen von AShingles, die in den Stichproben der kurzen Lizenz AEntry (alle Folgen) fehlen.</summary>
function ForeignShingles(const AEntry: TLicenseSample; const AShingles: TArray<Cardinal>): Integer;
var
  mReference: TDictionary<Cardinal, Boolean>;
  mIndex: Integer;
  mHash: Cardinal;
begin
  Result := 0;
  mReference := TDictionary<Cardinal, Boolean>.Create;
  try
    for mIndex := AEntry.First to AEntry.First + AEntry.Count - 1 do
    begin
      mReference.AddOrSetValue(cLicenseSamples[mIndex], True);
    end;
    for mHash in AShingles do
    begin
      if not mReference.ContainsKey(mHash) then
      begin
        Inc(Result);
      end;
    end;
  finally
    mReference.Free;
  end;
end;

/// <summary>Passt der Text zu AEntry? Zu kurzen Lizenzen (alle Folgen als Stichprobe) darf er kaum Fremdes
/// enthalten.</summary>
function Fits(const AEntry: TLicenseSample; const AShingles: TArray<Cardinal>; AHits: Integer): Boolean;
begin
  Result := AHits * 10 >= AEntry.Count * 9;
  if Result and (AEntry.Count = AEntry.Words - TLicenseTextMatch.cShingleWords + 1) then
  begin
    Result := ForeignShingles(AEntry, AShingles) * 12 <= Length(AShingles);
  end;
end;

/// <summary>Ist der Text höchstens 12 % kürzer und höchstens 2 % (mindestens 6 Wörter) länger als die Lizenz? Die Texte
/// der Lizenzen sind die vollständigen mit Anhang; ein Zusatz (Ausnahme, Bedingung) macht den Text länger.</summary>
function SimilarLength(AWords, AReference: Integer): Boolean;
begin
  Result := (AWords * 100 >= AReference * 88) and (AWords <= AReference + Max(AReference div 50, cTitleWords));
end;

class function TLicenseTextMatch.Identify(const AText: string; out AId: string): Boolean;
var
  mWords: TArray<string>;
  mShingles: TArray<Cardinal>;
  mSet: TDictionary<Cardinal, Boolean>;
  mHash: Cardinal;
  mEntry: TLicenseSample;
  mHits, mBestHits, mBestGap, mGap: Integer;
begin
  AId := '';
  Result := False;
  mWords := Words(AText);
  if Length(mWords) < cMinWords then
  begin
    Exit;
  end;
  mSet := TDictionary<Cardinal, Boolean>.Create;
  try
    mShingles := Shingles(mWords);
    for mHash in mShingles do
    begin
      mSet.AddOrSetValue(mHash, True);
    end;
    mBestHits := 0;
    mBestGap := MaxInt;
    for mEntry in cLicenseEntries do
    begin
      mHits := HitsOf(mEntry, mSet);
      mGap := Abs(Length(mWords) - mEntry.Words);
      if Fits(mEntry, mShingles, mHits) and SimilarLength(Length(mWords), mEntry.Words) and
        ((mHits > mBestHits) or ((mHits = mBestHits) and (mGap < mBestGap))) then
      begin
        AId := mEntry.Id;
        mBestHits := mHits;
        mBestGap := mGap;
        Result := True;
      end;
    end;
  finally
    mSet.Free;
  end;
end;

end.
