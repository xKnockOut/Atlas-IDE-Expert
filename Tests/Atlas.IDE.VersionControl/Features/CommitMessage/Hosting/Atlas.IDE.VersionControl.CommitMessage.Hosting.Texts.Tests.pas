/// <summary>Texte zum Vorschlag der Commit-Nachricht (#2587): jede Kennung in beiden Sprachen, gleiche
/// Platzhalter.</summary>
unit Atlas.IDE.VersionControl.CommitMessage.Hosting.Texts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TAtlasCommitMessageTexts.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasCommitMessageTextsTests = class
  public
    /// <summary>Jeder Text ist in beiden Sprachen da und hat dieselben Platzhalter.</summary>
    [Test]
    procedure EveryTextExistsInBothLanguages;
    /// <summary>Ein Wechsel der Sprache in Base gilt sofort.</summary>
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Werte stehen in der Sprache der Oberfläche an ihrer Stelle im Satz.</summary>
    [Test]
    procedure PlaceholdersTakeTheirValues;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.VersionControl.CommitMessage.Hosting.Texts;

{ TAtlasCommitMessageTextsTests }

procedure TAtlasCommitMessageTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasCommitMessageTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasCommitMessageTextId) to High(TAtlasCommitMessageTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasCommitMessageTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasCommitMessageTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasCommitMessageTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasCommitMessageTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasCommitMessageTextId) to High(TAtlasCommitMessageTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasCommitMessageTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasCommitMessageTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasCommitMessageTextsTests.PlaceholdersTakeTheirValues;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Der KI-Anbieter meldet: Zeitlimit',
      TAtlasCommitMessageTexts.Fmt(TAtlasCommitMessageTextId.RefineFailed, ['Zeitlimit']));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('The AI provider reports: Zeitlimit',
      TAtlasCommitMessageTexts.Fmt(TAtlasCommitMessageTextId.RefineFailed, ['Zeitlimit']));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCommitMessageTextsTests);

end.
