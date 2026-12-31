unit Atlas.IDE.Tracker.Core.Texts.Tests;

// Meldungen der Adapter des Trackers: jede Id in beiden Sprachen mit genau einem Platzhalter (#1455).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerCoreTextsTests = class
  public
    [Test]
    procedure EveryTextNamesItsArgumentInBothLanguages;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Core.Texts;

{ TAtlasTrackerCoreTextsTests }

procedure TAtlasTrackerCoreTextsTests.EveryTextNamesItsArgumentInBothLanguages;
var
  mId: TAtlasTrackerCoreTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasTrackerCoreTextId) to High(TAtlasTrackerCoreTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasTrackerCoreTexts.Fmt(mId, ['Xy9']);
      Assert.EndsWith(': Xy9', mGerman);
      TAtlasStrings.Language := TAtlasLanguage.English;
      Assert.EndsWith(': Xy9', TAtlasTrackerCoreTexts.Fmt(mId, ['Xy9']));
      Assert.AreNotEqual(mGerman, TAtlasTrackerCoreTexts.Fmt(mId, ['Xy9']));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerCoreTextsTests);

end.
