unit Atlas.IDE.Tests.Testing.Hosting.SettingsTexts.Tests;

// Texte der Einstellungen des Moduls Tests (#1455): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestsSettingsTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Tests.Testing.Hosting.SettingsTexts;

{ TAtlasTestsSettingsTextsTests }

procedure TAtlasTestsSettingsTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasTestsSettingsTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasTestsSettingsTextId) to High(TAtlasTestsSettingsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasTestsSettingsTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasTestsSettingsTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTestsSettingsTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasTestsSettingsTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasTestsSettingsTextId) to High(TAtlasTestsSettingsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasTestsSettingsTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasTestsSettingsTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestsSettingsTextsTests);

end.
