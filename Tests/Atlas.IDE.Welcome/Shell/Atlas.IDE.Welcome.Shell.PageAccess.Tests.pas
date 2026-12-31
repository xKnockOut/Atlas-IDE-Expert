unit Atlas.IDE.Welcome.Shell.PageAccess.Tests;

// Zugang der Shell zu den Regeln der Seite; je Seite eine eigene Liste der Bereiche.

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
  TAtlasNewSectionsTests = class
  public
    [Test]
    procedure EveryPageGetsItsOwnList;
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

{ TAtlasNewSectionsTests }

procedure TAtlasNewSectionsTests.EveryPageGetsItsOwnList;
var
  mFirst, mSecond: IAtlasWelcomeSections;
begin
  mFirst := TAtlasPageRules.NewSections;
  mSecond := TAtlasPageRules.NewSections;
  mFirst.Add(TAtlasWelcomeSection.Create('atlas.x', 'X', 10, TAtlasWelcomeColumn.Left, nil));
  Assert.AreEqual(1, Integer(Length(mFirst.All)));
  Assert.AreEqual(0, Integer(Length(mSecond.All)), 'unabhängig von der ersten');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPageRulesTests);
  TDUnitX.RegisterTestFixture(TAtlasNewSectionsTests);

end.
