unit Atlas.IDE.Editor.Hide.Hosting.Texts.Tests;

// Texte des Features Ausblenden: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasHideTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Fmt setzt die Werte in den Text der aktuellen Sprache ein.</summary>
    [Test]
    procedure FmtInsertsValues;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Editor.Hide.Hosting.Texts;

{ TAtlasHideTextsTests }

procedure TAtlasHideTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasHideTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasHideTextId) to High(TAtlasHideTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasHideTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasHideTexts.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasHideTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasHideTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasHideTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasHideTextId) to High(TAtlasHideTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasHideTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasHideTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasHideTextsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('Log überall ausblenden', 'Hide Log everywhere',
    function: string
    begin
      Result := TAtlasHideTexts.Fmt(TAtlasHideTextId.HideEverywhere, ['Log']);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHideTextsTests);

end.
