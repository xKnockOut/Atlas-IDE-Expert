unit Atlas.IDE.Base.UnitProfile.Hosting.Texts.Tests;

// Texte des Reiters „Atlas“ unter dem Editor (#2654): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasUnitProfileStringsTests = class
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
  Atlas.IDE.Base.UnitProfile.Hosting.Texts;

{ TAtlasUnitProfileStringsTests }

procedure TAtlasUnitProfileStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasUnitProfileTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasUnitProfileTextId) to High(TAtlasUnitProfileTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasUnitProfileStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasUnitProfileStrings.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasUnitProfileTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasUnitProfileStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasUnitProfileTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasUnitProfileTextId) to High(TAtlasUnitProfileTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasUnitProfileStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasUnitProfileStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasUnitProfileStringsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('Zu Main.pas liegt nichts vor.', 'Nothing known about Main.pas.',
    function: string
    begin
      Result := TAtlasUnitProfileStrings.Fmt(TAtlasUnitProfileTextId.NothingFor, ['Main.pas']);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitProfileStringsTests);

end.
