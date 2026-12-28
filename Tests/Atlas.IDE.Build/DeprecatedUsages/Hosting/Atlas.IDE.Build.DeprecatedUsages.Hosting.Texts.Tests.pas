unit Atlas.IDE.Build.DeprecatedUsages.Hosting.Texts.Tests;

// Texte: Fenster „Veraltete Aufrufe“ (#568). Jede Id in beiden Sprachen, gleiche Platzhalter; die Sprache folgt Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasDeprecatedTextsTests = class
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
  Atlas.IDE.Build.DeprecatedUsages.Hosting.Texts;

procedure TAtlasDeprecatedTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasDeprecatedTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasDeprecatedTextId) to High(TAtlasDeprecatedTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasDeprecatedStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasDeprecatedStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasDeprecatedTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasDeprecatedTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasDeprecatedTextId) to High(TAtlasDeprecatedTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasDeprecatedStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasDeprecatedStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasDeprecatedTextsTests.PlaceholdersFormat;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('2 symbols with 5 uses.', TAtlasDeprecatedStrings.Fmt(TAtlasDeprecatedTextId.Summary, [2, 5]));
    Assert.AreEqual('Replace Old with New: 3 places.',
      TAtlasDeprecatedStrings.Fmt(TAtlasDeprecatedTextId.PreviewHint, ['Old', 'New', 3]));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

end.
