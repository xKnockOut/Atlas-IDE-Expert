unit Atlas.IDE.Welcome.Page.Hosting.OwnTileTexts.Tests;

// Texte der Optionsseite „Eigene Kacheln“ und ihres Dialogs (#3807): jede Id in beiden Sprachen, Spaltentexte der
// Tabelle, Auswahl der Abfragen und Vorschau.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasOwnTileEditTextsTests = class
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
    procedure SourceNamesConnectionAndQuery;
    [Test]
    procedure SourceCountsLinesAndEntries;
    [Test]
    procedure RefreshPerKind;
    [Test]
    procedure SavedInMeOrProject;
    [Test]
    procedure KindsLineListsWhatNewOffers;
    [Test]
    procedure QueryCaptionTellsNamedFromSaved;
    [Test]
    procedure ConnectionCaptionShowsProvider;
    [Test]
    procedure CommandTargetShowsItsCaption;
    [Test]
    procedure EveryMissingValueHasAHint;
    [Test]
    procedure PreviewShowsCountAndFirstHit;
    [Test]
    procedure PreviewTellsWhyNothingCame;
    [Test]
    procedure GermanTexts;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileTexts;

/// <summary>Kachel der Art AKind ohne weitere Angaben.</summary>
function Tile(AKind: TAtlasOwnTileKind): TAtlasOwnTile;
begin
  Result := Default(TAtlasOwnTile);
  Result.Kind := AKind;
end;

/// <summary>Geladene Antwort mit ATotal Treffern; der erste ist ATL-412.</summary>
function Hits(ATotal: Integer; AMore: Boolean): TAtlasIssueQueryResult;
begin
  Result := Default(TAtlasIssueQueryResult);
  Result.Outcome := TAtlasIssueQueryOutcome.Loaded;
  Result.Total := ATotal;
  Result.More := AMore;
  if ATotal > 0 then
  begin
    SetLength(Result.Items, 1);
    Result.Items[0].Key := 'ATL-412';
    Result.Items[0].Title := 'Crash';
  end;
end;

{ TAtlasOwnTileEditTextsTests }

procedure TAtlasOwnTileEditTextsTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
end;

procedure TAtlasOwnTileEditTextsTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasOwnTileEditTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasOwnTileEditTextId;
  mGerman: string;
begin
  for mId := Low(TAtlasOwnTileEditTextId) to High(TAtlasOwnTileEditTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasOwnTileEditTexts.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    AssertTextPair(mGerman, TAtlasOwnTileEditTexts.Text(mId), Ord(mId));
  end;
end;

procedure TAtlasOwnTileEditTextsTests.SourceNamesConnectionAndQuery;
var
  mTile: TAtlasOwnTile;
begin
  mTile := Tile(TAtlasOwnTileKind.Query);
  mTile.Connection := 'Company';
  mTile.Query := 'Bugs 2.6';
  mTile.SavedId := '9-1';
  Assert.AreEqual('Company · Saved search “Bugs 2.6”', TAtlasOwnTileEditTexts.Source(mTile));
  mTile.SavedId := '';
  mTile.Connection := '';
  Assert.AreEqual('Named query “Bugs 2.6”', TAtlasOwnTileEditTexts.Source(mTile), 'Tracker des Projekts');
end;

procedure TAtlasOwnTileEditTextsTests.SourceCountsLinesAndEntries;
var
  mTile: TAtlasOwnTile;
begin
  mTile := Tile(TAtlasOwnTileKind.Note);
  Assert.AreEqual('0 lines', TAtlasOwnTileEditTexts.Source(mTile));
  mTile.Text := 'a';
  Assert.AreEqual('1 line', TAtlasOwnTileEditTexts.Source(mTile));
  mTile.Text := 'a'#10#10'b'#10'c'#10;
  Assert.AreEqual('4 lines', TAtlasOwnTileEditTexts.Source(mTile), 'ohne den Umbruch am Ende');
  mTile := Tile(TAtlasOwnTileKind.Links);
  SetLength(mTile.Links, 1);
  Assert.AreEqual('1 entry', TAtlasOwnTileEditTexts.Source(mTile));
  SetLength(mTile.Links, 4);
  Assert.AreEqual('4 entries', TAtlasOwnTileEditTexts.Source(mTile));
  Assert.AreEqual('Current project', TAtlasOwnTileEditTexts.Source(Tile(TAtlasOwnTileKind.Numbers)));
end;

procedure TAtlasOwnTileEditTextsTests.RefreshPerKind;
var
  mTile: TAtlasOwnTile;
begin
  mTile := Tile(TAtlasOwnTileKind.Query);
  mTile.RefreshMinutes := 5;
  Assert.AreEqual('5 min', TAtlasOwnTileEditTexts.Refresh(mTile));
  Assert.AreEqual('–', TAtlasOwnTileEditTexts.Refresh(Tile(TAtlasOwnTileKind.Note)));
  Assert.AreEqual('–', TAtlasOwnTileEditTexts.Refresh(Tile(TAtlasOwnTileKind.Links)));
  Assert.AreEqual('On build', TAtlasOwnTileEditTexts.Refresh(Tile(TAtlasOwnTileKind.Numbers)));
end;

procedure TAtlasOwnTileEditTextsTests.SavedInMeOrProject;
begin
  Assert.AreEqual('Me', TAtlasOwnTileEditTexts.SavedIn(TAtlasOwnTileSource.Personal));
  Assert.AreEqual('Project', TAtlasOwnTileEditTexts.SavedIn(TAtlasOwnTileSource.Team));
  Assert.AreEqual('Me (all projects)', TAtlasOwnTileEditTexts.SaveIn(TAtlasOwnTileSource.Personal));
  Assert.AreEqual('Project (.atlas)', TAtlasOwnTileEditTexts.SaveIn(TAtlasOwnTileSource.Team));
end;

procedure TAtlasOwnTileEditTextsTests.KindsLineListsWhatNewOffers;
begin
  Assert.AreEqual('New ▾: Query · Note · Links · Numbers', TAtlasOwnTileEditTexts.KindsLine);
end;

procedure TAtlasOwnTileEditTextsTests.QueryCaptionTellsNamedFromSaved;
var
  mQuery: TAtlasIssueQueryRef;
begin
  mQuery := Default(TAtlasIssueQueryRef);
  mQuery.Name := 'Bugs 2.6';
  Assert.AreEqual('Named query: Bugs 2.6', TAtlasOwnTileEditTexts.QueryCaption(mQuery));
  mQuery.Kind := TAtlasIssueQueryKind.Saved;
  Assert.AreEqual('Saved search: Bugs 2.6', TAtlasOwnTileEditTexts.QueryCaption(mQuery));
  mQuery.Owner := 'mine';
  Assert.AreEqual('Saved search: Bugs 2.6 (mine)', TAtlasOwnTileEditTexts.QueryCaption(mQuery));
end;

procedure TAtlasOwnTileEditTextsTests.ConnectionCaptionShowsProvider;
var
  mConnection: TAtlasIssueQueryConnection;
begin
  mConnection := Default(TAtlasIssueQueryConnection);
  Assert.AreEqual('Tracker of the project', TAtlasOwnTileEditTexts.ConnectionCaption(mConnection));
  mConnection.Name := 'Company';
  Assert.AreEqual('Company', TAtlasOwnTileEditTexts.ConnectionCaption(mConnection), 'Anbieter unbekannt');
  mConnection.Provider := 'YouTrack';
  Assert.AreEqual('Company (YouTrack)', TAtlasOwnTileEditTexts.ConnectionCaption(mConnection));
end;

procedure TAtlasOwnTileEditTextsTests.CommandTargetShowsItsCaption;
var
  mCommand: TAtlasOwnTileLink;
begin
  mCommand := TAtlasOwnTileLink.Create(TAtlasOwnTileLinkKind.Command, 'Build', 'Atlas.Build.All');
  Assert.AreEqual('Atlas command: Build all projects', TAtlasOwnTileEditTexts.LinkTarget(mCommand,
    'Build all projects'));
  Assert.AreEqual('Atlas command: Atlas.Build.All', TAtlasOwnTileEditTexts.LinkTarget(mCommand, ''),
    'den Befehl gibt es gerade nicht');
  Assert.AreEqual('https://wiki.example.com', TAtlasOwnTileEditTexts.LinkTarget(
    TAtlasOwnTileLink.Create(TAtlasOwnTileLinkKind.Url, 'Wiki', 'https://wiki.example.com'), ''));
end;

procedure TAtlasOwnTileEditTextsTests.EveryMissingValueHasAHint;
var
  mMissing: TAtlasOwnTileMissing;
begin
  for mMissing := Low(TAtlasOwnTileMissing) to High(TAtlasOwnTileMissing) do
  begin
    Assert.AreEqual(mMissing = TAtlasOwnTileMissing.None, TAtlasOwnTileEditTexts.Missing(mMissing) = '',
      IntToStr(Ord(mMissing)));
  end;
  Assert.AreEqual('Rows shown: 1 to 20.', TAtlasOwnTileEditTexts.Missing(TAtlasOwnTileMissing.Rows));
end;

procedure TAtlasOwnTileEditTextsTests.PreviewShowsCountAndFirstHit;
begin
  Assert.AreEqual('12 issues · first: ATL-412 Crash', TAtlasOwnTileEditTexts.Preview(Hits(12, False)));
  Assert.AreEqual('1 issue · first: ATL-412 Crash', TAtlasOwnTileEditTexts.Preview(Hits(1, False)));
  Assert.AreEqual('More than 100 issues · first: ATL-412 Crash', TAtlasOwnTileEditTexts.Preview(Hits(100, True)));
  Assert.AreEqual('No issues', TAtlasOwnTileEditTexts.Preview(Hits(0, False)));
end;

procedure TAtlasOwnTileEditTextsTests.PreviewTellsWhyNothingCame;
var
  mResult: TAtlasIssueQueryResult;
begin
  mResult := Default(TAtlasIssueQueryResult);
  mResult.Outcome := TAtlasIssueQueryOutcome.NotFound;
  mResult.ErrorText := 'the query does not exist (HTTP 404)';
  Assert.AreEqual('Could not load: the query does not exist (HTTP 404)', TAtlasOwnTileEditTexts.Preview(mResult));
  mResult.ErrorText := '';
  Assert.AreEqual('Could not load.', TAtlasOwnTileEditTexts.Preview(mResult), 'ohne Grund');
end;

procedure TAtlasOwnTileEditTextsTests.GermanTexts;
var
  mTile: TAtlasOwnTile;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mTile := Tile(TAtlasOwnTileKind.Query);
  mTile.Connection := 'Firma';
  mTile.Query := 'Bugs 2.6';
  mTile.SavedId := '9-1';
  Assert.AreEqual('Firma · Gespeicherte Suche „Bugs 2.6“', TAtlasOwnTileEditTexts.Source(mTile));
  Assert.AreEqual('Neu ▾: Abfrage · Notiz · Links · Zahlen', TAtlasOwnTileEditTexts.KindsLine);
  Assert.AreEqual('Ich', TAtlasOwnTileEditTexts.SavedIn(TAtlasOwnTileSource.Personal));
  Assert.AreEqual('12 Issues · erstes: ATL-412 Crash', TAtlasOwnTileEditTexts.Preview(Hits(12, False)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOwnTileEditTextsTests);

end.
