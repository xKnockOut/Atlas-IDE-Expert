unit Atlas.IDE.Analysis.Hotspots.Hosting.Texts.Tests;

// Texte des Moduls Analyse (#1455): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasHotspotsStringsTests = class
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
  Atlas.IDE.Analysis.Hotspots.Hosting.Texts;

{ TAtlasHotspotsStringsTests }

procedure TAtlasHotspotsStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasHotspotsTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasHotspotsTextId) to High(TAtlasHotspotsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasHotspotsStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasHotspotsStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasHotspotsStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasHotspotsTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasHotspotsTextId) to High(TAtlasHotspotsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasHotspotsStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasHotspotsStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasHotspotsStringsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('Verlauf von Kern: 12 Commits im Zeitraum', 'History of Kern: 12 commits in the period',
    function: string
    begin
      Result := TAtlasHotspotsStrings.Fmt(TAtlasHotspotsTextId.HotspotsHistoryOf, ['Kern', 12]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHotspotsStringsTests);

end.
