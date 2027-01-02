/// <summary>Im Tracker gespeicherte Suchen je Verbindung (#2439), für „Meine Issues“ gemerkt.</summary>
/// <remarks>
/// Die Suchen gehören zum Benutzer der Verbindung, nicht zu einem Projekt;
/// deshalb eine Ablage je Anbieter und Server. savedqueries.json in
/// %LOCALAPPDATA%\Atlas\issues hält sie über den Neustart: Sonst gäbe es die
/// gewählte Suche beim ersten Zeichnen noch nicht, und „Meine Issues“ fragte
/// mit der ersten eigenen Abfrage.
/// Due sagt, wann neu zu laden ist: einmal je Sitzung, danach stündlich, nach
/// einem Fehler nach zehn Minuten; Expire („Tracker jetzt abfragen“) sofort.
/// Nur im Hauptthread, ohne Netz.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.SavedQueryBook;

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  /// <summary>Gemerkte Suchen aller Verbindungen.</summary>
  TAtlasSavedQueryBook = class
  public const
    /// <summary>Datei im Ordner der Ablage.</summary>
    cFileName = 'savedqueries.json';
    /// <summary>So lange gelten geladene Suchen.</summary>
    cRefreshMinutes = 60;
    /// <summary>So lange fragt nach einem Fehler niemand.</summary>
    cRetryMinutes = 10;
  private type
    /// <summary>Suchen einer Verbindung und wann sie neu zu laden sind.</summary>
    TShelf = record
      /// <summary>Suchen in der Reihenfolge des Anbieters.</summary>
      Queries: TArray<TAtlasSavedQuery>;
      /// <summary>Ab dann neu laden.</summary>
      Refresh: TAtlasDeadline;
    end;
  private
    /// <summary>Ordner der Datei.</summary>
    FFolder: string;
    /// <summary>Dateizugriff.</summary>
    FFiles: IAtlasTrackerFiles;
    /// <summary>Datei schon gelesen?</summary>
    FLoaded: Boolean;
    /// <summary>Kennung der Verbindung zu ihren Suchen.</summary>
    FShelves: TDictionary<string, TShelf>;
    /// <summary>Datei beim ersten Zugriff lesen; fehlt sie oder ist sie unlesbar, bleibt die Ablage leer.</summary>
    procedure EnsureLoaded;
    /// <summary>Alle Suchen schreiben; Fehler still, die Suchen lassen sich neu laden.</summary>
    procedure Store;
    /// <summary>Suchen der Verbindung AId; False ohne.</summary>
    function Find(const AId: string; out AShelf: TShelf): Boolean;
  public
    /// <summary>Ablage in AFolder; liest erst beim ersten Zugriff. AFiles: Dateizugriff.</summary>
    constructor Create(const AFolder: string; const AFiles: IAtlasTrackerFiles);
    /// <summary>Gibt die Ablage frei, ohne zu schreiben.</summary>
    destructor Destroy; override;
    /// <summary>Gemerkte Suchen der Verbindung von ATarget; leer ohne.</summary>
    function QueriesOf(const ATarget: TAtlasTrackerTarget): TArray<TAtlasSavedQuery>;
    /// <summary>Sind die Suchen dieser Verbindung neu zu laden? Ohne Tracker nie.</summary>
    function Due(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Geladene Suchen AQueries merken; True, wenn sich etwas geändert hat. Ohne AOwnerKnown sagen sie
    /// nicht, welche die eigenen sind: Dann gilt dafür der gemerkte Stand, und der nächste Versuch kommt schon nach
    /// cRetryMinutes.</summary>
    function Keep(const ATarget: TAtlasTrackerTarget; const AQueries: TArray<TAtlasSavedQuery>;
      AOwnerKnown: Boolean = True): Boolean;
    /// <summary>Laden misslungen: die gemerkten bleiben, der nächste Versuch wartet.</summary>
    procedure Failed(const ATarget: TAtlasTrackerTarget);
    /// <summary>Alle Verbindungen gleich neu laden.</summary>
    procedure Expire;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Internals.Files,
  Atlas.IDE.Tracker.Issues.Internals.Notify;

const
  /// <summary>Millisekunden je Minute.</summary>
  cMinuteMs = 60 * 1000;

/// <summary>Gleiche Suchen in gleicher Reihenfolge?</summary>
function SameQueries(const ALeft, ARight: TArray<TAtlasSavedQuery>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(ALeft) = Length(ARight);
  mIndex := 0;
  while Result and (mIndex < Length(ALeft)) do
  begin
    Result := (ALeft[mIndex].Id = ARight[mIndex].Id) and (ALeft[mIndex].Name = ARight[mIndex].Name) and
      (ALeft[mIndex].Query = ARight[mIndex].Query) and (ALeft[mIndex].Mine = ARight[mIndex].Mine) and
      (ALeft[mIndex].Owner = ARight[mIndex].Owner);
    Inc(mIndex);
  end;
end;

/// <summary>Kennt AKnown die Suche AId als eigene?</summary>
function IsMine(const AKnown: TArray<TAtlasSavedQuery>; const AId: string): Boolean;
var
  mQuery: TAtlasSavedQuery;
begin
  Result := False;
  for mQuery in AKnown do
  begin
    Result := Result or ((mQuery.Id = AId) and mQuery.Mine);
  end;
end;

/// <summary>AQueries, als eigene markiert, was AKnown als eigene kennt; diese stehen vorn, sonst bleibt die
/// Reihenfolge.</summary>
function WithKnownOwner(const AQueries, AKnown: TArray<TAtlasSavedQuery>): TArray<TAtlasSavedQuery>;
var
  mQuery: TAtlasSavedQuery;
  mOthers: TArray<TAtlasSavedQuery>;
begin
  Result := nil;
  mOthers := nil;
  for mQuery in AQueries do
  begin
    if IsMine(AKnown, mQuery.Id) then
    begin
      Result := Result + [mQuery];
      Result[High(Result)].Mine := True;
    end
    else
    begin
      mOthers := mOthers + [mQuery];
    end;
  end;
  Result := Result + mOthers;
end;

/// <summary>Suchen einer Verbindung als JSON-Liste.</summary>
function QueriesJson(const AQueries: TArray<TAtlasSavedQuery>): TJSONArray;
var
  mQuery: TAtlasSavedQuery;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mQuery in AQueries do
  begin
    mItem := TJSONObject.Create;
    TJsonBuild.AddText(mItem, 'id', mQuery.Id);
    TJsonBuild.AddText(mItem, 'name', mQuery.Name);
    TJsonBuild.AddText(mItem, 'query', mQuery.Query);
    TJsonBuild.AddText(mItem, 'owner', mQuery.Owner);
    TJsonBuild.AddFlag(mItem, 'mine', mQuery.Mine);
    Result.AddElement(mItem);
  end;
end;

/// <summary>Suchen aus der Liste AName von AConnections; ohne Kennung oder Suchtext entfallen sie.</summary>
function QueriesFrom(AConnections: TJSONObject; const AName: string): TArray<TAtlasSavedQuery>;
var
  mItem: TJSONObject;
  mQuery: TAtlasSavedQuery;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(AConnections, AName) do
  begin
    mQuery := TAtlasSavedQuery.Create(TJsonRead.Text(mItem, 'id'), TJsonRead.Text(mItem, 'name'),
      TJsonRead.Text(mItem, 'query'), TJsonRead.Text(mItem, 'owner'), TJsonRead.Flag(mItem, 'mine'));
    if (mQuery.Id <> '') and (mQuery.Name <> '') and (mQuery.Query <> '') then
    begin
      Result := Result + [mQuery];
    end;
  end;
end;

{ TAtlasSavedQueryBook }

constructor TAtlasSavedQueryBook.Create(const AFolder: string; const AFiles: IAtlasTrackerFiles);
begin
  inherited Create;
  FFiles := AFiles;
  FFolder := AFolder;
  FShelves := TDictionary<string, TShelf>.Create;
end;

destructor TAtlasSavedQueryBook.Destroy;
begin
  FShelves.Free;
  inherited;
end;

procedure TAtlasSavedQueryBook.EnsureLoaded;
var
  mText: string;
  mRoot, mConnections: TJSONObject;
  mIndex: Integer;
  mShelf: TShelf;
  mName: string;
begin
  if FLoaded then
  begin
    Exit;
  end;
  FLoaded := True;
  if not FFiles.ReadText(TAtlasTrackerFiles.Join(FFolder, cFileName), mText) then
  begin
    Exit;
  end;
  mRoot := TJsonRead.ParseObjectOrEmpty(mText);
  try
    mConnections := TJsonRead.Obj(mRoot, 'connections');
    if mConnections = nil then
    begin
      Exit;
    end;
    for mIndex := 0 to mConnections.Count - 1 do
    begin
      mName := mConnections.Pairs[mIndex].JsonString.Value;
      mShelf.Queries := QueriesFrom(mConnections, mName);
      mShelf.Refresh := TAtlasDeadline.Passed;
      FShelves.AddOrSetValue(mName, mShelf);
    end;
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasSavedQueryBook.Store;
var
  mRoot, mConnections: TJSONObject;
  mPair: TPair<string, TShelf>;
begin
  mRoot := TJSONObject.Create;
  mConnections := TJSONObject.Create;
  mRoot.AddPair('connections', mConnections);
  for mPair in FShelves do
  begin
    if Length(mPair.Value.Queries) > 0 then
    begin
      mConnections.AddPair(mPair.Key, QueriesJson(mPair.Value.Queries));
    end;
  end;
  FFiles.ReplaceText(TAtlasTrackerFiles.Join(FFolder, cFileName), TJsonBuild.TextAndFree(mRoot));
end;

function TAtlasSavedQueryBook.Find(const AId: string; out AShelf: TShelf): Boolean;
begin
  EnsureLoaded;
  Result := (AId <> '') and FShelves.TryGetValue(AId, AShelf);
  if not Result then
  begin
    AShelf.Queries := nil;
    AShelf.Refresh := TAtlasDeadline.Passed;
  end;
end;

function TAtlasSavedQueryBook.QueriesOf(const ATarget: TAtlasTrackerTarget): TArray<TAtlasSavedQuery>;
var
  mShelf: TShelf;
begin
  Find(TAtlasTrackerNotify.ConnectionId(ATarget), mShelf);
  Result := mShelf.Queries;
end;

function TAtlasSavedQueryBook.Due(const ATarget: TAtlasTrackerTarget): Boolean;
var
  mId: string;
  mShelf: TShelf;
begin
  mId := TAtlasTrackerNotify.ConnectionId(ATarget);
  Find(mId, mShelf);
  Result := (mId <> '') and mShelf.Refresh.Reached;
end;

function TAtlasSavedQueryBook.Keep(const ATarget: TAtlasTrackerTarget;
  const AQueries: TArray<TAtlasSavedQuery>; AOwnerKnown: Boolean): Boolean;
var
  mId: string;
  mShelf: TShelf;
  mQueries: TArray<TAtlasSavedQuery>;
begin
  mId := TAtlasTrackerNotify.ConnectionId(ATarget);
  if mId = '' then
  begin
    Exit(False);
  end;
  Find(mId, mShelf);
  mQueries := AQueries;
  mShelf.Refresh := TAtlasDeadline.After(cRefreshMinutes * cMinuteMs);
  if not AOwnerKnown then
  begin
    mQueries := WithKnownOwner(AQueries, mShelf.Queries);
    mShelf.Refresh := TAtlasDeadline.After(cRetryMinutes * cMinuteMs);
  end;
  Result := not SameQueries(mShelf.Queries, mQueries);
  mShelf.Queries := mQueries;
  FShelves.AddOrSetValue(mId, mShelf);
  if Result then
  begin
    Store;
  end;
end;

procedure TAtlasSavedQueryBook.Failed(const ATarget: TAtlasTrackerTarget);
var
  mId: string;
  mShelf: TShelf;
begin
  mId := TAtlasTrackerNotify.ConnectionId(ATarget);
  if mId <> '' then
  begin
    Find(mId, mShelf);
    mShelf.Refresh := TAtlasDeadline.After(cRetryMinutes * cMinuteMs);
    FShelves.AddOrSetValue(mId, mShelf);
  end;
end;

procedure TAtlasSavedQueryBook.Expire;
var
  mId: string;
  mShelf: TShelf;
begin
  for mId in FShelves.Keys.ToArray do
  begin
    Find(mId, mShelf);
    mShelf.Refresh := TAtlasDeadline.Passed;
    FShelves.AddOrSetValue(mId, mShelf);
  end;
end;

end.
