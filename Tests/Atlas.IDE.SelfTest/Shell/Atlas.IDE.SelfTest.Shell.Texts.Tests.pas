unit Atlas.IDE.SelfTest.Shell.Texts.Tests;

// Texte des Moduls Selbsttest (#3638): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasSelfTestStringsTests = class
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
  Atlas.IDE.SelfTest.Shell.Texts;

{ TAtlasSelfTestStringsTests }

procedure TAtlasSelfTestStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasSelfTestTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasSelfTestTextId) to High(TAtlasSelfTestTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasSelfTestStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasSelfTestStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasSelfTestStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasSelfTestTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasSelfTestTextId) to High(TAtlasSelfTestTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasSelfTestStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasSelfTestStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasSelfTestStringsTests.ModuleNameFollowsLanguage;
begin
  AssertModuleName('Selbsttest', 'Self-test',
    function: string
    begin
      Result := TAtlasSelfTestStrings.Text(TAtlasSelfTestTextId.ModuleName);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelfTestStringsTests);

end.
