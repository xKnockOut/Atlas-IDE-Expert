unit Atlas.IDE.Base.Setup.Hosting.Texts.Tests;

// Texte des Features Einrichtung: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSetupStringsTests = class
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
  Atlas.IDE.Base.Setup.Hosting.Texts;

{ TAtlasSetupStringsTests }

procedure TAtlasSetupStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasSetupTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasSetupTextId) to High(TAtlasSetupTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasSetupStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasSetupStrings.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasSetupTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasSetupStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasSetupTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasSetupTextId) to High(TAtlasSetupTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasSetupStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasSetupStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasSetupStringsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('2 von 5 erledigt', '2 of 5 done',
    function: string
    begin
      Result := TAtlasSetupStrings.Fmt(TAtlasSetupTextId.SetupProgress, [2, 5]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSetupStringsTests);

end.
