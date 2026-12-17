unit Atlas.IDE.Base.Platform.StatusBar.Texts.Tests;

// Texte des Features Statusleiste: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasStatusBarStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Fmt setzt das Alter der Prüfung an die Stelle, die die Sprache verlangt.</summary>
    [Test]
    procedure FmtPlacesTheAgeByLanguage;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Base.Platform.StatusBar.Texts;

{ TAtlasStatusBarStringsTests }

procedure TAtlasStatusBarStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasStatusBarTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasStatusBarTextId) to High(TAtlasStatusBarTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasStatusBarStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasStatusBarStrings.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasStatusBarTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasStatusBarStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasStatusBarTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasStatusBarTextId) to High(TAtlasStatusBarTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasStatusBarStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasStatusBarStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasStatusBarStringsTests.FmtPlacesTheAgeByLanguage;
begin
  AssertModuleName('geprüft vor 5 min', 'checked 5 min ago',
    function: string
    begin
      Result := TAtlasStatusBarStrings.Fmt(TAtlasStatusBarTextId.StatusBarCheckedAgo, ['5 min']);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStatusBarStringsTests);

end.
