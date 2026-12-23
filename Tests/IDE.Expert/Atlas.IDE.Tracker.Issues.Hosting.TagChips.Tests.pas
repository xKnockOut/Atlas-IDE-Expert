/// <summary>Tests der Farben und Maße eines Tag-Chips (#3803).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.TagChips.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Hosting.TagChips;

type
  /// <summary>Farben des Trackers, Ersatz ohne sie und lesbare Schrift.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTagChipTests = class
  public
    /// <summary>YouTrack nennt beide Farben: Sie gelten unverändert.</summary>
    [Test]
    procedure TakesBothColorsOfTheTracker;
    /// <summary>GitHub nennt nur den Hintergrund: Schrift schwarz auf hell, weiß auf dunkel.</summary>
    [Test]
    procedure PicksReadableText;
    /// <summary>Ohne Hintergrund gelten beide Farben des Fensters, auch wenn eine Schriftfarbe da ist.</summary>
    [Test]
    procedure FallsBackToTheWindow;
  end;

implementation

uses
  Atlas.Plugin.Style.Color,
  Atlas.IDE.Tracker.Issues.Contract.Tags;

const
  /// <summary>Farben des Fensters im Test.</summary>
  cWindow: TAtlasTagChipColors = (Back: $00102030; Text: $00F0E0D0);

procedure TAtlasTagChipTests.TakesBothColorsOfTheTracker;
var
  mColors: TAtlasTagChipColors;
begin
  mColors := TAtlasTagChipColors.ForTag(TAtlasIssueTag.Create('6-5', 'Star', '#e30000', '#fff'), cWindow);
  Assert.AreEqual('#E30000', TAtlasColorMath.ToHex(mColors.Back));
  Assert.AreEqual('#FFFFFF', TAtlasColorMath.ToHex(mColors.Text));
end;

procedure TAtlasTagChipTests.PicksReadableText;
var
  mColors: TAtlasTagChipColors;
begin
  mColors := TAtlasTagChipColors.ForTag(TAtlasIssueTag.Create('bug', 'bug', 'fbca04', ''), cWindow);
  Assert.AreEqual('#000000', TAtlasColorMath.ToHex(mColors.Text), 'gelb');
  mColors := TAtlasTagChipColors.ForTag(TAtlasIssueTag.Create('bug', 'bug', '0b3d91', ''), cWindow);
  Assert.AreEqual('#FFFFFF', TAtlasColorMath.ToHex(mColors.Text), 'dunkelblau');
end;

procedure TAtlasTagChipTests.FallsBackToTheWindow;
var
  mColors: TAtlasTagChipColors;
begin
  mColors := TAtlasTagChipColors.ForTag(TAtlasIssueTag.Create('6-5', 'Star', '', '#fff'), cWindow);
  Assert.AreEqual(Int64(cWindow.Back), Int64(mColors.Back));
  Assert.AreEqual(Int64(cWindow.Text), Int64(mColors.Text));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTagChipTests);

end.
