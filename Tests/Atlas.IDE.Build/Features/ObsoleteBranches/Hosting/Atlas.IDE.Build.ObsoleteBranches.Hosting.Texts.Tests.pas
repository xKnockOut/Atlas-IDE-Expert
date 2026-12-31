unit Atlas.IDE.Build.ObsoleteBranches.Hosting.Texts.Tests;

// Texte des Befehls „Veraltete Versionszweige auflösen“ (#574): Jede Id in beiden Sprachen, die Sprache folgt Base, die
// Texte mit Platzhaltern.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasObsoleteBranchesTextsTests = class
  private
    FSaved: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure PlaceholdersTakeTheirArguments;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.ObsoleteBranches.Hosting.Texts;

{ TAtlasObsoleteBranchesTextsTests }

procedure TAtlasObsoleteBranchesTextsTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
end;

procedure TAtlasObsoleteBranchesTextsTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasObsoleteBranchesTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasObsoleteTextId;
  mGerman: string;
begin
  for mId := Low(TAtlasObsoleteTextId) to High(TAtlasObsoleteTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasObsoleteStrings.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    AssertTextPair(mGerman, TAtlasObsoleteStrings.Text(mId), Ord(mId));
  end;
end;

procedure TAtlasObsoleteBranchesTextsTests.FollowsLanguageOfBase;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('Auflösen', TAtlasObsoleteStrings.Text(TAtlasObsoleteTextId.Apply));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Resolve', TAtlasObsoleteStrings.Text(TAtlasObsoleteTextId.Apply));
end;

procedure TAtlasObsoleteBranchesTextsTests.PlaceholdersTakeTheirArguments;
begin
  Assert.AreEqual('Resolve obsolete version branches (from Delphi 12)',
    TAtlasObsoleteStrings.Fmt(TAtlasObsoleteTextId.Title, ['Delphi 12']));
  Assert.AreEqual('3 obsolete version branches in 2 files. Each file gets its own undo step.',
    TAtlasObsoleteStrings.Fmt(TAtlasObsoleteTextId.Hint, [3, 2]));
  Assert.AreEqual('3 obsolete version branches in 2 files resolved (from Delphi 12).',
    TAtlasObsoleteStrings.Fmt(TAtlasObsoleteTextId.Done, [3, 2, 'Delphi 12']));
  Assert.AreEqual('No obsolete version branches in the project (from Delphi 12).',
    TAtlasObsoleteStrings.Fmt(TAtlasObsoleteTextId.Nothing, ['Delphi 12']));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasObsoleteBranchesTextsTests);

end.
