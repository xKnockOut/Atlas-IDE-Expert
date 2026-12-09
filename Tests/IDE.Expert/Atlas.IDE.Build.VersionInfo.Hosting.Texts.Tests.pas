unit Atlas.IDE.Build.VersionInfo.Hosting.Texts.Tests;

// Texte: Fenster „Versionsinfo“ (#790). Jede Id in beiden Sprachen, gleiche Platzhalter; die Sprache folgt Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasVersionInfoTextsTests = class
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
  Atlas.IDE.Build.VersionInfo.Hosting.Texts;

{ TAtlasVersionInfoTextsTests }

procedure TAtlasVersionInfoTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasVersionInfoTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasVersionInfoTextId) to High(TAtlasVersionInfoTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasVersionInfoStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasVersionInfoStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasVersionInfoTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasVersionInfoTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasVersionInfoTextId) to High(TAtlasVersionInfoTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasVersionInfoStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasVersionInfoStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasVersionInfoTextsTests.PlaceholdersFormat;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('10 entries, 2 differ.', TAtlasVersionInfoStrings.Fmt(TAtlasVersionInfoTextId.Summary,
      [10, 2]));
    Assert.AreEqual('Version info: App', TAtlasVersionInfoStrings.Fmt(TAtlasVersionInfoTextId.Title, ['App']));
    Assert.AreEqual('Version info: build number of App increased to 7.',
      TAtlasVersionInfoStrings.Fmt(TAtlasVersionInfoTextId.Incremented, ['App', 7]));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

end.
