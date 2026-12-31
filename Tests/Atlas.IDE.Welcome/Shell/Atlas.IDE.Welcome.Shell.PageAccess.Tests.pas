unit Atlas.IDE.Welcome.Shell.PageAccess.Tests;

// Zugang der Shell zu den Regeln der Seite und zur gemeinsamen Liste der Bereiche (eine bis zum Lösen, danach eine
// neue).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasPageRulesTests = class
  public
    [Test]
    procedure EveryAreaHasRules;
    [Test]
    procedure QuickActionRunsUseTheKey;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeSectionsTests = class
  public
    [Test]
    procedure DefaultIsSharedUntilReleased;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract.QuickActions,
  Atlas.IDE.Welcome.Page.Contract.Sections,
  Atlas.IDE.Welcome.Shell.PageAccess,
  Atlas.IDE.Welcome.Page.Contract;

{ TAtlasPageRulesTests }

procedure TAtlasPageRulesTests.EveryAreaHasRules;
begin
  Assert.IsTrue(TAtlasPageRules.Steps <> nil, 'Steps');
  Assert.IsTrue(TAtlasPageRules.Issues <> nil, 'Issues');
  Assert.IsTrue(TAtlasPageRules.Saved <> nil, 'Saved');
  Assert.IsTrue(TAtlasPageRules.Unsaved <> nil, 'Unsaved');
  Assert.IsTrue(TAtlasPageRules.QuickActions <> nil, 'QuickActions');
  Assert.IsTrue(TAtlasPageRules.News <> nil, 'News');
  Assert.IsTrue(TAtlasPageRules.Trends <> nil, 'Trends');
  Assert.IsTrue(TAtlasPageRules.Hits <> nil, 'Hits');
  Assert.IsTrue(TAtlasPageRules.Cards <> nil, 'Cards');
  Assert.IsTrue(TAtlasPageRules.Layouts <> nil, 'Layouts');
  Assert.IsTrue(TAtlasPageRules.Board <> nil, 'Board');
end;

procedure TAtlasPageRulesTests.QuickActionRunsUseTheKey;
var
  mRuns: IAtlasQuickActionRuns;
  mKeys: Integer;
begin
  mKeys := 0;
  mRuns := TAtlasPageRules.NewQuickActionRuns(
    function(const AProject: string): string
    begin
      Inc(mKeys);
      Result := LowerCase(AProject);
    end);
  Assert.AreEqual<TAtlasQuickActionPhase>(TAtlasQuickActionPhase.Idle, mRuns.State('C:\A.dproj').Phase);
  Assert.IsTrue(mKeys > 0, 'über den Schlüssel');
end;

{ TAtlasWelcomeSectionsTests }

procedure TAtlasWelcomeSectionsTests.DefaultIsSharedUntilReleased;
var
  mFirst: IAtlasWelcomeSections;
begin
  TAtlasWelcomeSections.ReleaseDefault;
  try
    mFirst := TAtlasWelcomeSections.Default;
    Assert.IsTrue(mFirst = TAtlasWelcomeSections.Default, 'dieselbe Liste');
    TAtlasWelcomeSections.ReleaseDefault;
    Assert.IsFalse(mFirst = TAtlasWelcomeSections.Default, 'nach dem Lösen eine neue');
  finally
    TAtlasWelcomeSections.ReleaseDefault;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPageRulesTests);
  TDUnitX.RegisterTestFixture(TAtlasWelcomeSectionsTests);

end.
