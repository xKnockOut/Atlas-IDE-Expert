unit Atlas.IDE.Base.Platform.Generate.Texts.Tests;

// Texte des Features Codeerzeugung: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasGenerateStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Fmt setzt den frei getippten Text in die Anführungszeichen der Sprache.</summary>
    [Test]
    procedure FmtQuotesTheFreeText;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Base.Platform.Generate.Texts;

{ TAtlasGenerateStringsTests }

procedure TAtlasGenerateStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasGenerateTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasGenerateTextId) to High(TAtlasGenerateTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasGenerateStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasGenerateStrings.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasGenerateTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasGenerateStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasGenerateTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasGenerateTextId) to High(TAtlasGenerateTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasGenerateStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasGenerateStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasGenerateStringsTests.FmtQuotesTheFreeText;
begin
  AssertModuleName('„TList<T>“ verwenden', 'Use “TList<T>”',
    function: string
    begin
      Result := TAtlasGenerateStrings.Fmt(TAtlasGenerateTextId.GenerateFreeText, ['TList<T>']);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGenerateStringsTests);

end.
