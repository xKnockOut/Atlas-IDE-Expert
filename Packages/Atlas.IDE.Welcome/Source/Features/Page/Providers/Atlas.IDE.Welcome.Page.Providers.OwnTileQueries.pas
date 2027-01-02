/// <summary>Lädt die Treffer eigener Kacheln beim Issue-Tracker: Fälligkeit, Zwischenspeicher, Fehler.</summary>
/// <remarks>
/// Laden der eigenen Kacheln der Art Query (#3807), ohne VCL und Open Tools API.
/// - Je Kachel höchstens ein Lauf zur Zeit. Fällig ist sie ohne Versuch in dieser Sitzung und ohne gespeicherten
///   Stand, nach RefreshMinutes seit dem letzten Versuch (auch einem gescheiterten) oder wenn die Uhr zurückgestellt
///   wurde. Wann gefragt wird, entscheidet der Aufrufer (nur für sichtbare Kacheln).
/// - Ändert sich die Anfrage (andere Abfrage, Verbindung, Zeilenzahl, anderes Projekt ohne feste Verbindung), gelten
///   Treffer und laufende Antwort nicht mehr. Titel und Takt ändern nichts daran.
/// - Fragt dieselbe Anfrage inzwischen etwas anderes (Text der Abfrage geändert, Projekt einem anderen Tracker
///   zugeordnet), ist die Kachel gleich fällig; ihre Treffer bleiben bis zur Antwort. Das sagt nur der Tracker
///   (Fingerprint); solange er fehlt, gilt der gespeicherte Stand.
/// - Bei einem Fehler bleiben die letzten Treffer stehen. Hat sich danach ein Token geändert (AccessNumber), ist die
///   Kachel gleich wieder fällig.
/// - Der Tracker ist ein anderes Modul und kann jederzeit gehen: Hier hält nichts einen Verweis auf ihn; er wird je
///   Aufruf erfragt. Seine Antworten erreichen die Verwaltung über eine Verbindung, die ihr Ende kappt.
/// Alles im Hauptthread.</remarks>
unit Atlas.IDE.Welcome.Page.Providers.OwnTileQueries;

interface

uses
  System.Generics.Collections,
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.IDE.Welcome.Page.Contract.OwnTileQueries;

type
  /// <summary>Was das Laden von außen braucht.</summary>
  TAtlasOwnTileQueriesAccess = record
    /// <summary>Der Tracker, wenn er gerade da ist; sonst nil.</summary>
    Provider: TFunc<IAtlasIssueQueries>;
    /// <summary>Jetzt (UTC).</summary>
    NowUtc: TFunc<TDateTime>;
    /// <summary>Ordner des Zwischenspeichers.</summary>
    Folder: string;
    /// <summary>Die Kachel mit dieser Kennung hat einen neuen Stand.</summary>
    Changed: TProc<string>;
  end;

  /// <inheritdoc/>
  TAtlasOwnTileQueries = class(TInterfacedObject, IAtlasOwnTileQueries)
  private type
    /// <summary>Verbindung für Antworten des Trackers; Cut am Ende der Verwaltung.</summary>
    ILink = interface
      ['{D2C7A3B4-60F1-4E9B-8A35-17F94E6D0C52}']
      /// <summary>Antwort AResult auf den Lauf ASerial der Kachel AId.</summary>
      procedure Done(const AId: string; ASerial: Integer; const AResult: TAtlasIssueQueryResult);
      /// <summary>Verwaltung vergessen.</summary>
      procedure Cut;
    end;

    /// <summary>Umsetzung von ILink.</summary>
    TLink = class(TInterfacedObject, ILink)
    private
      FOwner: TAtlasOwnTileQueries;
    public
      /// <summary>Verbindung zu AOwner.</summary>
      constructor Create(AOwner: TAtlasOwnTileQueries);
      /// <inheritdoc/>
      procedure Done(const AId: string; ASerial: Integer; const AResult: TAtlasIssueQueryResult);
      /// <inheritdoc/>
      procedure Cut;
    end;

    /// <summary>Eine Kachel mit ihrem Stand.</summary>
    TEntry = record
      /// <summary>Kennung auf der Seite.</summary>
      Id: string;
      /// <summary>Anfrage an den Tracker.</summary>
      Request: TAtlasIssueQueryRequest;
      /// <summary>Kennzeichen der Anfrage (TAtlasOwnTileCache.RequestKey).</summary>
      Key: string;
      /// <summary>Kennzeichen des Ziels beim letzten Versuch bzw. im gespeicherten Stand.</summary>
      Target: string;
      /// <summary>Kennzeichen des Ziels, zu dem die Treffer gehören.</summary>
      LoadedTarget: string;
      /// <summary>Takt in Minuten.</summary>
      RefreshMinutes: Integer;
      /// <summary>Gezeigter Stand.</summary>
      Hits: TAtlasOwnTileHits;
      /// <summary>Beginn des letzten Versuchs bzw. Zeitpunkt des gespeicherten Stands (UTC); 0 ohne.</summary>
      TriedAt: TDateTime;
      /// <summary>Änderungsnummer der Zugänge beim letzten Versuch.</summary>
      Access: Integer;
      /// <summary>Laufende Anfrage beim Tracker; 0 ohne.</summary>
      Run: Integer;
      /// <summary>Eigene Nummer des laufenden Versuchs; 0 ohne. Antworten mit einer anderen gelten nicht.</summary>
      Serial: Integer;
    end;
  private
    FAccess: TAtlasOwnTileQueriesAccess;
    FEntries: TDictionary<string, TEntry>;
    FLink: ILink;
    FSerial: Integer;
    /// <summary>Anfrage der Kachel ATile für das Projekt AProject.</summary>
    class function RequestOf(const ATile: TAtlasOwnTile; const AProject: string): TAtlasIssueQueryRequest; static;
    /// <summary>Rückruf für den Lauf ASerial der Kachel AId; hält nur ALink.</summary>
    class function DoneOf(const ALink: ILink; const AId: string; ASerial: Integer): TAtlasIssueQueryDone; static;
    /// <summary>Phase von AEntry, wenn gerade kein Lauf unterwegs ist und nichts gescheitert ist.</summary>
    function IdlePhase(const AEntry: TEntry): TAtlasOwnTilePhase;
    /// <summary>Kennzeichen des Ziels von AEntry nach den jetzigen Einstellungen; ohne Tracker und bei seinem Fehler
    /// das gemerkte.</summary>
    function TargetOf(const AEntry: TEntry): string;
    /// <summary>Änderungsnummer der Zugänge beim Tracker; ohne ihn AKnown.</summary>
    function AccessOf(AKnown: Integer): Integer;
    /// <summary>Ist AEntry gescheitert, und hat sich seitdem ein Token geändert?</summary>
    function IsWorthRetrying(const AEntry: TEntry): Boolean;
    /// <summary>Ist AEntry fällig?</summary>
    function IsDue(const AEntry: TEntry): Boolean;
    /// <summary>Den letzten Versuch von AEntry vergessen; es zählt wieder der Stand, den die Kachel zeigt.</summary>
    class procedure ForgetTry(var AEntry: TEntry); static;
    /// <summary>Lauf von AEntry beim Tracker verwerfen; seine Antwort gilt nicht mehr.</summary>
    procedure Abandon(var AEntry: TEntry);
    /// <summary>Kachel AId laden, wenn kein Lauf unterwegs ist und Tracker und Projekt da sind.</summary>
    procedure Start(const AId: string);
    /// <summary>Antwort AResult in AEntry übernehmen und Treffer speichern.</summary>
    procedure Take(var AEntry: TEntry; const AResult: TAtlasIssueQueryResult);
    /// <summary>Antwort AResult auf den Lauf ASerial der Kachel AId.</summary>
    procedure Answered(const AId: string; ASerial: Integer; const AResult: TAtlasIssueQueryResult);
  public
    /// <summary>Verwaltung mit den Zugängen AAccess.</summary>
    constructor Create(const AAccess: TAtlasOwnTileQueriesAccess);
    /// <summary>Verwirft laufende Anfragen; spätere Antworten erreichen nichts mehr.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Define(const AId: string; const ATile: TAtlasOwnTile; const AProject: string);
    /// <inheritdoc/>
    procedure Drop(const AId: string);
    /// <inheritdoc/>
    procedure LoadIfDue(const AId: string);
    /// <inheritdoc/>
    procedure LoadNow(const AId: string);
    /// <inheritdoc/>
    procedure ProviderChanged;
    /// <inheritdoc/>
    function HitsOf(const AId: string): TAtlasOwnTileHits;
    /// <inheritdoc/>
    procedure OpenIssue(const AId, AKey: string);
    /// <inheritdoc/>
    procedure CleanUp(const APersonal: TArray<string>);
  end;

implementation

uses
  System.DateUtils,
  Atlas.IDE.Welcome.Page.Internals.OwnTileCache,
  Atlas.Plugin.Diagnostics.Guard;

const
  cLogNoTarget = 'Eigene Kachel: Ziel der Abfrage beim Tracker mit %s nicht erfahren'; // german-ok Protokoll

{ TAtlasOwnTileQueries.TLink }

constructor TAtlasOwnTileQueries.TLink.Create(AOwner: TAtlasOwnTileQueries);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasOwnTileQueries.TLink.Done(const AId: string; ASerial: Integer;
  const AResult: TAtlasIssueQueryResult);
begin
  if FOwner <> nil then
  begin
    FOwner.Answered(AId, ASerial, AResult);
  end;
end;

procedure TAtlasOwnTileQueries.TLink.Cut;
begin
  FOwner := nil;
end;

{ TAtlasOwnTileQueries }

constructor TAtlasOwnTileQueries.Create(const AAccess: TAtlasOwnTileQueriesAccess);
begin
  inherited Create;
  FAccess := AAccess;
  FEntries := TDictionary<string, TEntry>.Create;
  FLink := TLink.Create(Self);
end;

destructor TAtlasOwnTileQueries.Destroy;
var
  mId: string;
begin
  if FLink <> nil then
  begin
    FLink.Cut;
  end;
  if FEntries <> nil then
  begin
    for mId in FEntries.Keys.ToArray do
    begin
      Drop(mId);
    end;
  end;
  FEntries.Free;
  inherited Destroy;
end;

class function TAtlasOwnTileQueries.RequestOf(const ATile: TAtlasOwnTile;
  const AProject: string): TAtlasIssueQueryRequest;
begin
  Result := Default(TAtlasIssueQueryRequest);
  Result.Query.Kind := TAtlasIssueQueryKind.Named;
  if ATile.SavedId <> '' then
  begin
    Result.Query.Kind := TAtlasIssueQueryKind.Saved;
  end;
  Result.Query.Id := ATile.SavedId;
  Result.Query.Name := ATile.Query;
  Result.Query.Connection := ATile.Connection;
  Result.Project := AProject;
  Result.MaxItems := ATile.Rows;
end;

class function TAtlasOwnTileQueries.DoneOf(const ALink: ILink; const AId: string;
  ASerial: Integer): TAtlasIssueQueryDone;
var
  mLink: ILink;
  mId: string;
begin
  mLink := ALink;
  mId := AId;
  Result :=
    procedure(const AResult: TAtlasIssueQueryResult)
    begin
      mLink.Done(mId, ASerial, AResult);
    end;
end;

function TAtlasOwnTileQueries.IdlePhase(const AEntry: TEntry): TAtlasOwnTilePhase;
begin
  if FAccess.Provider() = nil then
  begin
    Result := TAtlasOwnTilePhase.NoTracker;
  end
  else if (AEntry.Request.Query.Connection = '') and (AEntry.Request.Project = '') then
  begin
    Result := TAtlasOwnTilePhase.NoProject;
  end
  else if AEntry.Hits.LoadedAt > 0 then
  begin
    Result := TAtlasOwnTilePhase.Ready;
  end
  else
  begin
    Result := TAtlasOwnTilePhase.Loading;
  end;
end;

function TAtlasOwnTileQueries.TargetOf(const AEntry: TEntry): string;
var
  mProvider: IAtlasIssueQueries;
begin
  Result := AEntry.Target;
  mProvider := FAccess.Provider();
  if mProvider = nil then
  begin
    Exit;
  end;
  try
    Result := mProvider.Fingerprint(AEntry.Request);
  except
    on E: Exception do
    begin
      // Fremdes Modul: Dann zählt nur der Takt, und seinen Fehler zeigt das nächste Laden.
      TAtlasGuard.Log(Format(cLogNoTarget, [E.ClassName], TFormatSettings.Invariant));
    end;
  end;
end;

function TAtlasOwnTileQueries.AccessOf(AKnown: Integer): Integer;
var
  mProvider: IAtlasIssueQueries;
begin
  Result := AKnown;
  mProvider := FAccess.Provider();
  if mProvider <> nil then
  begin
    Result := mProvider.AccessNumber;
  end;
end;

function TAtlasOwnTileQueries.IsWorthRetrying(const AEntry: TEntry): Boolean;
begin
  Result := (AEntry.Hits.Phase = TAtlasOwnTilePhase.Failed) and (AccessOf(AEntry.Access) <> AEntry.Access);
end;

function TAtlasOwnTileQueries.IsDue(const AEntry: TEntry): Boolean;
var
  mNow: TDateTime;
begin
  mNow := FAccess.NowUtc();
  // Sekunden statt ganzer Minuten: MinutesBetween schneidet ab und rundet Gleitkommareste.
  Result := (AEntry.TriedAt <= 0) or (mNow < AEntry.TriedAt) or
    (SecondsBetween(mNow, AEntry.TriedAt) >= AEntry.RefreshMinutes * SecsPerMin) or
    (TargetOf(AEntry) <> AEntry.Target) or IsWorthRetrying(AEntry);
end;

class procedure TAtlasOwnTileQueries.ForgetTry(var AEntry: TEntry);
begin
  AEntry.TriedAt := AEntry.Hits.LoadedAt;
  AEntry.Target := AEntry.LoadedTarget;
end;

procedure TAtlasOwnTileQueries.Abandon(var AEntry: TEntry);
var
  mProvider: IAtlasIssueQueries;
begin
  AEntry.Serial := 0;
  if AEntry.Run = 0 then
  begin
    Exit;
  end;
  mProvider := FAccess.Provider();
  if mProvider <> nil then
  begin
    mProvider.Cancel(AEntry.Run);
  end;
  AEntry.Run := 0;
end;

procedure TAtlasOwnTileQueries.Define(const AId: string; const ATile: TAtlasOwnTile; const AProject: string);
var
  mEntry: TEntry;
  mRequest: TAtlasIssueQueryRequest;
  mStand: TAtlasOwnTileStand;
  mKnown: Boolean;
begin
  mRequest := RequestOf(ATile, AProject);
  mKnown := FEntries.TryGetValue(AId, mEntry);
  if mKnown and (mEntry.Key = TAtlasOwnTileCache.RequestKey(mRequest)) then
  begin
    mEntry.Request := mRequest;
    mEntry.RefreshMinutes := ATile.RefreshMinutes;
    FEntries.AddOrSetValue(AId, mEntry);
    Exit;
  end;
  if mKnown then
  begin
    Abandon(mEntry);
  end;
  mEntry := Default(TEntry);
  mEntry.Id := AId;
  mEntry.Request := mRequest;
  mEntry.Key := TAtlasOwnTileCache.RequestKey(mRequest);
  mEntry.RefreshMinutes := ATile.RefreshMinutes;
  if TAtlasOwnTileCache.TryLoad(FAccess.Folder, AId, mEntry.Key, mStand) then
  begin
    mEntry.Hits.LoadedAt := mStand.At;
    mEntry.Hits.Items := mStand.Items;
    mEntry.Hits.Total := mStand.Total;
    mEntry.Hits.More := mStand.More;
    mEntry.LoadedTarget := mStand.Target;
    ForgetTry(mEntry);
  end;
  mEntry.Hits.Phase := IdlePhase(mEntry);
  FEntries.AddOrSetValue(AId, mEntry);
end;

procedure TAtlasOwnTileQueries.Drop(const AId: string);
var
  mEntry: TEntry;
begin
  if FEntries.TryGetValue(AId, mEntry) then
  begin
    Abandon(mEntry);
    FEntries.Remove(AId);
  end;
end;

procedure TAtlasOwnTileQueries.LoadIfDue(const AId: string);
var
  mEntry: TEntry;
  mPhase: TAtlasOwnTilePhase;
begin
  if not FEntries.TryGetValue(AId, mEntry) then
  begin
    Exit;
  end;
  // Ein startendes Modul meldet seine Dienste an, bevor es als aktiv gilt: Der Tracker kann inzwischen da sein.
  mPhase := IdlePhase(mEntry);
  if (mEntry.Hits.Phase = TAtlasOwnTilePhase.NoTracker) and (mPhase <> TAtlasOwnTilePhase.NoTracker) then
  begin
    mEntry.Hits.Phase := mPhase;
    FEntries.AddOrSetValue(AId, mEntry);
    FAccess.Changed(AId);
  end;
  if IsDue(mEntry) then
  begin
    Start(AId);
  end;
end;

procedure TAtlasOwnTileQueries.LoadNow(const AId: string);
begin
  Start(AId);
end;

procedure TAtlasOwnTileQueries.Start(const AId: string);
var
  mEntry: TEntry;
  mProvider: IAtlasIssueQueries;
  mIdle: TAtlasOwnTilePhase;
  mFailed: TAtlasIssueQueryResult;
begin
  if (not FEntries.TryGetValue(AId, mEntry)) or (mEntry.Serial <> 0) then
  begin
    Exit;
  end;
  mProvider := FAccess.Provider();
  mIdle := IdlePhase(mEntry);
  if (mProvider = nil) or (mIdle = TAtlasOwnTilePhase.NoProject) then
  begin
    Exit;
  end;
  Inc(FSerial);
  mEntry.Serial := FSerial;
  mEntry.TriedAt := FAccess.NowUtc();
  mEntry.Target := TargetOf(mEntry);
  mEntry.Access := AccessOf(mEntry.Access);
  mEntry.Hits.Phase := TAtlasOwnTilePhase.Loading;
  try
    mEntry.Run := mProvider.Load(mEntry.Request, DoneOf(FLink, AId, mEntry.Serial));
  except
    on E: Exception do
    begin
      // Fremdes Modul: Sein Fehler ist einer dieser Kachel, nicht der ganzen Seite.
      mFailed := Default(TAtlasIssueQueryResult);
      mFailed.Outcome := TAtlasIssueQueryOutcome.Failed;
      mFailed.ErrorText := E.Message;
      Take(mEntry, mFailed);
    end;
  end;
  FEntries.AddOrSetValue(AId, mEntry);
  FAccess.Changed(AId);
end;

procedure TAtlasOwnTileQueries.Take(var AEntry: TEntry; const AResult: TAtlasIssueQueryResult);
var
  mStand: TAtlasOwnTileStand;
begin
  AEntry.Run := 0;
  AEntry.Serial := 0;
  AEntry.Hits.ErrorText := AResult.ErrorText;
  if AResult.Outcome <> TAtlasIssueQueryOutcome.Loaded then
  begin
    AEntry.Hits.Phase := TAtlasOwnTilePhase.Failed;
    Exit;
  end;
  AEntry.Hits.Phase := TAtlasOwnTilePhase.Ready;
  AEntry.Hits.ErrorText := '';
  AEntry.Hits.LoadedAt := FAccess.NowUtc();
  AEntry.LoadedTarget := AEntry.Target;
  AEntry.Hits.Items := AResult.Items;
  AEntry.Hits.Total := AResult.Total;
  AEntry.Hits.More := AResult.More;
  mStand := Default(TAtlasOwnTileStand);
  mStand.At := AEntry.Hits.LoadedAt;
  mStand.Request := AEntry.Key;
  mStand.Target := AEntry.Target;
  mStand.Items := AResult.Items;
  mStand.Total := AResult.Total;
  mStand.More := AResult.More;
  TAtlasOwnTileCache.Save(FAccess.Folder, AEntry.Id, mStand);
end;

procedure TAtlasOwnTileQueries.Answered(const AId: string; ASerial: Integer; const AResult: TAtlasIssueQueryResult);
var
  mEntry: TEntry;
begin
  if (not FEntries.TryGetValue(AId, mEntry)) or (mEntry.Serial <> ASerial) then
  begin
    Exit;
  end;
  Take(mEntry, AResult);
  FEntries.AddOrSetValue(AId, mEntry);
  FAccess.Changed(AId);
end;

procedure TAtlasOwnTileQueries.ProviderChanged;
var
  mId: string;
  mEntry: TEntry;
  mPhase: TAtlasOwnTilePhase;
begin
  for mId in FEntries.Keys.ToArray do
  begin
    mEntry := FEntries[mId];
    mPhase := mEntry.Hits.Phase;
    if mEntry.Serial <> 0 then
    begin
      // Der Lauf gehörte dem alten Tracker: Seine Antwort kommt nicht mehr und zählt nicht als Versuch.
      mEntry.Run := 0;
      mEntry.Serial := 0;
      ForgetTry(mEntry);
      mEntry.Hits.Phase := IdlePhase(mEntry);
    end
    else if (mPhase <> TAtlasOwnTilePhase.Failed) or (FAccess.Provider() = nil) then
    begin
      if mPhase = TAtlasOwnTilePhase.Failed then
      begin
        // Der Fehler gehörte dem alten Tracker: Beim nächsten gleich wieder fragen.
        ForgetTry(mEntry);
      end;
      mEntry.Hits.Phase := IdlePhase(mEntry);
    end;
    FEntries.AddOrSetValue(mId, mEntry);
    if mEntry.Hits.Phase <> mPhase then
    begin
      FAccess.Changed(mId);
    end;
  end;
end;

function TAtlasOwnTileQueries.HitsOf(const AId: string): TAtlasOwnTileHits;
var
  mEntry: TEntry;
begin
  Result := Default(TAtlasOwnTileHits);
  if FEntries.TryGetValue(AId, mEntry) then
  begin
    Result := mEntry.Hits;
  end;
end;

procedure TAtlasOwnTileQueries.OpenIssue(const AId, AKey: string);
var
  mEntry: TEntry;
  mProvider: IAtlasIssueQueries;
begin
  mProvider := FAccess.Provider();
  if (mProvider <> nil) and FEntries.TryGetValue(AId, mEntry) then
  begin
    mProvider.Open(mEntry.Request, AKey);
  end;
end;

procedure TAtlasOwnTileQueries.CleanUp(const APersonal: TArray<string>);
begin
  TAtlasOwnTileCache.Cleanup(FAccess.Folder, APersonal, FAccess.NowUtc());
end;

end.
