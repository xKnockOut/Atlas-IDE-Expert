unit Atlas.IDE.Build.ErrorInsight.Hosting.Texts.Tests;

// Texte: Vergleich mit der Error Insight (#567). Jede Id in beiden Sprachen, gleiche Platzhalter; die Sprache folgt
// Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasInsightTextsTests = class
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
  Atlas.IDE.Build.ErrorInsight.Hosting.Texts;

{ TAtlasInsightTextsTests }

procedure TAtlasInsightTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasInsightTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasInsightTextId) to High(TAtlasInsightTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasInsightStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasInsightStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasInsightTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasInsightTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasInsightTextId) to High(TAtlasInsightTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasInsightStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasInsightStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasInsightTextsTests.PlaceholdersFormat;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Error Insight: 4 unconfirmed', TAtlasInsightStrings.Fmt(TAtlasInsightTextId.StatusText, [4]));
    Assert.IsTrue(Pos('4 errors', TAtlasInsightStrings.Fmt(TAtlasInsightTextId.StatusHint, [4])) > 0,
      'Anzahl im Hinweis');
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Error Insight: 4 unbestätigt', TAtlasInsightStrings.Fmt(TAtlasInsightTextId.StatusText, [4]));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInsightTextsTests);

end.
