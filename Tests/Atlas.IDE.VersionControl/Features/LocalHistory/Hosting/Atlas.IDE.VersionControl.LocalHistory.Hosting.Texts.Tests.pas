/// <summary>Texte des Fensters „Atlas-Lokaler Verlauf“ (#4005): jede Kennung in beiden Sprachen, gleiche Platzhalter.
/// </summary>
unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Texts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TAtlasLocalHistoryTexts.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryTextsTests = class
  public
    /// <summary>Jeder Text ist in beiden Sprachen da und hat dieselben Platzhalter.</summary>
    [Test]
    procedure EveryTextExistsInBothLanguages;
    /// <summary>Ein Stück bekommt seinen eigenen Text, mehrere die Zahl.</summary>
    [Test]
    procedure CountedKnowsOne;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Texts;

{ TAtlasLocalHistoryTextsTests }

procedure TAtlasLocalHistoryTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasLocalHistoryTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasLocalHistoryTextId) to High(TAtlasLocalHistoryTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasLocalHistoryTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasLocalHistoryTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasLocalHistoryTextsTests.CountedKnowsOne;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('1 Stand', TAtlasLocalHistoryTexts.Counted(TAtlasLocalHistoryTextId.StandOne,
      TAtlasLocalHistoryTextId.StandMany, 1));
    Assert.AreEqual('0 Stände', TAtlasLocalHistoryTexts.Counted(TAtlasLocalHistoryTextId.StandOne,
      TAtlasLocalHistoryTextId.StandMany, 0));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryTextsTests);

end.
