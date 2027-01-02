/// <summary>Abfrage der Versionen, ohne IDE prüfbar: Lauf im Hintergrund, Stand, Zwischenspeicher und Zeitpunkt der
/// nächsten Abfrage.</summary>
/// <remarks>
/// Den Hintergrundarbeiter ruft Atlas.IDE.Tracker.Issues.Internals.VersionsQuery, die Oberfläche
/// Atlas.IDE.Tracker.Issues.Internals.IdeVersions. Hier steht:
/// - TAtlasTrackerVersionJob: eine Abfrage im Hintergrund, höchstens cTimeoutMs für alles zusammen.
/// - TAtlasTrackerVersionState: Stand eines Trackers aus der Datei, nach Antwort bzw. Fehler.
/// - TAtlasTrackerVersionLoad: Zugriff zum Anbieter, Fälligkeit und Datei.
/// Zwischenspeicher neben dem Board (%LOCALAPPDATA%\Atlas\issues): "&lt;TrackerId&gt;-versions.json" mit Versionen,
/// Zahlen und Versionsfeld; keine Zugangsdaten, Personen oder Issues. Die Aufräumer der Issues und Pull Requests gehen
/// nur durch Unterordner und lassen die Datei stehen. Kachel und Board teilen sie sich: Wer zuerst fragt, schreibt, die
/// andere Ansicht übernimmt den neueren Stand (Renew) und fragt erst, wenn auch der alt ist.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.VersionsLoad;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Internals.VersionsAccess,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  /// <summary>Ergebnis einer Abfrage im Hintergrund.</summary>
  TAtlasTrackerVersionResult = record
    /// <summary>Snapshot gilt.</summary>
    Succeeded: Boolean;
    /// <summary>Gelesener Stand; Fetched setzt erst TAtlasTrackerVersionState.Take.</summary>
    Snapshot: TAtlasTrackerVersionSnapshot;
    /// <summary>Grund ohne Erfolg.</summary>
    Error: TAtlasCiFetchError;
    /// <summary>Abgebrochen mit einer Ausnahme dieser Klasse (für das Protokoll); '' sonst.</summary>
    Aborted: string;
    /// <summary>Fehlschlag mit AError.</summary>
    class function Failed(AError: TAtlasCiFetchError): TAtlasTrackerVersionResult; static;
  end;

  /// <summary>Eine Abfrage aller Versionen eines Projekts.</summary>
  TAtlasTrackerVersionJob = record
    /// <summary>Zugriff auf die Versionen des Anbieters.</summary>
    Access: IAtlasTrackerVersions;
    /// <summary>Ziel, Versionsfeld und Zählbaustein.</summary>
    Request: TAtlasTrackerVersionRequest;
    /// <summary>Ergebnis nach Execute.</summary>
    Outcome: TAtlasTrackerVersionResult;
    /// <summary>Läuft im Hintergrund, schreibt nur Outcome, lässt keine Ausnahme durch und gibt den Transport
    /// frei.</summary>
    procedure Execute;
  end;

  /// <summary>Stand eines Trackers: letzte Antwort bzw. Zwischenspeicher.</summary>
  TAtlasTrackerVersionState = record
    /// <summary>Snapshot gilt.</summary>
    HasSnapshot: Boolean;
    /// <summary>Letzter Stand.</summary>
    Snapshot: TAtlasTrackerVersionSnapshot;
    /// <summary>Die letzte Abfrage ist gescheitert; Error nennt den Grund.</summary>
    Stale: Boolean;
    /// <summary>Grund der letzten gescheiterten Abfrage.</summary>
    Error: TAtlasCiFetchError;
    /// <summary>Neu beginnen mit dem Stand aus der Datei von ATarget; verworfen, wenn er mit einem anderen
    /// Versionsfeld als ASetting geladen wurde.</summary>
    procedure Restore(const AFiles: IAtlasTrackerFiles; const AFolder: string; const ATarget: TAtlasTrackerTarget;
      const ASetting: string);
    /// <summary>Stand der Datei übernehmen, wenn er neuer ist als dieser (die andere Ansicht hat gefragt); True, wenn
    /// übernommen.</summary>
    function Renew(const AFiles: IAtlasTrackerFiles; const AFolder: string; const ATarget: TAtlasTrackerTarget;
      const ASetting: string): Boolean;
    /// <summary>Antwort ohne Erfolg: letzter Stand bleibt mit Grund AError.</summary>
    procedure Fail(AError: TAtlasCiFetchError);
    /// <summary>Antwort AResult übernehmen, abgerufen ANow (UTC).</summary>
    procedure Take(const AResult: TAtlasTrackerVersionResult; ANow: TDateTime);
    /// <summary>Version AId aus der Liste nehmen (gerade veröffentlicht); Kopien des Standes bleiben, wie sie sind.
    /// </summary>
    procedure Remove(const AId: string);
  end;

  /// <summary>Zugriff, Fälligkeit und Zwischenspeicher der Versionen.</summary>
  TAtlasTrackerVersionLoad = class
  public const
    /// <summary>Name der Datei im Zwischenspeicher.</summary>
    cCacheName = 'versions';
    /// <summary>Zeitgrenze einer Abfrage samt Zählen.</summary>
    cTimeoutMs = 30000;
  private const
    /// <summary>Fassung der Datei; andere werden verworfen.</summary>
    cFormat = 1;
    /// <summary>So weit darf die Uhr der Datei vorgehen (Rundung beim Schreiben, gestellte Uhr).</summary>
    cFutureMinutes = 1;
  public
    /// <summary>Zugriff zum Anbieter AProvider ("youtrack", "github"); nil sonst.</summary>
    class function AccessOf(const AProvider: string): IAtlasTrackerVersions; static;
    /// <summary>Was AProvider hat, solange noch kein Stand es sagt: GitHub Meilensteine, sonst Versionen.</summary>
    class function KindOf(const AProvider: string): TAtlasTrackerVersionKind; static;
    /// <summary>Seite zu allen Versionen von ATarget: GitHub die Meilensteine, YouTrack die Suche des Projekts (eine
    /// Seite nur mit Versionen hat es nicht); '' ohne Projekt.</summary>
    class function PageOf(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Neu fragen? Der letzte Versuch (ATriedTick; 0 = keiner) und der Stand AState müssen beide älter als
    /// ADueMinutes sein: So fragt nach einem Fehler niemand sofort wieder und mit frischer Datei niemand neu. Ein
    /// Stand aus der Zukunft ist alt. ANowMs und ANow (UTC) sind jetzt.</summary>
    class function Due(const AState: TAtlasTrackerVersionState; ATriedTick, ANowMs: UInt64; ANow: TDateTime;
      ADueMinutes: Integer): Boolean; static;
    /// <summary>ASnapshot als JSON für den Zwischenspeicher.</summary>
    class function ToJson(const ASnapshot: TAtlasTrackerVersionSnapshot): string; static;
    /// <summary>Umkehrung von ToJson; False bei ungültigem JSON oder anderer Fassung. Fehlende Zahlen sind
    /// unbekannt.</summary>
    class function FromJson(const AJson: string; out ASnapshot: TAtlasTrackerVersionSnapshot): Boolean; static;
    /// <summary>ASnapshot als letzten Stand von ATarget merken; Fehler beim Schreiben werden übergangen.</summary>
    class procedure Save(const AFiles: IAtlasTrackerFiles; const AFolder: string; const ATarget: TAtlasTrackerTarget;
      const ASnapshot: TAtlasTrackerVersionSnapshot); static;
    /// <summary>Letzter Stand von ATarget; False ohne lesbare Datei.</summary>
    class function Load(const AFiles: IAtlasTrackerFiles; const AFolder: string; const ATarget: TAtlasTrackerTarget;
      out ASnapshot: TAtlasTrackerVersionSnapshot): Boolean; static;
    /// <summary>Die Datei von ATarget ist nach eigenem Schreiben überholt: ihren Stand ohne die Version AId ('' =
    /// keine) als alt merken, damit die nächste Abfrage nicht auf ihn wartet.</summary>
    class procedure Outdate(const AFiles: IAtlasTrackerFiles; const AFolder: string;
      const ATarget: TAtlasTrackerTarget; const AId: string); static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Internals.Board,
  Atlas.IDE.Tracker.Issues.Internals.SprintLoad,
  Atlas.IDE.Tracker.Issues.Internals.GitHubVersions,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackFlow,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackVersions;

const
  /// <summary>Art im Zwischenspeicher.</summary>
  cKindKeys: array[TAtlasTrackerVersionKind] of string = ('version', 'milestone');

/// <summary>ACount, wenn es eine Anzahl ist; sonst unbekannt.</summary>
function CountOf(ACount: Integer): Integer;
begin
  Result := ACount;
  if Result < 0 then
  begin
    Result := TAtlasTrackerVersionCounts.cUnknown;
  end;
end;

/// <summary>Versionsfeld AField als JSON; der Aufrufer gibt es frei.</summary>
function FieldJson(const AField: TAtlasTrackerVersionField): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AField.Id);
  Result.AddPair('name', AField.Name);
  Result.AddPair('localName', AField.LocalName);
  Result.AddPair('bundle', AField.BundleId);
  Result.AddPair('multi', TJSONBool.Create(AField.Multi));
  Result.AddPair('query', AField.Query);
end;

/// <summary>Versionsfeld aus AObject; leer bei nil.</summary>
function FieldOf(AObject: TJSONObject): TAtlasTrackerVersionField;
begin
  Result.Id := TJsonRead.Text(AObject, 'id');
  Result.Name := TJsonRead.Text(AObject, 'name');
  Result.LocalName := TJsonRead.Text(AObject, 'localName');
  Result.BundleId := TJsonRead.Text(AObject, 'bundle');
  Result.Multi := TJsonRead.Flag(AObject, 'multi');
  Result.Query := TJsonRead.Text(AObject, 'query');
end;

/// <summary>Version AVersion als JSON; der Aufrufer gibt es frei.</summary>
function VersionJson(const AVersion: TAtlasTrackerVersion): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AVersion.Id);
  Result.AddPair('name', AVersion.Name);
  Result.AddPair('date', TAtlasTrackerBoard.TimeText(AVersion.ReleaseDate));
  Result.AddPair('released', TJSONBool.Create(AVersion.Released));
  Result.AddPair('archived', TJSONBool.Create(AVersion.Archived));
  Result.AddPair('ordinal', TJSONNumber.Create(AVersion.Ordinal));
  Result.AddPair('page', AVersion.Page);
  Result.AddPair('open', TJSONNumber.Create(AVersion.Counts.Open));
  Result.AddPair('done', TJSONNumber.Create(AVersion.Counts.Done));
  Result.AddPair('blocked', TJSONNumber.Create(AVersion.Counts.Blocked));
  Result.AddPair('blockedAtLeast', TJSONBool.Create(AVersion.Counts.BlockedAtLeast));
end;

/// <summary>Version aus AObject; Zahlen, die fehlen, sind unbekannt.</summary>
function VersionOf(AObject: TJSONObject): TAtlasTrackerVersion;
begin
  Result.Id := TJsonRead.Text(AObject, 'id');
  Result.Name := TJsonRead.Text(AObject, 'name');
  Result.ReleaseDate := TAtlasTrackerBoard.TimeValue(TJsonRead.Text(AObject, 'date'));
  Result.Released := TJsonRead.Flag(AObject, 'released');
  Result.Archived := TJsonRead.Flag(AObject, 'archived');
  Result.Ordinal := TJsonRead.Int(AObject, 'ordinal');
  Result.Page := TJsonRead.Text(AObject, 'page');
  Result.Counts.Open := CountOf(TJsonRead.IntOr(AObject, 'open', TAtlasTrackerVersionCounts.cUnknown));
  Result.Counts.Done := CountOf(TJsonRead.IntOr(AObject, 'done', TAtlasTrackerVersionCounts.cUnknown));
  Result.Counts.Blocked := CountOf(TJsonRead.IntOr(AObject, 'blocked', TAtlasTrackerVersionCounts.cUnknown));
  Result.Counts.BlockedAtLeast := TJsonRead.Flag(AObject, 'blockedAtLeast');
end;

{ TAtlasTrackerVersionResult }

class function TAtlasTrackerVersionResult.Failed(AError: TAtlasCiFetchError): TAtlasTrackerVersionResult;
begin
  Result := Default(TAtlasTrackerVersionResult);
  Result.Error := AError;
end;

{ TAtlasTrackerVersionJob }

procedure TAtlasTrackerVersionJob.Execute;
begin
  Outcome := TAtlasTrackerVersionResult.Failed(TAtlasCiFetchError.Network);
  try
    Outcome.Succeeded := Access.Load(Request, Outcome.Snapshot, Outcome.Error);
  except
    // Kein Dialog, kein Fehler an die IDE: als Netzfehler werten; die IDE schreibt die Klasse ins Protokoll.
    on E: Exception do
    begin
      Outcome := TAtlasTrackerVersionResult.Failed(TAtlasCiFetchError.Network);
      Outcome.Aborted := E.ClassName;
    end;
  end;
  Request.Call.Transport := nil;
end;

/// <summary>AVersions als JSON; der Aufrufer gibt es frei.</summary>
function VersionsJson(const AVersions: TArray<TAtlasTrackerVersion>): TJSONArray;
var
  mVersion: TAtlasTrackerVersion;
begin
  Result := TJSONArray.Create;
  for mVersion in AVersions do
  begin
    Result.AddElement(VersionJson(mVersion));
  end;
end;

/// <summary>Versionen mit Kennung aus der Liste AName von ARoot.</summary>
function VersionsOf(ARoot: TJSONObject; const AName: string): TArray<TAtlasTrackerVersion>;
var
  mItem: TJSONObject;
  mVersion: TAtlasTrackerVersion;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(ARoot, AName) do
  begin
    mVersion := VersionOf(mItem);
    if mVersion.Id <> '' then
    begin
      Result := Result + [mVersion];
    end;
  end;
end;

{ TAtlasTrackerVersionState }

procedure TAtlasTrackerVersionState.Restore(const AFiles: IAtlasTrackerFiles; const AFolder: string;
  const ATarget: TAtlasTrackerTarget;
  const ASetting: string);
begin
  Self := Default(TAtlasTrackerVersionState);
  Renew(AFiles, AFolder, ATarget, ASetting);
end;

function TAtlasTrackerVersionState.Renew(const AFiles: IAtlasTrackerFiles; const AFolder: string;
  const ATarget: TAtlasTrackerTarget;
  const ASetting: string): Boolean;
var
  mFile: TAtlasTrackerVersionSnapshot;
begin
  Result := TAtlasTrackerVersionLoad.Load(AFiles, AFolder, ATarget, mFile) and SameText(mFile.Setting, ASetting) and
    (not HasSnapshot or (CompareDateTime(mFile.Fetched, Snapshot.Fetched) > 0));
  if Result then
  begin
    Snapshot := mFile;
    HasSnapshot := True;
    Stale := False;
    Error := TAtlasCiFetchError.None;
  end;
end;

procedure TAtlasTrackerVersionState.Fail(AError: TAtlasCiFetchError);
begin
  Stale := True;
  Error := AError;
end;

procedure TAtlasTrackerVersionState.Take(const AResult: TAtlasTrackerVersionResult; ANow: TDateTime);
begin
  Snapshot := AResult.Snapshot;
  Snapshot.Fetched := ANow;
  HasSnapshot := True;
  Stale := False;
  Error := TAtlasCiFetchError.None;
end;

procedure TAtlasTrackerVersionState.Remove(const AId: string);
var
  mIndex: Integer;
begin
  mIndex := Snapshot.IndexOf(AId);
  if mIndex >= 0 then
  begin
    Snapshot.Versions := Copy(Snapshot.Versions, 0, mIndex) + Copy(Snapshot.Versions, mIndex + 1, MaxInt);
  end;
end;

{ TAtlasTrackerVersionLoad }

class function TAtlasTrackerVersionLoad.AccessOf(const AProvider: string): IAtlasTrackerVersions;
begin
  Result := nil;
  if SameText(AProvider, TAtlasTrackerTarget.cYouTrack) then
  begin
    Result := TAtlasYouTrackVersions.Create;
  end
  else if SameText(AProvider, TAtlasTrackerTarget.cGitHub) then
  begin
    Result := TAtlasGitHubVersions.Create;
  end;
end;

class function TAtlasTrackerVersionLoad.KindOf(const AProvider: string): TAtlasTrackerVersionKind;
begin
  Result := TAtlasTrackerVersionKind.Version;
  if SameText(AProvider, TAtlasTrackerTarget.cGitHub) then
  begin
    Result := TAtlasTrackerVersionKind.Milestone;
  end;
end;

class function TAtlasTrackerVersionLoad.PageOf(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if (ATarget.Server = '') or (Trim(ATarget.Project) = '') then
  begin
    Exit;
  end;
  if KindOf(ATarget.Provider) = TAtlasTrackerVersionKind.Milestone then
  begin
    Result := ATarget.Server + '/' + TTextUris.PercentEncode(Trim(ATarget.Project)) + '/milestones';
  end
  else
  begin
    Result := ATarget.Url + '/issues?q=' + TTextUris.PercentEncode(TAtlasYouTrackFlow.ProjectQuery(ATarget));
  end;
end;

class function TAtlasTrackerVersionLoad.Due(const AState: TAtlasTrackerVersionState; ATriedTick, ANowMs: UInt64;
  ANow: TDateTime; ADueMinutes: Integer): Boolean;
var
  mFetched: TDateTime;
begin
  Result := TAtlasSprintLoad.Due(ATriedTick, ANowMs, ADueMinutes, False);
  if Result and AState.HasSnapshot then
  begin
    mFetched := AState.Snapshot.Fetched;
    Result := (CompareDateTime(IncMinute(mFetched, ADueMinutes), ANow) <= 0) or
      (CompareDateTime(mFetched, IncMinute(ANow, cFutureMinutes)) > 0);
  end;
end;

class function TAtlasTrackerVersionLoad.ToJson(const ASnapshot: TAtlasTrackerVersionSnapshot): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('format', TJSONNumber.Create(cFormat));
    mRoot.AddPair('kind', cKindKeys[ASnapshot.Kind]);
    mRoot.AddPair('setting', ASnapshot.Setting);
    mRoot.AddPair('fetched', TAtlasTrackerBoard.TimeText(ASnapshot.Fetched));
    mRoot.AddPair('countsError', TAtlasCiBuild.ErrorKey(ASnapshot.CountsError));
    mRoot.AddPair('field', FieldJson(ASnapshot.Field));
    mRoot.AddPair('versions', VersionsJson(ASnapshot.Versions));
    mRoot.AddPair('later', VersionsJson(ASnapshot.Later));
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasTrackerVersionLoad.FromJson(const AJson: string;
  out ASnapshot: TAtlasTrackerVersionSnapshot): Boolean;
var
  mRoot: TJSONObject;
begin
  ASnapshot := Default(TAtlasTrackerVersionSnapshot);
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Result := (TJsonRead.Int(mRoot, 'format') = cFormat) and (TJsonRead.Items(mRoot, 'versions') <> nil);
    if not Result then
    begin
      Exit;
    end;
    if TJsonRead.Text(mRoot, 'kind') = cKindKeys[TAtlasTrackerVersionKind.Milestone] then
    begin
      ASnapshot.Kind := TAtlasTrackerVersionKind.Milestone;
    end;
    ASnapshot.Setting := TJsonRead.Text(mRoot, 'setting');
    ASnapshot.Fetched := TAtlasTrackerBoard.TimeValue(TJsonRead.Text(mRoot, 'fetched'));
    ASnapshot.CountsError := TAtlasCiBuild.ErrorOf(TJsonRead.Text(mRoot, 'countsError'));
    ASnapshot.Field := FieldOf(TJsonRead.Obj(mRoot, 'field'));
    ASnapshot.Versions := VersionsOf(mRoot, 'versions');
    ASnapshot.Later := VersionsOf(mRoot, 'later');
  finally
    mRoot.Free;
  end;
end;

class procedure TAtlasTrackerVersionLoad.Save(const AFiles: IAtlasTrackerFiles; const AFolder: string;
  const ATarget: TAtlasTrackerTarget;
  const ASnapshot: TAtlasTrackerVersionSnapshot);
begin
  TAtlasTrackerBoard.WriteText(AFiles, TAtlasTrackerBoard.CacheFile(AFolder, ATarget, cCacheName), ToJson(ASnapshot));
end;

class function TAtlasTrackerVersionLoad.Load(const AFiles: IAtlasTrackerFiles; const AFolder: string;
  const ATarget: TAtlasTrackerTarget;
  out ASnapshot: TAtlasTrackerVersionSnapshot): Boolean;
var
  mText: string;
begin
  ASnapshot := Default(TAtlasTrackerVersionSnapshot);
  Result := TAtlasTrackerBoard.ReadText(AFiles, TAtlasTrackerBoard.CacheFile(AFolder, ATarget, cCacheName), mText) and
    FromJson(mText, ASnapshot);
end;

class procedure TAtlasTrackerVersionLoad.Outdate(const AFiles: IAtlasTrackerFiles; const AFolder: string;
  const ATarget: TAtlasTrackerTarget;
  const AId: string);
var
  mState: TAtlasTrackerVersionState;
begin
  mState := Default(TAtlasTrackerVersionState);
  if Load(AFiles, AFolder, ATarget, mState.Snapshot) then
  begin
    mState.Remove(AId);
    mState.Snapshot.Fetched := 0;
    Save(AFiles, AFolder, ATarget, mState.Snapshot);
  end;
end;

end.
