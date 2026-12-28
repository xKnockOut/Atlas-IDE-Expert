unit Atlas.IDE.Build.RuleGaps.Hosting.Layout.Tests;

// Maße des Dialogs „Atlas-Regellücken“ (#3933): Verteilung der Höhe, Mindesthöhen, gemerkte Größe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRuleGapLayoutTests = class
  public
    /// <summary>Zusätzliche Höhe bekommt die Gruppenliste.</summary>
    [Test]
    procedure ExtraHeightGoesToTheGroups;
    /// <summary>Knappe Höhe: zuerst schrumpft der Ausschnitt, dann die Stellenliste.</summary>
    [Test]
    procedure SnippetShrinksFirst;
    [Test]
    procedure BelowTheMinimumTheContentScrolls;
    /// <summary>Der Teiler schiebt höchstens so weit, dass alle Flächen ihre Mindesthöhe behalten.</summary>
    [Test]
    procedure DraggedSitesKeepOtherMinimums;
    /// <summary>Die Flächen füllen den Inhalt ohne Lücke.</summary>
    [Test]
    [TestCase('Mindesthöhe', '204,100')]
    [TestCase('Vorgabe', '350,100')]
    [TestCase('Gezogen', '350,180')]
    [TestCase('Hoch', '900,100')]
    procedure PartsFillTheContent(AAvailable, ASites: Integer);
    [Test]
    [TestCase('Gemerkt', '900x600,900,600')]
    [TestCase('Zu klein', '100x100,480,400')]
    [TestCase('Leer', ',760,470')]
    [TestCase('Kein Text der Größe', 'breit,760,470')]
    [TestCase('Drei Teile', '1x2x3,760,470')]
    [TestCase('Keine Zahl', '900xhoch,760,470')]
    [TestCase('Zu groß', '900x20000,760,470')]
    procedure ReadsStoredSize(const AText: string; AWidth, AHeight: Integer);
    [Test]
    procedure SizeTextIsReadable;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Build.RuleGaps.Hosting.Layout;

const
  /// <summary>Alle Flächen in Mindesthöhe samt Teiler, Überschrift und Abstand.</summary>
  cSmallest = 204;

{ TAtlasRuleGapLayoutTests }

procedure TAtlasRuleGapLayoutTests.ExtraHeightGoesToTheGroups;
var
  mSmall, mLarge: TAtlasRuleGapHeights;
begin
  mSmall := TAtlasRuleGapLayout.Heights(300, TAtlasRuleGapLayout.cSites);
  mLarge := TAtlasRuleGapLayout.Heights(500, TAtlasRuleGapLayout.cSites);
  Assert.AreEqual(100, mSmall.Sites);
  Assert.AreEqual(44, mSmall.Snippet);
  Assert.AreEqual(100, mLarge.Sites);
  Assert.AreEqual(44, mLarge.Snippet);
  Assert.AreEqual(mSmall.Groups + 200, mLarge.Groups);
end;

procedure TAtlasRuleGapLayoutTests.SnippetShrinksFirst;
var
  mHeights: TAtlasRuleGapHeights;
begin
  mHeights := TAtlasRuleGapLayout.Heights(cSmallest + 40, TAtlasRuleGapLayout.cSites);
  Assert.AreEqual(100, mHeights.Sites, 'die Stellen behalten ihre Höhe');
  Assert.AreEqual(36, mHeights.Snippet, 'der Ausschnitt gibt nach');
  mHeights := TAtlasRuleGapLayout.Heights(cSmallest + 10, TAtlasRuleGapLayout.cSites);
  Assert.AreEqual(70, mHeights.Sites, 'danach die Stellen');
  Assert.AreEqual(80, mHeights.Groups);
end;

procedure TAtlasRuleGapLayoutTests.BelowTheMinimumTheContentScrolls;
var
  mHeights: TAtlasRuleGapHeights;
begin
  mHeights := TAtlasRuleGapLayout.Heights(120, TAtlasRuleGapLayout.cSites);
  Assert.AreEqual(80, mHeights.Groups);
  Assert.AreEqual(60, mHeights.Sites);
  Assert.AreEqual(36, mHeights.Snippet);
  Assert.AreEqual(cSmallest, mHeights.Content, 'höher als die Fläche: der Inhalt rollt');
end;

procedure TAtlasRuleGapLayoutTests.DraggedSitesKeepOtherMinimums;
var
  mHeights: TAtlasRuleGapHeights;
begin
  mHeights := TAtlasRuleGapLayout.Heights(cSmallest + 50, 1000);
  Assert.AreEqual(110, mHeights.Sites);
  Assert.AreEqual(80, mHeights.Groups);
  mHeights := TAtlasRuleGapLayout.Heights(cSmallest + 50, 0);
  Assert.AreEqual(60, mHeights.Sites, 'nie unter der Mindesthöhe');
end;

procedure TAtlasRuleGapLayoutTests.PartsFillTheContent(AAvailable, ASites: Integer);
var
  mHeights: TAtlasRuleGapHeights;
begin
  mHeights := TAtlasRuleGapLayout.Heights(AAvailable, ASites);
  Assert.AreEqual(AAvailable, mHeights.Content);
  Assert.AreEqual(AAvailable, mHeights.Groups + mHeights.Sites + mHeights.Snippet + TAtlasRuleGapLayout.cSplitter +
    TAtlasRuleGapLayout.cHeading + TAtlasRuleGapLayout.cGap);
end;

procedure TAtlasRuleGapLayoutTests.ReadsStoredSize(const AText: string; AWidth, AHeight: Integer);
var
  mSize: TSize;
begin
  mSize := TAtlasRuleGapLayout.SizeOf(AText);
  Assert.AreEqual(AWidth, Integer(mSize.cx));
  Assert.AreEqual(AHeight, Integer(mSize.cy));
end;

procedure TAtlasRuleGapLayoutTests.SizeTextIsReadable;
var
  mSize: TSize;
begin
  mSize := TAtlasRuleGapLayout.SizeOf(TAtlasRuleGapLayout.SizeText(TSize.Create(812, 633)));
  Assert.AreEqual(812, Integer(mSize.cx));
  Assert.AreEqual(633, Integer(mSize.cy));
end;

end.
