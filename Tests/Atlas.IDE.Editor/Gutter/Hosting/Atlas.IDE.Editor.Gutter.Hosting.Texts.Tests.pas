unit Atlas.IDE.Editor.Gutter.Hosting.Texts.Tests;

// Texte des Features Rinne: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasGutterTextsTests = class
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
  Atlas.IDE.Editor.Gutter.Hosting.Texts;

{ TAtlasGutterTextsTests }

procedure TAtlasGutterTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasGutterTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasGutterTextId) to High(TAtlasGutterTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasGutterTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasGutterTexts.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasGutterTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasGutterTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasGutterTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasGutterTextId) to High(TAtlasGutterTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasGutterTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasGutterTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasGutterTextsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('Rekursion über 3 Methoden', 'Recursion over 3 methods',
    function: string
    begin
      Result := TAtlasGutterTexts.Fmt(TAtlasGutterTextId.RecursionTipChain, [3]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGutterTextsTests);

end.
