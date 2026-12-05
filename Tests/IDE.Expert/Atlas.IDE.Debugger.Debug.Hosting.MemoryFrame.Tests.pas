unit Atlas.IDE.Debugger.Debug.Hosting.MemoryFrame.Tests;

// Fenster „Atlas: Speicher“ (#858), Oberfläche: Zeile der aktuellen Werte,
// Zuwachs im Bereich, Knöpfe erst mit Messungen, Bereich wählen und mit
// „Leeren“ aufheben, Hinweis der Linie.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugMemoryFrameTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NowTextListsEverySeries;
    [Test]
    procedure RangeTextNeedsValidGrowth;
    [Test]
    procedure ButtonsNeedSamples;
    [Test]
    procedure SelectionShowsGrowthAndClearResets;
    [Test]
    procedure HoverTextShowsValueBefore;
    [Test]
    procedure BarFitsOneRowWhenWide;
    [Test]
    procedure BarWrapsButtonsWhenNarrow;
    [Test]
    procedure BarStaysInsideAt200Px;
    [Test]
    procedure BarSkipsHiddenControls;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Debugger.Debug.Contract.Memory,
  Atlas.IDE.Debugger.Debug.MemoryTimeline,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryFrame,
  Atlas.Tests.DebugLogic;

function Sample(AAtMs, APrivate, AHandles: Int64): TAtlasMemorySample;
begin
  Result := Default(TAtlasMemorySample);
  Result.AtMs := AAtMs;
  Result.Values[TAtlasMemorySeries.PrivateBytes] := APrivate;
  Result.Values[TAtlasMemorySeries.Handles] := AHandles;
end;

function BarWidths(ASeries: Integer): TArray<Integer>;
begin
  Result := TArray<Integer>.Create(ASeries, 96, 96, 96);
end;

/// <summary>Keine zwei sichtbaren Rechtecke überlappen, alle liegen in AWidth x AHeight.</summary>
procedure AssertNoOverlap(const ALayout: TAtlasMemoryBarLayout; AWidth: Integer);
var
  mOuter, mInner: Integer;
  mCut: TRect;
begin
  for mOuter := 0 to High(ALayout.Rects) do
  begin
    if ALayout.Rects[mOuter].IsEmpty then
    begin
      Continue;
    end;
    Assert.IsTrue(ALayout.Rects[mOuter].Left >= 0, 'links ' + IntToStr(mOuter));
    Assert.IsTrue(ALayout.Rects[mOuter].Right <= AWidth, 'rechts ' + IntToStr(mOuter));
    Assert.IsTrue(ALayout.Rects[mOuter].Bottom <= ALayout.Height, 'unten ' + IntToStr(mOuter));
    for mInner := mOuter + 1 to High(ALayout.Rects) do
    begin
      Assert.IsFalse(IntersectRect(mCut, ALayout.Rects[mOuter], ALayout.Rects[mInner]),
        Format('%d und %d überlappen', [mOuter, mInner]));
    end;
  end;
end;

{ TAtlasDebugMemoryFrameTests }

procedure TAtlasDebugMemoryFrameTests.BarFitsOneRowWhenWide;
var
  mLayout: TAtlasMemoryBarLayout;
begin
  mLayout := TAtlasMemoryBarLayout.Arrange(600, BarWidths(170), 100, 32, 3);
  Assert.AreEqual(32, mLayout.Height);
  Assert.AreEqual(170, mLayout.Rects[0].Width);
  Assert.AreEqual(597, mLayout.Rects[3].Right, 'Knöpfe rechtsbündig');
  AssertNoOverlap(mLayout, 600);
end;

procedure TAtlasDebugMemoryFrameTests.BarWrapsButtonsWhenNarrow;
var
  mLayout: TAtlasMemoryBarLayout;
begin
  // Gemeldet: ~310 px, die Wahl der Reihe überdeckte die Knöpfe.
  mLayout := TAtlasMemoryBarLayout.Arrange(310, BarWidths(170), 100, 32, 3);
  Assert.IsTrue(mLayout.Height > 32, 'zweite Zeile');
  Assert.AreEqual(3, mLayout.Rects[1].Top - 32, 'Knöpfe ab Zeile 2');
  AssertNoOverlap(mLayout, 310);
  // Etwas breiter: Wahl schrumpft auf ihre Mindestbreite, alles in einer Zeile.
  mLayout := TAtlasMemoryBarLayout.Arrange(420, BarWidths(170), 100, 32, 3);
  Assert.AreEqual(32, mLayout.Height);
  Assert.IsTrue(mLayout.Rects[0].Width >= 100);
  AssertNoOverlap(mLayout, 420);
end;

procedure TAtlasDebugMemoryFrameTests.BarStaysInsideAt200Px;
var
  mWidth: Integer;
  mLayout: TAtlasMemoryBarLayout;
begin
  for mWidth := 120 to 700 do
  begin
    mLayout := TAtlasMemoryBarLayout.Arrange(mWidth, BarWidths(170), 100, 32, 3);
    AssertNoOverlap(mLayout, mWidth);
  end;
  mLayout := TAtlasMemoryBarLayout.Arrange(200, BarWidths(170), 100, 32, 3);
  Assert.AreEqual(170, mLayout.Rects[0].Width);
  Assert.AreEqual(26, mLayout.Rects[3].Height, 'Knopfhöhe: Zeile minus Rand');
end;

procedure TAtlasDebugMemoryFrameTests.BarSkipsHiddenControls;
var
  mLayout: TAtlasMemoryBarLayout;
begin
  mLayout := TAtlasMemoryBarLayout.Arrange(310, TArray<Integer>.Create(170, 0, 96, 0), 100, 32, 3);
  Assert.IsTrue(mLayout.Rects[1].IsEmpty);
  Assert.IsTrue(mLayout.Rects[3].IsEmpty);
  Assert.AreEqual(32, mLayout.Height);
  AssertNoOverlap(mLayout, 310);
  mLayout := TAtlasMemoryBarLayout.Arrange(200, TArray<Integer>.Create(0, 96, 96, 96), 100, 32, 3);
  Assert.IsTrue(mLayout.Rects[0].IsEmpty);
  AssertNoOverlap(mLayout, 200);
end;


procedure TAtlasDebugMemoryFrameTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasDebugMemoryFrameTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasDebugMemoryFrameTests.NowTextListsEverySeries;
var
  mValues: TAtlasMemoryValues;
  mText: string;
begin
  mValues := Default(TAtlasMemoryValues);
  mValues[TAtlasMemorySeries.Handles] := 312;
  mText := TAtlasMemoryTexts.NowText(mValues);
  Assert.StartsWith('Jetzt: Privater Speicher', mText);
  Assert.IsTrue(mText.Contains('Handles 312'), mText);
  Assert.IsTrue(mText.Contains('GDI-Objekte'), mText);
  Assert.IsTrue(mText.EndsWith('USER-Objekte 0'), mText);
end;

procedure TAtlasDebugMemoryFrameTests.RangeTextNeedsValidGrowth;
var
  mGrowth: TAtlasMemoryGrowth;
  mText: string;
begin
  mGrowth := Default(TAtlasMemoryGrowth);
  Assert.AreEqual('', TAtlasMemoryTexts.RangeText(mGrowth));
  mGrowth.Valid := True;
  mGrowth.FromMs := 4000;
  mGrowth.ToMs := 64000;
  mGrowth.Deltas[TAtlasMemorySeries.Handles] := 12;
  mText := TAtlasMemoryTexts.RangeText(mGrowth);
  Assert.StartsWith('Bereich ', mText);
  Assert.IsTrue(mText.Contains('Handles +12'), mText);
end;

procedure TAtlasDebugMemoryFrameTests.ButtonsNeedSamples;
var
  mFrame: TAtlasDebugMemoryFrame;
  mTimeline: IAtlasMemoryTimeline;
begin
  mTimeline := TAtlasMemoryTimeline.Create;
  mFrame := TAtlasDebugMemoryFrame.Create(nil);
  try
    mFrame.SetTimeline(mTimeline);
    Assert.IsFalse(mFrame.CopyCsvButton.Enabled, 'ohne Messung');
    Assert.AreEqual('', mFrame.NowLabel.Caption);
    mTimeline.AddSample(Sample(0, 1000, 10));
    mFrame.Refresh;
    Assert.IsTrue(mFrame.CopyCsvButton.Enabled);
    Assert.IsTrue(mFrame.MarkButton.Enabled);
    Assert.StartsWith('Jetzt: ', mFrame.NowLabel.Caption);
  finally
    mFrame.Free;
    mTimeline := nil;
  end;
end;

procedure TAtlasDebugMemoryFrameTests.SelectionShowsGrowthAndClearResets;
var
  mFrame: TAtlasDebugMemoryFrame;
  mTimeline: IAtlasMemoryTimeline;
  mCleared: Integer;
begin
  mCleared := 0;
  mTimeline := TAtlasMemoryTimeline.Create;
  mFrame := TAtlasDebugMemoryFrame.Create(nil);
  try
    mTimeline.AddSample(Sample(0, 1000, 10));
    mTimeline.AddSample(Sample(1000, 2000, 13));
    mTimeline.AddSample(Sample(2000, 3000, 15));
    mFrame.SetTimeline(mTimeline);
    mFrame.OnClear :=
      procedure
      begin
        Inc(mCleared);
      end;
    mFrame.Chart.SelectRange(2000, 0);
    Assert.AreEqual(Int64(0), mFrame.Chart.SelectionFromMs, 'Reihenfolge egal');
    Assert.IsTrue(string(mFrame.RangeLabel.Caption).Contains('Handles +5'), mFrame.RangeLabel.Caption);
    mFrame.ClearButton.Click;
    Assert.AreEqual(1, mCleared);
    Assert.IsFalse(mFrame.Chart.HasSelection);
    Assert.AreEqual('', mFrame.RangeLabel.Caption);
  finally
    mFrame.Free;
    mTimeline := nil;
  end;
end;

procedure TAtlasDebugMemoryFrameTests.HoverTextShowsValueBefore;
var
  mFrame: TAtlasDebugMemoryFrame;
  mTimeline: IAtlasMemoryTimeline;
begin
  mTimeline := TAtlasMemoryTimeline.Create;
  mFrame := TAtlasDebugMemoryFrame.Create(nil);
  try
    mFrame.SetTimeline(nil);
    Assert.AreEqual('', mFrame.Chart.HoverText(100), 'ohne Verlauf');
    mTimeline.AddSample(Sample(0, 1000, 10));
    mTimeline.AddSample(Sample(20000, 2000, 30));
    mFrame.SetTimeline(mTimeline);
    mFrame.Chart.Series := TAtlasMemorySeries.Handles;
    // Ganz links: erste Messung; ganz rechts: letzte.
    Assert.IsTrue(mFrame.Chart.HoverText(0).EndsWith(': 10'), mFrame.Chart.HoverText(0));
    Assert.IsTrue(mFrame.Chart.HoverText(mFrame.Chart.Width).EndsWith(': 30'),
      mFrame.Chart.HoverText(mFrame.Chart.Width));
  finally
    mFrame.Free;
    mTimeline := nil;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugMemoryFrameTests);

end.
