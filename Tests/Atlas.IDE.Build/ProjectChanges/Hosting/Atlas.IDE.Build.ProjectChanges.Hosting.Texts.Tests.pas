unit Atlas.IDE.Build.ProjectChanges.Hosting.Texts.Tests;

// Texte: Fenster „Projektänderungen“ (#561). Jede Id in beiden Sprachen, gleiche Platzhalter; die Sprache folgt Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasProjectChangesTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Texte mit Platzhaltern (%s, %d) bleiben nach Format lesbar.</summary>
    [Test]
    procedure PlaceholdersFormat;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.ProjectChanges.Hosting.Texts;

{ TAtlasProjectChangesTextsTests }

procedure TAtlasProjectChangesTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasProjectChangesTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasProjectChangesTextId) to High(TAtlasProjectChangesTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasProjectChangesStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasProjectChangesStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasProjectChangesTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasProjectChangesTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasProjectChangesTextId) to High(TAtlasProjectChangesTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasProjectChangesStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasProjectChangesStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasProjectChangesTextsTests.PlaceholdersFormat;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('3 changes.', TAtlasProjectChangesStrings.Fmt(TAtlasProjectChangesTextId.Summary, [3]));
    Assert.AreEqual('Project changes: App', TAtlasProjectChangesStrings.Fmt(TAtlasProjectChangesTextId.Title,
      ['App']));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProjectChangesTextsTests);

end.
