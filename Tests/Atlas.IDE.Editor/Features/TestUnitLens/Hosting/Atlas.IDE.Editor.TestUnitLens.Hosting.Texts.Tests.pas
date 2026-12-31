unit Atlas.IDE.Editor.TestUnitLens.Hosting.Texts.Tests;

// Texte des Features Testunit-Lens: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasTestUnitLensTextsTests = class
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
  Atlas.IDE.Editor.TestUnitLens.Hosting.Texts;

{ TAtlasTestUnitLensTextsTests }

procedure TAtlasTestUnitLensTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasTestUnitLensTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasTestUnitLensTextId) to High(TAtlasTestUnitLensTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasTestUnitLensTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasTestUnitLensTexts.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasTestUnitLensTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasTestUnitLensTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasTestUnitLensTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasTestUnitLensTextId) to High(TAtlasTestUnitLensTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasTestUnitLensTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasTestUnitLensTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasTestUnitLensTextsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('→ Testunit Main.Tests', '→ Test unit Main.Tests',
    function: string
    begin
      Result := TAtlasTestUnitLensTexts.Fmt(TAtlasTestUnitLensTextId.TestUnitLensTest, ['Main.Tests']);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestUnitLensTextsTests);

end.
