unit Atlas.IDE.VersionControl.Settings.Hosting.Texts.Tests;


interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasVcsSettingsTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Werte stehen in der Sprache der Oberfläche an ihrer Stelle im Satz.</summary>
    [Test]
    procedure PlaceholdersTakeTheirValues;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.VersionControl.Settings.Hosting.Texts;

{ TAtlasVcsSettingsTextsTests }

procedure TAtlasVcsSettingsTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasVcsSettingsTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasVcsSettingsTextId) to High(TAtlasVcsSettingsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasVcsSettingsTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasVcsSettingsTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasVcsSettingsTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasVcsSettingsTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasVcsSettingsTextId) to High(TAtlasVcsSettingsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasVcsSettingsTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasVcsSettingsTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasVcsSettingsTextsTests.PlaceholdersTakeTheirValues;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('App · Git, aber git.exe fehlt',
      TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsProjectToolMissing, ['App', 'Git', 'git.exe']));
    Assert.AreEqual('startet nicht (Exit-Code 3)',
      TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsToolStartFailed, [3]));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('App · Git, but git.exe is missing',
      TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsProjectToolMissing, ['App', 'Git', 'git.exe']));
    Assert.AreEqual('does not start (exit code 3)',
      TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsToolStartFailed, [3]));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsSettingsTextsTests);

end.
