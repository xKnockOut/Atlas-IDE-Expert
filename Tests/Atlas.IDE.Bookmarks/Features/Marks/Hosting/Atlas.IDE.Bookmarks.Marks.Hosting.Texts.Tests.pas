unit Atlas.IDE.Bookmarks.Marks.Hosting.Texts.Tests;

// Ansichtstexte der Notizen und Lesezeichen (#1455): jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasMarksViewTextsTests = class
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
  Atlas.IDE.Bookmarks.Marks.Hosting.Texts;

{ TAtlasMarksViewTextsTests }

procedure TAtlasMarksViewTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasMarksViewTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasMarksViewTextId) to High(TAtlasMarksViewTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasMarksViewTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasMarksViewTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasMarksViewTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasMarksViewTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasMarksViewTextId) to High(TAtlasMarksViewTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasMarksViewTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasMarksViewTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasMarksViewTextsTests.FmtInsertsValues;
begin
  AssertInBothLanguages('3 Lesezeichen an dieser Zeile', '3 bookmarks on this line',
    function: string
    begin
      Result := TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.BookmarksTipMore, [3]);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMarksViewTextsTests);

end.
