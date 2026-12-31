unit Atlas.IDE.Welcome.Page.Providers.NewsRules.Tests;

// Regeln der Karte „Neu in Atlas“ über den Vertrag.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWhatsNewRulesTests = class
  public
    [Test]
    procedure UnreadVersionsAreShownAfterAnUpdate;
    [Test]
    procedure KnownItemsAreNotAddedTwice;
    [Test]
    procedure SettingAndSeenVersion;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.News,
  Atlas.IDE.Welcome.Page.Providers.NewsRules;

const
  cVersions = '{"versions": [{"version": "1.1.0", "items": [{"title": "B"}]},' +
    '{"version": "1.0.0", "items": [{"title": "A"}]}]}';

{ TAtlasWhatsNewRulesTests }

procedure TAtlasWhatsNewRulesTests.UnreadVersionsAreShownAfterAnUpdate;
var
  mRules: IAtlasWhatsNewRules;
  mVersions, mShown: TAtlasWhatsNewVersions;
  mView: TAtlasWhatsNewView;
begin
  mRules := TAtlasWhatsNewRules.Create;
  mVersions := mRules.Parse(cVersions);
  Assert.AreEqual(2, Integer(Length(mVersions)));
  mView := mRules.ViewFor(TAtlasWhatsNewMode.AfterUpdate, mVersions, '1.0.0', '1.1.0');
  Assert.AreEqual<TAtlasWhatsNewView>(TAtlasWhatsNewView.Unread, mView);
  mShown := mRules.VersionsFor(mView, mVersions, '1.0.0', '1.1.0');
  Assert.AreEqual(1, Integer(Length(mShown)));
  Assert.AreEqual('1.1.0', mShown[0].Version);
end;

procedure TAtlasWhatsNewRulesTests.KnownItemsAreNotAddedTwice;
var
  mRules: IAtlasWhatsNewRules;
  mVersions: TAtlasWhatsNewVersions;
begin
  mRules := TAtlasWhatsNewRules.Create;
  mVersions := mRules.Parse(cVersions);
  mVersions := mRules.WithItems(mVersions, '1.1.0', mVersions[0].Items);
  Assert.AreEqual(1, Integer(Length(mVersions[0].Items)), 'gleicher Titel');
  mVersions := mRules.WithItems(mVersions, '1.2.0', mVersions[0].Items);
  Assert.AreEqual(3, Integer(Length(mVersions)), 'neue Version');
  Assert.AreEqual('1.2.0', mVersions[0].Version);
end;

procedure TAtlasWhatsNewRulesTests.SettingAndSeenVersion;
var
  mRules: IAtlasWhatsNewRules;
begin
  mRules := TAtlasWhatsNewRules.Create;
  Assert.AreEqual<TAtlasWhatsNewMode>(TAtlasWhatsNewMode.Off, mRules.ModeOf(mRules.ModeName(TAtlasWhatsNewMode.Off)));
  Assert.AreEqual<TAtlasWhatsNewMode>(TAtlasWhatsNewMode.AfterUpdate, mRules.ModeOf('unbekannt'));
  Assert.AreEqual('1.1.0', mRules.SeenAfterStart('', '1.1.0'), 'erste Installation');
  Assert.AreEqual('1.0.0', mRules.SeenAfterStart('1.0.0', '1.1.0'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWhatsNewRulesTests);

end.
