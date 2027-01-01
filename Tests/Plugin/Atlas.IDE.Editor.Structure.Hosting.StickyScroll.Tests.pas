unit Atlas.IDE.Editor.Structure.Hosting.StickyScroll.Tests;

// Mitlaufender Kopf und Paarfarben als Objekte ihrer Composition: ohne Kopf die leeren Antworten von früher, und beide
// lassen sich in jeder Reihenfolge abbauen. Ohne IDE, also ohne Editordienste.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasStickyScrollLifeTests = class
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Kopf: keine Fundstelle, kein übernommener Klick, und Einstellungen und Thema tun nichts.</summary>
    [Test]
    procedure WithoutHeaderNothingIsCovered;
    /// <summary>Nach dem Freigeben fragt kein Zeichner mehr den Kopf.</summary>
    [Test]
    procedure FreedHeaderCoversNothing;
    /// <summary>Ein zweites Install lässt den laufenden Kopf stehen; ein Uninstall genügt.</summary>
    [Test]
    procedure SecondInstallKeepsTheHeader;
    /// <summary>Der Kopf geht vor den Paarfarben, kommt wieder und bleibt nach ihnen.</summary>
    [Test]
    procedure PairsAndHeaderEndInAnyOrder;
  end;

implementation

uses
  System.Types,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.IDE.Editor.Structure.Contract,
  Atlas.IDE.Editor.Structure.Composition,
  Atlas.IDE.Editor.Structure.Hosting.StickyQuestions,
  Atlas.IDE.Editor.Structure.Hosting.StickyScroll,
  Atlas.IDE.Editor.Structure.Providers.Plan;

{ TAtlasStickyScrollLifeTests }

procedure TAtlasStickyScrollLifeTests.TearDown;
begin
  TAtlasStructureComposition.StopPairs;
  TAtlasStructureComposition.Uninstall;
end;

procedure TAtlasStickyScrollLifeTests.WithoutHeaderNothingIsCovered;
var
  mSource: TAtlasStickyHeaderSource;
  mView: TAtlasStickyViewSource;
  mLine, mIndex: Integer;
begin
  mSource := TAtlasStructureComposition.HeaderSource;
  mLine := 7;
  mIndex := 7;
  Assert.IsTrue(mSource.MouseSourceAt(1, mLine, mIndex) = TAtlasStickyHit.None);
  Assert.AreEqual(0, mLine);
  Assert.AreEqual(-1, mIndex);
  mLine := 7;
  mIndex := 7;
  mView := TAtlasStructureComposition.ViewSource();
  Assert.IsTrue(mView(nil, 0, 0, 1, mLine, mIndex) = TAtlasStickyHit.None);
  Assert.AreEqual(0, mLine);
  Assert.AreEqual(-1, mIndex);
  Assert.IsFalse(mSource.TakeCtrlClick('Unit1.pas'));
  TAtlasStructureComposition.ApplySettings;
  TAtlasStructureComposition.ThemeChanged;
end;

procedure TAtlasStickyScrollLifeTests.FreedHeaderCoversNothing;
var
  mPlan: IAtlasStickyPlan;
  mScroll: TAtlasIdeStickyScroll;
begin
  mPlan := TAtlasStickyPlanProvider.Create;
  mScroll := TAtlasIdeStickyScroll.Create(mPlan, nil, nil);
  try
    Assert.AreEqual(0, mScroll.CoverRows(nil), 'ohne Ansicht keine Kopfzeilen');
    Assert.IsFalse(mScroll.TaperBelow('Unit1.pas', 1));
  finally
    mScroll.Free;
  end;
  Assert.IsFalse(TAtlasIdeEditorCover.Covers(TRect.Create(0, 0, 10, 10), nil));
end;

procedure TAtlasStickyScrollLifeTests.SecondInstallKeepsTheHeader;
var
  mSource: TAtlasStickyHeaderSource;
begin
  TAtlasStructureComposition.Install(nil, nil);
  TAtlasStructureComposition.Install(nil, nil);
  mSource := TAtlasStructureComposition.HeaderSource;
  Assert.IsFalse(mSource.TakeCtrlClick('Unit1.pas'), 'kein Klick auf den Kopf');
  TAtlasStructureComposition.Uninstall;
  Assert.IsFalse(mSource.TakeCtrlClick('Unit1.pas'), 'die Quelle überlebt den Kopf');
end;

procedure TAtlasStickyScrollLifeTests.PairsAndHeaderEndInAnyOrder;
begin
  TAtlasStructureComposition.Install(nil, nil);
  TAtlasStructureComposition.StartPairs(nil, nil);
  Assert.IsTrue(TAtlasStructureComposition.PairsStarted);
  TAtlasStructureComposition.Uninstall;
  Assert.IsTrue(TAtlasStructureComposition.PairsStarted, 'die Paarfarben laufen ohne Kopf weiter');
  TAtlasStructureComposition.Install(nil, nil);
  TAtlasStructureComposition.StopPairs;
  Assert.IsFalse(TAtlasStructureComposition.PairsStarted);
end;

end.
