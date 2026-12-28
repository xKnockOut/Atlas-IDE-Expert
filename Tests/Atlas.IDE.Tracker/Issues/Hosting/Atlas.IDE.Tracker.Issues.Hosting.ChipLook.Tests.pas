/// <summary>Tests der kleinen Schilder im Fenster „Atlas-Issue“ (#2457) ohne Fenster: Umbruch, Treffer, Reihenfolge
/// der Tasten und Farben.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.ChipLook.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Hosting.ChipLook;

type
  /// <summary>Tests der Anordnung.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueChipFlowTests = class
  public
    /// <summary>Nebeneinander, solange Platz ist; genau passend zählt noch.</summary>
    [Test]
    procedure WrapsAtTheEdge;
    /// <summary>Ein Schild, das breiter ist als die Fläche, wird so breit wie sie und steht allein.</summary>
    [Test]
    procedure TooWideFillsTheRow;
    /// <summary>Ohne Breite (Fenster noch nicht ausgerichtet) steht jedes in seiner Zeile.</summary>
    [Test]
    procedure WithoutRoomOnePerRow;
    /// <summary>Treffer nur im Schild, nicht im Abstand.</summary>
    [Test]
    procedure IndexAtHitsOnlyChips;
  end;

  /// <summary>Tests von Reihenfolge und Farben.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueChipLookTests = class
  private
    /// <summary>Hervorgehobenes Schild auf AColors: Rand im Akzent, Füllung abgesetzt, Schrift lesbar.</summary>
    procedure CheckActive(const AName: string; const AColors: TAtlasColors);
  public
    /// <summary>Pfeiltasten überspringen, was nicht anklickbar ist, und bleiben am Ende stehen.</summary>
    [Test]
    procedure NextSkipsPlainChips;
    /// <summary>Gewählt bleibt, was anklickbar ist; sonst das nächste dahinter, dann davor.</summary>
    [Test]
    procedure NearestFindsClickable;
    /// <summary>Gewöhnliches Schild: abgesetzte Fläche, Linie, normale Schrift.</summary>
    [Test]
    procedure PlainColors;
    /// <summary>Hervorgehoben hell und dunkel, auch auf einer Karte und auf der Fensterfarbe der IDE.</summary>
    [Test]
    procedure ActiveColorsAreReadable;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Style.Color;

const
  /// <summary>Kontrast, ab dem kleine Schrift lesbar ist.</summary>
  cReadable = 4.5;

/// <summary>Kanten von ARects: links, oben, rechts, unten; je Fläche durch „ | “ getrennt.</summary>
function RectsText(const ARects: TArray<TRect>): string;
var
  mRect: TRect;
begin
  Result := '';
  for mRect in ARects do
  begin
    if Result <> '' then
    begin
      Result := Result + ' | ';
    end;
    Result := Result + Format('%d,%d,%d,%d', [mRect.Left, mRect.Top, mRect.Right, mRect.Bottom]);
  end;
end;

/// <summary>Schilder, anklickbar wo APattern ein „x“ hat.</summary>
function Chips(const APattern: string): TArray<TAtlasIssueChip>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(APattern));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := Default(TAtlasIssueChip);
    Result[mIndex].Clickable := APattern[mIndex + 1] = 'x';
  end;
end;

{ TAtlasIssueChipFlowTests }

procedure TAtlasIssueChipFlowTests.WrapsAtTheEdge;
begin
  Assert.AreEqual('0,0,50,17 | 54,0,114,17 | 0,21,40,38',
    RectsText(TAtlasIssueChipFlow.Rects(TArray<Integer>.Create(50, 60, 40), 120, 17, 4)));
  Assert.AreEqual('0,0,50,17 | 54,0,114,17',
    RectsText(TAtlasIssueChipFlow.Rects(TArray<Integer>.Create(50, 60), 114, 17, 4)), 'genau passend');
  Assert.AreEqual('0,0,50,17 | 0,21,60,38',
    RectsText(TAtlasIssueChipFlow.Rects(TArray<Integer>.Create(50, 60), 113, 17, 4)), 'ein Pixel zu schmal');
  Assert.AreEqual('', RectsText(TAtlasIssueChipFlow.Rects(nil, 120, 17, 4)));
end;

procedure TAtlasIssueChipFlowTests.TooWideFillsTheRow;
begin
  Assert.AreEqual('0,0,30,10 | 0,12,80,22 | 0,24,20,34',
    RectsText(TAtlasIssueChipFlow.Rects(TArray<Integer>.Create(30, 200, 20), 80, 10, 2)));
end;

procedure TAtlasIssueChipFlowTests.WithoutRoomOnePerRow;
begin
  Assert.AreEqual('0,0,30,10 | 0,12,20,22',
    RectsText(TAtlasIssueChipFlow.Rects(TArray<Integer>.Create(30, 20), 0, 10, 2)));
end;

procedure TAtlasIssueChipFlowTests.IndexAtHitsOnlyChips;
var
  mRects: TArray<TRect>;
begin
  mRects := TAtlasIssueChipFlow.Rects(TArray<Integer>.Create(50, 60), 120, 17, 4);
  Assert.AreEqual(0, TAtlasIssueChipFlow.IndexAt(mRects, TPoint.Create(0, 0)));
  Assert.AreEqual(1, TAtlasIssueChipFlow.IndexAt(mRects, TPoint.Create(113, 16)));
  Assert.AreEqual(-1, TAtlasIssueChipFlow.IndexAt(mRects, TPoint.Create(52, 5)), 'Abstand');
  Assert.AreEqual(-1, TAtlasIssueChipFlow.IndexAt(mRects, TPoint.Create(60, 17)), 'darunter');
  Assert.AreEqual(-1, TAtlasIssueChipFlow.IndexAt(nil, TPoint.Create(0, 0)));
end;

{ TAtlasIssueChipLookTests }

procedure TAtlasIssueChipLookTests.NextSkipsPlainChips;
var
  mChips: TArray<TAtlasIssueChip>;
begin
  mChips := Chips('-xx-x-');
  Assert.AreEqual(2, TAtlasIssueChipLook.Next(mChips, 1, 1));
  Assert.AreEqual(4, TAtlasIssueChipLook.Next(mChips, 2, 1), 'übersprungen');
  Assert.AreEqual(4, TAtlasIssueChipLook.Next(mChips, 4, 1), 'Ende');
  Assert.AreEqual(2, TAtlasIssueChipLook.Next(mChips, 4, -1));
  Assert.AreEqual(1, TAtlasIssueChipLook.Next(mChips, 1, -1), 'Anfang');
end;

procedure TAtlasIssueChipLookTests.NearestFindsClickable;
var
  mChips: TArray<TAtlasIssueChip>;
begin
  mChips := Chips('-xx-x-');
  Assert.AreEqual(1, TAtlasIssueChipLook.Nearest(mChips, -1), 'noch keins gewählt');
  Assert.AreEqual(2, TAtlasIssueChipLook.Nearest(mChips, 2));
  Assert.AreEqual(4, TAtlasIssueChipLook.Nearest(mChips, 3), 'dahinter');
  Assert.AreEqual(4, TAtlasIssueChipLook.Nearest(mChips, 9), 'weniger Schilder als vorher');
  Assert.AreEqual(-1, TAtlasIssueChipLook.Nearest(Chips('---'), 1));
  Assert.AreEqual(-1, TAtlasIssueChipLook.Nearest(nil, 0));
end;

procedure TAtlasIssueChipLookTests.PlainColors;
var
  mColors: TAtlasColors;
  mLook: TAtlasIssueChipColors;
begin
  mColors := TAtlasColors.Dark;
  mLook := TAtlasIssueChipLook.ColorsOf(False, mColors);
  Assert.AreEqual(TAtlasColorMath.ToHex(mColors.Gutter), TAtlasColorMath.ToHex(mLook.Fill));
  Assert.AreEqual(TAtlasColorMath.ToHex(mColors.Line), TAtlasColorMath.ToHex(mLook.Border));
  Assert.AreEqual(TAtlasColorMath.ToHex(mColors.Text), TAtlasColorMath.ToHex(mLook.Text));
end;

procedure TAtlasIssueChipLookTests.CheckActive(const AName: string; const AColors: TAtlasColors);
var
  mLook: TAtlasIssueChipColors;
begin
  mLook := TAtlasIssueChipLook.ColorsOf(True, AColors);
  Assert.AreEqual(TAtlasColorMath.ToHex(AColors.Accent), TAtlasColorMath.ToHex(mLook.Border), AName);
  Assert.AreNotEqual(TAtlasColorMath.ToHex(AColors.Surface), TAtlasColorMath.ToHex(mLook.Fill), AName);
  Assert.IsTrue(TAtlasColorMath.Contrast(mLook.Fill, AColors.Surface) < 1.5, AName + ': dezent');
  Assert.IsTrue(TAtlasColorMath.Contrast(mLook.Text, mLook.Fill) >= cReadable, AName + ': lesbar');
  Assert.AreNotEqual(TAtlasColorMath.ToHex(AColors.Text), TAtlasColorMath.ToHex(mLook.Text), AName);
end;

procedure TAtlasIssueChipLookTests.ActiveColorsAreReadable;
var
  mColors: TAtlasColors;
begin
  CheckActive('hell', TAtlasColors.Light);
  CheckActive('dunkel', TAtlasColors.Dark);
  mColors := TAtlasColors.ForWindow(TAtlasColorMath.FromHex('#2D2D30'), TAtlasColorMath.FromHex('#F0F0F0'));
  CheckActive('Fenster der IDE', mColors);
  // Karte eines Kommentars: Fläche leicht zum Text hin.
  mColors.Surface := TAtlasColorMath.Mix(mColors.Text, mColors.Surface, 0.04);
  CheckActive('Karte', mColors);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueChipFlowTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueChipLookTests);

end.
