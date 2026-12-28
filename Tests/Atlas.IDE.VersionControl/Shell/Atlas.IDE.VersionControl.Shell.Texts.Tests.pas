unit Atlas.IDE.VersionControl.Shell.Texts.Tests;

// Texte der Shell des Moduls Versionsverwaltung (#1905): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasVcsShellTextsTests = class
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
  Atlas.IDE.VersionControl.Shell.Texts;

{ TAtlasVcsShellTextsTests }

procedure TAtlasVcsShellTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasVcsShellTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasVcsShellTextId) to High(TAtlasVcsShellTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasVcsShellTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasVcsShellTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasVcsShellTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasVcsShellTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasVcsShellTextId) to High(TAtlasVcsShellTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasVcsShellTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasVcsShellTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasVcsShellTextsTests.ModuleNameFollowsLanguage;
begin
  AssertModuleName('Versionsverwaltung', 'Version control',
    function: string
    begin
      Result := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.ModuleName);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsShellTextsTests);

end.
