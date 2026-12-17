unit Atlas.IDE.Base.Settings.Hosting.Texts.Tests;

// Texte des Features Einstellungen: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSettingsStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Fmt setzt die Werte in den Text der aktuellen Sprache ein.</summary>
    [Test]
    procedure FmtInsertsValues;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Base.Settings.Hosting.Texts;

{ TAtlasSettingsStringsTests }

procedure TAtlasSettingsStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasSettingsTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasSettingsTextId) to High(TAtlasSettingsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasSettingsStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasSettingsStrings.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasSettingsTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasSettingsStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasSettingsTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasSettingsTextId) to High(TAtlasSettingsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasSettingsStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasSettingsStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasSettingsStringsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('Verwendet: /opt/atlas/AtlasServer (gefunden)', 'In use: /opt/atlas/AtlasServer (found)',
    function: string
    begin
      Result := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsServerFound, ['/opt/atlas/AtlasServer']);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsStringsTests);

end.
