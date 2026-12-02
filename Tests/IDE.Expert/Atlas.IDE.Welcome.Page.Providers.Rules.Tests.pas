unit Atlas.IDE.Welcome.Page.Providers.Rules.Tests;

// Regeln der Willkommensseite (#3093): Der Satz der Shell ist vollständig, reicht an die Logik des Features weiter
// und lässt sich für die Ansichten setzen und wieder zurücknehmen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeRuleProvidersTests = class
  public
    [Test]
    procedure AllFillsEveryRule;
    [Test]
    procedure RulesForwardToTheFeature;
    [Test]
    procedure ReleaseClearsTheViews;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract.Rules,
  Atlas.IDE.Welcome.Page.Providers.Rules,
  Atlas.IDE.Welcome.Page.Hosting.Rules,
  Atlas.IDE.Welcome.Page.Greeting,
  Atlas.IDE.Welcome.Page.Trends;

{ TAtlasWelcomeRuleProvidersTests }

procedure TAtlasWelcomeRuleProvidersTests.AllFillsEveryRule;
var
  mSet: TAtlasWelcomeRuleSet;
begin
  mSet := TAtlasWelcomeRuleProviders.All;
  Assert.IsNotNull(mSet.Board, 'Board');
  Assert.IsNotNull(mSet.Work, 'Work');
  Assert.IsNotNull(mSet.Header, 'Header');
  Assert.IsNotNull(mSet.Projects, 'Projects');
  Assert.IsNotNull(mSet.QuickActions, 'QuickActions');
  Assert.IsNotNull(mSet.Search, 'Search');
  Assert.IsNotNull(mSet.Setup, 'Setup');
  Assert.IsNotNull(mSet.Status, 'Status');
end;

procedure TAtlasWelcomeRuleProvidersTests.RulesForwardToTheFeature;
var
  mSet: TAtlasWelcomeRuleSet;
  mHour: Integer;
begin
  mSet := TAtlasWelcomeRuleProviders.All;
  for mHour := 0 to 23 do
  begin
    Assert.IsTrue(mSet.Header.DayTimeOf(mHour) = TAtlasWelcomeGreeting.DayTimeOf(mHour), IntToStr(mHour));
  end;
  Assert.AreEqual(TAtlasWelcomeTrends.ShortCommit('0123456789abcdef'),
    mSet.Status.ShortCommit('0123456789abcdef'));
  Assert.IsTrue(mSet.Board.Same(mSet.Board.Atlas, mSet.Board.Atlas), 'Standardanordnung gleich sich selbst');
end;

procedure TAtlasWelcomeRuleProvidersTests.ReleaseClearsTheViews;
begin
  TAtlasWelcomeRules.Use(TAtlasWelcomeRuleProviders.All);
  try
    Assert.IsNotNull(TAtlasWelcomeRules.Status, 'gesetzt');
    TAtlasWelcomeRules.Release;
    Assert.IsNull(TAtlasWelcomeRules.Status, 'zurückgenommen');
  finally
    // Die übrigen Tests der Ansichten erwarten die Regeln wie nach dem Anmelden.
    TAtlasWelcomeRules.Use(TAtlasWelcomeRuleProviders.All);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeRuleProvidersTests);

end.
