unit Atlas.IDE.Welcome.Shell.Texts.Tests;

// Texte der Shell der Willkommensseite (#1455): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeShellStringsTests = class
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
  Atlas.IDE.Welcome.Shell.Texts;

{ TAtlasWelcomeShellStringsTests }

procedure TAtlasWelcomeShellStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasWelcomeShellTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasWelcomeShellTextId) to High(TAtlasWelcomeShellTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasWelcomeShellStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasWelcomeShellStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasWelcomeShellStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasWelcomeShellTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasWelcomeShellTextId) to High(TAtlasWelcomeShellTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasWelcomeShellStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasWelcomeShellStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasWelcomeShellStringsTests.ModuleNameFollowsLanguage;
begin
  AssertModuleName('Willkommensseite', 'Welcome page',
    function: string
    begin
      Result := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.ModuleName);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeShellStringsTests);

end.
