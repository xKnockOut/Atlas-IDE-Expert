unit Atlas.IDE.Help.Topics.Texts.Tests;

// Texte des Moduls Hilfe (#1886): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Help')]
  TAtlasHelpStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Name der Modulseite unter Optionen › Atlas › Module folgt der Sprache (#3569).</summary>
    [Test]
    procedure ModuleNameFollowsLanguage;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Help.Topics.Texts;

{ TAtlasHelpStringsTests }

procedure TAtlasHelpStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasHelpTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasHelpTextId) to High(TAtlasHelpTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasHelpStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasHelpStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasHelpStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasHelpTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasHelpTextId) to High(TAtlasHelpTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasHelpStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasHelpStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasHelpStringsTests.ModuleNameFollowsLanguage;
begin
  AssertModuleName('Hilfe', 'Help',
    function: string
    begin
      Result := TAtlasHelpStrings.Text(TAtlasHelpTextId.ModuleName);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHelpStringsTests);

end.
