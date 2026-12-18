unit Atlas.IDE.Analysis.SymbolPath.Hosting.Texts.Tests;

// Texte des Moduls Analyse (#1455): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasSymbolPathSearchTextsTests = class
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
  Atlas.IDE.Analysis.SymbolPath.Hosting.Texts;

{ TAtlasSymbolPathSearchTextsTests }

procedure TAtlasSymbolPathSearchTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasSymbolPathSearchTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasSymbolPathSearchTextId) to High(TAtlasSymbolPathSearchTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasSymbolPathSearchTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasSymbolPathSearchTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasSymbolPathSearchTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasSymbolPathSearchTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasSymbolPathSearchTextId) to High(TAtlasSymbolPathSearchTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasSymbolPathSearchTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasSymbolPathSearchTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasSymbolPathSearchTextsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('Weg von TA.Run nach TB.Save', 'Path from TA.Run to TB.Save',
    function: string
    begin
      Result := TAtlasSymbolPathSearchTexts.Fmt(TAtlasSymbolPathSearchTextId.SymbolPathTitle, ['TA.Run', 'TB.Save']);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSymbolPathSearchTextsTests);

end.
