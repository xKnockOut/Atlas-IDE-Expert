unit Atlas.IDE.Base.Outline.Hosting.Strings.Tests;

// Texte des Features Gliederung: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasOutlineStringsTests = class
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
  Atlas.IDE.Base.Outline.Hosting.Strings;

{ TAtlasOutlineStringsTests }

procedure TAtlasOutlineStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasOutlineTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasOutlineTextId) to High(TAtlasOutlineTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasOutlineStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasOutlineStrings.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasOutlineTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasOutlineStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasOutlineTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasOutlineTextId) to High(TAtlasOutlineTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasOutlineStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasOutlineStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasOutlineStringsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('Main.pas · Zeile 42', 'Main.pas · line 42',
    function: string
    begin
      Result := TAtlasOutlineStrings.Fmt(TAtlasOutlineTextId.BreadcrumbsPlaceLine, ['Main.pas', 42]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineStringsTests);

end.
