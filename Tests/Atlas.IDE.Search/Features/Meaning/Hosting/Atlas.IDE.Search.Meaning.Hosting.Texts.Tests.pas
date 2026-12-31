unit Atlas.IDE.Search.Meaning.Hosting.Texts.Tests;

// Texte der Suche nach Bedeutung (#2294): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasMeaningStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FormattedTextsFollowLanguage;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Search.Meaning.Hosting.Texts;

{ TAtlasMeaningStringsTests }

procedure TAtlasMeaningStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasMeaningTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasMeaningTextId) to High(TAtlasMeaningTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasMeaningStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasMeaningStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasMeaningStringsTests.FormattedTextsFollowLanguage;
begin
  AssertInBothLanguages('Bedeutung „Rabatt“ · 3 Stellen · ohne KI', 'Meaning “Rabatt” · 3 places · without AI',
    function: string
    begin
      Result := TAtlasMeaningStrings.Fmt(TAtlasMeaningTextId.ListTitle, ['Rabatt', 3]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMeaningStringsTests);

end.
