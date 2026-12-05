unit Atlas.IDE.Build.Shell.Texts.Tests;

// Texte: Optionsseite, Befehle und Menü des Moduls Build-Werkzeuge. Jede Id in beiden Sprachen, gleiche
// Platzhalter; die Sprache folgt Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasBuildTextsTests = class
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
  Atlas.IDE.Build.Shell.Texts;

{ TAtlasBuildTextsTests }

procedure TAtlasBuildTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasBuildTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasBuildTextId) to High(TAtlasBuildTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasBuildTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasBuildTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasBuildTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasBuildTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasBuildTextId) to High(TAtlasBuildTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasBuildTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasBuildTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasBuildTextsTests.ModuleNameFollowsLanguage;
begin
  AssertModuleName('Build-Werkzeuge', 'Build tools',
    function: string
    begin
      Result := TAtlasBuildTexts.Text(TAtlasBuildTextId.ModuleName);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuildTextsTests);

end.
