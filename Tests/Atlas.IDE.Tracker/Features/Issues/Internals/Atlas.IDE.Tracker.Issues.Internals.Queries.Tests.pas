unit Atlas.IDE.Tracker.Issues.Internals.Queries.Tests;

// Tests der benannten Abfragen für „Meine Issues“ (#1262) ohne Netz und ohne
// Dateien: Liste lesen und schreiben, passende Abfragen je Projekt (Verbindung,
// Tracker-Projekt, Vorgabe des Anbieters), gewählte Abfrage mit und ohne
// Klappliste und das Merken von Wahl und Trefferzahl je Projekt. Die Übernahme
// von issues.query prüft Atlas.Plugin.Settings.QueryMigration.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerQueriesTests = class
  public
    [Test]
    procedure ReadAndWriteRoundTrip;
    [Test]
    procedure ReadSkipsIncompleteAndDuplicateRows;
    /// <summary>Abnahme: Eine Abfrage mit Verbindung „GitHub“ erscheint in einem YouTrack-Projekt nicht.</summary>
    [Test]
    procedure AvailableFiltersByConnectionAndProject;
    /// <summary>Ohne passende eigene Abfrage gilt „Mir zugewiesen“ (Abfrage leer = Vorgabe des Anbieters).
    /// </summary>
    [Test]
    procedure AvailableFallsBackToProviderDefault;
    /// <summary>Tracker aus der .atlas (ohne benannte Verbindung): Abfrage passt über Anbieter und Server.</summary>
    [Test]
    procedure TeamTrackerMatchesByServer;
    /// <summary>Abnahme: Mit issues.queryPicker aus gilt die erste passende Abfrage.</summary>
    [Test]
    procedure ChooseHonoursPicker;
    /// <summary>Gefragt wird beim Tracker der gewählten Verbindung in deren Sprache.</summary>
    [Test]
    procedure TargetFollowsTheConnection;
    /// <summary>„(alle)“ nimmt die erste Verbindung; ohne Verbindung oder bei einer fehlenden gibt es kein Ziel.
    /// </summary>
    [Test]
    procedure TargetNeedsAConnection;
    [Test]
    procedure RenameConnectionFollows;
    /// <summary>Abnahme: Wahl und Trefferzahl je Projekt bleiben in der Zusammenfassung (nach Neustart).</summary>
    [Test]
    procedure SelectionAndCountsSurviveSummary;
    /// <summary>Gespeicherte Suchen (#2439) stehen hinter den eigenen Abfragen; ohne eigene hinter der Vorgabe.
    /// </summary>
    [Test]
    procedure SavedQueriesFollowOwn;
    /// <summary>Eine eigene Abfrage und eine gespeicherte Suche gleichen Namens bleiben getrennt wählbar.</summary>
    [Test]
    procedure SavedQueryIsChosenById;
    /// <summary>Dieselbe Kennung auf zwei Servern ist nicht dieselbe Suche.</summary>
    [Test]
    procedure SavedKeysDifferPerServer;
    /// <summary>Kommt der Tracker aus der .atlas, gilt eine persönliche Verbindung zum selben Server, sonst das
    /// Tracker-Projekt; nie der Name der Projektdatei.</summary>
    [Test]
    procedure ScopeNamesAPersonalConnection;
    /// <summary>Zwei Projekte mit derselben .atlas teilen sich die übernommene Abfrage.</summary>
    [Test]
    procedure TakenQueryServesAllProjectsOfTheTeamFile;
    /// <summary>Nach einem anderen Tracker oder Tracker-Projekt gelten die gemerkten Zahlen nicht mehr.</summary>
    [Test]
    procedure OtherTrackerForgetsTheNumbers;
    /// <summary>Zahlen aus einer älteren Datei gelten für den Tracker ihrer Liste.</summary>
    [Test]
    procedure OldNumbersBelongToTheirList;
    /// <summary>Gespeicherte Suchen gehören dem Tracker: nie in issues.queries, nie umbenannt.</summary>
    [Test]
    procedure SavedQueriesAreNeverWritten;
    /// <summary>„In Atlas übernehmen“ hängt eine eigene Abfrage mit der Verbindung an.</summary>
    [Test]
    procedure TakeOverAddsOwnQuery;
    /// <summary>Übernehmen: ein vergebener Name bekommt eine Zahl, dieselbe Suche kommt kein zweites Mal.</summary>
    [Test]
    procedure TakeOverKeepsNamesUnique;
    /// <summary>Gezählte Trefferzahlen (#2440) ersetzen die alten und bleiben als gezählt gemerkt.</summary>
    [Test]
    procedure CountedNumbersSurviveSummary;
    /// <summary>Die erste übernommene Suche verdrängt „Mir zugewiesen“ nicht: Die Vorgabe wird eine eigene Abfrage.
    /// </summary>
    [Test]
    procedure TakeOverKeepsBuiltin;
    /// <summary>Eine volle Liste ersetzt keine größere gezählte Zahl, eine kurze schon.</summary>
    [Test]
    procedure FullListKeepsCountedNumber;
    /// <summary>Eine volle Liste ist keine Trefferzahl: Ohne gezählte Zahl bleibt sie neben gezählten unbekannt.
    /// </summary>
    [Test]
    procedure FullListIsNoCountedNumber;
    /// <summary>Die späte Liste eines vorigen Trackers lässt die Zahlen des neuen stehen (#4343); eine andere Abfrage
    /// desselben Trackers ist kein Wechsel.</summary>
    [Test]
    procedure LateListOfTheOldTrackerIsIgnored;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Queries,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Connections;

const
  cDefaultName = 'Mir zugewiesen';

function Connections: TArray<TAtlasTrackerConnection>;
begin
  Result := TArray<TAtlasTrackerConnection>.Create(
    TAtlasTrackerConnection.Create('Firma', 'youtrack', 'https://youtrack.firma.local'),
    TAtlasTrackerConnection.Create('GitHub', 'github', 'https://github.com'));
end;

/// <summary>YouTrack-Projekt „KASSE“ der Tests.</summary>
function Tracker: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('youtrack', 'https://youtrack.firma.local', 'KASSE', '');
end;

/// <summary>Geltung für die Verbindung AConnection.</summary>
function Scope(const AConnection: string): TAtlasQueryScope;
begin
  Result.Connection := AConnection;
  Result.Project := '';
end;

/// <summary>Zwei gespeicherte Suchen: „Sprint“ gehört mir, „Offen“ ist geteilt.</summary>
function SavedQueries: TArray<TAtlasSavedQuery>;
begin
  Result := TArray<TAtlasSavedQuery>.Create(
    TAtlasSavedQuery.Create('12-1', 'Sprint', 'Sprint: {Aktuell}', 'marie', True),
    TAtlasSavedQuery.Create('12-2', 'Offen', '#Unresolved', 'paul', False));
end;

/// <summary>Verbindungen „Firma“ (YouTrack, deutsch) und „GitHub“.</summary>
function TwoConnections: TArray<TAtlasTrackerConnection>;
begin
  Result := [TAtlasTrackerConnection.Create('Firma', TAtlasTrackerTarget.cYouTrack, 'https://yt.local'),
    TAtlasTrackerConnection.Create('GitHub', TAtlasTrackerTarget.cGitHub, 'https://github.com')];
  Result[0].Language := 'de';
end;

{ TAtlasTrackerQueriesTests }

procedure TAtlasTrackerQueriesTests.ReadAndWriteRoundTrip;
var
  mQueries: TArray<TAtlasTrackerQuery>;
  mJson: string;
begin
  mJson := '[{"name": "Standard", "query": "assignee: meine #Ungelöst"}, ' +
    '{"name": "Sprint", "query": "#{Aktueller Sprint}", "connection": "Firma", "project": "KASSE"}]';
  mQueries := TAtlasTrackerQueries.Read(mJson);
  Assert.AreEqual(2, Integer(Length(mQueries)));
  Assert.AreEqual('Standard', mQueries[0].Name);
  Assert.AreEqual('', mQueries[0].Connection);
  Assert.AreEqual('Firma', mQueries[1].Connection);
  Assert.AreEqual('KASSE', mQueries[1].Project);
  Assert.AreEqual(mJson, TAtlasTrackerQueries.ToJson(mQueries), 'leere Angaben fallen weg');
  // Die Vorgabe des Anbieters wird nie gespeichert.
  Assert.AreEqual('[]', TAtlasTrackerQueries.ToJson(TArray<TAtlasTrackerQuery>.Create(
    TAtlasTrackerQuery.Fallback(cDefaultName))));
  mQueries := nil;
end;

procedure TAtlasTrackerQueriesTests.ReadSkipsIncompleteAndDuplicateRows;
var
  mQueries: TArray<TAtlasTrackerQuery>;
begin
  mQueries := TAtlasTrackerQueries.Read('[{"name": "A", "query": "x"}, {"name": "a", "query": "y"}, ' +
    '{"name": "", "query": "z"}, {"name": "B", "query": "  "}, 3, {"name": "C", "query": " c "}]');
  Assert.AreEqual('A;C;', QueryNames(mQueries));
  Assert.AreEqual('c', mQueries[1].Query);
  Assert.AreEqual(0, Integer(Length(TAtlasTrackerQueries.Read('kein JSON'))));
  Assert.AreEqual(0, Integer(Length(TAtlasTrackerQueries.Read('{}'))));
  mQueries := nil;
end;

procedure TAtlasTrackerQueriesTests.AvailableFiltersByConnectionAndProject;
var
  mQueries: TArray<TAtlasTrackerQuery>;
  mYouTrack, mGitHub: TAtlasTrackerTarget;
begin
  mQueries := TAtlasTrackerQueries.Read('[{"name": "Überall", "query": "x"}, ' +
    '{"name": "PRs", "query": "is:pr", "connection": "GitHub"}, ' +
    '{"name": "Sprint", "query": "#{Aktueller Sprint}", "connection": "Firma"}, ' +
    '{"name": "Nur Lager", "query": "y", "connection": "Firma", "project": "LAGER"}, ' +
    '{"name": "Weg", "query": "z", "connection": "Gibt es nicht"}]');
  mYouTrack := TAtlasTrackerTarget.Create('youtrack', 'https://youtrack.firma.local', 'KASSE', '');
  mGitHub := TAtlasTrackerTarget.Create('github', 'https://github.com', 'xKnockOut/Atlas-IDE-Expert', '');
  Assert.AreEqual('Überall;Sprint;', QueryNames(TAtlasTrackerQueries.Available(mQueries, mYouTrack, 'Firma',
    Connections, cDefaultName)));
  Assert.AreEqual('Überall;PRs;', QueryNames(TAtlasTrackerQueries.Available(mQueries, mGitHub, 'GitHub',
    Connections, cDefaultName)));
  mYouTrack := TAtlasTrackerTarget.Create('youtrack', 'https://youtrack.firma.local', 'lager', '');
  Assert.AreEqual('Überall;Sprint;Nur Lager;', QueryNames(TAtlasTrackerQueries.Available(mQueries, mYouTrack, 'Firma',
    Connections, cDefaultName)), 'Tracker-Projekt ohne Groß-/Kleinschreibung');
  // Ohne Tracker keine Abfragen.
  Assert.AreEqual(0, Integer(Length(TAtlasTrackerQueries.Available(mQueries, TAtlasTrackerTarget.Create('', '', '',
    ''), '', Connections, cDefaultName))));
  mQueries := nil;
end;

procedure TAtlasTrackerQueriesTests.AvailableFallsBackToProviderDefault;
var
  mAvailable: TArray<TAtlasTrackerQuery>;
begin
  mAvailable := TAtlasTrackerQueries.Available(TAtlasTrackerQueries.Read(
    '[{"name": "PRs", "query": "is:pr", "connection": "GitHub"}]'), TAtlasTrackerTarget.Create('youtrack',
    'https://youtrack.firma.local', 'KASSE', ''), 'Firma', Connections, cDefaultName);
  Assert.AreEqual(1, Integer(Length(mAvailable)));
  Assert.AreEqual(cDefaultName, mAvailable[0].Name);
  Assert.AreEqual('', mAvailable[0].Query, 'Vorgabe des Anbieters');
  Assert.IsTrue(mAvailable[0].Builtin);
  mAvailable := nil;
end;

procedure TAtlasTrackerQueriesTests.TeamTrackerMatchesByServer;
var
  mQueries: TArray<TAtlasTrackerQuery>;
begin
  mQueries := TAtlasTrackerQueries.Read('[{"name": "Sprint", "query": "s", "connection": "Firma"}]');
  // .atlas nennt denselben Server (mit „/“ am Ende): die Abfrage der Verbindung „Firma“ passt.
  Assert.AreEqual('Sprint;', QueryNames(TAtlasTrackerQueries.Available(mQueries, TAtlasTrackerTarget.Create('youtrack',
    'https://YouTrack.firma.local/', 'KASSE', ''), 'Kasse', Connections, cDefaultName)));
  Assert.AreEqual(cDefaultName + ';', QueryNames(TAtlasTrackerQueries.Available(mQueries,
    TAtlasTrackerTarget.Create('youtrack', 'https://anderer.firma.local', 'KASSE', ''), 'Kasse', Connections,
    cDefaultName)), 'anderer Server');
  mQueries := nil;
end;

procedure TAtlasTrackerQueriesTests.ChooseHonoursPicker;
var
  mQueries: TArray<TAtlasTrackerQuery>;
begin
  mQueries := TAtlasTrackerQueries.Read('[{"name": "A", "query": "a"}, {"name": "B", "query": "b"}]');
  Assert.AreEqual(1, TAtlasTrackerQueries.Choose(mQueries, 'b', True));
  Assert.AreEqual(0, TAtlasTrackerQueries.Choose(mQueries, 'b', False), 'ohne Klappliste die erste');
  Assert.AreEqual(0, TAtlasTrackerQueries.Choose(mQueries, 'Gelöscht', True), 'gewählte gibt es nicht mehr');
  Assert.AreEqual(0, TAtlasTrackerQueries.Choose(mQueries, '', True));
  Assert.AreEqual(-1, TAtlasTrackerQueries.Choose(nil, 'A', True));
  mQueries := nil;
end;

procedure TAtlasTrackerQueriesTests.TargetFollowsTheConnection;
var
  mTarget: TAtlasTrackerTarget;
begin
  Assert.IsTrue(TAtlasTrackerQueries.TargetOf(TwoConnections,
    TAtlasTrackerQuery.Create('A', 'x', 'firma', 'ATL'), mTarget));
  Assert.AreEqual(TAtlasTrackerTarget.cYouTrack, mTarget.Provider);
  Assert.AreEqual('https://yt.local', mTarget.Url);
  Assert.AreEqual('ATL', mTarget.Project);
  Assert.AreEqual('de', mTarget.Language);
  Assert.IsTrue(TAtlasTrackerQueries.TargetOf(TwoConnections,
    TAtlasTrackerQuery.Create('A', 'x', 'GitHub', 'a/b'), mTarget));
  Assert.AreEqual(TAtlasTrackerTarget.cGitHub, mTarget.Provider);
end;

procedure TAtlasTrackerQueriesTests.TargetNeedsAConnection;
var
  mTarget: TAtlasTrackerTarget;
begin
  Assert.IsTrue(TAtlasTrackerQueries.TargetOf(TwoConnections,
    TAtlasTrackerQuery.Create('A', 'x', '', ''), mTarget));
  Assert.AreEqual('https://yt.local', mTarget.Url, '„(alle)“');
  Assert.IsFalse(TAtlasTrackerQueries.TargetOf(TwoConnections,
    TAtlasTrackerQuery.Create('A', 'x', 'Alt', ''), mTarget), 'gibt es nicht mehr');
  Assert.IsFalse(TAtlasTrackerQueries.TargetOf(nil,
    TAtlasTrackerQuery.Create('A', 'x', '', ''), mTarget), 'keine Verbindung');
end;

procedure TAtlasTrackerQueriesTests.RenameConnectionFollows;
var
  mQueries: TArray<TAtlasTrackerQuery>;
begin
  mQueries := TAtlasTrackerQueries.Read('[{"name": "A", "query": "a", "connection": "Firma"}, ' +
    '{"name": "B", "query": "b"}]');
  TAtlasTrackerQueries.RenameConnection(mQueries, 'firma', 'Werk');
  Assert.AreEqual('Werk', mQueries[0].Connection);
  Assert.AreEqual('', mQueries[1].Connection, 'ohne Verbindung bleibt ohne');
  mQueries := nil;
end;

procedure TAtlasTrackerQueriesTests.SelectionAndCountsSurviveSummary;
var
  mState, mLoaded: TAtlasIssuesState;
  mQueries: TArray<TAtlasTrackerQuery>;
  mCounts: TArray<Integer>;
begin
  mState := TAtlasIssuesState.Empty;
  mState.Selected := 'Sprint';
  mState.SetCount('Sprint', 3);
  mState.SetCount('Standard', 12);
  mState.SetCount('sprint', 4);
  Assert.IsTrue(TAtlasMyIssues.FromJson(TAtlasMyIssues.ToJson(mState), mLoaded));
  Assert.AreEqual('Sprint', mLoaded.Selected);
  Assert.AreEqual(4, mLoaded.CountOf('SPRINT'), 'je Name einmal, ohne Groß-/Kleinschreibung');
  Assert.AreEqual(12, mLoaded.CountOf('Standard'));
  Assert.AreEqual(-1, mLoaded.CountOf('Neu'));
  mQueries := TAtlasTrackerQueries.Read('[{"name": "Standard", "query": "a"}, {"name": "Neu", "query": "b"}, ' +
    '{"name": "Sprint", "query": "c"}]');
  mCounts := TAtlasMyIssues.QueryCounts(mLoaded, mQueries);
  Assert.AreEqual(3, Integer(Length(mCounts)));
  Assert.AreEqual(12, mCounts[0]);
  Assert.AreEqual(-1, mCounts[1]);
  Assert.AreEqual(4, mCounts[2]);
  Assert.AreEqual(2, TAtlasTrackerQueries.Choose(mQueries, mLoaded.Selected, True));
  mQueries := nil;
  mCounts := nil;
end;

procedure TAtlasTrackerQueriesTests.SavedQueriesFollowOwn;
var
  mOwn, mAll: TArray<TAtlasTrackerQuery>;
begin
  mOwn := TAtlasTrackerQueries.Read('[{"name": "Sprint", "query": "a"}]');
  mAll := TAtlasTrackerQueries.WithSaved(mOwn, SavedQueries, Tracker);
  Assert.AreEqual(3, Integer(Length(mAll)));
  Assert.IsFalse(mAll[0].IsSaved, 'eigene zuerst');
  Assert.AreEqual('12-1', mAll[1].SavedId);
  Assert.AreEqual('Sprint: {Aktuell}', mAll[1].Query);
  Assert.IsTrue(mAll[1].Mine);
  Assert.IsFalse(mAll[2].Mine, 'geteilt');
  mAll := TAtlasTrackerQueries.WithSaved(TArray<TAtlasTrackerQuery>.Create(
    TAtlasTrackerQuery.Fallback(cDefaultName)), SavedQueries, Tracker);
  Assert.IsTrue(mAll[0].Builtin, 'die Vorgabe des Anbieters bleibt wählbar');
  Assert.AreEqual(3, Integer(Length(mAll)));
  Assert.AreEqual(1, Integer(Length(TAtlasTrackerQueries.WithSaved(mOwn, nil, Tracker))));
  Assert.AreEqual(0, Integer(Length(TAtlasTrackerQueries.WithSaved(nil, SavedQueries, Tracker))),
    'ohne Tracker nichts');
  mOwn := nil;
  mAll := nil;
end;

procedure TAtlasTrackerQueriesTests.SavedQueryIsChosenById;
var
  mAll: TArray<TAtlasTrackerQuery>;
  mRenamed: TArray<TAtlasSavedQuery>;
begin
  mAll := TAtlasTrackerQueries.WithSaved(TAtlasTrackerQueries.Read('[{"name": "Sprint", "query": "a"}]'), SavedQueries,
    Tracker);
  Assert.AreEqual('Sprint', mAll[0].Key, 'eigene: der Name, wie bisher gemerkt');
  Assert.AreEqual(0, TAtlasTrackerQueries.Choose(mAll, 'sprint', True));
  Assert.AreEqual(1, TAtlasTrackerQueries.Choose(mAll, mAll[1].Key, True), 'gleicher Name, andere Abfrage');
  Assert.AreEqual(0, TAtlasTrackerQueries.Choose(mAll, 'Offen', True), 'ein Name wählt nie eine gespeicherte Suche');
  // Im Tracker umbenannt: Die Wahl hängt an der Kennung.
  mRenamed := SavedQueries;
  mRenamed[1].Name := 'Alles Offene';
  Assert.AreEqual(2, TAtlasTrackerQueries.Choose(TAtlasTrackerQueries.WithSaved(TAtlasTrackerQueries.Read(
    '[{"name": "Sprint", "query": "a"}]'), mRenamed, Tracker), mAll[2].Key, True));
  Assert.AreEqual(0, TAtlasTrackerQueries.Choose(TArray<TAtlasTrackerQuery>.Create(mAll[0]), mAll[2].Key, True),
    'im Tracker gelöscht: die erste passende');
  mAll := nil;
  mRenamed := nil;
end;

procedure TAtlasTrackerQueriesTests.SavedKeysDifferPerServer;
var
  mHere, mThere: TAtlasTrackerQuery;
begin
  mHere := TAtlasTrackerQuery.FromSaved(SavedQueries[0], Tracker);
  mThere := TAtlasTrackerQuery.FromSaved(SavedQueries[0],
    TAtlasTrackerTarget.Create('youtrack', 'https://andere.youtrack.cloud', 'KASSE', ''));
  Assert.IsFalse(SameText(mHere.Key, mThere.Key), 'Kennungen wie 12-1 hat jeder Server');
  Assert.AreEqual(mHere.Key, TAtlasTrackerQuery.FromSaved(SavedQueries[0],
    TAtlasTrackerTarget.Create('youtrack', 'https://youtrack.firma.local/', 'LAGER', '')).Key,
    'für alle Projekte dieses Servers dieselbe');
end;

procedure TAtlasTrackerQueriesTests.ScopeNamesAPersonalConnection;
var
  mScope: TAtlasQueryScope;
begin
  mScope := TAtlasQueryScope.ForTarget(Tracker, 'Firma', Connections);
  Assert.AreEqual('Firma|', mScope.Connection + '|' + mScope.Project);
  mScope := TAtlasQueryScope.ForTarget(Tracker, 'Kasse', Connections);
  Assert.AreEqual('Firma|', mScope.Connection + '|' + mScope.Project, '.atlas: die persönliche zum selben Server');
  mScope := TAtlasQueryScope.ForTarget(Tracker, 'Kasse', nil);
  Assert.AreEqual('|KASSE', mScope.Connection + '|' + mScope.Project, 'keine persönliche: das Tracker-Projekt');
  mScope := TAtlasQueryScope.ForTarget(TAtlasTrackerTarget.Create('youtrack', 'https://youtrack.firma.local', '', ''),
    'Kasse', nil);
  Assert.AreEqual('Kasse|', mScope.Connection + '|' + mScope.Project, 'nie überall');
end;

procedure TAtlasTrackerQueriesTests.TakenQueryServesAllProjectsOfTheTeamFile;
var
  mOwn, mTaken: TArray<TAtlasTrackerQuery>;
  mSaved, mAdded: TAtlasTrackerQuery;
begin
  mSaved := TAtlasTrackerQuery.FromSaved(SavedQueries[1], Tracker);
  mTaken := TAtlasTrackerQueries.TakeOver(nil, mSaved, TAtlasQueryScope.ForTarget(Tracker, 'Kasse', nil), mAdded);
  Assert.AreEqual('[{"name": "Offen", "query": "#Unresolved", "project": "KASSE"}]',
    TAtlasTrackerQueries.ToJson(mTaken));
  Assert.IsTrue(TAtlasTrackerQueries.Applies(mAdded, Tracker, 'Lager', nil), 'Lager.dproj mit derselben .atlas');
  mOwn := TAtlasTrackerQueries.TakeOver(mTaken, mSaved, TAtlasQueryScope.ForTarget(Tracker, 'Lager', nil), mAdded);
  Assert.AreEqual(1, Integer(Length(mOwn)), 'dort schon da');
  mOwn := nil;
  mTaken := nil;
end;

procedure TAtlasTrackerQueriesTests.OtherTrackerForgetsTheNumbers;
var
  mState, mLoaded, mOld: TAtlasIssuesState;
begin
  mState := TAtlasIssuesState.Empty;
  mState.CountFor(Tracker);
  mState.KeepCounts(TArray<TAtlasTrackerQuery>.Create(TAtlasTrackerQuery.Create('A', 'a', '', '')),
    TArray<Integer>.Create(29));
  mState.CountFor(TAtlasTrackerTarget.Create('YouTrack', 'https://youtrack.firma.local', 'kasse', 'andere Abfrage'));
  Assert.AreEqual(29, mState.CountOf('A'), 'derselbe Tracker');
  Assert.IsTrue(TAtlasMyIssues.FromJson(TAtlasMyIssues.ToJson(mState), mLoaded));
  mLoaded.CountFor(Tracker);
  Assert.AreEqual(29, mLoaded.CountOf('A'), 'auch nach dem Neustart');
  mOld := mState;
  mState.CountFor(TAtlasTrackerTarget.Create('youtrack', 'https://youtrack.firma.local', 'LAGER', ''));
  Assert.AreEqual(-1, mState.CountOf('A'), 'anderes Tracker-Projekt');
  Assert.IsFalse(mState.CountsExact);
  Assert.AreEqual(29, mOld.CountOf('A'), 'eigene Kopie');
end;

procedure TAtlasTrackerQueriesTests.OldNumbersBelongToTheirList;
var
  mLoaded: TAtlasIssuesState;
begin
  Assert.IsTrue(TAtlasMyIssues.FromJson('{"provider": "youtrack", ' +
    '"server": "https://youtrack.firma.local", "project": "KASSE", "counts": {"A": 7}}', mLoaded));
  mLoaded.CountFor(Tracker);
  Assert.AreEqual(7, mLoaded.CountOf('A'));
end;

procedure TAtlasTrackerQueriesTests.SavedQueriesAreNeverWritten;
var
  mAll: TArray<TAtlasTrackerQuery>;
begin
  mAll := TAtlasTrackerQueries.WithSaved(TAtlasTrackerQueries.Read('[{"name": "A", "query": "a"}]'), SavedQueries,
    Tracker);
  Assert.AreEqual('[{"name": "A", "query": "a"}]', TAtlasTrackerQueries.ToJson(mAll));
  mAll := nil;
end;

procedure TAtlasTrackerQueriesTests.TakeOverAddsOwnQuery;
var
  mOwn, mTaken: TArray<TAtlasTrackerQuery>;
  mSaved, mAdded: TAtlasTrackerQuery;
begin
  mOwn := TAtlasTrackerQueries.Read('[{"name": "A", "query": "a"}]');
  mSaved := TAtlasTrackerQuery.FromSaved(SavedQueries[1], Tracker);
  mTaken := TAtlasTrackerQueries.TakeOver(mOwn, mSaved, Scope('Firma'), mAdded);
  Assert.AreEqual(2, Integer(Length(mTaken)));
  Assert.AreEqual('[{"name": "A", "query": "a"}, {"name": "Offen", "query": "#Unresolved", "connection": "Firma"}]',
    TAtlasTrackerQueries.ToJson(mTaken));
  Assert.IsFalse(mAdded.IsSaved, 'jetzt eine eigene');
  Assert.AreEqual('Offen', mAdded.Key);
  mOwn := nil;
  mTaken := nil;
end;

procedure TAtlasTrackerQueriesTests.TakeOverKeepsNamesUnique;
var
  mOwn: TArray<TAtlasTrackerQuery>;
  mSaved, mAdded: TAtlasTrackerQuery;
begin
  mOwn := TAtlasTrackerQueries.Read('[{"name": "offen", "query": "a"}, {"name": "Offen (2)", "query": "b"}]');
  mSaved := TAtlasTrackerQuery.FromSaved(SavedQueries[1], Tracker);
  mOwn := TAtlasTrackerQueries.TakeOver(mOwn, mSaved, Scope('Firma'), mAdded);
  Assert.AreEqual('Offen (3)', mAdded.Name);
  Assert.AreEqual(3, Integer(Length(mOwn)));
  mOwn := TAtlasTrackerQueries.TakeOver(mOwn, mSaved, Scope('firma'), mAdded);
  Assert.AreEqual(3, Integer(Length(mOwn)), 'gleiche Suche und Verbindung: schon da');
  Assert.AreEqual('Offen (3)', mAdded.Name);
  mOwn := TAtlasTrackerQueries.TakeOver(mOwn, mSaved, Scope('Werk'), mAdded);
  Assert.AreEqual(4, Integer(Length(mOwn)), 'andere Verbindung');
  mOwn := nil;
end;

procedure TAtlasTrackerQueriesTests.CountedNumbersSurviveSummary;
var
  mState, mLoaded: TAtlasIssuesState;
  mAll: TArray<TAtlasTrackerQuery>;
begin
  mAll := TAtlasTrackerQueries.WithSaved(TAtlasTrackerQueries.Read('[{"name": "A", "query": "a"}]'), SavedQueries,
    Tracker);
  mState := TAtlasIssuesState.Empty;
  mState.SetCount('A', 7);
  mState.SetCount('Weg', 3);
  mState.KeepCounts(mAll, TArray<Integer>.Create(-1, 29, 0));
  Assert.IsTrue(TAtlasMyIssues.FromJson(TAtlasMyIssues.ToJson(mState), mLoaded));
  Assert.IsTrue(mLoaded.CountsExact);
  Assert.AreEqual(7, mLoaded.CountOf('A'), 'unbekannt: die alte Zahl bleibt');
  Assert.AreEqual(29, mLoaded.CountOf(mAll[1].Key));
  Assert.AreEqual(0, mLoaded.CountOf(mAll[2].Key), 'null Treffer ist eine Zahl');
  Assert.AreEqual(-1, mLoaded.CountOf('Weg'), 'Abfragen, die es nicht mehr gibt, entfallen');
  mState.KeepCounts(mAll, TArray<Integer>.Create(-1, -1, -1));
  Assert.IsTrue(mState.CountsExact, 'nichts gezählt ändert nichts');
  mAll := nil;
end;

procedure TAtlasTrackerQueriesTests.TakeOverKeepsBuiltin;
var
  mOwn, mShown: TArray<TAtlasTrackerQuery>;
begin
  mOwn := TAtlasTrackerQueries.Read('[{"name": "Mir zugewiesen", "query": "a", "connection": "Andere"}]');
  mShown := TArray<TAtlasTrackerQuery>.Create(TAtlasTrackerQuery.Fallback('Mir zugewiesen'));
  Assert.AreEqual('[{"name": "Mir zugewiesen", "query": "a", "connection": "Andere"}, ' +
    '{"name": "Mir zugewiesen (2)", "query": "for: me", "connection": "Firma"}]',
    TAtlasTrackerQueries.ToJson(TAtlasTrackerQueries.KeepBuiltin(mOwn, mShown, Scope('Firma'), 'for: me')));
  Assert.AreEqual(1, Integer(Length(TAtlasTrackerQueries.KeepBuiltin(mOwn, mOwn, Scope('Firma'), 'for: me'))),
    'eigene Abfragen sichtbar: nichts zu retten');
  mOwn := nil;
  mShown := nil;
end;

procedure TAtlasTrackerQueriesTests.FullListKeepsCountedNumber;
var
  mState, mOld: TAtlasIssuesState;
begin
  mState := TAtlasIssuesState.Empty;
  mState.ListCounted('A', TAtlasMyIssues.cMaxItems);
  Assert.AreEqual(TAtlasMyIssues.cMaxItems, mState.CountOf('A'), 'ohne Zählen gilt die Liste');
  mState.KeepCounts(TArray<TAtlasTrackerQuery>.Create(TAtlasTrackerQuery.Create('A', 'a', '', '')),
    TArray<Integer>.Create(29));
  mOld := mState;
  mState.ListCounted('A', TAtlasMyIssues.cMaxItems);
  Assert.AreEqual(29, mState.CountOf('A'));
  mState.ListCounted('A', 3);
  Assert.AreEqual(3, mState.CountOf('A'), 'eine kurze Liste ist vollständig und jünger');
  Assert.AreEqual(29, mOld.CountOf('A'), 'eigene Kopie');
end;

procedure TAtlasTrackerQueriesTests.FullListIsNoCountedNumber;
var
  mState: TAtlasIssuesState;
  mQueries: TArray<TAtlasTrackerQuery>;
begin
  mQueries := TArray<TAtlasTrackerQuery>.Create(TAtlasTrackerQuery.Create('A', 'a', '', ''),
    TAtlasTrackerQuery.Create('B', 'b', '', ''));
  mState := TAtlasIssuesState.Empty;
  mState.ListCounted('B', TAtlasMyIssues.cMaxItems);
  mState.KeepCounts(mQueries, TArray<Integer>.Create(29, -1));
  Assert.AreEqual(-1, mState.CountOf('B'), 'beim Zählen: „mindestens zehn“ gilt nicht als gezählt');
  mState.ListCounted('B', TAtlasMyIssues.cMaxItems);
  Assert.AreEqual(-1, mState.CountOf('B'), 'nach dem Zählen');
  Assert.AreEqual(29, mState.CountOf('A'));
  mState.ListCounted('B', 7);
  mState.ListCounted('B', TAtlasMyIssues.cMaxItems);
  Assert.AreEqual(-1, mState.CountOf('B'), 'inzwischen mehr als die gemerkten sieben');
  mState.KeepCounts(mQueries, TArray<Integer>.Create(-1, 10));
  mState.ListCounted('B', TAtlasMyIssues.cMaxItems);
  Assert.AreEqual(10, mState.CountOf('B'), 'genau zehn, gezählt');
  mState.KeepCounts(mQueries, TArray<Integer>.Create(30, -1));
  Assert.AreEqual(10, mState.CountOf('B'), 'die gezählte Zehn bleibt');
  mQueries := nil;
end;

procedure TAtlasTrackerQueriesTests.LateListOfTheOldTrackerIsIgnored;
var
  mState: TAtlasIssuesState;
  mOld, mNow: TAtlasTrackerTarget;
begin
  mOld := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://youtrack.firma.local', 'ALT', 'for: me');
  mNow := mOld;
  mNow.Project := 'NEU';
  mState := TAtlasIssuesState.Empty;
  mState.ListTaken(mNow, mNow, 'A', 4);
  mState.ListTaken(mOld, mNow, 'A', 9);
  Assert.AreEqual(4, mState.CountOf('A'));
  mNow.Query := '#Sprint';
  mOld := mNow;
  mOld.Query := 'for: me';
  mState.ListTaken(mOld, mNow, 'B', 2);
  Assert.AreEqual(4, mState.CountOf('A'));
  Assert.AreEqual(2, mState.CountOf('B'), 'inzwischen eine andere Abfrage gewählt');
  mOld.Project := 'DRITTES';
  mState.ListTaken(mOld, mOld, 'B', 1);
  Assert.AreEqual(-1, mState.CountOf('A'), 'neu zugeordnet: alte Zahlen entfallen');
  Assert.AreEqual(1, mState.CountOf('B'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerQueriesTests);

end.
