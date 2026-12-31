unit Atlas.IDE.Build.PathEditor.Hosting.Texts.Tests;

// Texte des Pfad-Editors (#781): Jede Id in beiden Sprachen, die Sprache folgt Base; dazu die Texte, die aus Zeilen und
// Änderungen entstehen (Zustand, „steht in“, Zusammenfassung der Fußzeile).

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasPathEditorTextsTests = class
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
    procedure TitleNamesTheProjectOnlyForTheSearchPath;
    [Test]
    procedure StateTextNamesEveryState;
    [Test]
    procedure StateTextNamesTheFirstOfADuplicate;
    [Test]
    procedure ScopeTextSaysAllOnlyHereOrCount;
    [Test]
    procedure ScopeTextIsEmptyWithoutPeers;
    [Test]
    procedure SummaryTextCountsAddedAndRemoved;
    [Test]
    procedure SummaryTextNamesReorderAndLevels;
    [Test]
    procedure SummaryTextOfNothingSaysSo;
    [Test]
    procedure ButtonsNameConfigurationsOrPlatforms;
    [Test]
    procedure SavedTextCarriesTheSummary;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.Framework.Paths.Contract,
  Atlas.IDE.Build.PathEditor.Hosting.Texts;

function Entry(AState: TAtlasPathState; ADuplicateOf: Integer): TAtlasPathEntry;
begin
  Result := Default(TAtlasPathEntry);
  Result.State := AState;
  Result.DuplicateOf := ADuplicateOf;
end;

function Row(APeers, AHaving: Integer): TAtlasPathRow;
begin
  Result := Default(TAtlasPathRow);
  Result.Peers := APeers;
  Result.Having := AHaving;
end;

{ TAtlasPathEditorTextsTests }

procedure TAtlasPathEditorTextsTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
end;

procedure TAtlasPathEditorTextsTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasPathEditorTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasPathEditorTextId;
  mGerman: string;
begin
  for mId := Low(TAtlasPathEditorTextId) to High(TAtlasPathEditorTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasPathEditorStrings.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    AssertTextPair(mGerman, TAtlasPathEditorStrings.Text(mId), Ord(mId));
  end;
end;

procedure TAtlasPathEditorTextsTests.FollowsLanguageOfBase;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('Übernehmen', TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.Apply));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Apply', TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.Apply));
end;

procedure TAtlasPathEditorTextsTests.TitleNamesTheProjectOnlyForTheSearchPath;
begin
  Assert.AreEqual('Edit search path: App', TAtlasPathEditorStrings.Title(TAtlasPathKind.Search, 'App'));
  Assert.AreNotEqual('App', TAtlasPathEditorStrings.Title(TAtlasPathKind.Libraries, 'App'));
  Assert.IsFalse(TAtlasPathEditorStrings.Title(TAtlasPathKind.Libraries, 'App').Contains('App'));
end;

procedure TAtlasPathEditorTextsTests.StateTextNamesEveryState;
begin
  Assert.AreEqual('present', TAtlasPathEditorStrings.StateText(Entry(TAtlasPathState.Present, 0)));
  Assert.AreEqual('missing', TAtlasPathEditorStrings.StateText(Entry(TAtlasPathState.Missing, 0)));
  Assert.AreEqual('only .dcu/.dcp', TAtlasPathEditorStrings.StateText(Entry(TAtlasPathState.OnlyBinary, 0)));
  Assert.AreEqual('empty (no units)', TAtlasPathEditorStrings.StateText(Entry(TAtlasPathState.Empty, 0)));
  Assert.AreEqual('macro unknown', TAtlasPathEditorStrings.StateText(Entry(TAtlasPathState.Unresolved, 0)));
  Assert.AreEqual('inherited from the level above',
    TAtlasPathEditorStrings.StateText(Entry(TAtlasPathState.FromParent, 0)));
end;

procedure TAtlasPathEditorTextsTests.StateTextNamesTheFirstOfADuplicate;
begin
  Assert.AreEqual('present, duplicate (same as no. 2)',
    TAtlasPathEditorStrings.StateText(Entry(TAtlasPathState.Present, 2)));
end;

procedure TAtlasPathEditorTextsTests.ScopeTextSaysAllOnlyHereOrCount;
begin
  Assert.AreEqual('all', TAtlasPathEditorStrings.ScopeText(Row(2, 2)));
  Assert.AreEqual('only here', TAtlasPathEditorStrings.ScopeText(Row(2, 0)));
  Assert.AreEqual('2 of 3', TAtlasPathEditorStrings.ScopeText(Row(2, 1)));
end;

procedure TAtlasPathEditorTextsTests.ScopeTextIsEmptyWithoutPeers;
begin
  Assert.AreEqual('', TAtlasPathEditorStrings.ScopeText(Row(0, 0)));
end;

procedure TAtlasPathEditorTextsTests.SummaryTextCountsAddedAndRemoved;
var
  mSummary: TAtlasPathSummary;
begin
  mSummary := Default(TAtlasPathSummary);
  mSummary.Added := 2;
  mSummary.Removed := 1;
  mSummary.Levels := 1;
  Assert.AreEqual('2 added, 1 removed', TAtlasPathEditorStrings.SummaryText(mSummary));
  mSummary.Removed := 0;
  Assert.AreEqual('2 added', TAtlasPathEditorStrings.SummaryText(mSummary));
end;

procedure TAtlasPathEditorTextsTests.SummaryTextNamesReorderAndLevels;
var
  mSummary: TAtlasPathSummary;
begin
  mSummary := Default(TAtlasPathSummary);
  mSummary.Reordered := True;
  mSummary.Levels := 3;
  Assert.AreEqual('order changed, Levels: 3', TAtlasPathEditorStrings.SummaryText(mSummary));
end;

procedure TAtlasPathEditorTextsTests.SummaryTextOfNothingSaysSo;
begin
  Assert.AreEqual('No changes.', TAtlasPathEditorStrings.SummaryText(Default(TAtlasPathSummary)));
end;

procedure TAtlasPathEditorTextsTests.ButtonsNameConfigurationsOrPlatforms;
begin
  Assert.AreEqual('Apply to all configurations', TAtlasPathEditorStrings.ShareText(TAtlasPathKind.Search));
  Assert.AreEqual('Apply to all platforms', TAtlasPathEditorStrings.ShareText(TAtlasPathKind.Libraries));
  Assert.AreEqual('Remove from all configurations', TAtlasPathEditorStrings.RemoveAllText(TAtlasPathKind.Search));
  Assert.AreEqual('Remove from all platforms', TAtlasPathEditorStrings.RemoveAllText(TAtlasPathKind.Libraries));
end;

procedure TAtlasPathEditorTextsTests.SavedTextCarriesTheSummary;
var
  mSummary: TAtlasPathSummary;
begin
  mSummary := Default(TAtlasPathSummary);
  mSummary.Added := 1;
  mSummary.Levels := 1;
  Assert.IsTrue(TAtlasPathEditorStrings.SavedText(TAtlasPathKind.Search, mSummary).Contains('1 added'));
  Assert.IsTrue(TAtlasPathEditorStrings.SavedText(TAtlasPathKind.Libraries, mSummary).Contains('1 added'));
  Assert.IsTrue(TAtlasPathEditorStrings.SavedText(TAtlasPathKind.Search, mSummary).Contains('.dproj'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPathEditorTextsTests);

end.
