unit Atlas.IDE.Bookmarks.Marks.Hosting.SettingsTexts.Tests;

// Texte der Lesezeichen im Optionsdialog: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasMarksSettingsTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Bookmarks.Marks.Hosting.SettingsTexts;

{ TAtlasMarksSettingsTextsTests }

procedure TAtlasMarksSettingsTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasMarksSettingsTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasMarksSettingsTextId) to High(TAtlasMarksSettingsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasMarksSettingsTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasMarksSettingsTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMarksSettingsTextsTests);

end.
