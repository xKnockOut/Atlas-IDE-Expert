unit Atlas.IDE.Search.Query.Hosting.Texts.Tests;

// Texte des Fensters „Atlas-Abfrage“ (#1455): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasQueryStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure FormattedTextsFollowLanguage;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Search.Query.Hosting.Texts;

{ TAtlasQueryStringsTests }

procedure TAtlasQueryStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasQueryTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasQueryTextId) to High(TAtlasQueryTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasQueryStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasQueryStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasQueryStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasQueryTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasQueryTextId) to High(TAtlasQueryTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasQueryStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasQueryStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasQueryStringsTests.FormattedTextsFollowLanguage;
begin
  AssertInBothLanguages('7 Zeilen als CSV in die Zwischenablage kopiert.', 'Copied 7 rows as CSV to the clipboard.',
    function: string
    begin
      Result := TAtlasQueryStrings.Fmt(TAtlasQueryTextId.QueryCopied, [7]);
    end);
  AssertInBothLanguages('In atlas.json als Regel query:gross gespeichert.', 'Saved in atlas.json as rule query:gross.',
    function: string
    begin
      Result := TAtlasQueryStrings.Fmt(TAtlasQueryTextId.QueryRuleSaved, ['atlas.json', 'gross']);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQueryStringsTests);

end.
