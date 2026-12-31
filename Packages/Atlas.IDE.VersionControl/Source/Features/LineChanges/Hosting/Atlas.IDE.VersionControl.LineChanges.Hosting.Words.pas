/// <summary>Wortvergleich eines geänderten Blocks der Änderungsmarken: welche Stellen anders sind, ohne VCL und
/// OTA.</summary>
/// <remarks>
/// Wortvergleich für den Inline-Diff (#898): Der alte und der neue Stand eines Blocks werden in Wörter, Leerraum,
/// einzelne Zeichen und Zeilenwechsel zerlegt und als Folge verglichen (TTextDiff). So passen die Zeilen auch dann
/// zusammen, wenn eine dazugekommen ist. Stellen, zwischen denen nur Leerraum gleich blieb, werden eine. Haben beide
/// Seiten kein Wort gemeinsam, gibt es keine Stellen: Dann ist der ganze Block anders, und das zeigt schon die
/// Farbe der Zeile. Zeilen und Zeichen sind 0-basiert.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Words;

interface

type
  /// <summary>Geänderte Stelle in einer Zeile.</summary>
  TAtlasWordRange = record
    /// <summary>Zeile im Block.</summary>
    Line: Integer;
    /// <summary>Erstes Zeichen.</summary>
    Start: Integer;
    /// <summary>Zeichen hinter dem letzten.</summary>
    Stop: Integer;
  end;

  /// <summary>Geänderte Stellen eines Blocks, aufsteigend nach Zeile und Zeichen.</summary>
  TAtlasWordRanges = TArray<TAtlasWordRange>;

  /// <summary>Geänderte Stellen beider Seiten.</summary>
  TAtlasWordChanges = record
    /// <summary>Stellen im alten Stand, die es im neuen nicht gibt.</summary>
    Old: TAtlasWordRanges;
    /// <summary>Stellen im neuen Stand, die es im alten nicht gab.</summary>
    New: TAtlasWordRanges;
  end;

  /// <summary>Vergleicht einen Block wortweise.</summary>
  TAtlasWordDiff = class
  public const
    /// <summary>Hat eine Seite mehr Zeilen, bleibt der Block ohne Stellen; der Vergleich läuft beim Aufklappen im
    /// Hauptthread.</summary>
    cMaxLines = 200;
  public
    /// <summary>Geänderte Stellen von AOld nach ANew; leer, wenn eine Seite keine Zeilen hat, der Block zu groß ist
    /// oder beide kein Wort gemeinsam haben.</summary>
    class function Compare(const AOld, ANew: TArray<string>): TAtlasWordChanges; static;
    /// <summary>Stellen aus ARanges in der Zeile ALine.</summary>
    class function OnLine(const ARanges: TAtlasWordRanges; ALine: Integer): TAtlasWordRanges; static;
  end;

implementation

uses
  System.SysUtils,
  System.Character,
  Atlas.Text.Diff;

type
  /// <summary>Wort, Leerraum, einzelnes Zeichen oder Zeilenwechsel eines Blocks.</summary>
  TWordToken = record
    Place: TAtlasWordRange;
    Text: string;
  end;

  /// <summary>Art eines Zeichens; aufeinanderfolgende Zeichen gleicher Art sind ein Token, sonstige stehen allein.
  /// </summary>
  TCharKind = (ckWord, ckSpace, ckOther);

const
  /// <summary>Token des Zeilenwechsels.</summary>
  cLineBreak = #10;

function KindOf(AChar: Char): TCharKind;
begin
  Result := ckOther;
  if AChar.IsLetterOrDigit or (AChar = '_') then
  begin
    Result := ckWord;
  end
  else if AChar.IsWhiteSpace then
  begin
    Result := ckSpace;
  end;
end;

/// <summary>Zeichen hinter dem Token, das in ALine bei AStart (0-basiert) beginnt.</summary>
function TokenStop(const ALine: string; AStart: Integer): Integer;
var
  mKind: TCharKind;
begin
  mKind := KindOf(ALine.Chars[AStart]);
  Result := AStart + 1;
  while (mKind <> ckOther) and (Result < Length(ALine)) and (KindOf(ALine.Chars[Result]) = mKind) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Zahl der Token von ALines samt Zeilenwechseln.</summary>
function CountTokens(const ALines: TArray<string>): Integer;
var
  mLine: string;
  mStart: Integer;
begin
  Result := Length(ALines);
  for mLine in ALines do
  begin
    mStart := 0;
    while mStart < Length(mLine) do
    begin
      mStart := TokenStop(mLine, mStart);
      Inc(Result);
    end;
  end;
end;

/// <summary>Zerlegt ALines; jede Zeile endet mit dem Token cLineBreak ohne Breite.</summary>
function Tokenize(const ALines: TArray<string>): TArray<TWordToken>;
var
  mLine, mStart, mCount: Integer;
begin
  Result := nil;
  SetLength(Result, CountTokens(ALines));
  mCount := 0;
  for mLine := 0 to High(ALines) do
  begin
    mStart := 0;
    while mStart < Length(ALines[mLine]) do
    begin
      Result[mCount].Place.Line := mLine;
      Result[mCount].Place.Start := mStart;
      Result[mCount].Place.Stop := TokenStop(ALines[mLine], mStart);
      Result[mCount].Text := Copy(ALines[mLine], mStart + 1, Result[mCount].Place.Stop - mStart);
      mStart := Result[mCount].Place.Stop;
      Inc(mCount);
    end;
    Result[mCount].Place.Line := mLine;
    Result[mCount].Place.Start := mStart;
    Result[mCount].Place.Stop := mStart;
    Result[mCount].Text := cLineBreak;
    Inc(mCount);
  end;
end;

function TextsOf(const ATokens: TArray<TWordToken>): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ATokens));
  for mIndex := 0 to High(ATokens) do
  begin
    Result[mIndex] := ATokens[mIndex].Text;
  end;
end;

/// <summary>Blieb außerhalb der geänderten Blöcke AHunks ein Wort aus ATokens (alter Stand) gleich?</summary>
function SharesWord(const ATokens: TArray<TWordToken>; const AHunks: TArray<TTextLineHunk>): Boolean;
var
  mIndex, mHunk: Integer;
begin
  Result := False;
  mHunk := 0;
  mIndex := 0;
  while not Result and (mIndex < Length(ATokens)) do
  begin
    if (mHunk <= High(AHunks)) and (mIndex >= AHunks[mHunk].OldStart) then
    begin
      mIndex := AHunks[mHunk].OldStart + AHunks[mHunk].OldCount;
      Inc(mHunk);
    end
    else
    begin
      Result := KindOf(ATokens[mIndex].Text.Chars[0]) = ckWord;
      Inc(mIndex);
    end;
  end;
end;

/// <summary>Hängt die Token AFrom bis vor ATill an ARanges an; was in derselben Zeile nur Leerraum von der letzten
/// Stelle trennt, gehört zu ihr.</summary>
procedure AddTokens(var ARanges: TAtlasWordRanges; const ALines: TArray<string>; const ATokens: TArray<TWordToken>;
  AFrom, ATill: Integer);
var
  mIndex, mLast: Integer;
  mPlace: TAtlasWordRange;
begin
  for mIndex := AFrom to ATill - 1 do
  begin
    mPlace := ATokens[mIndex].Place;
    mLast := High(ARanges);
    if mPlace.Stop = mPlace.Start then
    begin
      // Zeilenwechsel: nichts zu zeigen.
      Continue;
    end;
    if (mLast >= 0) and (ARanges[mLast].Line = mPlace.Line) and
      (Trim(Copy(ALines[mPlace.Line], ARanges[mLast].Stop + 1, mPlace.Start - ARanges[mLast].Stop)) = '') then
    begin
      ARanges[mLast].Stop := mPlace.Stop;
    end
    else
    begin
      ARanges := ARanges + [mPlace];
    end;
  end;
end;

/// <summary>Ist zwischen gleichem Anfang und Ende zu viel anders, um es im Hauptthread Wort für Wort zu
/// vergleichen?</summary>
function TooManyTokens(const AOld, ANew: TArray<string>): Boolean;
var
  mPrefix, mSuffix: Integer;
begin
  TTextDiff.CommonPrefixSuffix(AOld, ANew, mPrefix, mSuffix);
  Result := Int64(Length(AOld) - mPrefix - mSuffix + 1) * (Length(ANew) - mPrefix - mSuffix + 1) >
    TTextDiff.cMaxCells;
end;

{ TAtlasWordDiff }

class function TAtlasWordDiff.Compare(const AOld, ANew: TArray<string>): TAtlasWordChanges;
var
  mOld, mNew: TArray<TWordToken>;
  mOldTexts, mNewTexts: TArray<string>;
  mHunks: TArray<TTextLineHunk>;
  mHunk: TTextLineHunk;
begin
  Result := Default(TAtlasWordChanges);
  if (AOld = nil) or (ANew = nil) or (Length(AOld) > cMaxLines) or (Length(ANew) > cMaxLines) then
  begin
    Exit;
  end;
  mOld := Tokenize(AOld);
  mNew := Tokenize(ANew);
  mOldTexts := TextsOf(mOld);
  mNewTexts := TextsOf(mNew);
  if TooManyTokens(mOldTexts, mNewTexts) then
  begin
    Exit;
  end;
  mHunks := TTextDiff.Hunks(mOldTexts, mNewTexts);
  if not SharesWord(mOld, mHunks) then
  begin
    Exit;
  end;
  for mHunk in mHunks do
  begin
    AddTokens(Result.Old, AOld, mOld, mHunk.OldStart, mHunk.OldStart + mHunk.OldCount);
    AddTokens(Result.New, ANew, mNew, mHunk.NewStart, mHunk.NewStart + mHunk.NewCount);
  end;
end;

class function TAtlasWordDiff.OnLine(const ARanges: TAtlasWordRanges; ALine: Integer): TAtlasWordRanges;
var
  mRange: TAtlasWordRange;
begin
  Result := nil;
  for mRange in ARanges do
  begin
    if mRange.Line = ALine then
    begin
      Result := Result + [mRange];
    end;
  end;
end;

end.
