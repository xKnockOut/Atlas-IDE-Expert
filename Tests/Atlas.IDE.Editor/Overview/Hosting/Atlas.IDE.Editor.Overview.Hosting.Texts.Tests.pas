unit Atlas.IDE.Editor.Overview.Hosting.Texts.Tests;

// Texte des Features Übersichtsleiste und Minimap: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOverviewTextsStringsTests = class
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
  Atlas.IDE.Editor.Overview.Hosting.Texts;

{ TAtlasOverviewTextsStringsTests }

procedure TAtlasOverviewTextsStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasOverviewTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasOverviewTextId) to High(TAtlasOverviewTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasOverviewTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasOverviewTexts.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasOverviewTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasOverviewTextsStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasOverviewTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasOverviewTextId) to High(TAtlasOverviewTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasOverviewTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasOverviewTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasOverviewTextsStringsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('Zeile 42', 'Line 42',
    function: string
    begin
      Result := TAtlasOverviewTexts.Fmt(TAtlasOverviewTextId.OverviewLine, [42]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOverviewTextsStringsTests);

end.
