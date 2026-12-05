unit Atlas.UI.Welcome.Strings.Tests;

// Texte des Moduls Willkommensseite (#1455): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure LocalTimeEmptyWithoutTime;
    /// <summary>Name der Modulseite unter Optionen › Atlas › Module folgt der Sprache (#3569).</summary>
    [Test]
    procedure ModuleNameFollowsLanguage;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.UI.Welcome.Strings,
  System.SysUtils;

{ TAtlasWelcomeStringsTests }

procedure TAtlasWelcomeStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasWelcomeTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasWelcomeTextId) to High(TAtlasWelcomeTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasWelcomeStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasWelcomeStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasWelcomeStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasWelcomeTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasWelcomeTextId) to High(TAtlasWelcomeTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasWelcomeStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasWelcomeStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasWelcomeStringsTests.LocalTimeEmptyWithoutTime;
begin
  Assert.AreEqual('', TAtlasWelcomeStrings.LocalTime(0));
  Assert.AreNotEqual('', TAtlasWelcomeStrings.LocalTime(EncodeDate(2026, 11, 21)));
end;

procedure TAtlasWelcomeStringsTests.ModuleNameFollowsLanguage;
begin
  AssertModuleName('Willkommensseite', 'Welcome page',
    function: string
    begin
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.ModuleName);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeStringsTests);

end.
