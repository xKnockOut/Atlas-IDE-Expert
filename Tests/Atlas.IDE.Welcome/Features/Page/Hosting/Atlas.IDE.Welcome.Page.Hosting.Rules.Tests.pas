unit Atlas.IDE.Welcome.Page.Hosting.Rules.Tests;

// TAtlasWelcomeRules: Use stellt die Regeln der Ansichten bereit, Release nimmt sie zurück (#3140).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeRulesTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UseHandsOutEveryRule;
    [Test]
    procedure ReleaseTakesEveryRuleBack;
    [Test]
    procedure UseReplacesPreviousSet;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Contract.Rules,
  Atlas.IDE.Welcome.Page.Providers.Rules,
  Atlas.IDE.Welcome.Page.Hosting.Rules;

{ TAtlasWelcomeRulesTests }

procedure TAtlasWelcomeRulesTests.TearDown;
begin
  // Die übrigen Willkommens-Tests setzen die Regeln einmal beim Start (TestSupport): wieder herstellen, sonst
  // lesen sie je nach Reihenfolge nil.
  TAtlasWelcomeRules.Use(TAtlasWelcomeRuleProviders.All);
end;

procedure TAtlasWelcomeRulesTests.UseHandsOutEveryRule;
var
  mSet: TAtlasWelcomeRuleSet;
begin
  mSet := TAtlasWelcomeRuleProviders.All;
  TAtlasWelcomeRules.Use(mSet);
  Assert.IsTrue(TAtlasWelcomeRules.Board = mSet.Board, 'Board');
  Assert.IsTrue(TAtlasWelcomeRules.Work = mSet.Work, 'Work');
  Assert.IsTrue(TAtlasWelcomeRules.Header = mSet.Header, 'Header');
  Assert.IsTrue(TAtlasWelcomeRules.Projects = mSet.Projects, 'Projects');
  Assert.IsTrue(TAtlasWelcomeRules.QuickActions = mSet.QuickActions, 'QuickActions');
  Assert.IsTrue(TAtlasWelcomeRules.Search = mSet.Search, 'Search');
  Assert.IsTrue(TAtlasWelcomeRules.Setup = mSet.Setup, 'Setup');
  Assert.IsTrue(TAtlasWelcomeRules.Status = mSet.Status, 'Status');
  Assert.IsTrue(TAtlasWelcomeRules.Scroll = mSet.Scroll, 'Scroll');
  Assert.IsTrue(TAtlasWelcomeRules.OwnTiles = mSet.OwnTiles, 'OwnTiles');
  Assert.IsTrue(TAtlasWelcomeRules.Board <> nil, 'Board gesetzt');
  Assert.IsTrue(TAtlasWelcomeRules.Status <> nil, 'Status gesetzt');
end;

procedure TAtlasWelcomeRulesTests.ReleaseTakesEveryRuleBack;
begin
  TAtlasWelcomeRules.Use(TAtlasWelcomeRuleProviders.All);
  TAtlasWelcomeRules.Release;
  Assert.IsTrue(TAtlasWelcomeRules.Board = nil, 'Board');
  Assert.IsTrue(TAtlasWelcomeRules.Work = nil, 'Work');
  Assert.IsTrue(TAtlasWelcomeRules.Header = nil, 'Header');
  Assert.IsTrue(TAtlasWelcomeRules.Projects = nil, 'Projects');
  Assert.IsTrue(TAtlasWelcomeRules.QuickActions = nil, 'QuickActions');
  Assert.IsTrue(TAtlasWelcomeRules.Search = nil, 'Search');
  Assert.IsTrue(TAtlasWelcomeRules.Setup = nil, 'Setup');
  Assert.IsTrue(TAtlasWelcomeRules.Status = nil, 'Status');
  Assert.IsTrue(TAtlasWelcomeRules.Scroll = nil, 'Scroll');
  Assert.IsTrue(TAtlasWelcomeRules.OwnTiles = nil, 'OwnTiles');
end;

procedure TAtlasWelcomeRulesTests.UseReplacesPreviousSet;
var
  mFirst: TAtlasWelcomeRuleSet;
begin
  mFirst := TAtlasWelcomeRuleProviders.All;
  TAtlasWelcomeRules.Use(mFirst);
  TAtlasWelcomeRules.Use(Default(TAtlasWelcomeRuleSet));
  Assert.IsTrue(TAtlasWelcomeRules.Board = nil, 'der neue Satz löst den alten ab');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeRulesTests);

end.
