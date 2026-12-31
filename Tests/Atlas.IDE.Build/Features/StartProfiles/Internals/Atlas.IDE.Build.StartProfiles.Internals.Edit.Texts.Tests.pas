unit Atlas.IDE.Build.StartProfiles.Internals.Edit.Texts.Tests;

// Texte: Dialog „Startprofile bearbeiten“ (#2300). Jede Id in beiden Sprachen, gleiche Platzhalter; ForDialog füllt
// jedes Feld des Records, und die Platzhalter passen zu dem, was der Dialog einsetzt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasStartEditTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure DialogTextsAreAllFilled;
    [Test]
    procedure PlaceholdersFitTheirArguments;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.StartProfiles.Contract.Edit,
  Atlas.IDE.Build.StartProfiles.Internals.Edit.Texts;

{ TAtlasStartEditTextsTests }

procedure TAtlasStartEditTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasStartEditTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasStartEditTextId) to High(TAtlasStartEditTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasStartEditTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasStartEditTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasStartEditTextsTests.FollowsLanguageOfBase;
var
  mSaved: TAtlasLanguage;
  mGerman: string;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasStartEditTexts.Text(TAtlasStartEditTextId.ButtonDelete);
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreNotEqual(mGerman, TAtlasStartEditTexts.Text(TAtlasStartEditTextId.ButtonDelete));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasStartEditTextsTests.DialogTextsAreAllFilled;
var
  mTexts: TAtlasStartEditDialogTexts;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mTexts := TAtlasStartEditTexts.ForDialog;
    Assert.AreEqual('Atlas-Startprofile bearbeiten', mTexts.Title, 'Fenstertitel Atlas-<Name>');
    Assert.AreEqual('Team-Datei öffnen …', mTexts.ButtonOpenTeam);
    Assert.AreEqual('(keine)', mTexts.NoTask);
    Assert.AreNotEqual('', mTexts.Header);
    Assert.AreNotEqual('', mTexts.ColumnName);
    Assert.AreNotEqual('', mTexts.ColumnSource);
    Assert.AreNotEqual('', mTexts.ColumnBefore);
    Assert.AreNotEqual('', mTexts.ColumnAfter);
    Assert.AreNotEqual('', mTexts.SourceTeam);
    Assert.AreNotEqual('', mTexts.SourcePersonal);
    Assert.AreNotEqual('', mTexts.Empty);
    Assert.AreNotEqual('', mTexts.ButtonNew);
    Assert.AreNotEqual('', mTexts.ButtonCopy);
    Assert.AreNotEqual('', mTexts.ButtonDelete);
    Assert.AreNotEqual('', mTexts.OpenTeamBlocked);
    Assert.AreNotEqual('', mTexts.LabelName);
    Assert.AreNotEqual('', mTexts.LabelParameters);
    Assert.AreNotEqual('', mTexts.LabelWorkingDir);
    Assert.AreNotEqual('', mTexts.LabelHost);
    Assert.AreNotEqual('', mTexts.LabelEnvironment);
    Assert.AreNotEqual('', mTexts.LabelBefore);
    Assert.AreNotEqual('', mTexts.LabelLogFiles);
    Assert.AreNotEqual('', mTexts.HintLogFiles);
    Assert.AreNotEqual('', mTexts.LabelAfter);
    Assert.AreNotEqual('', mTexts.MissingEntry);
    Assert.AreNotEqual('', mTexts.NoteTeam);
    Assert.AreNotEqual('', mTexts.NoteBeforeMissing);
    Assert.AreNotEqual('', mTexts.NoteAfterMissing);
    Assert.AreNotEqual('', mTexts.ProblemEmptyName);
    Assert.AreNotEqual('', mTexts.ProblemDuplicateName);
    Assert.AreNotEqual('', mTexts.ProblemBadEnvironment);
    Assert.AreNotEqual('', mTexts.Keys);
    Assert.AreNotEqual('', mTexts.Save);
    Assert.AreNotEqual('', mTexts.Cancel);
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

/// <summary>Der Dialog setzt in diese Texte genau ein Wort ein (Format mit %s): Ein Text ohne Platzhalter würde den
/// Namen verschlucken, einer mit zwei ließe Format scheitern.</summary>
procedure TAtlasStartEditTextsTests.PlaceholdersFitTheirArguments;
var
  mLanguage: TAtlasLanguage;
  mSaved: TAtlasLanguage;
  mTexts: TAtlasStartEditDialogTexts;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mLanguage := Low(TAtlasLanguage) to High(TAtlasLanguage) do
    begin
      TAtlasStrings.Language := mLanguage;
      mTexts := TAtlasStartEditTexts.ForDialog;
      Assert.IsTrue(Format(mTexts.Header, ['App.dproj']).Contains('App.dproj'));
      Assert.IsTrue(Format(mTexts.MissingEntry, ['Alt']).Contains('Alt'));
      Assert.IsTrue(Format(mTexts.NoteBeforeMissing, ['Alt']).Contains('Alt'));
      Assert.IsTrue(Format(mTexts.NoteAfterMissing, ['Alt']).Contains('Alt'));
      Assert.IsTrue(Format(mTexts.ProblemDuplicateName, ['Demo']).Contains('Demo'));
      Assert.IsTrue(Format(TAtlasStartEditTexts.Text(TAtlasStartEditTextId.CopyFormat), ['Demo']).Contains('Demo'));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStartEditTextsTests);

end.
