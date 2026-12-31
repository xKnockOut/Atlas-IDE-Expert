/// <summary>Aussehen einer Person ohne Fenster (#2455): Initialen, Farbe und die Bildpunkte des runden
/// Ausschnitts.</summary>
/// <remarks>
/// Aussehen einer Person (#2455), ohne VCL und damit ohne Fenster prüfbar. Gezeichnet wird in
/// Atlas.IDE.Tracker.Issues.Hosting.Avatars.
/// - TAtlasAvatarLook: Initialen aus Anzeige- bzw. Anmeldenamen und eine von acht Farben, die an der Person hängt,
///   nicht an der Reihenfolge der Liste. Die Farben kommen aus TAtlasColors; die Initialen haben die Farbe der
///   Fläche, der Kreis wird so weit zum Text hin gemischt, bis sie lesbar sind (4,5 : 1).
/// - TAtlasAvatarPixels: rechnet auf Bildpunkten $AARRGGBB mit vormultipliziertem Alpha, zeilenweise von oben, wie
///   sie WIC liefert und AlphaBlend erwartet. Verkleinert wird über die Fläche jedes Zielpunkts samt Alpha (HALFTONE
///   übergeht den Alphakanal), der Rand des Kreises ist weich. So passt ein Bild auf jeden Untergrund.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.AvatarLook;

interface

uses
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Initialen und Farbe einer Person.</summary>
  TAtlasAvatarLook = class
  public const
    /// <summary>So viele Farben unterscheidet ColorsAt.</summary>
    cColorCount = 8;
  public
    /// <summary>Initialen zu AUser aus dem Anzeigenamen, sonst aus dem Anmeldenamen: erster und letzter Name („Anna
    /// Lena Berger“ → „AB“), bei einem Wort dessen erste zwei Buchstaben („anna“ → „AN“); ohne Buchstaben das erste
    /// Zeichen, ohne Namen „?“.</summary>
    class function Initials(const AUser: TAtlasTrackerUser): string; static;
    /// <summary>Farbe zu AUser, 0 bis ACount - 1: immer dieselbe zum selben Anmeldenamen, ohne Groß-/Kleinschreibung;
    /// ohne Anmeldenamen zählt der Anzeigename.</summary>
    class function ColorIndex(const AUser: TAtlasTrackerUser; ACount: Integer): Integer; static;
    /// <summary>Farbe des Kreises und der Initialen zu AIndex (0 bis cColorCount - 1).</summary>
    class function ColorsAt(AIndex: Integer; const AColors: TAtlasColors): TAtlasBadgeColors; static;
  end;

  /// <summary>Bildpunkte eines Kreises, $AARRGGBB mit vormultipliziertem Alpha.</summary>
  TAtlasAvatarPixels = class
  public
    /// <summary>Deckung des Kreises am Punkt AX, AY in einem Quadrat der Kantenlänge ASize: 0 außen, 255 innen, am
    /// Rand dazwischen.</summary>
    class function Coverage(AX, AY, ASize: Integer): Byte; static;
    /// <summary>Gefüllter Kreis in AColor; leer ohne Größe.</summary>
    class function Disc(AColor: TAtlasColor; ASize: Integer): TArray<Cardinal>; static;
    /// <summary>Mittleres Quadrat des Bildes APixels (AWidth × AHeight) auf die Kantenlänge ASize gebracht und rund
    /// ausgeschnitten; leer, wenn die Maße nicht passen.</summary>
    class function Photo(const APixels: TArray<Cardinal>; AWidth, AHeight, ASize: Integer): TArray<Cardinal>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Character,
  System.Math;

const
  cUnknownPerson = '?';
  /// <summary>Zeichen, die in Anzeige- und Anmeldenamen Wörter trennen.</summary>
  cSeparators: array[0..6] of Char = (' ', #9, '.', '_', '-', '+', ',');
  /// <summary>FNV-1a, 32 Bit.</summary>
  cFnvOffset = 2166136261;
  cFnvPrime = 16777619;
  cLow32 = $FFFFFFFF;
  cHalfBits = 16;
  /// <summary>Kontrast, ab dem kleiner Text lesbar ist (WCAG AA).</summary>
  cReadableContrast = 4.5;
  /// <summary>Schrittweite, in der die Farbe des Kreises zum Text hin gemischt wird.</summary>
  cMixStep = 0.05;
  /// <summary>Volle Deckung.</summary>
  cOpaque = 255;
  /// <summary>Kanäle eines Bildpunkts und Bits je Kanal.</summary>
  cChannels = 4;
  cChannelBits = 8;
  cChannelMask = $FF;
  /// <summary>Lage der Kanäle in $AARRGGBB.</summary>
  cAlphaShift = 24;
  cRedShift = 16;
  cGreenShift = 8;

type
  /// <summary>Quadrat im Bild, dessen Bildpunkte zu einem Zielpunkt zusammenfallen.</summary>
  TArea = record
    /// <summary>Linker Rand.</summary>
    Left: Double;
    /// <summary>Oberer Rand.</summary>
    Top: Double;
    /// <summary>Kantenlänge.</summary>
    Side: Double;
  end;

/// <summary>Zeichen von AText ab AIndex, das zusammengehört: Ersatzzeichenpaar, Buchstabe samt Zeichen darüber.
/// </summary>
function WholeAt(const AText: string; AIndex: Integer): string;
var
  mEnd: Integer;
begin
  mEnd := AIndex + 1;
  if AText[AIndex].IsHighSurrogate and (mEnd <= Length(AText)) and AText[mEnd].IsLowSurrogate then
  begin
    Inc(mEnd);
  end;
  while (mEnd <= Length(AText)) and
    (AText[mEnd].GetUnicodeCategory in [TUnicodeCategory.ucNonSpacingMark, TUnicodeCategory.ucCombiningMark]) do
  begin
    Inc(mEnd);
  end;
  Result := Copy(AText, AIndex, mEnd - AIndex);
end;

/// <summary>Die ersten AMax Buchstaben von AWord, groß; '' ohne Buchstaben.</summary>
function LettersOf(const AWord: string; AMax: Integer): string;
var
  mIndex, mCount: Integer;
  mWhole: string;
begin
  Result := '';
  mIndex := 1;
  mCount := 0;
  while (mIndex <= Length(AWord)) and (mCount < AMax) do
  begin
    mWhole := WholeAt(AWord, mIndex);
    if AWord[mIndex].IsLetter then
    begin
      Result := Result + AWord[mIndex].ToUpper + Copy(mWhole, 2, MaxInt);
      Inc(mCount);
    end;
    Inc(mIndex, Length(mWhole));
  end;
end;

/// <summary>AText bis vor AMark, wenn davor etwas steht.</summary>
function Before(const AText, AMark: string): string;
begin
  Result := AText;
  if Pos(AMark, AText) > 1 then
  begin
    Result := Trim(Copy(AText, 1, Pos(AMark, AText) - 1));
  end;
end;

/// <summary>Wörter von AText, die einen Buchstaben enthalten.</summary>
function WordsOf(const AText: string): TArray<string>;
var
  mWord: string;
begin
  Result := nil;
  for mWord in AText.Split(cSeparators) do
  begin
    if LettersOf(mWord, 1) <> '' then
    begin
      Result := Result + [mWord];
    end;
  end;
end;

/// <summary>Anzeigename von AUser, sonst Anmeldename; ohne Leerraum am Rand.</summary>
function NameOf(const AUser: TAtlasTrackerUser): string;
begin
  Result := Trim(AUser.Name);
  if Result = '' then
  begin
    Result := Trim(AUser.Login);
  end;
end;

{ TAtlasAvatarLook }

class function TAtlasAvatarLook.Initials(const AUser: TAtlasTrackerUser): string;
var
  mName: string;
  mWords: TArray<string>;
begin
  mName := NameOf(AUser);
  if mName = '' then
  begin
    Exit(cUnknownPerson);
  end;
  // „Marco B. (mb)“ und „anna.berger@firma.example“: nur der Name davor.
  mWords := WordsOf(Before(Before(mName, '('), '@'));
  case Length(mWords) of
    0:
      Result := WholeAt(mName, 1);
    1:
      Result := LettersOf(mWords[0], 2);
  else
    Result := LettersOf(mWords[0], 1) + LettersOf(mWords[High(mWords)], 1);
  end;
end;

class function TAtlasAvatarLook.ColorIndex(const AUser: TAtlasTrackerUser; ACount: Integer): Integer;
var
  mChar: Char;
  mKey: string;
  mHash: Cardinal;
begin
  Result := 0;
  if ACount <= 0 then
  begin
    Exit;
  end;
  mKey := Trim(AUser.Login);
  if mKey = '' then
  begin
    mKey := NameOf(AUser);
  end;
  // In 64 Bit gerechnet und auf 32 gekürzt: kein Überlauf, auf jeder Plattform dasselbe.
  mHash := cFnvOffset;
  for mChar in mKey do
  begin
    mHash := mHash xor Ord(mChar.ToLower);
    mHash := Cardinal((UInt64(mHash) * cFnvPrime) and cLow32);
  end;
  // Die unteren Bits hängen nur an den unteren Bits der Zeichen: die oberen dazunehmen.
  mHash := mHash xor (mHash shr cHalfBits);
  Result := Integer(mHash mod Cardinal(ACount));
end;

/// <summary>Grundfarbe AIndex: die sechs Farben der Platzhalter (blau, orange, grün, violett, türkis, gelb), Rot und
/// Grau.</summary>
function BaseColor(AIndex: Integer; const AColors: TAtlasColors): TAtlasColor;
begin
  if AIndex <= High(AColors.Placeholders) then
  begin
    Result := AColors.Placeholders[Max(AIndex, Low(AColors.Placeholders))];
  end
  else if AIndex = High(AColors.Placeholders) + 1 then
  begin
    Result := AColors.Error;
  end
  else
  begin
    Result := AColors.Muted;
  end;
end;

class function TAtlasAvatarLook.ColorsAt(AIndex: Integer; const AColors: TAtlasColors): TAtlasBadgeColors;
var
  mBase, mBack: TAtlasColor;
  mShare: Double;
begin
  mBase := BaseColor(AIndex, AColors);
  mBack := mBase;
  mShare := 1;
  while (mShare > cMixStep) and (TAtlasColorMath.Contrast(AColors.Surface, mBack) < cReadableContrast) do
  begin
    mShare := mShare - cMixStep;
    mBack := TAtlasColorMath.Mix(mBase, AColors.Text, mShare);
  end;
  Result.Text := AColors.Surface;
  Result.Background := mBack;
end;

/// <summary>Überdeckung des Bildpunkts AIndex mit der Strecke von AFrom, ALength lang.</summary>
function Overlap(AIndex: Integer; AFrom, ALength: Double): Double;
var
  mLow, mHigh: Double;
begin
  mLow := AIndex;
  mHigh := AIndex + 1;
  if AFrom > mLow then
  begin
    mLow := AFrom;
  end;
  if AFrom + ALength < mHigh then
  begin
    mHigh := AFrom + ALength;
  end;
  Result := 0;
  if mHigh > mLow then
  begin
    Result := mHigh - mLow;
  end;
end;

/// <summary>Mittel der Bildpunkte in AArea, mit AAlpha (0 bis 255) verrechnet. AWidth: Breite des Bildes.</summary>
function Average(const APixels: TArray<Cardinal>; AWidth: Integer; const AArea: TArea; AAlpha: Byte): Cardinal;
var
  mX, mY, mRight, mBottom, mChannel: Integer;
  mWeight, mTotal: Double;
  mPixel: Cardinal;
  mSums: array[0..cChannels - 1] of Double;
begin
  Result := 0;
  mTotal := 0;
  FillChar(mSums, SizeOf(mSums), 0);
  // Rundet Ceil am letzten Zielpunkt einen Bildpunkt zu weit, hält Min den Zugriff im Bild.
  mRight := Min(Ceil(AArea.Left + AArea.Side), AWidth);
  mBottom := Min(Ceil(AArea.Top + AArea.Side), Integer(Length(APixels)) div AWidth);
  for mY := Floor(AArea.Top) to mBottom - 1 do
  begin
    for mX := Floor(AArea.Left) to mRight - 1 do
    begin
      mWeight := Overlap(mX, AArea.Left, AArea.Side) * Overlap(mY, AArea.Top, AArea.Side);
      mTotal := mTotal + mWeight;
      mPixel := APixels[mY * AWidth + mX];
      for mChannel := 0 to cChannels - 1 do
      begin
        mSums[mChannel] := mSums[mChannel] + mWeight * ((mPixel shr (mChannel * cChannelBits)) and cChannelMask);
      end;
    end;
  end;
  if mTotal <= 0 then
  begin
    Exit;
  end;
  for mChannel := 0 to cChannels - 1 do
  begin
    Result := Result or (Cardinal(Round(mSums[mChannel] / mTotal * AAlpha / cOpaque)) shl (mChannel * cChannelBits));
  end;
end;

{ TAtlasAvatarPixels }

class function TAtlasAvatarPixels.Coverage(AX, AY, ASize: Integer): Byte;
const
  // Vom Rand eines Bildpunkts bis zu seiner Mitte.
  cHalf = 0.5;
var
  mX, mY, mInside: Double;
begin
  mX := AX + cHalf - ASize / 2;
  mY := AY + cHalf - ASize / 2;
  // Abstand der Mitte des Bildpunkts vom Rand; über einen Bildpunkt geht die Deckung von 0 auf 1.
  mInside := ASize / 2 - Sqrt(mX * mX + mY * mY) + cHalf;
  Result := 0;
  if mInside >= 1 then
  begin
    Result := cOpaque;
  end
  else if mInside > 0 then
  begin
    Result := Round(mInside * cOpaque);
  end;
end;

class function TAtlasAvatarPixels.Disc(AColor: TAtlasColor; ASize: Integer): TArray<Cardinal>;
var
  mX, mY: Integer;
  mCover: Cardinal;
begin
  Result := nil;
  if ASize <= 0 then
  begin
    Exit;
  end;
  SetLength(Result, ASize * ASize);
  for mY := 0 to ASize - 1 do
  begin
    for mX := 0 to ASize - 1 do
    begin
      mCover := Coverage(mX, mY, ASize);
      Result[mY * ASize + mX] := (mCover shl cAlphaShift) or
        ((TAtlasColorMath.Red(AColor) * mCover div cOpaque) shl cRedShift) or
        ((TAtlasColorMath.Green(AColor) * mCover div cOpaque) shl cGreenShift) or
        (TAtlasColorMath.Blue(AColor) * mCover div cOpaque);
    end;
  end;
end;

class function TAtlasAvatarPixels.Photo(const APixels: TArray<Cardinal>; AWidth, AHeight, ASize: Integer):
  TArray<Cardinal>;
var
  mX, mY, mSide: Integer;
  mArea: TArea;
begin
  Result := nil;
  mSide := Min(AWidth, AHeight);
  if (ASize <= 0) or (mSide <= 0) or (Int64(AWidth) * AHeight <> Length(APixels)) then
  begin
    Exit;
  end;
  SetLength(Result, ASize * ASize);
  mArea.Side := mSide / ASize;
  for mY := 0 to ASize - 1 do
  begin
    mArea.Top := (AHeight - mSide) div 2 + mY * mArea.Side;
    for mX := 0 to ASize - 1 do
    begin
      mArea.Left := (AWidth - mSide) div 2 + mX * mArea.Side;
      Result[mY * ASize + mX] := Average(APixels, AWidth, mArea, Coverage(mX, mY, ASize));
    end;
  end;
end;

end.
