unit Atlas.IDE.SelfTest.Scenarios.Hosting.Layout.Tests;

// Tests für die Layout-Rechnung des Fensters „Atlas-Selbsttest“ (#3638): Einzelheiten geben zuerst nach, der Baum
// behält seine Mindesthöhe, Breite der Knöpfe und der Zeitspalte.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasSelfTestLayoutTests = class
  public
    /// <summary>Genug Platz: die gezogene Höhe, sonst höchstens so viel, dass der Baum seine Mindesthöhe behält.
    /// </summary>
    [Test]
    procedure DetailsKeepWantedHeightWhileTreeKeepsItsMinimum;
    /// <summary>Wird der Platz knapp, geben die Einzelheiten zuerst nach, nie unter ihre Mindesthöhe.</summary>
    [Test]
    procedure DetailsYieldFirstButNotBelowMinimum;
    /// <summary>Reicht es nicht für beide Mindesthöhen, teilen sie den Platz im Verhältnis; ohne Platz 0.</summary>
    [Test]
    procedure ScarceSpaceIsSharedProportionally;
    /// <summary>Nach dem Vergrößern kehren die Einzelheiten zur gezogenen Höhe zurück (Rechnung ist ohne Gedächtnis).
    /// </summary>
    [Test]
    procedure GrowingGivesBackTheWantedHeight;
    /// <summary>Knopfbreite: Textbreite des längsten Textes plus 32, mindestens 75.</summary>
    [Test]
    procedure ButtonWidthFollowsLongestText;
    /// <summary>Zeitspalte: mindestens die Vorgabe, bei breiterem Text dessen Breite plus Abstand.</summary>
    [Test]
    procedure TimeColumnGrowsWithText;
  end;

implementation

uses
  Atlas.IDE.SelfTest.Scenarios.Hosting.Layout;

const
  cMinTree = TAtlasSelfTestLayout.cMinTreeHeight;
  cMinDetails = TAtlasSelfTestLayout.cMinDetailsHeight;

procedure TAtlasSelfTestLayoutTests.DetailsKeepWantedHeightWhileTreeKeepsItsMinimum;
begin
  Assert.AreEqual(140, TAtlasSelfTestLayout.DetailsHeight(500, 140, cMinTree, cMinDetails));
  Assert.AreEqual(300, TAtlasSelfTestLayout.DetailsHeight(500, 300, cMinTree, cMinDetails));
  Assert.AreEqual(400, TAtlasSelfTestLayout.DetailsHeight(500, 900, cMinTree, cMinDetails),
    'der Baum behält seine 100');
end;

procedure TAtlasSelfTestLayoutTests.DetailsYieldFirstButNotBelowMinimum;
begin
  Assert.AreEqual(100, TAtlasSelfTestLayout.DetailsHeight(200, 140, cMinTree, cMinDetails));
  Assert.AreEqual(60, TAtlasSelfTestLayout.DetailsHeight(160, 140, cMinTree, cMinDetails));
  Assert.AreEqual(60, TAtlasSelfTestLayout.DetailsHeight(500, 10, cMinTree, cMinDetails), 'nie unter die Mindesthöhe');
end;

procedure TAtlasSelfTestLayoutTests.ScarceSpaceIsSharedProportionally;
begin
  Assert.AreEqual(30, TAtlasSelfTestLayout.DetailsHeight(80, 140, cMinTree, cMinDetails));
  Assert.AreEqual(0, TAtlasSelfTestLayout.DetailsHeight(0, 140, cMinTree, cMinDetails));
  Assert.AreEqual(0, TAtlasSelfTestLayout.DetailsHeight(-5, 140, cMinTree, cMinDetails));
end;

procedure TAtlasSelfTestLayoutTests.GrowingGivesBackTheWantedHeight;
var
  mSmall, mLarge: Integer;
begin
  mSmall := TAtlasSelfTestLayout.DetailsHeight(170, 140, cMinTree, cMinDetails);
  mLarge := TAtlasSelfTestLayout.DetailsHeight(600, 140, cMinTree, cMinDetails);
  Assert.AreEqual(70, mSmall);
  Assert.AreEqual(140, mLarge);
end;

procedure TAtlasSelfTestLayoutTests.ButtonWidthFollowsLongestText;
begin
  Assert.AreEqual(75, TAtlasSelfTestLayout.ButtonWidth(nil));
  Assert.AreEqual(75, TAtlasSelfTestLayout.ButtonWidth(TArray<Integer>.Create(20, 30)));
  Assert.AreEqual(102, TAtlasSelfTestLayout.ButtonWidth(TArray<Integer>.Create(40, 70, 55)));
  Assert.AreEqual(75, TAtlasSelfTestLayout.ButtonWidth(TArray<Integer>.Create(43)), 'genau 43 + 32 = 75');
end;

procedure TAtlasSelfTestLayoutTests.TimeColumnGrowsWithText;
begin
  Assert.AreEqual(70, TAtlasSelfTestLayout.TimeColumnWidth(40, 6));
  Assert.AreEqual(86, TAtlasSelfTestLayout.TimeColumnWidth(80, 6));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelfTestLayoutTests);

end.
