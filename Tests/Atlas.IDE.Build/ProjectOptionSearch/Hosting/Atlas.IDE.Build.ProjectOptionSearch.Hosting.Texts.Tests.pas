unit Atlas.IDE.Build.ProjectOptionSearch.Hosting.Texts.Tests;

// Texte der Optionssuche (#792): Jede Id in beiden Sprachen, gleiche Platzhalter, die Sprache folgt Base; dazu die
// Texte, die aus einem Treffer entstehen (Wert in der Liste, Hinweiszeile, Zwischenablage, Seitenhinweis).

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasOptionSearchTextsTests = class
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
    procedure PlaceholdersFormat;
    [Test]
    procedure ValueSummaryJoinsDistinctValues;
    [Test]
    procedure ValueSummaryOfUnsetOptionSaysDefault;
    [Test]
    procedure HitNoteNamesPropertySwitchAndPage;
    [Test]
    procedure HitNoteWithoutPageSaysSo;
    [Test]
    procedure CopyTextListsNameValuesPerColumn;
    [Test]
    procedure PageHintNamesOptionAndPage;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.ProjectOptionSearch.Contract,
  Atlas.IDE.Build.ProjectOptionSearch.Hosting.Texts;

function SampleHit: TAtlasOptionSearchHit;
begin
  Result := Default(TAtlasOptionSearchHit);
  Result.Name := 'DCC_RangeChecking';
  Result.Display := 'Range checking';
  Result.Page := 'Building › Delphi Compiler › Compiling';
  Result.PageLeaves := TArray<string>.Create('Compiling', 'Kompilieren');
  Result.Switch := '$R';
  Result.LongSwitch := '$RANGECHECKS';
  Result.Known := True;
  Result.IsSet := True;
  SetLength(Result.Cells, 2);
  Result.Cells[0].Present := True;
  Result.Cells[0].Value := 'true';
  Result.Cells[0].Origin := 'Project';
  Result.Cells[1].Present := False;
end;

{ TAtlasOptionSearchTextsTests }

procedure TAtlasOptionSearchTextsTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
end;

procedure TAtlasOptionSearchTextsTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasOptionSearchTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasOptionSearchTextId;
  mGerman: string;
begin
  for mId := Low(TAtlasOptionSearchTextId) to High(TAtlasOptionSearchTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasOptionSearchStrings.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    AssertTextPair(mGerman, TAtlasOptionSearchStrings.Text(mId), Ord(mId));
  end;
end;

procedure TAtlasOptionSearchTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasOptionSearchTextId;
  mGerman: string;
  mDiffers: Integer;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mDiffers := 0;
  for mId := Low(TAtlasOptionSearchTextId) to High(TAtlasOptionSearchTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasOptionSearchStrings.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    if mGerman <> TAtlasOptionSearchStrings.Text(mId) then
    begin
      Inc(mDiffers);
    end;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasOptionSearchTextsTests.PlaceholdersFormat;
begin
  Assert.AreEqual('3 of 10 options.', TAtlasOptionSearchStrings.CountText(3, 10));
  Assert.AreEqual('4 options.', TAtlasOptionSearchStrings.CountText(4, 4));
  Assert.AreEqual('Search project options: App', TAtlasOptionSearchStrings.Fmt(TAtlasOptionSearchTextId.Title,
    ['App']));
end;

procedure TAtlasOptionSearchTextsTests.ValueSummaryJoinsDistinctValues;
var
  mHit: TAtlasOptionSearchHit;
begin
  mHit := SampleHit;
  mHit.Cells[1].Present := True;
  mHit.Cells[1].Value := 'false';
  Assert.AreEqual('true | false', TAtlasOptionSearchStrings.ValueSummary(mHit));
  mHit.Cells[1].Value := 'TRUE';
  Assert.AreEqual('true', TAtlasOptionSearchStrings.ValueSummary(mHit), 'gleiche Werte nur einmal');
end;

procedure TAtlasOptionSearchTextsTests.ValueSummaryOfUnsetOptionSaysDefault;
var
  mHit: TAtlasOptionSearchHit;
begin
  mHit := SampleHit;
  mHit.IsSet := False;
  Assert.AreEqual(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.NotSet),
    TAtlasOptionSearchStrings.ValueSummary(mHit));
  Assert.Contains(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.NotSet), 'compiler default');
end;

procedure TAtlasOptionSearchTextsTests.HitNoteNamesPropertySwitchAndPage;
var
  mNote: string;
begin
  mNote := TAtlasOptionSearchStrings.HitNote(SampleHit);
  Assert.Contains(mNote, 'DCC_RangeChecking');
  Assert.Contains(mNote, '$R');
  Assert.Contains(mNote, '$RANGECHECKS');
  Assert.Contains(mNote, 'Building › Delphi Compiler › Compiling');
  Assert.IsFalse(mNote.Contains(TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.NoPage)));
end;

procedure TAtlasOptionSearchTextsTests.HitNoteWithoutPageSaysSo;
var
  mHit: TAtlasOptionSearchHit;
begin
  mHit := Default(TAtlasOptionSearchHit);
  mHit.Name := 'Foo_Bar';
  Assert.Contains(TAtlasOptionSearchStrings.HitNote(mHit), TAtlasOptionSearchStrings.Text(
    TAtlasOptionSearchTextId.NoPage));
end;

procedure TAtlasOptionSearchTextsTests.CopyTextListsNameValuesPerColumn;
var
  mText: string;
begin
  mText := TAtlasOptionSearchStrings.CopyText(SampleHit, TArray<string>.Create('Debug, Win32', 'Release, Win32'));
  Assert.Contains(mText, 'Range checking (DCC_RangeChecking)');
  Assert.Contains(mText, 'Page: Building › Delphi Compiler › Compiling');
  Assert.Contains(mText, 'Switch: $R');
  Assert.Contains(mText, 'Debug, Win32: true');
  Assert.Contains(mText, 'Release, Win32: ' + TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.NotSet));
end;

procedure TAtlasOptionSearchTextsTests.PageHintNamesOptionAndPage;
var
  mHint: string;
begin
  mHint := TAtlasOptionSearchStrings.PageHint(SampleHit);
  Assert.Contains(mHint, 'Range checking');
  Assert.Contains(mHint, 'Building › Delphi Compiler › Compiling');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOptionSearchTextsTests);

end.
