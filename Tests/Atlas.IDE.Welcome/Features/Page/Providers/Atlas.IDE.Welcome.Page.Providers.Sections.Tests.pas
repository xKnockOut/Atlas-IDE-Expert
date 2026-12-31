unit Atlas.IDE.Welcome.Page.Providers.Sections.Tests;

// Bereiche der Willkommensseite (#753): Reihenfolge, Ersetzen, Schalter und Beobachter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeSectionsTests = class
  public
    [Test]
    procedure SortsByOrderThenId;
    [Test]
    procedure AddReplacesSameId;
    [Test]
    procedure VisibleFollowsSwitch;
    [Test]
    procedure ListenersHearChanges;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Sections,
  Atlas.IDE.Welcome.Page.Providers.Sections;

function Section(const AId: string; AOrder: Integer; AColumn: TAtlasWelcomeColumn): TAtlasWelcomeSection;
begin
  Result := TAtlasWelcomeSection.Create(AId, AId, AOrder, AColumn, nil);
end;

function Joined(const AIds: TArray<string>): string;
begin
  Result := string.Join(',', AIds);
end;

{ TAtlasWelcomeSectionsTests }

procedure TAtlasWelcomeSectionsTests.SortsByOrderThenId;
var
  mSections: IAtlasWelcomeSections;
begin
  mSections := TAtlasWelcomeSectionList.Create;
  mSections.Add(Section('atlas.news', 20, TAtlasWelcomeColumn.Right));
  mSections.Add(Section('atlas.continue', 10, TAtlasWelcomeColumn.Left));
  mSections.Add(Section('atlas.b', 30, TAtlasWelcomeColumn.Left));
  mSections.Add(Section('atlas.a', 30, TAtlasWelcomeColumn.Left));
  Assert.AreEqual('atlas.continue,atlas.news,atlas.a,atlas.b', Joined(mSections.VisibleIds));
end;

procedure TAtlasWelcomeSectionsTests.AddReplacesSameId;
var
  mSections: IAtlasWelcomeSections;
  mFound: TAtlasWelcomeSection;
begin
  mSections := TAtlasWelcomeSectionList.Create;
  mSections.Add(Section('atlas.news', 20, TAtlasWelcomeColumn.Right));
  mSections.Add(TAtlasWelcomeSection.Create('ATLAS.NEWS', 'Neu in Atlas', 5, TAtlasWelcomeColumn.Right, nil));
  Assert.AreEqual(1, Integer(Length(mSections.All)));
  Assert.IsTrue(mSections.Find('atlas.news', mFound));
  Assert.AreEqual('Neu in Atlas', mFound.Title);
  mSections.Remove('atlas.news');
  Assert.IsFalse(mSections.Find('atlas.news', mFound));
  Assert.AreEqual('', mFound.Id);
end;

procedure TAtlasWelcomeSectionsTests.VisibleFollowsSwitch;
var
  mSections: IAtlasWelcomeSections;
  mShown: Boolean;
begin
  mShown := False;
  mSections := TAtlasWelcomeSectionList.Create;
  mSections.Add(TAtlasWelcomeSection.Create('atlas.tests', 'Tests', 10, TAtlasWelcomeColumn.Right,
    function: Boolean
    begin
      Result := mShown;
    end));
  mSections.Add(Section('atlas.help', 20, TAtlasWelcomeColumn.Right));
  Assert.AreEqual('atlas.help', Joined(mSections.VisibleIds), 'Schalter aus');
  mShown := True;
  Assert.AreEqual('atlas.tests,atlas.help', Joined(mSections.VisibleIds), 'Schalter an');
  Assert.AreEqual(2, Integer(Length(mSections.All)));
end;

procedure TAtlasWelcomeSectionsTests.ListenersHearChanges;
var
  mSections: IAtlasWelcomeSections;
  mHeard: TList<string>;
  mHandle, mVersion: Integer;
begin
  mHeard := nil;
  try
    mHeard := TList<string>.Create;
    mSections := TAtlasWelcomeSectionList.Create;
    mHandle := mSections.AddListener(
      procedure(AId: string)
      begin
        mHeard.Add(AId);
      end);
    mVersion := mSections.Version;
    mSections.Add(Section('atlas.state', 10, TAtlasWelcomeColumn.Right));
    mSections.Changed('atlas.state');
    mSections.Changed;
    Assert.AreEqual(3, Integer(mHeard.Count));
    Assert.AreEqual('', mHeard[0], 'Hinzufügen ändert die Menge');
    Assert.AreEqual('atlas.state', mHeard[1], 'Inhalt eines Bereichs');
    Assert.AreEqual('', mHeard[2]);
    Assert.AreEqual(mVersion + 3, mSections.Version);
    mSections.RemoveListener(mHandle);
    mSections.Changed;
    Assert.AreEqual(3, Integer(mHeard.Count), 'abgemeldet');
  finally
    mHeard.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeSectionsTests);

end.
