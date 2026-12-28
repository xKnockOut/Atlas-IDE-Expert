/// <summary>Texte des Fensters „Atlas-Vergleich“ (#2055): jede Kennung in beiden Sprachen, gleiche
/// Platzhalter.</summary>
unit Atlas.IDE.VersionControl.UnitCompare.Hosting.Texts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TAtlasUnitCompareTexts.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasUnitCompareTextsTests = class
  public
    /// <summary>Jeder Text ist in beiden Sprachen da und hat dieselben Platzhalter.</summary>
    [Test]
    procedure EveryTextExistsInBothLanguages;
    /// <summary>Ein Wechsel der Sprache in Base gilt sofort.</summary>
    [Test]
    procedure FollowsLanguageOfBase;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Texts;

{ TAtlasUnitCompareTextsTests }

procedure TAtlasUnitCompareTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasUnitCompareTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasUnitCompareTextId) to High(TAtlasUnitCompareTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasUnitCompareTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasUnitCompareTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasUnitCompareTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasUnitCompareTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasUnitCompareTextId) to High(TAtlasUnitCompareTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasUnitCompareTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasUnitCompareTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitCompareTextsTests);

end.
