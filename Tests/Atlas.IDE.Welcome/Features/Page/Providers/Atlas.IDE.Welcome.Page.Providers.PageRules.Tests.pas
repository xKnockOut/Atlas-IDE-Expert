unit Atlas.IDE.Welcome.Page.Providers.PageRules.Tests;

// Regeln der kleineren Karten, der Suche und des Projektverlaufs über den Vertrag.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasTrendRulesTests = class
  public
    [Test]
    procedure SeriesAndProjectChoice;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasHitRulesTests = class
  public
    [Test]
    procedure SearchFindsTheCandidate;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasCardRulesTests = class
  public
    [Test]
    procedure StateCardWithoutStatusLines;
    [Test]
    procedure OtherCards;
  end;

implementation

uses
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Views,
  Atlas.IDE.Welcome.Page.Contract.PageRules,
  Atlas.IDE.Welcome.Page.Providers.PageRules;

{ TAtlasTrendRulesTests }

procedure TAtlasTrendRulesTests.SeriesAndProjectChoice;
var
  mRules: IAtlasTrendRules;
  mSeries: TAtlasTrendSeriesList;
begin
  mRules := TAtlasTrendRules.Create;
  mSeries := mRules.ParseSeries('');
  Assert.AreEqual(mRules.SeriesText(mSeries), mRules.NormalizeSeries(''));
  Assert.AreEqual('b.dproj', mRules.Choose(TArray<string>.Create('a.dproj', 'b.dproj'), 'B.dproj'));
  Assert.AreEqual('a.dproj', mRules.Choose(TArray<string>.Create('a.dproj', 'b.dproj'), 'fehlt'));
  Assert.AreEqual(0, Integer(Length(mRules.View(Default(TAtlasProjectSummary), nil, 10).Tiles)));
end;

{ TAtlasHitRulesTests }

procedure TAtlasHitRulesTests.SearchFindsTheCandidate;
var
  mRules: IAtlasHitRules;
  mHit: TAtlasWelcomeHit;
begin
  mRules := TAtlasHitRules.Create;
  mHit := Default(TAtlasWelcomeHit);
  mHit.Caption := 'Kunde';
  Assert.AreEqual(1, Integer(Length(mRules.Search('kunde', TArray<TAtlasWelcomeHit>.Create(mHit), ''))));
  Assert.AreEqual(0, Integer(Length(mRules.Search('xyz', TArray<TAtlasWelcomeHit>.Create(mHit), ''))));
  Assert.IsTrue(mRules.IsProjectFile('C:\A\B.dproj'));
  Assert.IsFalse(mRules.IsProjectFile('C:\A\B.pas'));
  Assert.AreEqual(0, Integer(Length(mRules.RecentProjects(nil))));
end;

{ TAtlasCardRulesTests }

procedure TAtlasCardRulesTests.StateCardWithoutStatusLines;
var
  mRules: IAtlasCardRules;
  mRows: TAtlasStateRows;
begin
  mRules := TAtlasCardRules.Create;
  mRows := mRules.StateRows(nil);
  Assert.AreEqual(5, Integer(Length(mRows)));
  Assert.AreEqual(mRules.StateSignature(mRows), mRules.StateSignature(mRules.StateRows(nil)));
  Assert.IsFalse(mRules.StateVisible(False, False, mRows), 'Karte aus');
  Assert.IsTrue(mRules.StateVisible(True, False, mRows));
end;

procedure TAtlasCardRulesTests.OtherCards;
var
  mRules: IAtlasCardRules;
begin
  mRules := TAtlasCardRules.Create;
  Assert.AreEqual<TAtlasDiscoverAgeKind>(TAtlasDiscoverAgeKind.None, mRules.TipAge(False, 0, 0, 46000).Kind);
  Assert.AreEqual('Eva', mRules.FirstName('Eva Muster', 'emuster'));
  Assert.AreNotEqual<TAtlasSetupRun>(mRules.SetupFinished(True), mRules.SetupFinished(False));
  Assert.AreEqual(0, Integer(Length(mRules.ProjectEntries(nil, nil, 5))));
  Assert.AreEqual(mRules.DocsTarget('C:\Atlas', nil), mRules.DocsTarget('C:\Atlas',
    function(AFileName: string): Boolean
    begin
      Result := False;
    end), 'ohne Datei dieselbe Adresse');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrendRulesTests);
  TDUnitX.RegisterTestFixture(TAtlasHitRulesTests);
  TDUnitX.RegisterTestFixture(TAtlasCardRulesTests);

end.
