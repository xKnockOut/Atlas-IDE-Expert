unit Atlas.IDE.Base.ActivityBar.Hosting.Texts.Tests;

// Texte der Aktivitätsleisten (#3055): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasActivityBarStringsTests = class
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
  Atlas.IDE.Base.ActivityBar.Hosting.Texts;

{ TAtlasActivityBarStringsTests }

procedure TAtlasActivityBarStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasActivityBarTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasActivityBarTextId) to High(TAtlasActivityBarTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasActivityBarStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasActivityBarStrings.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasActivityBarTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasActivityBarStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasActivityBarTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasActivityBarTextId) to High(TAtlasActivityBarTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasActivityBarStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasActivityBarStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasActivityBarStringsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('bereit · Klick: Fenster „Atlas-Server“', 'bereit · Click: “Atlas Server” window',
    function: string
    begin
      Result := TAtlasActivityBarStrings.Fmt(TAtlasActivityBarTextId.ServerHint, ['bereit']);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasActivityBarStringsTests);

end.
