/// <summary>Tests des Aussehens der Personen (#2455) ohne Fenster: Initialen, Farbe, Bildpunkte des Kreises.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.AvatarLook.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Tests von TAtlasAvatarLook.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasAvatarLookTests = class
  private
    /// <summary>Alle Farben zu AColors: Initialen lesbar, Kreise untereinander und von der Fläche verschieden.
    /// </summary>
    procedure CheckColors(const AColors: TAtlasColors; const AWhat: string);
  public
    /// <summary>Initialen aus dem Anzeigenamen.</summary>
    [Test]
    [TestCase('Zwei Wörter', 'Anna Berger,AB')]
    [TestCase('Ein Wort', 'anna,AN')]
    [TestCase('Drei Wörter', 'Anna Lena Berger,AB')]
    [TestCase('Bindestrich und Punkt', 'anna-lena.berger,AB')]
    [TestCase('Unterstrich', 'max_muster,MM')]
    [TestCase('Klammer', 'Marco B. (mb),MB')]
    [TestCase('Nur Klammer', '(mb),MB')]
    [TestCase('Ein Buchstabe', 'x,X')]
    [TestCase('Zahl im Wort', 'x7y,XY')]
    [TestCase('Zahl als Wort', 'Anna 2 Berger 42,AB')]
    [TestCase('Apostroph', 'O''Brien,OB')]
    procedure InitialsFromName(const AName, AExpected: string);
    /// <summary>Umlaute und andere Schriften bleiben Buchstaben und werden groß.</summary>
    [Test]
    procedure InitialsKeepUmlauts;
    /// <summary>Ohne Anzeigenamen gilt der Anmeldename, bei einer E-Mail-Adresse der Teil davor.</summary>
    [Test]
    procedure InitialsFromLogin;
    /// <summary>Emoji vor dem Namen zählt nicht; ohne Buchstaben gilt das erste Zeichen ganz.</summary>
    [Test]
    procedure SymbolsStayWhole;
    /// <summary>Zerlegter Umlaut (Buchstabe und Zeichen darüber) bleibt zusammen.</summary>
    [Test]
    procedure CombiningMarksStayWithLetter;
    /// <summary>Ohne Namen „?“.</summary>
    [Test]
    procedure UnknownPersonHasQuestionMark;
    /// <summary>Farbe hängt nur am Anmeldenamen und bleibt über Versionen gleich.</summary>
    [Test]
    [TestCase('anna', 'anna,7')]
    [TestCase('m.muster', 'm.muster,2')]
    [TestCase('ben', 'ben,4')]
    [TestCase('clara', 'clara,0')]
    procedure ColorIsStable(const ALogin: string; AExpected: Integer);
    /// <summary>Groß-/Kleinschreibung und Anzeigename ändern die Farbe nicht; ohne Anmeldenamen zählt der Name.
    /// </summary>
    [Test]
    procedure ColorIgnoresCaseAndName;
    /// <summary>Immer im Bereich, auch ohne Farben.</summary>
    [Test]
    procedure ColorStaysInRange;
    /// <summary>Hell, dunkel und in einem Fenster mit eigenen Farben der IDE.</summary>
    [Test]
    procedure ColorsAreReadable;
  end;

  /// <summary>Tests von TAtlasAvatarPixels.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasAvatarPixelsTests = class
  public
    /// <summary>Mitte deckt ganz, Ecken gar nicht, der Rand dazwischen teilweise.</summary>
    [Test]
    [TestCase('16', '16')]
    [TestCase('21', '21')]
    [TestCase('48', '48')]
    procedure CoverageIsRoundAndSoft(ASize: Integer);
    /// <summary>Kreis: Farbe in der Mitte, am Rand mit Alpha verrechnet, außen durchsichtig.</summary>
    [Test]
    procedure DiscIsPremultiplied;
    /// <summary>Breites und hohes Bild: nur das mittlere Quadrat zählt.</summary>
    [Test]
    procedure PhotoTakesTheMiddleSquare;
    /// <summary>Verkleinern mittelt die Fläche, auch bei krummem Verhältnis.</summary>
    [Test]
    procedure PhotoAveragesTheArea;
    /// <summary>Kleines Bild wird vergrößert, ohne über den Rand zu lesen.</summary>
    [Test]
    procedure SmallPhotoIsEnlarged;
    /// <summary>Durchsichtiges bleibt durchsichtig.</summary>
    [Test]
    procedure PhotoKeepsTransparency;
    /// <summary>Zu wenige Bildpunkte oder keine Größe: leer.</summary>
    [Test]
    procedure WrongSizesAreEmpty;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Style.Color,
  Atlas.IDE.Tracker.Issues.Hosting.AvatarLook;

const
  /// <summary>Lesbarer Text nach WCAG (AA).</summary>
  cReadable = 4.5;
  cRed = Cardinal($FFFF0000);
  cGreen = Cardinal($FF00FF00);
  cBlack = Cardinal($FF000000);
  cWhite = Cardinal($FFFFFFFF);

/// <summary>Initialen zu Anmeldenamen und Anzeigenamen.</summary>
function InitialsOf(const ALogin, AName: string): string;
begin
  Result := TAtlasAvatarLook.Initials(TAtlasTrackerUser.Create(ALogin, AName));
end;

/// <summary>Farbe zu Anmeldenamen und Anzeigenamen.</summary>
function ColorOf(const ALogin, AName: string): Integer;
begin
  Result := TAtlasAvatarLook.ColorIndex(TAtlasTrackerUser.Create(ALogin, AName), TAtlasAvatarLook.cColorCount);
end;

/// <summary>ACount Bildpunkte APixel.</summary>
function Filled(APixel: Cardinal; ACount: Integer): TArray<Cardinal>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := APixel;
  end;
end;

{ TAtlasAvatarLookTests }

procedure TAtlasAvatarLookTests.InitialsFromName(const AName, AExpected: string);
begin
  Assert.AreEqual(AExpected, InitialsOf('zz', AName));
end;

procedure TAtlasAvatarLookTests.InitialsKeepUmlauts;
begin
  // Nicht als TestCase: Der Testlauf unter Linux gibt Zeichen außerhalb von ASCII in Attributen nicht weiter.
  Assert.AreEqual('ÖÄ', InitialsOf('', 'öner äschbach'));
  Assert.AreEqual('MÜ', InitialsOf('', 'müller'));
  Assert.AreEqual('ИП', InitialsOf('', 'иван петров'));
end;

procedure TAtlasAvatarLookTests.InitialsFromLogin;
begin
  Assert.AreEqual('AB', InitialsOf('anna.berger', ''));
  Assert.AreEqual('AB', InitialsOf('anna.berger@firma.example', '  '));
  Assert.AreEqual('OC', InitialsOf('octocat', ''));
  Assert.AreEqual('AN', InitialsOf('@anna', ''));
end;

procedure TAtlasAvatarLookTests.SymbolsStayWhole;
const
  cRocket = #$D83D#$DE80;
begin
  Assert.AreEqual('AB', InitialsOf('', cRocket + 'Anna Berger'));
  Assert.AreEqual('AN', InitialsOf('', cRocket + ' anna'));
  Assert.AreEqual('AB', InitialsOf('', 'Anna Berger ' + cRocket));
  Assert.AreEqual(cRocket, InitialsOf('', cRocket + cRocket));
  Assert.AreEqual('4', InitialsOf('', '4711'));
  Assert.AreEqual('.', InitialsOf('', '...'));
  // Halbes Paar am Ende: kein Zugriff über das Textende.
  Assert.AreEqual(#$D83D, InitialsOf('', #$D83D));
end;

procedure TAtlasAvatarLookTests.CombiningMarksStayWithLetter;
begin
  Assert.AreEqual('O'#$0308'A', InitialsOf('', 'o'#$0308'ner aydin'));
  Assert.AreEqual('MU'#$0308, InitialsOf('', 'mu'#$0308'ller'));
end;

procedure TAtlasAvatarLookTests.UnknownPersonHasQuestionMark;
begin
  Assert.AreEqual('?', InitialsOf('', ''));
  Assert.AreEqual('?', InitialsOf(' ', '  '));
end;

procedure TAtlasAvatarLookTests.ColorIsStable(const ALogin: string; AExpected: Integer);
begin
  Assert.AreEqual(AExpected, ColorOf(ALogin, ''));
end;

procedure TAtlasAvatarLookTests.ColorIgnoresCaseAndName;
begin
  Assert.AreEqual(ColorOf('anna', ''), ColorOf('ANNA', 'Anna Berger'));
  Assert.AreEqual(ColorOf('öner', ''), ColorOf('ÖNER', ''));
  Assert.AreEqual(ColorOf('', 'Clara'), ColorOf('clara', ''));
end;

procedure TAtlasAvatarLookTests.ColorStaysInRange;
var
  mIndex, mColor: Integer;
begin
  for mIndex := 0 to 200 do
  begin
    mColor := ColorOf('benutzer' + IntToStr(mIndex), '');
    Assert.IsTrue((mColor >= 0) and (mColor < TAtlasAvatarLook.cColorCount));
  end;
  Assert.AreEqual(0, TAtlasAvatarLook.ColorIndex(TAtlasTrackerUser.Create('anna', ''), 0));
  Assert.AreEqual(0, TAtlasAvatarLook.ColorIndex(TAtlasTrackerUser.Create('anna', ''), 1));
end;

procedure TAtlasAvatarLookTests.CheckColors(const AColors: TAtlasColors; const AWhat: string);
const
  // So weit liegen zwei Kreise mindestens auseinander (ΔE2000); Farben der Fläche noch deutlicher.
  cApart = 8;
  cFromSurface = 25;
var
  mIndex, mOther: Integer;
  mLook: TAtlasBadgeColors;
begin
  for mIndex := 0 to TAtlasAvatarLook.cColorCount - 1 do
  begin
    mLook := TAtlasAvatarLook.ColorsAt(mIndex, AColors);
    Assert.IsTrue(TAtlasColorMath.Contrast(mLook.Text, mLook.Background) >= cReadable,
      Format('%s, Farbe %d: Initialen', [AWhat, mIndex]));
    Assert.IsTrue(TAtlasColorMath.DeltaE2000(mLook.Background, AColors.Surface) >= cFromSurface,
      Format('%s, Farbe %d: Fläche', [AWhat, mIndex]));
    for mOther := 0 to mIndex - 1 do
    begin
      Assert.IsTrue(TAtlasColorMath.DeltaE2000(mLook.Background, TAtlasAvatarLook.ColorsAt(mOther,
        AColors).Background) >= cApart, Format('%s, Farben %d und %d', [AWhat, mIndex, mOther]));
    end;
  end;
end;

procedure TAtlasAvatarLookTests.ColorsAreReadable;
begin
  CheckColors(TAtlasColors.Light, 'hell');
  CheckColors(TAtlasColors.Dark, 'dunkel');
  CheckColors(TAtlasColors.ForWindow($00F0F0F0, $00000000), 'grau');
  CheckColors(TAtlasColors.ForWindow($00322F2D, $00FFFFFF), 'dunkelgrau');
end;

{ TAtlasAvatarPixelsTests }

procedure TAtlasAvatarPixelsTests.CoverageIsRoundAndSoft(ASize: Integer);
var
  mX, mY, mSoft: Integer;
  mCover: Byte;
begin
  Assert.AreEqual(255, Integer(TAtlasAvatarPixels.Coverage(ASize div 2, ASize div 2, ASize)));
  Assert.AreEqual(0, Integer(TAtlasAvatarPixels.Coverage(0, 0, ASize)));
  Assert.AreEqual(0, Integer(TAtlasAvatarPixels.Coverage(ASize - 1, ASize - 1, ASize)));
  mSoft := 0;
  for mY := 0 to ASize - 1 do
  begin
    for mX := 0 to ASize - 1 do
    begin
      mCover := TAtlasAvatarPixels.Coverage(mX, mY, ASize);
      Inc(mSoft, Ord((mCover > 0) and (mCover < 255)));
      Assert.AreEqual(Integer(mCover), Integer(TAtlasAvatarPixels.Coverage(ASize - 1 - mX, mY, ASize)), 'gespiegelt');
    end;
  end;
  Assert.IsTrue(mSoft > ASize, 'weicher Rand');
end;

procedure TAtlasAvatarPixelsTests.DiscIsPremultiplied;
var
  mPixels: TArray<Cardinal>;
  mPixel, mAlpha: Cardinal;
begin
  // $00BBGGRR: Rot 200, Grün 100, Blau 50.
  mPixels := TAtlasAvatarPixels.Disc(TAtlasColor($003264C8), 20);
  Assert.AreEqual(400, Integer(Length(mPixels)));
  Assert.AreEqual(Int64($FFC86432), Int64(mPixels[10 * 20 + 10]), 'Mitte');
  Assert.AreEqual(Int64(0), Int64(mPixels[0]), 'Ecke');
  for mPixel in mPixels do
  begin
    mAlpha := mPixel shr 24;
    Assert.IsTrue((((mPixel shr 16) and $FF) <= mAlpha) and (((mPixel shr 8) and $FF) <= mAlpha) and
      ((mPixel and $FF) <= mAlpha), 'vormultipliziert');
  end;
end;

procedure TAtlasAvatarPixelsTests.PhotoTakesTheMiddleSquare;
var
  mPixels: TArray<Cardinal>;
begin
  // Vier Spalten, zwei Zeilen: außen rot, innen grün.
  mPixels := TArray<Cardinal>.Create(cRed, cGreen, cGreen, cRed, cRed, cGreen, cGreen, cRed);
  mPixels := TAtlasAvatarPixels.Photo(mPixels, 4, 2, 10);
  Assert.AreEqual(100, Integer(Length(mPixels)));
  Assert.AreEqual(Int64(cGreen), Int64(mPixels[5 * 10 + 1]), 'links');
  Assert.AreEqual(Int64(cGreen), Int64(mPixels[5 * 10 + 8]), 'rechts');
  // Dasselbe hochkant: zwei Spalten, vier Zeilen.
  mPixels := TArray<Cardinal>.Create(cRed, cRed, cGreen, cGreen, cGreen, cGreen, cRed, cRed);
  mPixels := TAtlasAvatarPixels.Photo(mPixels, 2, 4, 10);
  Assert.AreEqual(Int64(cGreen), Int64(mPixels[1 * 10 + 5]), 'oben');
  Assert.AreEqual(Int64(cGreen), Int64(mPixels[8 * 10 + 5]), 'unten');
end;

procedure TAtlasAvatarPixelsTests.PhotoAveragesTheArea;
var
  mPixels, mPhoto: TArray<Cardinal>;
  mIndex: Integer;
  mGrey: Cardinal;
begin
  // Spalten abwechselnd schwarz und weiß; je zwei ergeben Mittelgrau.
  mPixels := Filled(cBlack, 40 * 40);
  for mIndex := 0 to High(mPixels) do
  begin
    if Odd(mIndex mod 40) then
    begin
      mPixels[mIndex] := cWhite;
    end;
  end;
  mPhoto := TAtlasAvatarPixels.Photo(mPixels, 40, 40, 20);
  mGrey := mPhoto[10 * 20 + 10] and $FF;
  Assert.IsTrue((mGrey >= 127) and (mGrey <= 128), 'halbe Größe');
  // 40 auf 16: je Bildpunkt zweieinhalb Spalten, also zwei oder drei Fünftel weiß.
  mPhoto := TAtlasAvatarPixels.Photo(mPixels, 40, 40, 16);
  for mIndex := 4 to 11 do
  begin
    mGrey := mPhoto[8 * 16 + mIndex] and $FF;
    Assert.IsTrue((mGrey >= 101) and (mGrey <= 154), 'krummes Verhältnis');
  end;
end;

procedure TAtlasAvatarPixelsTests.SmallPhotoIsEnlarged;
var
  mPhoto: TArray<Cardinal>;
  mSize: Integer;
begin
  for mSize := 3 to 64 do
  begin
    mPhoto := TAtlasAvatarPixels.Photo(Filled(cRed, 9), 3, 3, mSize);
    Assert.AreEqual(mSize * mSize, Integer(Length(mPhoto)));
    Assert.AreEqual(Int64(cRed), Int64(mPhoto[(mSize div 2) * mSize + mSize div 2]));
  end;
end;

procedure TAtlasAvatarPixelsTests.PhotoKeepsTransparency;
var
  mPhoto: TArray<Cardinal>;
begin
  mPhoto := TAtlasAvatarPixels.Photo(Filled(0, 16), 4, 4, 8);
  Assert.AreEqual(Int64(0), Int64(mPhoto[4 * 8 + 4]));
  mPhoto := TAtlasAvatarPixels.Photo(Filled($80400000, 16), 4, 4, 8);
  Assert.AreEqual(Int64($80400000), Int64(mPhoto[4 * 8 + 4]));
end;

procedure TAtlasAvatarPixelsTests.WrongSizesAreEmpty;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasAvatarPixels.Photo(Filled(cRed, 8), 3, 3, 8))), 'zu wenige');
  Assert.AreEqual(0, Integer(Length(TAtlasAvatarPixels.Photo(nil, 0, 0, 8))), 'kein Bild');
  Assert.AreEqual(0, Integer(Length(TAtlasAvatarPixels.Photo(Filled(cRed, 9), 3, 3, 0))), 'keine Größe');
  Assert.AreEqual(0, Integer(Length(TAtlasAvatarPixels.Disc(0, 0))), 'kein Kreis');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAvatarLookTests);
  TDUnitX.RegisterTestFixture(TAtlasAvatarPixelsTests);

end.
