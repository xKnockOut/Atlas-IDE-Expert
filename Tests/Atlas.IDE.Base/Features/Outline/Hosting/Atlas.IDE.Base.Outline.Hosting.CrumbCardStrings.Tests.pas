unit Atlas.IDE.Base.Outline.Hosting.CrumbCardStrings.Tests;

// Texte des Features Popup: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasPopupStringsTests = class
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
  Atlas.IDE.Base.Outline.Hosting.CrumbCardStrings;

{ TAtlasPopupStringsTests }

procedure TAtlasPopupStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasPopupTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasPopupTextId) to High(TAtlasPopupTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasPopupStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasPopupStrings.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasPopupTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasPopupStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasPopupTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasPopupTextId) to High(TAtlasPopupTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasPopupStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasPopupStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasPopupStringsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('LOC 80 (Grenze 60)', 'LOC 80 (limit 60)',
    function: string
    begin
      Result := TAtlasPopupStrings.Fmt(TAtlasPopupTextId.MetricsLimit, ['LOC 80', 60]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPopupStringsTests);

end.
