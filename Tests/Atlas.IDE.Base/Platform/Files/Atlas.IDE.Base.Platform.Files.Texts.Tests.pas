unit Atlas.IDE.Base.Platform.Files.Texts.Tests;

// Meldungen des Neuladens geänderter Dateien: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasFilesStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Fmt setzt die Zahl der neu geladenen Dateien ein, in beiden Sprachen.</summary>
    [Test]
    procedure FmtFillsTheCount;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Base.Platform.Files.Texts;

{ TAtlasFilesStringsTests }

procedure TAtlasFilesStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasFilesTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasFilesTextId) to High(TAtlasFilesTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasFilesStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasFilesStrings.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasFilesTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasFilesStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasFilesTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Meldungen.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasFilesTextId) to High(TAtlasFilesTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasFilesStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasFilesStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasFilesStringsTests.FmtFillsTheCount;
begin
  AssertModuleName('Atlas: 3 Dateien neu geladen', 'Atlas: 3 files reloaded',
    function: string
    begin
      Result := TAtlasFilesStrings.Fmt(TAtlasFilesTextId.ReloadDone, [3]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFilesStringsTests);

end.
