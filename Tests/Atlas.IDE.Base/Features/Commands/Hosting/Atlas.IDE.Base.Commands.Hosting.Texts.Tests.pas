unit Atlas.IDE.Base.Commands.Hosting.Texts.Tests;

// Texte des Features Befehle: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasCommandsStringsTests = class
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
  Atlas.IDE.Base.Commands.Hosting.Texts;

{ TAtlasCommandsStringsTests }

procedure TAtlasCommandsStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasCommandsTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasCommandsTextId) to High(TAtlasCommandsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasCommandsStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasCommandsStrings.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasCommandsTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasCommandsStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasCommandsTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasCommandsTextId) to High(TAtlasCommandsTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasCommandsStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasCommandsStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasCommandsStringsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('12 Kürzel, 3 Konflikte', '12 shortcuts, 3 conflicts',
    function: string
    begin
      Result := TAtlasCommandsStrings.Fmt(TAtlasCommandsTextId.KeyMapSummary, [12, 3]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCommandsStringsTests);

end.
