unit Atlas.IDE.Analysis.UnitRelations.Hosting.Texts.Tests;

// Texte des Moduls Analyse (#1455): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasUnitRelationsStringsTests = class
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
  Atlas.IDE.Analysis.UnitRelations.Hosting.Texts;

{ TAtlasUnitRelationsStringsTests }

procedure TAtlasUnitRelationsStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasUnitRelationsTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasUnitRelationsTextId) to High(TAtlasUnitRelationsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasUnitRelationsStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasUnitRelationsStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasUnitRelationsStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasUnitRelationsTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasUnitRelationsTextId) to High(TAtlasUnitRelationsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasUnitRelationsStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasUnitRelationsStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasUnitRelationsStringsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('Verwendet (7)', 'Uses (7)',
    function: string
    begin
      Result := TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.UnitRelationsUses, [7]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitRelationsStringsTests);

end.
