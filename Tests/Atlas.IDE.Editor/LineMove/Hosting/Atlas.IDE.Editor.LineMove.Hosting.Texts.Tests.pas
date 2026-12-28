unit Atlas.IDE.Editor.LineMove.Hosting.Texts.Tests;

// Texte von „Zeilen verschieben und duplizieren“ (#634): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasLineMoveTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Editor.LineMove.Hosting.Texts;

{ TAtlasLineMoveTextsTests }

procedure TAtlasLineMoveTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasLineMoveTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasLineMoveTextId) to High(TAtlasLineMoveTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasLineMoveTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasLineMoveTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasLineMoveTextsTests.FollowsLanguageOfBase;
var
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasLineMoveTexts.Text(TAtlasLineMoveTextId.NoNeighbour);
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreNotEqual(mGerman, TAtlasLineMoveTexts.Text(TAtlasLineMoveTextId.NoNeighbour));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineMoveTextsTests);

end.
