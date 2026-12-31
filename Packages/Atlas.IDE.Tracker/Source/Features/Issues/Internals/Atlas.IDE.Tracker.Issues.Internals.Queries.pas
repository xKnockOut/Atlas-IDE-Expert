/// <summary>Benannte Abfragen für „Meine Issues“ ohne VCL: Name, Abfrage, Verbindung und Tracker-Projekt.</summary>
/// <remarks>
/// Benannte Abfragen für „Meine Issues“ (#1262), ohne VCL und Open Tools API.
/// - TAtlasTrackerQuery (Contract.MyIssues): Name, Abfrage in der Syntax des Trackers (ohne
///   "project: …", das setzt der Anbieter davor), optional Verbindung (Name aus
///   issues.connections, #1260) und Tracker-Projekt. Persönlich in
///   %APPDATA%\Atlas\settings.json unter issues.queries
///   (TAtlasTrackerIssuesValues.IssuesQueries, JSON-Text).
/// - Available: die Abfragen, die zum Tracker eines Projekts passen. Ohne
///   Verbindung gilt eine Abfrage überall; mit Verbindung nur, wo diese
///   Verbindung gilt (gleicher Name oder gleicher Anbieter und Server, damit
///   auch der Tracker aus der .atlas passt); mit Projekt nur für dieses
///   Tracker-Projekt. Passt keine, gilt die Vorgabe des Anbieters
///   („Mir zugewiesen“, Abfrage leer = IAtlasTrackerProvider.DefaultQuery).
/// - WithSaved: dahinter die im Tracker gespeicherten Suchen (#2439), nur
///   lesend; TakeOver macht aus einer davon eine eigene Abfrage.
/// - Choose: die gewählte Abfrage je Projekt (gemerkt in der
///   Projekt-Zusammenfassung, über TAtlasTrackerQuery.Key); ohne Klappliste
///   (issues.queryPicker aus) oder wenn es die gewählte nicht mehr gibt, die
///   erste passende.
/// Die Übernahme des früheren issues.query als „Standard“ liegt bei den
/// Einstellungen (Atlas.Plugin.Settings.QueryMigration).
/// Ohne Netz, ohne Dateizugriff.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.Queries;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Connections;

type
  /// <summary>Wofür eine übernommene Abfrage gilt.</summary>
  TAtlasQueryScope = record
    /// <summary>Name der persönlichen Verbindung; '' ohne.</summary>
    Connection: string;
    /// <summary>Tracker-Projekt; nur ohne Verbindung gesetzt.</summary>
    Project: string;
    /// <summary>Geltung für ATarget: seine Verbindung AConnectionName, sonst eine persönliche mit demselben Server.
    /// Kommt der Tracker aus der .atlas und gibt es keine solche, gilt das Tracker-Projekt; dort ist AConnectionName
    /// nur der Name der Projektdatei.</summary>
    class function ForTarget(const ATarget: TAtlasTrackerTarget; const AConnectionName: string;
      const AConnections: TArray<TAtlasTrackerConnection>): TAtlasQueryScope; static;
    /// <summary>Gilt AQuery genau hierfür?</summary>
    function Covers(const AQuery: TAtlasTrackerQuery): Boolean;
  end;

  TAtlasTrackerQueries = class
  public
    /// <summary>Zeilen aus issues.queries; ohne Name oder Abfrage und doppelte Namen fallen weg.</summary>
    class function Read(const AJson: string): TArray<TAtlasTrackerQuery>; static;
    /// <summary>JSON-Text für issues.queries; Vorgaben (Builtin) und gespeicherte Suchen des Trackers fallen weg.
    /// </summary>
    class function ToJson(const AItems: TArray<TAtlasTrackerQuery>): string; static;
    /// <summary>Index der Abfrage mit dem Namen AName (ohne Groß- und Kleinschreibung); -1 ohne.</summary>
    class function IndexOfName(const AItems: TArray<TAtlasTrackerQuery>; const AName: string): Integer; static;
    /// <summary>Index der Abfrage mit der Kennung AKey (TAtlasTrackerQuery.Key, ohne Groß- und Kleinschreibung); -1
    /// ohne.</summary>
    class function IndexOfKey(const AItems: TArray<TAtlasTrackerQuery>; const AKey: string): Integer; static;
    /// <summary>Gilt AQuery für ATarget mit der Verbindung AConnectionName ('' bei .atlas ohne Namen)?</summary>
    class function Applies(const AQuery: TAtlasTrackerQuery; const ATarget: TAtlasTrackerTarget;
      const AConnectionName: string; const AConnections: TArray<TAtlasTrackerConnection>): Boolean; static;
    /// <summary>Passende Abfragen in ihrer Reihenfolge; ohne Treffer die Vorgabe ADefaultName; ohne Tracker leer.
    /// </summary>
    class function Available(const AItems: TArray<TAtlasTrackerQuery>; const ATarget: TAtlasTrackerTarget;
      const AConnectionName: string; const AConnections: TArray<TAtlasTrackerConnection>;
      const ADefaultName: string): TArray<TAtlasTrackerQuery>; static;
    /// <summary>AOwn und dahinter die bei ATarget gespeicherten Suchen ASaved; ohne AOwn (kein Tracker) leer.</summary>
    class function WithSaved(const AOwn: TArray<TAtlasTrackerQuery>; const ASaved: TArray<TAtlasSavedQuery>;
      const ATarget: TAtlasTrackerTarget): TArray<TAtlasTrackerQuery>; static;
    /// <summary>AItems, dazu die Vorgabe aus AAvailable (Builtin, „Mir zugewiesen“) als eigene Abfrage mit dem Text
    /// ASentText: Die erste übernommene Suche verdrängte sie sonst. Ohne Vorgabe in AAvailable bleibt AItems.
    /// </summary>
    class function KeepBuiltin(const AItems, AAvailable: TArray<TAtlasTrackerQuery>; const AScope: TAtlasQueryScope;
      const ASentText: string): TArray<TAtlasTrackerQuery>; static;
    /// <summary>AItems mit der gespeicherten Suche ASaved als eigener Abfrage mit der Geltung AScope (AAdded);
    /// ein vergebener Name bekommt eine Zahl. Gibt es dieselbe Abfrage dort schon, bleibt AItems und AAdded ist
    /// die vorhandene.</summary>
    class function TakeOver(const AItems: TArray<TAtlasTrackerQuery>; const ASaved: TAtlasTrackerQuery;
      const AScope: TAtlasQueryScope; out AAdded: TAtlasTrackerQuery): TArray<TAtlasTrackerQuery>; static;
    /// <summary>Index der gewählten Abfrage ASelected (Key) in AAvailable; ohne Klappliste (APicker False) oder ohne
    /// Treffer 0; -1 bei leerer Liste.</summary>
    class function Choose(const AAvailable: TArray<TAtlasTrackerQuery>; const ASelected: string;
      APicker: Boolean): Integer; static;
    /// <summary>Tracker, bei dem zu AQuery gefragt wird: der ihrer Verbindung, ohne Angabe der ersten in
    /// AConnections; False ohne passende Verbindung.</summary>
    class function TargetOf(const AConnections: TArray<TAtlasTrackerConnection>; const AQuery: TAtlasTrackerQuery;
      out ATarget: TAtlasTrackerTarget): Boolean; static;
    /// <summary>Verbindung AOld heißt jetzt ANew: Zeilen mit AOld nachziehen.</summary>
    class procedure RenameConnection(var AItems: TArray<TAtlasTrackerQuery>; const AOld, ANew: string); static;
  end;

implementation

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Internals.Connections;

/// <summary>Zeigt AConnection auf Anbieter und Server von ATarget?</summary>
function SameServer(const AConnection: TAtlasTrackerConnection; const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := SameText(AConnection.Provider, ATarget.Provider) and (AConnection.Target.Server <> '') and
    SameText(AConnection.Target.Server, ATarget.Server);
end;

{ TAtlasQueryScope }

class function TAtlasQueryScope.ForTarget(const ATarget: TAtlasTrackerTarget; const AConnectionName: string;
  const AConnections: TArray<TAtlasTrackerConnection>): TAtlasQueryScope;
var
  mConnection: TAtlasTrackerConnection;
begin
  Result.Connection := '';
  Result.Project := '';
  for mConnection in AConnections do
  begin
    if SameServer(mConnection, ATarget) and
      ((Result.Connection = '') or SameText(mConnection.Name, AConnectionName)) then
    begin
      Result.Connection := mConnection.Name;
    end;
  end;
  if Result.Connection = '' then
  begin
    Result.Project := ATarget.Project;
  end;
  if (Result.Connection = '') and (Result.Project = '') then
  begin
    // Ohne beides gälte sie überall, auch bei Trackern mit anderer Suchsprache.
    Result.Connection := AConnectionName;
  end;
end;

function TAtlasQueryScope.Covers(const AQuery: TAtlasTrackerQuery): Boolean;
begin
  Result := SameText(AQuery.Connection, Connection) and SameText(AQuery.Project, Project);
end;

{ TAtlasTrackerQueries }

class function TAtlasTrackerQueries.Read(const AJson: string): TArray<TAtlasTrackerQuery>;
var
  mRoot: TJSONValue;
  mItem: TJSONValue;
  mQuery: TAtlasTrackerQuery;
begin
  Result := nil;
  if Trim(AJson) = '' then
  begin
    Exit;
  end;
  mRoot := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mRoot is TJSONArray) then
    begin
      Exit;
    end;
    for mItem in TJSONArray(mRoot) do
    begin
      if not (mItem is TJSONObject) then
      begin
        Continue;
      end;
      mQuery := TAtlasTrackerQuery.Create(TJsonRead.Text(TJSONObject(mItem), 'name'),
        TJsonRead.Text(TJSONObject(mItem), 'query'), TJsonRead.Text(TJSONObject(mItem), 'connection'),
        TJsonRead.Text(TJSONObject(mItem), 'project'));
      if (mQuery.Name = '') or (mQuery.Query = '') or (IndexOfName(Result, mQuery.Name) >= 0) then
      begin
        Continue;
      end;
      Result := Result + [mQuery];
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasTrackerQueries.ToJson(const AItems: TArray<TAtlasTrackerQuery>): string;
var
  mItem: TAtlasTrackerQuery;
  mParts: TArray<string>;
  mPart: string;
begin
  mParts := nil;
  for mItem in AItems do
  begin
    if mItem.Builtin or mItem.IsSaved then
    begin
      Continue;
    end;
    mPart := '{"name": ' + TJsonText.Quote(mItem.Name) + ', "query": ' + TJsonText.Quote(mItem.Query);
    if mItem.Connection <> '' then
    begin
      mPart := mPart + ', "connection": ' + TJsonText.Quote(mItem.Connection);
    end;
    if mItem.Project <> '' then
    begin
      mPart := mPart + ', "project": ' + TJsonText.Quote(mItem.Project);
    end;
    mParts := mParts + [mPart + '}'];
  end;
  Result := '[' + string.Join(', ', mParts) + ']';
end;

class function TAtlasTrackerQueries.IndexOfName(const AItems: TArray<TAtlasTrackerQuery>;
  const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(AItems) do
  begin
    if SameText(AItems[mIndex].Name, Trim(AName)) then
    begin
      Exit(mIndex);
    end;
  end;
end;

class function TAtlasTrackerQueries.IndexOfKey(const AItems: TArray<TAtlasTrackerQuery>;
  const AKey: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(AItems) do
  begin
    if SameText(AItems[mIndex].Key, Trim(AKey)) then
    begin
      Exit(mIndex);
    end;
  end;
end;

class function TAtlasTrackerQueries.Applies(const AQuery: TAtlasTrackerQuery; const ATarget: TAtlasTrackerTarget;
  const AConnectionName: string; const AConnections: TArray<TAtlasTrackerConnection>): Boolean;
var
  mIndex: Integer;
begin
  if not ATarget.Configured then
  begin
    Exit(False);
  end;
  if (AQuery.Project <> '') and not SameText(AQuery.Project, ATarget.Project) then
  begin
    Exit(False);
  end;
  if (AQuery.Connection = '') or SameText(AQuery.Connection, AConnectionName) then
  begin
    Exit(True);
  end;
  // Andere oder keine benannte Verbindung (.atlas): passt, wenn die Verbindung der Abfrage auf denselben Server
  // desselben Anbieters zeigt.
  mIndex := TAtlasTrackerConnections.IndexOfName(AConnections, AQuery.Connection);
  Result := (mIndex >= 0) and SameServer(AConnections[mIndex], ATarget);
end;

class function TAtlasTrackerQueries.Available(const AItems: TArray<TAtlasTrackerQuery>;
  const ATarget: TAtlasTrackerTarget; const AConnectionName: string;
  const AConnections: TArray<TAtlasTrackerConnection>; const ADefaultName: string): TArray<TAtlasTrackerQuery>;
var
  mItem: TAtlasTrackerQuery;
begin
  Result := nil;
  if not ATarget.Configured then
  begin
    Exit;
  end;
  for mItem in AItems do
  begin
    if not mItem.Builtin and Applies(mItem, ATarget, AConnectionName, AConnections) then
    begin
      Result := Result + [mItem];
    end;
  end;
  if Length(Result) = 0 then
  begin
    Result := [TAtlasTrackerQuery.Fallback(ADefaultName)];
  end;
end;

class function TAtlasTrackerQueries.WithSaved(const AOwn: TArray<TAtlasTrackerQuery>;
  const ASaved: TArray<TAtlasSavedQuery>; const ATarget: TAtlasTrackerTarget): TArray<TAtlasTrackerQuery>;
var
  mSaved: TAtlasSavedQuery;
begin
  Result := Copy(AOwn);
  if Length(AOwn) = 0 then
  begin
    Exit;
  end;
  for mSaved in ASaved do
  begin
    Result := Result + [TAtlasTrackerQuery.FromSaved(mSaved, ATarget)];
  end;
end;

/// <summary>AName bzw. mit Zahl dahinter, sodass keine Abfrage in AItems so heißt.</summary>
function FreeName(const AItems: TArray<TAtlasTrackerQuery>; const AName: string): string;
var
  mNumber: Integer;
begin
  Result := AName;
  mNumber := 1;
  while TAtlasTrackerQueries.IndexOfName(AItems, Result) >= 0 do
  begin
    Inc(mNumber);
    Result := Format('%s (%d)', [AName, mNumber], TFormatSettings.Invariant);
  end;
end;

class function TAtlasTrackerQueries.KeepBuiltin(const AItems, AAvailable: TArray<TAtlasTrackerQuery>;
  const AScope: TAtlasQueryScope; const ASentText: string): TArray<TAtlasTrackerQuery>;
var
  mItem: TAtlasTrackerQuery;
begin
  Result := Copy(AItems);
  for mItem in AAvailable do
  begin
    if mItem.Builtin and (ASentText <> '') then
    begin
      Result := Result + [TAtlasTrackerQuery.Create(FreeName(Result, mItem.Name), ASentText, AScope.Connection,
        AScope.Project)];
    end;
  end;
end;

class function TAtlasTrackerQueries.TakeOver(const AItems: TArray<TAtlasTrackerQuery>;
  const ASaved: TAtlasTrackerQuery; const AScope: TAtlasQueryScope; out AAdded: TAtlasTrackerQuery):
  TArray<TAtlasTrackerQuery>;
var
  mItem: TAtlasTrackerQuery;
begin
  Result := Copy(AItems);
  for mItem in AItems do
  begin
    if (mItem.Query = ASaved.Query) and AScope.Covers(mItem) then
    begin
      AAdded := mItem;
      Exit;
    end;
  end;
  AAdded := TAtlasTrackerQuery.Create(FreeName(AItems, ASaved.Name), ASaved.Query, AScope.Connection,
    AScope.Project);
  Result := Result + [AAdded];
end;

class function TAtlasTrackerQueries.Choose(const AAvailable: TArray<TAtlasTrackerQuery>; const ASelected: string;
  APicker: Boolean): Integer;
begin
  if Length(AAvailable) = 0 then
  begin
    Exit(-1);
  end;
  Result := -1;
  if APicker and (Trim(ASelected) <> '') then
  begin
    Result := IndexOfKey(AAvailable, ASelected);
  end;
  if Result < 0 then
  begin
    Result := 0;
  end;
end;

class function TAtlasTrackerQueries.TargetOf(const AConnections: TArray<TAtlasTrackerConnection>;
  const AQuery: TAtlasTrackerQuery; out ATarget: TAtlasTrackerTarget): Boolean;
var
  mConnection: TAtlasTrackerConnection;
begin
  Result := False;
  for mConnection in AConnections do
  begin
    if (AQuery.Connection = '') or SameText(mConnection.Name, AQuery.Connection) then
    begin
      ATarget := TAtlasTrackerTarget.Create(mConnection.Provider, mConnection.Url, AQuery.Project, AQuery.Query);
      ATarget.Language := mConnection.Language;
      Exit(True);
    end;
  end;
end;

class procedure TAtlasTrackerQueries.RenameConnection(var AItems: TArray<TAtlasTrackerQuery>; const AOld,
  ANew: string);
var
  mIndex: Integer;
begin
  if AOld = '' then
  begin
    Exit;
  end;
  for mIndex := 0 to High(AItems) do
  begin
    if SameText(AItems[mIndex].Connection, AOld) then
    begin
      AItems[mIndex].Connection := ANew;
    end;
  end;
end;

end.
