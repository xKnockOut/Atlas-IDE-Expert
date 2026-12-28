unit Atlas.IDE.Build.ConditionalSymbols.Hosting.Texts.Tests;

// Texte des Fensters „Bedingte Symbole“ (#572): Jede Id in beiden Sprachen, die Sprache folgt Base, die Texte mit
// Platzhaltern.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasConditionalSymbolsTextsTests = class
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
  Atlas.IDE.Build.ConditionalSymbols.Hosting.Texts;

{ TAtlasConditionalSymbolsTextsTests }

procedure TAtlasConditionalSymbolsTextsTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
end;

procedure TAtlasConditionalSymbolsTextsTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasConditionalSymbolsTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasConditionalTextId;
  mGerman: string;
begin
  for mId := Low(TAtlasConditionalTextId) to High(TAtlasConditionalTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasConditionalStrings.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    AssertTextPair(mGerman, TAtlasConditionalStrings.Text(mId), Ord(mId));
  end;
end;

procedure TAtlasConditionalSymbolsTextsTests.FollowsLanguageOfBase;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('unbekannt', TAtlasConditionalStrings.Text(TAtlasConditionalTextId.StatusUnknown));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('unknown', TAtlasConditionalStrings.Text(TAtlasConditionalTextId.StatusUnknown));
end;

procedure TAtlasConditionalSymbolsTextsTests.PlaceholdersTakeTheirArguments;
begin
  Assert.AreEqual('Conditional symbols: App.dproj', TAtlasConditionalStrings.Fmt(TAtlasConditionalTextId.Title,
    ['App.dproj']));
  Assert.AreEqual('3 findings in 12 files.', TAtlasConditionalStrings.Fmt(TAtlasConditionalTextId.Summary, [3, 12]));
  Assert.AreEqual('No findings in 12 files.', TAtlasConditionalStrings.Fmt(TAtlasConditionalTextId.SummaryNone, [12]));
  Assert.AreEqual('project options (2 of 3 configurations)',
    TAtlasConditionalStrings.Fmt(TAtlasConditionalTextId.SetByOptionsSome, [2, 3]));
  Assert.AreEqual('{$DEFINE} (2)', TAtlasConditionalStrings.Fmt(TAtlasConditionalTextId.SetByDefine, [2]));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConditionalSymbolsTextsTests);

end.
