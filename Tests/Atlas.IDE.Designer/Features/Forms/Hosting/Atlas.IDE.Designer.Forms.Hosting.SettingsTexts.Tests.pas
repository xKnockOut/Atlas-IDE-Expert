unit Atlas.IDE.Designer.Forms.Hosting.SettingsTexts.Tests;

// Texte des Designers im Optionsdialog: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerSettingsTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    /// <summary>Englische Texte ohne deutsche Anführungszeichen (#4607).</summary>
    [Test]
    procedure EnglishUsesEnglishQuotes;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Designer.Forms.Hosting.SettingsTexts;

{ TAtlasDesignerSettingsTextsTests }

procedure TAtlasDesignerSettingsTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasDesignerSettingsTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasDesignerSettingsTextId) to High(TAtlasDesignerSettingsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasDesignerSettingsTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasDesignerSettingsTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasDesignerSettingsTextsTests.EnglishUsesEnglishQuotes;
var
  mId: TAtlasDesignerSettingsTextId;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    for mId := Low(TAtlasDesignerSettingsTextId) to High(TAtlasDesignerSettingsTextId) do
    begin
      Assert.IsFalse(TAtlasDesignerSettingsTexts.Text(mId).Contains(#$201E), TAtlasDesignerSettingsTexts.Text(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDesignerSettingsTextsTests);

end.
