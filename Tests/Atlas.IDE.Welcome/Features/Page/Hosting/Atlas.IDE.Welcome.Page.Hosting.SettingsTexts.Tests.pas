unit Atlas.IDE.Welcome.Page.Hosting.SettingsTexts.Tests;

// Texte der Willkommensseite im Optionsdialog: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeSettingsTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Welcome.Page.Hosting.SettingsTexts;

{ TAtlasWelcomeSettingsTextsTests }

procedure TAtlasWelcomeSettingsTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasWelcomeSettingsTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasWelcomeSettingsTextId) to High(TAtlasWelcomeSettingsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasWelcomeSettingsTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasWelcomeSettingsTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeSettingsTextsTests);

end.
