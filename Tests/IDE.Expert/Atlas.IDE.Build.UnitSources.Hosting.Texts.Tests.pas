unit Atlas.IDE.Build.UnitSources.Hosting.Texts.Tests;

// Texte des Suchpfad-Doktors (#2624): Jede Id in beiden Sprachen, die Sprache folgt Base, die Texte mit Platzhaltern.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasUnitSourcesTextsTests = class
  private
    FSaved: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure PlaceholdersTakeTheirArguments;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.UnitSources.Hosting.Texts;

{ TAtlasUnitSourcesTextsTests }

procedure TAtlasUnitSourcesTextsTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
end;

procedure TAtlasUnitSourcesTextsTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasUnitSourcesTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasUnitSourcesTextId;
  mGerman: string;
begin
  for mId := Low(TAtlasUnitSourcesTextId) to High(TAtlasUnitSourcesTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasUnitSourcesStrings.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    AssertTextPair(mGerman, TAtlasUnitSourcesStrings.Text(mId), Ord(mId));
  end;
end;

procedure TAtlasUnitSourcesTextsTests.FollowsLanguageOfBase;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('gewinnt', TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.RoleWins));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('wins', TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.RoleWins));
end;

procedure TAtlasUnitSourcesTextsTests.PlaceholdersTakeTheirArguments;
begin
  Assert.AreEqual('Search path doctor: App.dproj', TAtlasUnitSourcesStrings.Fmt(TAtlasUnitSourcesTextId.Title,
    ['App.dproj']));
  Assert.AreEqual('3 findings in 12 examined units.', TAtlasUnitSourcesStrings.Fmt(TAtlasUnitSourcesTextId.Summary,
    [3, 12]));
  Assert.AreEqual('No findings in 12 examined units.',
    TAtlasUnitSourcesStrings.Fmt(TAtlasUnitSourcesTextId.SummaryNone, [12]));
  Assert.AreEqual('Uncertain: 2 folders with an open macro were not read.',
    TAtlasUnitSourcesStrings.Fmt(TAtlasUnitSourcesTextId.Uncertain, [2]));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitSourcesTextsTests);

end.
