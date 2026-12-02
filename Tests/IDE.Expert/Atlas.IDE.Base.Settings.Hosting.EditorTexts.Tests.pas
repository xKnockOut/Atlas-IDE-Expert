unit Atlas.IDE.Base.Settings.Hosting.EditorTexts.Tests;

// Tests für die Texte der Optionsseiten zu Editor-Funktionen (#2935): Auswahl „Regionen beim Öffnen“ passend zu den
// Werten der Einstellung (#1814), beide Sprachen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSettingsEditorTextsTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RegionFoldChoicesMatchSettingValues;
    [Test]
    procedure EnglishTexts;
  end;

implementation

uses
  Atlas.Plugin.Localization.Language,
  Atlas.Plugin.Settings.Exchange,
  Atlas.IDE.Base.Settings.Hosting.EditorTexts;

{ TAtlasSettingsEditorTextsTests }

procedure TAtlasSettingsEditorTextsTests.TearDown;
begin
  TAtlasTextLanguage.Current := TAtlasLanguage.German;
end;

procedure TAtlasSettingsEditorTextsTests.RegionFoldChoicesMatchSettingValues;
var
  mChoices: TArray<string>;
begin
  TAtlasTextLanguage.Current := TAtlasLanguage.German;
  mChoices := TAtlasSettingsEditorTexts.RegionFoldChoices;
  Assert.AreEqual(Integer(Length(cAtlasRegionFoldModes)), Integer(Length(mChoices)));
  Assert.AreEqual('unverändert lassen', mChoices[0], 'keep steht vorn');
  Assert.AreEqual('aus (auch keine Befehle)', mChoices[3], 'off steht hinten');
end;

procedure TAtlasSettingsEditorTextsTests.EnglishTexts;
begin
  TAtlasTextLanguage.Current := TAtlasLanguage.English;
  Assert.AreEqual('collapse all', TAtlasSettingsEditorTexts.RegionFoldChoices[1]);
  Assert.AreEqual('Large blocks can be collapsed',
    TAtlasSettingsEditorTexts.Text(TAtlasSettingsEditorText.BlockFolds));
  Assert.AreEqual('Learn from usage (Tab and Esc count)',
    TAtlasSettingsEditorTexts.Text(TAtlasSettingsEditorText.SuggestionsLearnFromUsage));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsEditorTextsTests);

end.
