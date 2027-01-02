unit Atlas.IDE.Tracker.Issues.Internals.SettingsTables.Tests;

// Tests der Tabellen der Seite Issue-Tracker (#1455) ohne Oberfläche:
// Verbindungen (Auswahl, Umbenennen, Adresse, Prüfung, .atlas), Projekte
// (Quelle, Hinweis, Hinzufügen), Abfragen (Auswahl der Verbindung, Namen) und
// Textbausteine; gespeichert werden nur vollständige Zeilen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerSettingsTablesTests = class
  public
    [Test]
    procedure ConnectionsSelectAndSaveOnlyComplete;
    [Test]
    procedure ConnectionsTeamRowsAreReadOnly;
    [Test]
    procedure ConnectionsUrlNameAndProvider;
    [Test]
    procedure ConnectionsCheckRunsOncePerServer;
    [Test]
    procedure ConnectionsValuesConnection;
    [Test]
    procedure ProjectsSourceNoteAndAdd;
    [Test]
    procedure ProjectsMatchAndRename;
    /// <summary>Arbeitskopien (#1926) der gewählten Zeile setzen; sie gehen mit ToJson mit.</summary>
    [Test]
    procedure ProjectsPaths;
    [Test]
    procedure QueriesChoicesNamesAndAdd;
    [Test]
    procedure SnippetsEditAndLimit;
    /// <summary>Mit English zeigt die Tabelle die unveränderten Vorgaben englisch, „Vorgaben“ setzt englische
    /// (#1458).</summary>
    [Test]
    procedure SnippetsDefaultsInLanguage;
    [Test]
    procedure TablesLoadSaveAndRename;
    /// <summary>Eigene Kacheln der Willkommensseite (#3807) verweisen per Name auf eine Verbindung.</summary>
    [Test]
    procedure RenameReachesOwnTiles;
    /// <summary>Beim Tippen entstehen Zwischennamen; am Ende zählen nur der erste und der letzte.</summary>
    [Test]
    procedure RenameInStepsAndSwapped;
    /// <summary>Ohne betroffene Kachel bleibt der gespeicherte Text unberührt, auch mit Einträgen, die Atlas nicht
    /// kennt.</summary>
    [Test]
    procedure OwnTilesStayAsTheyAre;
    /// <summary>Eine betroffene Kachel bekommt nur den neuen Namen; was Atlas daran und daneben nicht kennt, bleibt.
    /// </summary>
    [Test]
    procedure RenameChangesOnlyTheConnection;
    /// <summary>Die Seite „Willkommensseite“ schreibt dieselbe Einstellung: Es gilt der Stand beim Speichern.
    /// </summary>
    [Test]
    procedure RenameTakesTilesAtSave;
    /// <summary>#4347: Auch umbenannte Abfragen ziehen in den eigenen Kacheln nach; eine gespeicherte Suche des
    /// Servers mit gleichem Namen und der Titel der Kachel bleiben.</summary>
    [Test]
    procedure RenamedQueryReachesOwnTiles;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Tests.SettingsValues,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Connections,
  Atlas.IDE.Tracker.Issues.Internals.Projects,
  Atlas.IDE.Tracker.Issues.Internals.Queries,
  Atlas.IDE.Tracker.Issues.Internals.CommentEditor,
  Atlas.IDE.Tracker.Issues.Internals.SettingsTables,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.Projects,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTables,
  Atlas.IDE.Tracker.Issues.Providers.SettingsTables;

const
  cTwoConnections = '[{"name": "Firma", "provider": "youtrack", "url": "https://yt.firma.local"},' +
    ' {"name": "GitHub", "provider": "github", "url": "https://github.com"}]';

function TeamConnection: TAtlasTrackerConnection;
begin
  Result := TAtlasTrackerConnection.FromTeamFile('Atlas', TAtlasTrackerTarget.Create('github',
    'https://github.com', 'xKnockOut/Atlas-IDE-Expert', ''));
end;

{ TAtlasTrackerSettingsTablesTests }

procedure TAtlasTrackerSettingsTablesTests.ConnectionsSelectAndSaveOnlyComplete;
var
  mTable: TAtlasTrackerConnectionTable;
begin
  mTable := TAtlasTrackerConnectionTable.Create;
  try
    Assert.AreEqual(-1, mTable.Selected);
    mTable.Load(cTwoConnections);
    Assert.AreEqual(0, mTable.Selected);
    Assert.IsTrue(mTable.Editable);
    Assert.AreEqual('Firma', mTable.SelectedRow.Name);
    // Neue Zeile ohne Adresse: gewählt, aber nicht gespeichert.
    mTable.Add('Neu');
    Assert.AreEqual(2, mTable.Selected);
    Assert.AreEqual(3, Integer(Length(mTable.Items)));
    Assert.AreEqual(2, Integer(Length(TAtlasTrackerConnections.Read(mTable.ToJson))));
    Assert.AreEqual('youtrack', mTable.SelectedRow.Provider, 'erster Anbieter');
    // Entfernen wählt die letzte verbliebene Zeile.
    Assert.AreEqual('Neu', mTable.Remove.Name);
    Assert.AreEqual(1, mTable.Selected);
    Assert.AreEqual('YouTrack', mTable.ProviderCaption('youtrack'));
    Assert.AreEqual('gitlab', mTable.ProviderCaption('gitlab'));
    Assert.IsFalse(mTable.SetProviders(TArray<string>.Create('a'), nil));
    Assert.IsTrue(mTable.SetProviders(TArray<string>.Create('a'), TArray<string>.Create('A')));
    Assert.AreEqual(0, mTable.ProviderIndex('A'));
  finally
    mTable.Free;
  end;
end;

procedure TAtlasTrackerSettingsTablesTests.ConnectionsTeamRowsAreReadOnly;
var
  mTable: TAtlasTrackerConnectionTable;
begin
  mTable := TAtlasTrackerConnectionTable.Create;
  try
    mTable.Load(cTwoConnections);
    mTable.SetTeam(TArray<TAtlasTrackerConnection>.Create(TeamConnection));
    Assert.AreEqual(3, Integer(Length(mTable.Rows)));
    mTable.Select(2);
    Assert.IsTrue(mTable.HasSelection);
    Assert.IsFalse(mTable.Editable);
    Assert.AreEqual('', mTable.Rename('X'), 'Zeile aus der .atlas bleibt');
    Assert.AreEqual('', mTable.Remove.Name);
    // Ohne .atlas rückt die Wahl auf die letzte Zeile.
    mTable.SetTeam(nil);
    Assert.AreEqual(1, mTable.Selected);
    Assert.AreEqual(2, Integer(Length(mTable.Names)));
    Assert.IsFalse(mTable.ToJson.Contains('Atlas'));
  finally
    mTable.Free;
  end;
end;

procedure TAtlasTrackerSettingsTablesTests.ConnectionsUrlNameAndProvider;
var
  mTable: TAtlasTrackerConnectionTable;
begin
  mTable := TAtlasTrackerConnectionTable.Create;
  try
    mTable.Load(cTwoConnections);
    mTable.SetWorkflow('State', 'Assignee', 'In Arbeit', 'Fertig, Erledigt', 'Ursache');
    // Absicht: Die Seite soll eine Adresse ohne https ablehnen.
    // lsp-ignore: security-insecure-http
    Assert.AreEqual<TAtlasTrackerUrlCheck>(TAtlasTrackerUrlCheck.NotHttps, mTable.SetUrl('http://yt2.firma.local'));
    Assert.AreEqual('https://yt.firma.local', mTable.SelectedRow.Url);
    Assert.AreEqual<TAtlasTrackerUrlCheck>(TAtlasTrackerUrlCheck.Valid, mTable.SetUrl('https://yt2.firma.local/'));
    Assert.AreEqual('https://yt2.firma.local', mTable.SelectedRow.Url);
    Assert.AreEqual('State', mTable.SelectedRow.StateField, 'Werte bleiben mit neuer Adresse');
    Assert.AreEqual(2, Integer(Length(mTable.SelectedRow.EndStates)));
    Assert.AreEqual('Ursache', string.Join(',', mTable.SelectedRow.EndFields), 'Felder beim Beenden (#2123)');
    Assert.IsTrue(mTable.NameTaken('github'));
    Assert.IsFalse(mTable.NameTaken('Lager'));
    Assert.AreEqual('Firma', mTable.Rename('Lager'));
    Assert.AreEqual('Lager', mTable.Items[0].Name);
    Assert.IsTrue(mTable.SetProvider(1));
    Assert.AreEqual('github', mTable.Items[0].Provider);
    Assert.IsFalse(mTable.SetProvider(5));
  finally
    mTable.Free;
  end;
end;

procedure TAtlasTrackerSettingsTablesTests.ConnectionsCheckRunsOncePerServer;
var
  mTable: TAtlasTrackerConnectionTable;
  mConnection: TAtlasTrackerConnection;
begin
  mTable := TAtlasTrackerConnectionTable.Create;
  try
    mTable.Load(cTwoConnections);
    Assert.IsTrue(mTable.StartCheck(mConnection));
    Assert.AreEqual('Firma', mConnection.Name);
    Assert.IsTrue(mTable.Checking(mConnection));
    Assert.IsFalse(mTable.StartCheck(mConnection), 'läuft schon');
    mTable.CheckDone(mConnection, 'de');
    Assert.IsFalse(mTable.Checking(mConnection));
    Assert.AreEqual('de', mTable.Items[0].Language);
    Assert.AreEqual('', mTable.Items[1].Language);
  finally
    mTable.Free;
  end;
end;

procedure TAtlasTrackerSettingsTablesTests.ConnectionsValuesConnection;
var
  mTable: TAtlasTrackerConnectionTable;
  mConnection: TAtlasTrackerConnection;
begin
  mTable := TAtlasTrackerConnectionTable.Create;
  try
    Assert.IsFalse(mTable.ValuesConnection(mConnection));
    mTable.Load(cTwoConnections);
    mTable.Add('Neu');
    // Gewählte Zeile ohne Adresse: die erste mit Server.
    Assert.IsTrue(mTable.ValuesConnection(mConnection));
    Assert.AreEqual('Firma', mConnection.Name);
    mTable.Select(1);
    Assert.IsTrue(mTable.ValuesConnection(mConnection));
    Assert.AreEqual('GitHub', mConnection.Name);
  finally
    mTable.Free;
  end;
end;

procedure TAtlasTrackerSettingsTablesTests.ProjectsSourceNoteAndAdd;
var
  mTable: TAtlasTrackerProjectTable;
  mContext: TAtlasTrackerProjectContext;
begin
  mTable := TAtlasTrackerProjectTable.Create;
  try
    mTable.Load('[{"match": "C:\\Src\\Kasse.dproj", "connection": "Firma", "project": "KASSE"}]');
    Assert.AreEqual<TAtlasTrackerProjectNote>(TAtlasTrackerProjectNote.NoConnection, mTable.NoteOf(mTable.SelectedRow));
    mTable.SetChoices(TArray<string>.Create('Lager'));
    Assert.AreEqual<TAtlasTrackerProjectNote>(TAtlasTrackerProjectNote.ConnectionMissing,
      mTable.NoteOf(mTable.SelectedRow));
    mTable.SetChoices(TArray<string>.Create('Lager', 'Firma'));
    Assert.AreEqual<TAtlasTrackerProjectNote>(TAtlasTrackerProjectNote.None, mTable.NoteOf(mTable.SelectedRow));
    Assert.AreEqual(1, mTable.ChoiceOf('firma'));
    Assert.AreEqual<TAtlasTrackerProjectSource>(TAtlasTrackerProjectSource.Personal,
      mTable.SourceOf(mTable.SelectedRow));
    mContext := TAtlasTrackerProjectContext.Empty;
    mContext.ProjectFile := 'C:\Src\Kasse.dproj';
    mContext.Team := TArray<TAtlasTrackerProjectMapping>.Create(
      TAtlasTrackerProjectMapping.FromTeamFile('C:\Src\Kasse.dproj', 'Atlas', 'KASSE'));
    mTable.SetContext(mContext);
    Assert.AreEqual<TAtlasTrackerProjectSource>(TAtlasTrackerProjectSource.Covered, mTable.SourceOf(mTable.Items[0]));
    Assert.AreEqual<TAtlasTrackerProjectNote>(TAtlasTrackerProjectNote.Covered, mTable.NoteOf(mTable.Items[0]));
    Assert.AreEqual<TAtlasTrackerProjectSource>(TAtlasTrackerProjectSource.Team, mTable.SourceOf(mTable.Rows[1]));
    Assert.AreEqual<TAtlasTrackerProjectNote>(TAtlasTrackerProjectNote.ReadOnly, mTable.NoteOf(mTable.Rows[1]));
    Assert.AreEqual('C:\Src\Kasse.dproj', mTable.CurrentMatch);
    // Hinzufügen: vorhandene Zeile wählen, neue mit der ersten Verbindung.
    Assert.IsFalse(mTable.Add(' '));
    Assert.IsTrue(mTable.Add('C:\Src\Lager'));
    Assert.AreEqual(1, mTable.Selected);
    Assert.AreEqual('Lager', mTable.SelectedRow.Connection);
    Assert.IsTrue(mTable.Add('C:\Src\Kasse.dproj'));
    Assert.AreEqual(0, mTable.Selected);
  finally
    mTable.Free;
  end;
end;

procedure TAtlasTrackerSettingsTablesTests.ProjectsMatchAndRename;
var
  mTable: TAtlasTrackerProjectTable;
begin
  mTable := TAtlasTrackerProjectTable.Create;
  try
    mTable.SetChoices(TArray<string>.Create('Firma'));
    mTable.Add('C:\A.dproj');
    mTable.Add('C:\B.dproj');
    Assert.IsFalse(mTable.SetMatch('C:\A.dproj'), 'Pfad hat schon eine Zeile');
    Assert.IsTrue(mTable.SetMatch('C:\C.dproj'));
    mTable.SetProject('KASSE');
    Assert.IsFalse(mTable.SetConnection(3));
    Assert.IsTrue(mTable.SetConnection(0));
    mTable.RenameConnection('Firma', 'Lager');
    Assert.AreEqual('Lager', mTable.Items[0].Connection);
    Assert.AreEqual('Lager', mTable.Items[1].Connection);
    Assert.AreEqual('KASSE', mTable.Items[1].Project);
    mTable.Remove;
    Assert.AreEqual(0, mTable.Selected);
    Assert.AreEqual(1, Integer(Length(TAtlasTrackerProjects.Read(mTable.ToJson))));
  finally
    mTable.Free;
  end;
end;

procedure TAtlasTrackerSettingsTablesTests.ProjectsPaths;
var
  mTable: TAtlasTrackerProjectTable;
  mRows: TArray<TAtlasTrackerProjectMapping>;
begin
  mTable := TAtlasTrackerProjectTable.Create;
  try
    mTable.SetChoices(TArray<string>.Create('Firma'));
    mTable.Add('C:\Kasse\Kasse.groupproj');
    Assert.IsTrue(mTable.SetConnection(0));
    mTable.SetProject('KASSE');
    mTable.SetPaths(TArray<string>.Create('D:\SVN\Kasse\trunk', 'D:\SVN\Basis\trunk'));
    Assert.AreEqual(2, Integer(Length(mTable.SelectedRow.Paths)));
    mRows := TAtlasTrackerProjects.Read(mTable.ToJson);
    Assert.AreEqual(1, Integer(Length(mRows)));
    Assert.AreEqual('D:\SVN\Kasse\trunk', mRows[0].MainFolder);
    mTable.SetPaths(nil);
    Assert.AreEqual('C:\Kasse', TAtlasTrackerProjects.Read(mTable.ToJson)[0].MainFolder);
    // Sichtbarkeit neuer Kommentare (#2436).
    mTable.SetCommentVisibility(' Nur Entwicklung ');
    Assert.AreEqual('Nur Entwicklung', TAtlasTrackerProjects.Read(mTable.ToJson)[0].CommentVisibility);
    mTable.SetVersionField('Beheben in');
    Assert.AreEqual('Beheben in', mTable.SelectedRow.VersionField);
    Assert.AreEqual('Beheben in', TAtlasTrackerProjects.Read(mTable.ToJson)[0].VersionField);
    mTable.Remove;
    mTable.SetVersionField('ohne Zeile');
    Assert.AreEqual('', mTable.SelectedRow.VersionField);
  finally
    mTable.Free;
  end;
  mRows := nil;
end;

procedure TAtlasTrackerSettingsTablesTests.QueriesChoicesNamesAndAdd;
var
  mTable: TAtlasTrackerQueryTable;
begin
  mTable := TAtlasTrackerQueryTable.Create;
  try
    mTable.SetChoices(TArray<string>.Create('Firma', 'GitHub'));
    mTable.Add('Neu');
    mTable.Add('Neu');
    Assert.AreEqual('Neu 2', mTable.SelectedRow.Name);
    Assert.AreEqual<TAtlasTrackerQueryNote>(TAtlasTrackerQueryNote.Empty, mTable.NoteOf(mTable.SelectedRow));
    Assert.AreEqual(0, Integer(Length(TAtlasTrackerQueries.Read(mTable.ToJson))), 'ohne Abfrage nicht gespeichert');
    mTable.SetQuery('#Unresolved');
    Assert.IsFalse(mTable.SetName('Neu'), 'Name vergeben');
    Assert.IsFalse(mTable.SetName(''));
    Assert.IsTrue(mTable.SetName('Offen'));
    Assert.AreEqual(0, mTable.ChoiceOf(''));
    Assert.AreEqual(2, mTable.ChoiceOf('github'));
    Assert.AreEqual(-1, mTable.ChoiceOf('Lager'));
    Assert.IsTrue(mTable.SetConnection(2));
    Assert.AreEqual('GitHub', mTable.SelectedRow.Connection);
    Assert.IsTrue(mTable.SetConnection(0));
    Assert.AreEqual('', mTable.SelectedRow.Connection);
    Assert.IsFalse(mTable.SetConnection(3));
    mTable.SetProject('ATL');
    Assert.AreEqual(1, Integer(Length(mTable.Taken)));
    Assert.AreEqual('Neu', mTable.Taken[0]);
    mTable.Replace(TAtlasTrackerQuery.Create('Offen', 'state: Open', 'Lager', ''));
    Assert.AreEqual<TAtlasTrackerQueryNote>(TAtlasTrackerQueryNote.ConnectionMissing,
      mTable.NoteOf(mTable.SelectedRow));
    mTable.RenameConnection('Lager', 'Firma');
    Assert.AreEqual<TAtlasTrackerQueryNote>(TAtlasTrackerQueryNote.None, mTable.NoteOf(mTable.SelectedRow));
    Assert.AreEqual(1, Integer(Length(TAtlasTrackerQueries.Read(mTable.ToJson))));
    mTable.Remove;
    Assert.AreEqual(0, mTable.Selected);
  finally
    mTable.Free;
  end;
end;

procedure TAtlasTrackerSettingsTablesTests.SnippetsEditAndLimit;
var
  mTable: TAtlasTrackerSnippetTable;
  mIndex: Integer;
  mLine: string;
begin
  mTable := TAtlasTrackerSnippetTable.Create;
  try
    mTable.Defaults;
    Assert.AreEqual(0, mTable.Selected);
    Assert.IsTrue(Length(mTable.Items) > 0);
    mTable.SetName('Gruß');
    mTable.SetText('Hallo'#13#10'Welt');
    Assert.AreEqual('Gruß', mTable.Items[0].Name);
    Assert.AreEqual('Hallo'#10'Welt', mTable.Items[0].Text);
    mLine := mTable.Line(mTable.Items[0].Text);
    Assert.IsFalse(mLine.Contains(#10), mLine);
    Assert.IsTrue(mLine.StartsWith('Hallo ') and mLine.EndsWith(' Welt'), mLine);
    mTable.Load('[]');
    Assert.AreEqual(-1, mTable.Selected);
    for mIndex := 1 to TAtlasCommentSnippets.cMaxSnippets do
    begin
      mTable.Add('B' + IntToStr(mIndex));
    end;
    Assert.IsFalse(mTable.CanAdd);
    mTable.Add('Zu viel');
    Assert.AreEqual(TAtlasCommentSnippets.cMaxSnippets, Integer(Length(mTable.Items)));
    mTable.Remove;
    Assert.IsTrue(mTable.CanAdd);
    Assert.AreEqual(TAtlasCommentSnippets.cMaxSnippets - 2, mTable.Selected);
  finally
    mTable.Free;
  end;
end;

procedure TAtlasTrackerSettingsTablesTests.SnippetsDefaultsInLanguage;
var
  mTable: TAtlasTrackerSnippetTable;
begin
  mTable := TAtlasTrackerSnippetTable.Create;
  try
    mTable.English := True;
    mTable.Load(TAtlasCommentSnippets.DefaultJson(False));
    Assert.AreEqual('Please check with the current build', mTable.Items[0].Name);
    mTable.Load('[{"name": "Gruß", "text": "Hallo"}]');
    mTable.Defaults;
    Assert.AreEqual('Fixed in {commit}', mTable.Items[1].Name);
    mTable.English := False;
    mTable.Load(mTable.ToJson);
    Assert.AreEqual('Behoben in {commit}', mTable.Items[1].Name);
  finally
    mTable.Free;
  end;
end;

procedure TAtlasTrackerSettingsTablesTests.TablesLoadSaveAndRename;
var
  mTables: IAtlasTrackerSettingsTables;
  mValues: IAtlasSettingsValues;
begin
  mValues := TFakeSettingsValues.Create;
  mValues.WriteString(TAtlasTrackerSettingsKeys.cConnectionsKey, cTwoConnections);
  mValues.WriteString(TAtlasTrackerSettingsKeys.cProjectsKey,
    '[{"match": "C:\\A.dproj", "connection": "Firma", "project": "KASSE"}]');
  mValues.WriteString(TAtlasTrackerSettingsKeys.cQueriesKey,
    '[{"name": "Offen", "query": "#Unresolved", "connection": "Firma"}]');
  mValues.WriteString(TAtlasTrackerSettingsKeys.cSnippetsKey, '[{"name": "Gruß", "text": "Hallo"}]');
  mTables := TAtlasTrackerSettingsTables.Create;
  try
    mTables.Load(
      function(const AKey: string): string
      begin
        Result := mValues.ReadString(AKey);
      end);
    Assert.AreEqual(2, Integer(Length(mTables.Projects.Choices)));
    Assert.AreEqual(2, Integer(Length(mTables.Queries.Choices)));
    Assert.AreEqual(1, Integer(Length(mTables.Snippets.Items)));
    mTables.Connections.Rename('Lager');
    mTables.ConnectionRenamed('Firma', 'Lager');
    Assert.AreEqual('Lager', mTables.Projects.Items[0].Connection);
    Assert.AreEqual('Lager', mTables.Queries.Items[0].Connection);
    Assert.AreEqual('Lager', mTables.Projects.Choices[0]);
    mTables.Save(
      procedure(const AKey, AValue: string)
      begin
        mValues.WriteString(AKey, AValue);
      end);
    Assert.IsTrue(mValues.ReadString(TAtlasTrackerSettingsKeys.cProjectsKey).Contains('Lager'));
    Assert.IsTrue(mValues.ReadString(TAtlasTrackerSettingsKeys.cQueriesKey).Contains('Lager'));
    Assert.IsTrue(mValues.ReadString(TAtlasTrackerSettingsKeys.cConnectionsKey).Contains('Lager'));
  finally
    mTables := nil;
  end;
end;

/// <summary>Kacheln „a“ über die Verbindung AFirst und „b“ über ASecond, dazu eine Notiz.</summary>
function TilesJson(const AFirst, ASecond: string): string;
var
  mTiles: TArray<TAtlasOwnTile>;
begin
  mTiles := TAtlasOwnTiles.Read('[{"id": "a", "title": "A", "type": "query", "query": "Offen", "connection": "' +
    AFirst + '"}, {"id": "b", "title": "B", "type": "query", "query": "Bugs", "connection": "' + ASecond +
    '"}, {"id": "n", "title": "N", "type": "note", "text": "Text"}]', TAtlasOwnTileSource.Personal);
  Result := TAtlasOwnTiles.ToJson(mTiles);
end;

/// <summary>Tabellen mit den Verbindungen „Firma“ und „GitHub“ aus AValues.</summary>
function LoadedTables(const AValues: IAtlasSettingsValues): IAtlasTrackerSettingsTables;
var
  mValues: IAtlasSettingsValues;
begin
  mValues := AValues;
  mValues.WriteString(TAtlasTrackerSettingsKeys.cConnectionsKey, cTwoConnections);
  Result := TAtlasTrackerSettingsTables.Create;
  Result.Load(
    function(const AKey: string): string
    begin
      Result := mValues.ReadString(AKey);
    end);
end;

/// <summary>Kacheln von ATables in AValues speichern.</summary>
procedure SaveTiles(const ATables: IAtlasTrackerSettingsTables; const AValues: IAtlasSettingsValues);
var
  mValues: IAtlasSettingsValues;
begin
  mValues := AValues;
  ATables.SaveTiles(
    function(const AKey: string): string
    begin
      Result := mValues.ReadString(AKey);
    end,
    procedure(const AKey, AValue: string)
    begin
      mValues.WriteString(AKey, AValue);
    end);
end;

procedure TAtlasTrackerSettingsTablesTests.RenameReachesOwnTiles;
var
  mTables: IAtlasTrackerSettingsTables;
  mValues: IAtlasSettingsValues;
begin
  mValues := TFakeSettingsValues.Create;
  mValues.WriteString(TAtlasTrackerSettingsKeys.cTilesKey, TilesJson('firma', 'GitHub'));
  mTables := LoadedTables(mValues);
  try
    mTables.ConnectionRenamed('Firma', 'Lager');
    SaveTiles(mTables, mValues);
    Assert.AreEqual(TilesJson('Lager', 'GitHub'), mValues.ReadString(TAtlasTrackerSettingsKeys.cTilesKey));
    // „Übernehmen“ und danach OK: Der zweite Durchgang ändert nichts mehr.
    SaveTiles(mTables, mValues);
    Assert.AreEqual(TilesJson('Lager', 'GitHub'), mValues.ReadString(TAtlasTrackerSettingsKeys.cTilesKey));
  finally
    mTables := nil;
  end;
end;

procedure TAtlasTrackerSettingsTablesTests.RenameInStepsAndSwapped;
var
  mTables: IAtlasTrackerSettingsTables;
  mValues: IAtlasSettingsValues;
begin
  mValues := TFakeSettingsValues.Create;
  mValues.WriteString(TAtlasTrackerSettingsKeys.cTilesKey, TilesJson('Firma', 'GitHub'));
  mTables := LoadedTables(mValues);
  try
    mTables.ConnectionRenamed('Firma', 'Firm');
    mTables.ConnectionRenamed('Firm', 'X');
    mTables.ConnectionRenamed('GitHub', 'Firma');
    mTables.ConnectionRenamed('X', 'GitHub');
    SaveTiles(mTables, mValues);
    Assert.AreEqual(TilesJson('GitHub', 'Firma'), mValues.ReadString(TAtlasTrackerSettingsKeys.cTilesKey));
  finally
    mTables := nil;
  end;
end;

procedure TAtlasTrackerSettingsTablesTests.OwnTilesStayAsTheyAre;
const
  cForeign = '[ {"id":"neu","type":"chart"}, {"id":"b","type":"query","query":"Bugs","connection":"GitHub"} ]';
var
  mTables: IAtlasTrackerSettingsTables;
  mValues: IAtlasSettingsValues;
begin
  mValues := TFakeSettingsValues.Create;
  mValues.WriteString(TAtlasTrackerSettingsKeys.cTilesKey, cForeign);
  mTables := LoadedTables(mValues);
  try
    SaveTiles(mTables, mValues);
    Assert.AreEqual(cForeign, mValues.ReadString(TAtlasTrackerSettingsKeys.cTilesKey));
    // Umbenannt und wieder zurück bzw. eine Verbindung ohne Kachel.
    mTables.ConnectionRenamed('GitHub', 'Git');
    mTables.ConnectionRenamed('Git', 'GitHub');
    mTables.ConnectionRenamed('Firma', 'Lager');
    SaveTiles(mTables, mValues);
    Assert.AreEqual(cForeign, mValues.ReadString(TAtlasTrackerSettingsKeys.cTilesKey));
  finally
    mTables := nil;
  end;
end;

procedure TAtlasTrackerSettingsTablesTests.RenameChangesOnlyTheConnection;
const
  cForeign = '[{"id":"neu","type":"chart","connection":"Firma"},{"id":"b","type":"query","query":"Bugs",' +
    '"connection":"Firma","color":"red"},{"id":"l","title":"L","type":"links","links":[' +
    '{"caption":"W","url":"wiki.example.com"}]}]';
  cBroken = '[{"id":"b","type":"query","query":"Bugs","connection":"Firma"';
var
  mTables: IAtlasTrackerSettingsTables;
  mValues: IAtlasSettingsValues;
begin
  mValues := TFakeSettingsValues.Create;
  mValues.WriteString(TAtlasTrackerSettingsKeys.cTilesKey, cForeign);
  mTables := LoadedTables(mValues);
  try
    mTables.ConnectionRenamed('Firma', 'Lager');
    SaveTiles(mTables, mValues);
    Assert.AreEqual(cForeign.Replace('"Firma","color"', '"Lager","color"'),
      mValues.ReadString(TAtlasTrackerSettingsKeys.cTilesKey));
    mValues.WriteString(TAtlasTrackerSettingsKeys.cTilesKey, cBroken);
    SaveTiles(mTables, mValues);
    Assert.AreEqual(cBroken, mValues.ReadString(TAtlasTrackerSettingsKeys.cTilesKey), 'kein JSON');
  finally
    mTables := nil;
  end;
end;

procedure TAtlasTrackerSettingsTablesTests.RenameTakesTilesAtSave;
var
  mTables: IAtlasTrackerSettingsTables;
  mValues: IAtlasSettingsValues;
begin
  mValues := TFakeSettingsValues.Create;
  mValues.WriteString(TAtlasTrackerSettingsKeys.cTilesKey, TilesJson('Firma', 'Firma'));
  mTables := LoadedTables(mValues);
  try
    mTables.ConnectionRenamed('Firma', 'Lager');
    mValues.WriteString(TAtlasTrackerSettingsKeys.cTilesKey, TilesJson('Firma', 'GitHub'));
    SaveTiles(mTables, mValues);
    Assert.AreEqual(TilesJson('Lager', 'GitHub'), mValues.ReadString(TAtlasTrackerSettingsKeys.cTilesKey));
    // Neu geladen: Die alten Umbenennungen gelten nicht mehr.
    mTables.Load(
      function(const AKey: string): string
      begin
        Result := '';
      end);
    mValues.WriteString(TAtlasTrackerSettingsKeys.cTilesKey, TilesJson('Firma', 'GitHub'));
    SaveTiles(mTables, mValues);
    Assert.AreEqual(TilesJson('Firma', 'GitHub'), mValues.ReadString(TAtlasTrackerSettingsKeys.cTilesKey));
  finally
    mTables := nil;
  end;
end;

procedure TAtlasTrackerSettingsTablesTests.RenamedQueryReachesOwnTiles;
const
  cTile = '{"id":"%s","type":"query","query":"%s"%s}';
var
  mTables: IAtlasTrackerSettingsTables;
  mValues: IAtlasSettingsValues;

  /// <summary>Kacheln: benannte Abfrage ohne Titel, eine mit Titel, eine gespeicherte Suche gleichen Namens.</summary>
  function Tiles(const AFirst, ASecond: string): string;
  begin
    Result := '[' + Format(cTile, ['a', AFirst, '']) + ',' + Format(cTile, ['b', ASecond, ',"title":"Meine"']) + ',' +
      Format(cTile, ['c', 'Offen', ',"saved":"9-1"']) + ']';
  end;

begin
  mValues := TFakeSettingsValues.Create;
  mValues.WriteString(TAtlasTrackerSettingsKeys.cQueriesKey,
    '[{"name":"Alt","query":"a"},{"name":"Offen","query":"o"},{"name":"Bugs","query":"b"}]');
  mValues.WriteString(TAtlasTrackerSettingsKeys.cTilesKey, Tiles('offen', 'Bugs'));
  mTables := LoadedTables(mValues);
  try
    // Davor entfernt und dahinter hinzugefügt: Die Zeilen verschieben sich.
    mTables.Queries.Select(0);
    mTables.Queries.Remove;
    mTables.Queries.Add('Neu');
    mTables.Queries.Select(0);
    Assert.IsTrue(mTables.Queries.SetName('Of'));
    Assert.IsTrue(mTables.Queries.SetName('Bugs 2'));
    mTables.Queries.Select(1);
    // Der Dialog „Abfrage bearbeiten“ ersetzt die ganze Zeile.
    mTables.Queries.Replace(TAtlasTrackerQuery.Create('Offen', 'b', '', ''));
    SaveTiles(mTables, mValues);
    Assert.AreEqual(Tiles('Bugs 2', 'Offen'), mValues.ReadString(TAtlasTrackerSettingsKeys.cTilesKey));
  finally
    mTables := nil;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerSettingsTablesTests);

end.
