unit Atlas.IDE.Analysis.UnitSplit.Hosting.Texts.Tests;

// Texte des Dialogs „Unit aufteilen“ (#2154): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasUnitSplitStringsTests = class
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
  Atlas.IDE.Analysis.UnitSplit.Hosting.Texts;

{ TAtlasUnitSplitStringsTests }

procedure TAtlasUnitSplitStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasUnitSplitTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasUnitSplitTextId) to High(TAtlasUnitSplitTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasUnitSplitStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasUnitSplitStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasUnitSplitStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasUnitSplitTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasUnitSplitTextId) to High(TAtlasUnitSplitTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasUnitSplitStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasUnitSplitStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasUnitSplitStringsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('Kern (120 Codezeilen)', 'Kern (120 code lines)',
    function: string
    begin
      Result := TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitGroupCaption, ['Kern', 120]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitSplitStringsTests);

end.
