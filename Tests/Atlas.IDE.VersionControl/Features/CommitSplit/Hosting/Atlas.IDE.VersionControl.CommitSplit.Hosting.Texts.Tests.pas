/// <summary>Texte des Fensters „Atlas-Commits aufteilen“ (#2589): jede Kennung in beiden Sprachen, gleiche
/// Platzhalter.</summary>
unit Atlas.IDE.VersionControl.CommitSplit.Hosting.Texts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TAtlasCommitSplitTexts.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasCommitSplitTextsTests = class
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
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Texts;

{ TAtlasCommitSplitTextsTests }

procedure TAtlasCommitSplitTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasCommitSplitTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasCommitSplitTextId) to High(TAtlasCommitSplitTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasCommitSplitTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasCommitSplitTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasCommitSplitTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasCommitSplitTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasCommitSplitTextId) to High(TAtlasCommitSplitTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasCommitSplitTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasCommitSplitTexts.Text(mId) then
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
  TDUnitX.RegisterTestFixture(TAtlasCommitSplitTextsTests);

end.
