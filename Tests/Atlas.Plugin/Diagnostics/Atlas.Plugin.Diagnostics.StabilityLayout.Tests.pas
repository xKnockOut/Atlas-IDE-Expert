/// <summary>Tests für Atlas.Plugin.Diagnostics.StabilityLayout (#4016): Höhen des Reiters „Stabilität“ bei viel und
/// wenig Platz und die Lage der Tagesbalken.</summary>
unit Atlas.Plugin.Diagnostics.StabilityLayout.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.Plugin')]
  TAtlasStabilityLayoutTests = class
  public
    [Test]
    procedure EventsTakeTheRestOfATallWindow;
    [Test]
    procedure DraggedHeightIsKept;
    [Test]
    procedure EventsShrinkBeforeTheBars;
    [Test]
    procedure BarsShrinkToTheirMinimum;
    [Test]
    procedure BelowTheMinimumBothKeepTheirMinimum;
    [Test]
    procedure UpperPartKeepsItsMinimum;
    [Test]
    procedure HighResolutionScalesTheLimits;
    [Test]
    procedure ManyVersionsLeaveRoomForEvents;
    [Test]
    procedure BodyFillsTheFreeSpace;
    [Test]
    procedure BodyKeepsItsMinimumBesideTheScrollBars;
    [Test]
    procedure BodyGrowsWithTheFixedRows;
    [Test]
    procedure ColumnsFillTheWidthWithoutGaps;
    [Test]
    procedure DayAtInvertsTheColumns;
    [Test]
    procedure SegmentsStackFromTheBottom;
    [Test]
    procedure SmallCountsStayVisible;
    /// <summary>Ein niedriger Balken mit vielen Arten: Der Ausgleich geht von den höchsten Stücken ab, keins fällt
    /// unter die Mindesthöhe.</summary>
    [Test]
    procedure LowBarKeepsEverySegment;
    /// <summary>Beginnt das Buch erst im Zeitraum, steht die erste Version am ersten Tag mit Ereignis.</summary>
    [Test]
    procedure FirstVersionIsNamedAtItsFirstDay;
    [Test]
    procedure HighestIsAtLeastOne;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Text.Stability.Contract,
  Atlas.Plugin.Diagnostics.StabilityLayout;

const
  cPpi = 96;
  cFixed = 160;
  cSplitter = 4;

/// <summary>Platz AHeight mit den festen Zeilen des Tests, Wunschhöhe AVersions und gezogener Höhe AEvents.</summary>
function Space(AHeight, AVersions, AEvents: Integer): TAtlasStabilitySpace;
begin
  Result := Default(TAtlasStabilitySpace);
  Result.Height := AHeight;
  Result.Fixed := cFixed;
  Result.Splitter := cSplitter;
  Result.Versions := AVersions;
  Result.Events := AEvents;
end;

/// <summary>Zahl je Art: Abstürze, Hänger, Abschaltungen.</summary>
function Counts(ACrashes, AHangs, ATrips: Integer): TStabilityCounts;
begin
  Result := Default(TStabilityCounts);
  Result[TStabilityKind.Crash] := ACrashes;
  Result[TStabilityKind.Hang] := AHangs;
  Result[TStabilityKind.Trip] := ATrips;
end;

{ TAtlasStabilityLayoutTests }

procedure TAtlasStabilityLayoutTests.EventsTakeTheRestOfATallWindow;
var
  mHeights: TAtlasStabilityHeights;
begin
  mHeights := TAtlasStabilityLayout.Split(Space(800, 80, 0), cPpi);
  Assert.AreEqual(110, mHeights.Bars);
  Assert.AreEqual(800 - cSplitter - cFixed - 110 - 80, mHeights.Events);
end;

procedure TAtlasStabilityLayoutTests.DraggedHeightIsKept;
var
  mHeights: TAtlasStabilityHeights;
begin
  mHeights := TAtlasStabilityLayout.Split(Space(800, 80, 150), cPpi);
  Assert.AreEqual(110, mHeights.Bars);
  Assert.AreEqual(150, mHeights.Events);
end;

procedure TAtlasStabilityLayoutTests.EventsShrinkBeforeTheBars;
var
  mHeights: TAtlasStabilityHeights;
begin
  // 160 + 110 + 60 + 4 oben und Teiler: Für die Ereignisse bleiben 66.
  mHeights := TAtlasStabilityLayout.Split(Space(400, 80, 150), cPpi);
  Assert.AreEqual(110, mHeights.Bars);
  Assert.AreEqual(66, mHeights.Events);
end;

procedure TAtlasStabilityLayoutTests.BarsShrinkToTheirMinimum;
var
  mHeights: TAtlasStabilityHeights;
begin
  mHeights := TAtlasStabilityLayout.Split(Space(380, 80, 150), cPpi);
  Assert.AreEqual(60, mHeights.Events);
  Assert.AreEqual(380 - cSplitter - 60 - cFixed - 60, mHeights.Bars);
end;

procedure TAtlasStabilityLayoutTests.BelowTheMinimumBothKeepTheirMinimum;
var
  mHeights: TAtlasStabilityHeights;
begin
  mHeights := TAtlasStabilityLayout.Split(Space(200, 80, 150), cPpi);
  Assert.AreEqual(60, mHeights.Events);
  Assert.AreEqual(70, mHeights.Bars);
  mHeights := TAtlasStabilityLayout.Split(Space(0, 0, 0), cPpi);
  Assert.AreEqual(60, mHeights.Events, 'ohne Platz');
  Assert.AreEqual(70, mHeights.Bars, 'ohne Platz');
end;

procedure TAtlasStabilityLayoutTests.UpperPartKeepsItsMinimum;
var
  mSpace: TAtlasStabilitySpace;
begin
  // Ganz hochgezogener Teiler: Oben bleiben die festen Zeilen, der Balken und die Mindesthöhe der Tabelle.
  mSpace := Space(600, 80, 5000);
  Assert.AreEqual(600 - cSplitter - cFixed - 110 - 60, TAtlasStabilityLayout.Split(mSpace, cPpi).Events);
end;

procedure TAtlasStabilityLayoutTests.HighResolutionScalesTheLimits;
var
  mHeights: TAtlasStabilityHeights;
begin
  mHeights := TAtlasStabilityLayout.Split(Space(0, 0, 0), 2 * cPpi);
  Assert.AreEqual(120, mHeights.Events);
  Assert.AreEqual(140, mHeights.Bars);
end;

procedure TAtlasStabilityLayoutTests.ManyVersionsLeaveRoomForEvents;
var
  mHeights: TAtlasStabilityHeights;
begin
  // Dreißig Versionen: Die Tabelle rollt, statt die Ereignisse zu verdrängen.
  mHeights := TAtlasStabilityLayout.Split(Space(800, 620, 0), cPpi);
  Assert.AreEqual(800 - cSplitter - cFixed - 110 - 160, mHeights.Events);
end;

procedure TAtlasStabilityLayoutTests.BodyFillsTheFreeSpace;
var
  mSize: TSize;
begin
  mSize := TAtlasStabilityLayout.Body(640, 500, 17, 0, cPpi);
  Assert.AreEqual(640, Integer(mSize.cx));
  Assert.AreEqual(500, Integer(mSize.cy));
  mSize := TAtlasStabilityLayout.Body(TAtlasStabilityLayout.cMinWidth, TAtlasStabilityLayout.cMinHeight, 17, 0, cPpi);
  Assert.AreEqual(TAtlasStabilityLayout.cMinWidth, Integer(mSize.cx), 'Mindestbreite ohne Rollbalken');
  Assert.AreEqual(TAtlasStabilityLayout.cMinHeight, Integer(mSize.cy), 'Mindesthöhe ohne Rollbalken');
end;

procedure TAtlasStabilityLayoutTests.BodyKeepsItsMinimumBesideTheScrollBars;
var
  mSize: TSize;
begin
  mSize := TAtlasStabilityLayout.Body(640, 200, 17, 0, cPpi);
  Assert.AreEqual(623, Integer(mSize.cx), 'neben dem senkrechten Rollbalken');
  Assert.AreEqual(TAtlasStabilityLayout.cMinHeight, Integer(mSize.cy));
  mSize := TAtlasStabilityLayout.Body(200, 500, 17, 0, cPpi);
  Assert.AreEqual(TAtlasStabilityLayout.cMinWidth, Integer(mSize.cx));
  Assert.AreEqual(483, Integer(mSize.cy), 'über dem waagerechten Rollbalken');
  mSize := TAtlasStabilityLayout.Body(310, 200, 17, 0, cPpi);
  Assert.AreEqual(TAtlasStabilityLayout.cMinWidth, Integer(mSize.cx), 'der senkrechte Rollbalken macht zu schmal');
  mSize := TAtlasStabilityLayout.Body(200, 390, 17, 0, cPpi);
  Assert.AreEqual(TAtlasStabilityLayout.cMinHeight, Integer(mSize.cy), 'der waagerechte Rollbalken macht zu niedrig');
  mSize := TAtlasStabilityLayout.Body(640, 500, 34, 0, 192);
  Assert.AreEqual(606, Integer(mSize.cx), 'bei 200 % reicht die Höhe nicht');
  Assert.AreEqual(2 * TAtlasStabilityLayout.cMinHeight, Integer(mSize.cy));
end;

procedure TAtlasStabilityLayoutTests.BodyGrowsWithTheFixedRows;
var
  mHeights: TAtlasStabilityHeights;
  mNeeded: Integer;
  mSpace: TAtlasStabilitySpace;
begin
  // Umgebrochene Zeilen: Mit 380 Pixeln bliebe der Tabelle je Version zu wenig.
  mSpace := Space(TAtlasStabilityLayout.cMinHeight, 60, 0);
  mSpace.Fixed := 220;
  mNeeded := TAtlasStabilityLayout.Needed(mSpace, cPpi);
  Assert.AreEqual(220 + cSplitter + 70 + 60 + 60, mNeeded);
  mSpace.Height := Integer(TAtlasStabilityLayout.Body(300, 380, 17, mNeeded, cPpi).cy);
  Assert.AreEqual(mNeeded, mSpace.Height);
  mHeights := TAtlasStabilityLayout.Split(mSpace, cPpi);
  Assert.AreEqual(TAtlasStabilityLayout.cMinVersions,
    mSpace.Height - 220 - cSplitter - mHeights.Bars - mHeights.Events);
end;

procedure TAtlasStabilityLayoutTests.ColumnsFillTheWidthWithoutGaps;
var
  mIndex, mRight: Integer;
  mSpan: TPoint;
begin
  mRight := 0;
  for mIndex := 0 to 29 do
  begin
    mSpan := TAtlasStabilityBarMath.Column(mIndex, 30, 328);
    Assert.AreEqual(mRight, mSpan.X, 'Spalte ' + IntToStr(mIndex));
    mRight := mSpan.Y;
  end;
  Assert.AreEqual(328, mRight);
end;

procedure TAtlasStabilityLayoutTests.DayAtInvertsTheColumns;
var
  mIndex: Integer;
  mSpan: TPoint;
begin
  for mIndex := 0 to 89 do
  begin
    mSpan := TAtlasStabilityBarMath.Column(mIndex, 90, 328);
    Assert.AreEqual(mIndex, TAtlasStabilityBarMath.DayAt(mSpan.X, 90, 328));
    Assert.AreEqual(mIndex, TAtlasStabilityBarMath.DayAt(mSpan.Y - 1, 90, 328));
  end;
  Assert.AreEqual(-1, TAtlasStabilityBarMath.DayAt(-1, 90, 328));
  Assert.AreEqual(-1, TAtlasStabilityBarMath.DayAt(328, 90, 328));
  Assert.AreEqual(-1, TAtlasStabilityBarMath.DayAt(5, 0, 328), 'ohne Tage');
end;

procedure TAtlasStabilityLayoutTests.SegmentsStackFromTheBottom;
var
  mSegments: TArray<TAtlasStabilitySegment>;
begin
  mSegments := TAtlasStabilityBarMath.Segments(Counts(1, 3, 0), 8, 10, 90, 2);
  Assert.AreEqual(2, Integer(Length(mSegments)), 'Arten ohne Ereignis fehlen');
  Assert.IsTrue(mSegments[0].Kind = TStabilityKind.Crash);
  Assert.AreEqual(90, mSegments[0].Bottom);
  Assert.AreEqual(80, mSegments[0].Top);
  Assert.IsTrue(mSegments[1].Kind = TStabilityKind.Hang);
  Assert.AreEqual(80, mSegments[1].Bottom);
  Assert.AreEqual(50, mSegments[1].Top);
end;

procedure TAtlasStabilityLayoutTests.SmallCountsStayVisible;
var
  mSegments: TArray<TAtlasStabilitySegment>;
begin
  // Ein Absturz neben 400 Hängern wäre 0 Pixel hoch.
  mSegments := TAtlasStabilityBarMath.Segments(Counts(1, 400, 1), 402, 10, 90, 3);
  Assert.AreEqual(3, mSegments[0].Bottom - mSegments[0].Top);
  Assert.AreEqual(3, mSegments[2].Bottom - mSegments[2].Top);
  Assert.AreEqual(10, mSegments[2].Top, 'nicht über den Rand');
  Assert.AreEqual(mSegments[1].Top, mSegments[2].Bottom);
  Assert.AreEqual(mSegments[0].Top, mSegments[1].Bottom);
end;

procedure TAtlasStabilityLayoutTests.LowBarKeepsEverySegment;
const
  cMinSize = 2;
var
  mCounts: TStabilityCounts;
  mSegments: TArray<TAtlasStabilitySegment>;
  mSegment: TAtlasStabilitySegment;
begin
  mCounts := Counts(6, 6, 1);
  mCounts[TStabilityKind.ServerCrash] := 1;
  mCounts[TStabilityKind.CompilerInternal] := 1;
  // 15 von 111 Ereignissen auf 74 Pixeln: 10 Pixel für fünf Arten.
  mSegments := TAtlasStabilityBarMath.Segments(mCounts, 111, 0, 74, cMinSize);
  Assert.AreEqual(5, Integer(Length(mSegments)));
  for mSegment in mSegments do
  begin
    Assert.IsTrue(mSegment.Bottom - mSegment.Top >= cMinSize, IntToStr(mSegment.Bottom - mSegment.Top));
  end;
  Assert.AreEqual(64, mSegments[4].Top, 'der Balken bleibt so hoch wie sein Anteil');
end;

procedure TAtlasStabilityLayoutTests.FirstVersionIsNamedAtItsFirstDay;
var
  mDays: TArray<TStabilityDay>;
  mIndex: Integer;
  mLabels: TArray<Integer>;
begin
  mDays := nil;
  Assert.AreEqual(0, Integer(Length(TAtlasStabilityBarMath.VersionDays(mDays))));
  SetLength(mDays, 6);
  for mIndex := 0 to High(mDays) do
  begin
    mDays[mIndex] := Default(TStabilityDay);
  end;
  Assert.AreEqual(0, Integer(Length(TAtlasStabilityBarMath.VersionDays(mDays))), 'ohne Ereignis keine Version');
  mDays[3].Version := '2.6.0';
  mDays[4].Version := '2.6.0';
  mDays[5].Version := '2.6.1';
  mDays[5].VersionStart := True;
  mLabels := TAtlasStabilityBarMath.VersionDays(mDays);
  Assert.AreEqual(2, Integer(Length(mLabels)));
  Assert.AreEqual(3, mLabels[0]);
  Assert.AreEqual(5, mLabels[1]);
end;

procedure TAtlasStabilityLayoutTests.HighestIsAtLeastOne;
var
  mDays: TArray<TStabilityDay>;
begin
  mDays := nil;
  Assert.AreEqual(1, TAtlasStabilityBarMath.Highest(mDays));
  SetLength(mDays, 3);
  mDays[0] := Default(TStabilityDay);
  mDays[1] := Default(TStabilityDay);
  mDays[2] := Default(TStabilityDay);
  Assert.AreEqual(1, TAtlasStabilityBarMath.Highest(mDays));
  mDays[1].Counts := Counts(1, 5, 2);
  mDays[2].Counts := Counts(0, 7, 0);
  Assert.AreEqual(8, TAtlasStabilityBarMath.Highest(mDays));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStabilityLayoutTests);

end.
