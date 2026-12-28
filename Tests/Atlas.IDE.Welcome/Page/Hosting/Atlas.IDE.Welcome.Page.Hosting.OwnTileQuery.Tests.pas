unit Atlas.IDE.Welcome.Page.Hosting.OwnTileQuery.Tests;

// Auswahl der Abfrage im Dialog „Kachel bearbeiten“ (#3807): Verbindungen, benannte Abfragen und gespeicherte
// Suchen, fehlende Einträge bleiben stehen, Vorschau.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileQuery,
  Atlas.Plugin.Localization.Strings,
  Atlas.Tests.OwnTileChoices;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasOwnTileQueryTests = class
  private
    FSaved: TAtlasLanguage;
    FFake: TFakeOwnTileChoices;
    FChoices: IAtlasOwnTileChoices;
    FQuery: TAtlasOwnTileQueryChoice;
    FChanges: Integer;
    /// <summary>Auswahl für eine Kachel mit Verbindung, Abfrage und Kennung der gespeicherten Suche.</summary>
    procedure Open(const AConnection, AQuery, ASavedId: string);
    /// <summary>Zählt Änderungen.</summary>
    procedure Changed;
    /// <summary>Gewählte Angaben als „Verbindung/Abfrage/Kennung“.</summary>
    function Chosen: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ListsProjectTrackerAndConnections;
    [Test]
    procedure ListsNamedQueriesThenSavedSearches;
    [Test]
    procedure RenamedSavedSearchIsFoundByItsId;
    [Test]
    procedure MissingEntriesStayChosen;
    [Test]
    procedure OtherConnectionDropsWhatItDoesNotKnow;
    [Test]
    procedure QueryBoundToAConnectionSelectsIt;
    [Test]
    procedure PreviewFollowsTheChoice;
    [Test]
    procedure WithoutTrackerThereIsAHint;
    [Test]
    procedure FreeForgetsOpenRequests;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.Plugin.OwnTiles.Contract;

{ TAtlasOwnTileQueryTests }

procedure TAtlasOwnTileQueryTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
  FFake := TFakeOwnTileChoices.Create;
  FChoices := FFake;
  FChanges := 0;
end;

procedure TAtlasOwnTileQueryTests.TearDown;
begin
  FreeAndNil(FQuery);
  FChoices := nil;
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasOwnTileQueryTests.Changed;
begin
  Inc(FChanges);
end;

procedure TAtlasOwnTileQueryTests.Open(const AConnection, AQuery, ASavedId: string);
var
  mTile: TAtlasOwnTile;
begin
  mTile := Default(TAtlasOwnTile);
  mTile.Connection := AConnection;
  mTile.Query := AQuery;
  mTile.SavedId := ASavedId;
  FQuery := TAtlasOwnTileQueryChoice.Create(FChoices, mTile);
  FQuery.OnChange :=
    procedure
    begin
      Changed;
    end;
  FQuery.Start;
end;

function TAtlasOwnTileQueryTests.Chosen: string;
var
  mTile: TAtlasOwnTile;
begin
  mTile := Default(TAtlasOwnTile);
  FQuery.ApplyTo(mTile);
  Result := mTile.Connection + '/' + mTile.Query + '/' + mTile.SavedId;
end;

procedure TAtlasOwnTileQueryTests.ListsProjectTrackerAndConnections;
begin
  Open('Hub', 'Offen', '');
  Assert.AreEqual('Tracker of the project|Firma (YouTrack)|Hub (GitHub)', string.Join('|', FQuery.ConnectionCaptions));
  Assert.AreEqual(2, FQuery.ConnectionIndex);
  Assert.AreEqual('Lists the saved searches of YouTrack and your named queries.', FQuery.Hint);
end;

procedure TAtlasOwnTileQueryTests.ListsNamedQueriesThenSavedSearches;
begin
  Open('Firma', '', '');
  Assert.AreEqual('Named query: Offen', string.Join('|', FQuery.QueryCaptions));
  Assert.AreEqual(-1, FQuery.QueryIndex, 'noch keine gewählt');
  Assert.AreEqual('Loading the saved searches …', FQuery.Hint);
  FFake.AnswerSaved([TFakeOwnTileChoices.Saved('9-1', 'Bugs 2.6', 'mine')]);
  Assert.AreEqual(1, FChanges);
  Assert.AreEqual('Named query: Offen|Saved search: Bugs 2.6 (mine)', string.Join('|', FQuery.QueryCaptions));
  FQuery.SelectQuery(1);
  Assert.AreEqual(1, FQuery.QueryIndex);
  Assert.AreEqual('Firma/Bugs 2.6/9-1', Chosen);
end;

procedure TAtlasOwnTileQueryTests.RenamedSavedSearchIsFoundByItsId;
begin
  Open('Firma', 'Bugs 2.5', '9-1');
  Assert.AreEqual('Named query: Offen|Saved search: Bugs 2.5', string.Join('|', FQuery.QueryCaptions),
    'bis zur Antwort der gespeicherte Name');
  FFake.AnswerSaved([TFakeOwnTileChoices.Saved('9-1', 'Bugs 2.6', 'mine')]);
  Assert.AreEqual('Named query: Offen|Saved search: Bugs 2.6 (mine)', string.Join('|', FQuery.QueryCaptions));
  Assert.AreEqual(1, FQuery.QueryIndex);
  Assert.AreEqual('Firma/Bugs 2.6/9-1', Chosen);
end;

procedure TAtlasOwnTileQueryTests.MissingEntriesStayChosen;
begin
  Open('Alt', 'Weg', '');
  Assert.AreEqual(3, FQuery.ConnectionIndex);
  Assert.AreEqual('Alt', FQuery.ConnectionCaptions[3]);
  Assert.AreEqual(1, FQuery.QueryIndex);
  Assert.AreEqual('Named query: Weg', FQuery.QueryCaptions[1]);
  Assert.AreEqual('Alt/Weg/', Chosen, 'Öffnen und OK ändert nichts');
end;

procedure TAtlasOwnTileQueryTests.OtherConnectionDropsWhatItDoesNotKnow;
begin
  Open('Hub', 'Offen', '');
  FQuery.SelectConnection(1);
  Assert.AreEqual('Firma/Offen/', Chosen, 'gilt für beide');
  FQuery.SelectConnection(2);
  FQuery.SelectQuery(1);
  Assert.AreEqual('Hub/Meine PRs/', Chosen);
  FQuery.SelectConnection(1);
  Assert.AreEqual('Firma//', Chosen);
  Assert.AreEqual(-1, FQuery.QueryIndex);
  Assert.AreEqual('', FQuery.PreviewText);
end;

procedure TAtlasOwnTileQueryTests.QueryBoundToAConnectionSelectsIt;
begin
  Open('', '', '');
  FQuery.SelectQuery(1);
  Assert.AreEqual('Hub/Meine PRs/', Chosen);
  Assert.AreEqual(2, FQuery.ConnectionIndex);
end;

procedure TAtlasOwnTileQueryTests.PreviewFollowsTheChoice;
begin
  Open('Firma', 'Offen', '');
  Assert.AreEqual('Loading …', FQuery.PreviewText);
  FFake.AnswerPreview(12);
  Assert.AreEqual('12 issues · first: ATL-412 Crash', FQuery.PreviewText);
  Assert.AreEqual(1, FChanges);
  FFake.AnswerSaved([TFakeOwnTileChoices.Saved('9-1', 'Bugs 2.6', 'mine')]);
  Assert.AreEqual(1, Integer(Length(FFake.Previews)), 'dieselbe Abfrage nicht noch einmal');
  FQuery.SelectQuery(1);
  Assert.AreEqual('Loading …', FQuery.PreviewText);
  Assert.AreEqual('Firma/Bugs 2.6/9-1', FFake.Previews[1]);
end;

procedure TAtlasOwnTileQueryTests.WithoutTrackerThereIsAHint;
begin
  FFake.Available := False;
  Open('Firma', 'Offen', '');
  Assert.IsTrue(FQuery.Hint.StartsWith('No issue tracker'));
  Assert.AreEqual('', FQuery.PreviewText);
  Assert.AreEqual(0, Integer(Length(FFake.Previews)));
  Assert.AreEqual('Firma/Offen/', Chosen);
end;

procedure TAtlasOwnTileQueryTests.FreeForgetsOpenRequests;
begin
  Open('Firma', 'Offen', '');
  Assert.IsTrue(FFake.PreviewOpen);
  FreeAndNil(FQuery);
  Assert.IsFalse(FFake.PreviewOpen);
  FFake.AnswerSaved(nil);
  Assert.AreEqual(0, FChanges, 'nach dem Schließen kommt nichts mehr an');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOwnTileQueryTests);

end.
