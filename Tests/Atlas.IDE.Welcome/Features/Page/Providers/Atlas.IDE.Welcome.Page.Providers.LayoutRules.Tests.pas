unit Atlas.IDE.Welcome.Page.Providers.LayoutRules.Tests;

// Regeln der Layouts über den Vertrag: lesen, schreiben und ändern.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeLayoutRulesTests = class
  public
    [Test]
    procedure DefaultLayoutsAreWrittenAsEmptyText;
    [Test]
    procedure WrittenLayoutsAreReadAgain;
    [Test]
    procedure ChangesReachTheLayout;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Layouts,
  Atlas.IDE.Welcome.Page.Providers.LayoutRules;

{ TAtlasWelcomeLayoutRulesTests }

procedure TAtlasWelcomeLayoutRulesTests.DefaultLayoutsAreWrittenAsEmptyText;
var
  mRules: IAtlasWelcomeLayoutRules;
  mLayouts: TAtlasWelcomeLayouts;
begin
  mRules := TAtlasWelcomeLayoutRules.Create;
  mLayouts := mRules.FromJson('', '');
  Assert.AreEqual(TAtlasWelcomeLayout.cDefaultName, mLayouts.ActiveName);
  Assert.AreEqual('', mRules.ToJson(mLayouts));
end;

procedure TAtlasWelcomeLayoutRulesTests.WrittenLayoutsAreReadAgain;
var
  mRules: IAtlasWelcomeLayoutRules;
  mLayouts, mRead: TAtlasWelcomeLayouts;
begin
  mRules := TAtlasWelcomeLayoutRules.Create;
  Assert.IsTrue(mRules.FromJson('', '').Added('Arbeit', mLayouts));
  mRead := mRules.FromJson(mRules.ToJson(mLayouts), 'Arbeit');
  Assert.AreEqual(2, Integer(Length(mRead.Items)));
  Assert.AreEqual('Arbeit', mRead.ActiveName);
end;

procedure TAtlasWelcomeLayoutRulesTests.ChangesReachTheLayout;
var
  mRules: IAtlasWelcomeLayoutRules;
  mLayout: TAtlasWelcomeLayout;
  mAdded: TArray<string>;
  mLast: string;
begin
  mRules := TAtlasWelcomeLayoutRules.Create;
  mLayout := TAtlasWelcomeLayout.Atlas;
  mLast := mLayout.Slots[High(mLayout.Slots)].Id;
  mLayout := mRules.MovedToTop(mLayout, mLast);
  Assert.AreEqual(0, mLayout.Slots[mLayout.IndexOf(mLast)].Column);
  mLayout := mRules.WithVisible(mLayout, mLast, False);
  Assert.IsFalse(mLayout.Slots[mLayout.IndexOf(mLast)].Visible);
  mLayout := mRules.Adopted(mLayout, TArray<string>.Create(mLast, 'fremd.kachel'), nil, mAdded);
  Assert.AreEqual(1, Integer(Length(mAdded)), 'nur der neue Bereich');
  Assert.AreEqual('fremd.kachel', mAdded[0]);
  Assert.IsTrue(mLayout.IndexOf('fremd.kachel') >= 0);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeLayoutRulesTests);

end.
