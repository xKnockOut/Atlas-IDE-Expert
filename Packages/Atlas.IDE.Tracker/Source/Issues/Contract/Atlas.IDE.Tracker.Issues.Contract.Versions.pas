/// <summary>Vertrag der Versionen (YouTrack) und Meilensteine (GitHub) eines Tracker-Projekts, ohne VCL.</summary>
/// <remarks>
/// Versionen und Releases aus dem Tracker, ohne VCL und Open Tools API:
/// - TAtlasTrackerVersion: eine Version mit Datum und Zahlen (offen, erledigt, blockiert).
///   TAtlasTrackerVersionSnapshot: alle nicht veröffentlichten eines Projekts samt Versionsfeld.
/// - IAtlasTrackerVersions: lesen, offene Issues nennen, als veröffentlicht markieren; umgesetzt in
///   Atlas.IDE.Tracker.Issues.YouTrackVersions und …GitHubVersions. Reine Regeln (Feldwahl, Reihenfolge, Balken)
///   stehen in Atlas.IDE.Tracker.Issues.VersionsPlan.
/// - TAtlasTrackerVersionBlocks: Zählen, Sammelbefehl und Rechte kommen von anderen Features. Jedes Feld darf nil
///   sein: ohne Count sind Zahlen aus YouTrack unbekannt, ohne Move wird nicht verschoben, ohne Can entscheidet der
///   Tracker.
/// Unbekannte Zahlen sind cUnknown, nie 0.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Versions;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Version (YouTrack) oder Meilenstein (GitHub); bestimmt die Texte.</summary>
  TAtlasTrackerVersionKind = (Version, Milestone);
  /// <summary>Recht für einen Schritt: Version markieren, Issues verschieben.</summary>
  TAtlasTrackerVersionRight = (Release, Move);
  /// <summary>Antwort auf eine Rechtefrage; Unknown gilt wie Yes, der Tracker entscheidet.</summary>
  TAtlasTrackerVersionAllowed = (Unknown, Yes, No);
  /// <summary>Ergebnis des Sammellaufs für ein Issue. Open: nicht begonnen (Abbruch); Unclear: gesendet, aber ohne
  /// Antwort, der Tracker kann es geändert haben.</summary>
  TAtlasTrackerVersionMoveOutcome = (Open, Changed, Rejected, Unclear);
{$SCOPEDENUMS OFF}

  /// <summary>Versionsfeld eines YouTrack-Projekts; leer bei GitHub.</summary>
  TAtlasTrackerVersionField = record
    /// <summary>Id des Projektfelds.</summary>
    Id: string;
    /// <summary>Name des Felds („Fix versions“).</summary>
    Name: string;
    /// <summary>Übersetzter Name („Beheben in“); '' ohne.</summary>
    LocalName: string;
    /// <summary>Id des Versionssatzes; mehrere Projekte können sich einen teilen.</summary>
    BundleId: string;
    /// <summary>Mehrere Versionen je Issue (Feldtyp version[*]).</summary>
    Multi: Boolean;
    /// <summary>Name, den der Server in Abfragen angenommen hat; '' = noch nicht probiert.</summary>
    Query: string;
    /// <summary>Anzeigename: LocalName, sonst Name.</summary>
    function Caption: string;
    /// <summary>Heißt das Feld AName (Name oder LocalName, ohne Groß-/Kleinschreibung)?</summary>
    function Matches(const AName: string): Boolean;
  end;

  /// <summary>Zahlen einer Version. Blocked ist Teil von Open.</summary>
  TAtlasTrackerVersionCounts = record
  public const
    /// <summary>Anzahl nicht bekannt.</summary>
    cUnknown = -1;
    /// <summary>Kleinste Breite eines Teils im Balken.</summary>
    cMinShare = 2;
  public
    /// <summary>Offene Issues samt blockierten.</summary>
    Open: Integer;
    /// <summary>Erledigte Issues.</summary>
    Done: Integer;
    /// <summary>Offene Issues, die von einem offenen Issue abhängen.</summary>
    Blocked: Integer;
    /// <summary>Nur ein Teil der offenen Issues gelesen: „mindestens Blocked“.</summary>
    BlockedAtLeast: Boolean;
    /// <summary>Alles unbekannt.</summary>
    class function Unknown: TAtlasTrackerVersionCounts; static;
    /// <summary>Open und Done bekannt?</summary>
    function Known: Boolean;
    /// <summary>Open + Done; 0, wenn unbekannt.</summary>
    function Total: Integer;
    /// <summary>Breiten von erledigt, offen (ohne blockiert) und blockiert in einem Balken; Summe = AWidth. Alles 0
    /// ohne Zahlen oder ohne Issues. Teile über 0 sind mindestens cMinShare breit, soweit der Platz reicht.</summary>
    function Shares(AWidth: Integer): TArray<Integer>;
  end;

  /// <summary>Eine Version bzw. ein Meilenstein.</summary>
  TAtlasTrackerVersion = record
    /// <summary>YouTrack: Id des Werts; GitHub: Nummer des Meilensteins.</summary>
    Id: string;
    /// <summary>Name der Version bzw. Titel des Meilensteins.</summary>
    Name: string;
    /// <summary>Tag des Releases ohne Uhrzeit; 0 = ohne.</summary>
    ReleaseDate: TDateTime;
    /// <summary>Als veröffentlicht markiert bzw. geschlossen.</summary>
    Released: Boolean;
    /// <summary>Im Tracker archiviert (nur YouTrack).</summary>
    Archived: Boolean;
    /// <summary>Reihenfolge im Tracker (YouTrack ordinal, GitHub Nummer).</summary>
    Ordinal: Integer;
    /// <summary>Seite im Browser; '' ohne.</summary>
    Page: string;
    /// <summary>Zahlen; unbekannt, solange nicht gezählt wurde.</summary>
    Counts: TAtlasTrackerVersionCounts;
  end;

  /// <summary>Stand aller nicht veröffentlichten Versionen eines Tracker-Projekts.</summary>
  TAtlasTrackerVersionSnapshot = record
    /// <summary>Versionen oder Meilensteine.</summary>
    Kind: TAtlasTrackerVersionKind;
    /// <summary>Einstellung versionField, mit der geladen wurde ('' = automatisch).</summary>
    Setting: string;
    /// <summary>Versionsfeld (YouTrack); leer bei GitHub.</summary>
    Field: TAtlasTrackerVersionField;
    /// <summary>Höchstens TAtlasTrackerVersionPlan.cMaxVersions, früheste zuerst.</summary>
    Versions: TArray<TAtlasTrackerVersion>;
    /// <summary>Weitere Versionen, die nicht gelesen wurden.</summary>
    More: Integer;
    /// <summary>Grund fehlender Zahlen; None = alle da oder kein Zählbaustein.</summary>
    CountsError: TAtlasCiFetchError;
    /// <summary>Abgerufen (UTC).</summary>
    Fetched: TDateTime;
    /// <summary>Platz der Version AId; -1 ohne.</summary>
    function IndexOf(const AId: string): Integer;
  end;

  /// <summary>Zählt die Treffer von AQuery, ohne sie zu laden. AQuery ist vollständig (mit „project: …“), nichts wird
  /// angehängt; höchstens ACall.TimeoutMs samt Wiederholungen. True mit ACount ≥ 0. False mit AError: Invalid genau
  /// dann, wenn der Server die Abfrage ablehnt (HTTP 400), „zählt noch“ ist Timeout. Im Hintergrund.</summary>
  TAtlasTrackerVersionCount = reference to function(const ACall: TAtlasTrackerCall; const AQuery: string;
    out ACount: Integer; out AError: TAtlasCiFetchError): Boolean;

  /// <summary>Auftrag an IAtlasTrackerVersions.Load.</summary>
  TAtlasTrackerVersionRequest = record
    /// <summary>Ziel, Transport und Zeitgrenze für alles zusammen.</summary>
    Call: TAtlasTrackerCall;
    /// <summary>Versionsfeld aus der Einstellung; '' = automatisch.</summary>
    Setting: string;
    /// <summary>Zuletzt angenommener Abfragename (aus dem Zwischenspeicher); '' ohne.</summary>
    KnownQuery: string;
    /// <summary>nil = Zahlen unbekannt.</summary>
    Count: TAtlasTrackerVersionCount;
  end;

  /// <summary>Was ein Sammellauf an den Issues ändert.</summary>
  TAtlasTrackerVersionMove = record
    /// <summary>Kennungen der Issues.</summary>
    Keys: TArray<string>;
    /// <summary>Befehl für jedes Issue: YouTrack „add {Fix versions} v2 remove {Fix versions} v1“, GitHub
    /// „milestone:"v2"“.</summary>
    Command: string;
  end;

  /// <summary>Ergebnis eines Sammellaufs für ein Issue.</summary>
  TAtlasTrackerVersionMoveItem = record
    /// <summary>Kennung des Issues.</summary>
    Key: string;
    /// <summary>Was mit dem Issue geschah.</summary>
    Outcome: TAtlasTrackerVersionMoveOutcome;
    /// <summary>Grund bei Rejected und Unclear in der Sprache der Oberfläche; sonst ''.</summary>
    Reason: string;
  end;

  /// <summary>Fortschritt aus dem Hintergrund: ADone von ATotal.</summary>
  TAtlasTrackerVersionProgress = reference to procedure(ADone, ATotal: Integer);

  /// <summary>Ändert höchstens MaxPerRun Issues wie in AMove, ohne Rückfrage (die Liste ist bestätigt), und liefert je
  /// Kennung einen Eintrag in der Reihenfolge der Kennungen. ACancelled wird mindestens zwischen zwei Anfragen
  /// gefragt; nicht begonnene Issues bleiben Open. Im Hintergrund.</summary>
  TAtlasTrackerVersionMover = reference to function(const ACall: TAtlasTrackerCall;
    const AMove: TAtlasTrackerVersionMove; const ACancelled: TFunc<Boolean>;
    const AProgress: TAtlasTrackerVersionProgress): TArray<TAtlasTrackerVersionMoveItem>;

  /// <summary>Recht im Projekt von ATarget; Hauptthread, ohne Netz, aus dem Zwischenspeicher.</summary>
  TAtlasTrackerVersionCan = reference to function(const ATarget: TAtlasTrackerTarget;
    ARight: TAtlasTrackerVersionRight): TAtlasTrackerVersionAllowed;

  /// <summary>Bausteine anderer Features; jedes Feld darf fehlen.</summary>
  TAtlasTrackerVersionBlocks = record
    /// <summary>Zählen; nil: Zahlen aus YouTrack unbekannt.</summary>
    Count: TAtlasTrackerVersionCount;
    /// <summary>Issues gesammelt ändern; nil: Verschieben gesperrt.</summary>
    Move: TAtlasTrackerVersionMover;
    /// <summary>Rechte; nil: alles erlaubt, der Tracker entscheidet.</summary>
    Can: TAtlasTrackerVersionCan;
    /// <summary>Höchstens so viele Issues je Aufruf von Move; 0 = Vorgabe von TAtlasTrackerVersionPlan.</summary>
    MaxPerRun: Integer;
  end;

  /// <summary>Versionen bzw. Meilensteine eines Trackers. Zustandslos; Load, OpenIssues und MarkReleased laufen im
  /// Hintergrund.</summary>
  IAtlasTrackerVersions = interface
    ['{C1B3E263-B0F4-4591-9CD5-594502922C2E}']
    /// <summary>Nicht veröffentlichte Versionen mit Zahlen. True auch ohne Zahlen (CountsError nennt den Grund);
    /// False mit AError ohne Liste. NotFound heißt nur: das Projekt hat kein Versionsfeld; ein unbekanntes oder
    /// verborgenes Projekt ist Unauthorized.</summary>
    function Load(const ARequest: TAtlasTrackerVersionRequest; out ASnapshot: TAtlasTrackerVersionSnapshot;
      out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Abfrage „offene Issues der Version“ ohne Projekt, für TAtlasTrackerTarget.Query.</summary>
    function OpenQuery(const AField: TAtlasTrackerVersionField; const AVersion: TAtlasTrackerVersion): string;
    /// <summary>Kennung und Titel der offenen Issues von AVersion, höchstens AMax.</summary>
    function OpenIssues(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
      const AVersion: TAtlasTrackerVersion; AMax: Integer; out AIssues: TArray<TAtlasTrackerIssue>;
      out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Änderung, die AKeys von AFrom nach ATo bringt; andere Versionen am Issue bleiben.</summary>
    function MoveOf(const AField: TAtlasTrackerVersionField; const AFrom, ATo: TAtlasTrackerVersion;
      const AKeys: TArray<string>): TAtlasTrackerVersionMove;
    /// <summary>AVersion als veröffentlicht markieren bzw. den Meilenstein schließen.</summary>
    function MarkReleased(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
      const AVersion: TAtlasTrackerVersion): TAtlasTrackerWriteResult;
  end;

implementation

uses
  System.Math;

const
  /// <summary>Teile des Balkens: erledigt, offen, blockiert.</summary>
  cShareCount = 3;

/// <summary>Platz des größten Werts in AParts; bei Gleichstand der erste.</summary>
function LargestOf(const AParts: TArray<Integer>): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 1 to High(AParts) do
  begin
    if AParts[mIndex] > AParts[Result] then
    begin
      Result := mIndex;
    end;
  end;
end;

{ TAtlasTrackerVersionField }

function TAtlasTrackerVersionField.Caption: string;
begin
  Result := LocalName;
  if Result = '' then
  begin
    Result := Name;
  end;
end;

function TAtlasTrackerVersionField.Matches(const AName: string): Boolean;
begin
  Result := (Trim(AName) <> '') and (SameText(Trim(AName), Name) or SameText(Trim(AName), LocalName));
end;

{ TAtlasTrackerVersionCounts }

class function TAtlasTrackerVersionCounts.Unknown: TAtlasTrackerVersionCounts;
begin
  Result.Open := cUnknown;
  Result.Done := cUnknown;
  Result.Blocked := cUnknown;
  Result.BlockedAtLeast := False;
end;

function TAtlasTrackerVersionCounts.Known: Boolean;
begin
  Result := (Open >= 0) and (Done >= 0);
end;

function TAtlasTrackerVersionCounts.Total: Integer;
begin
  Result := 0;
  if Known then
  begin
    Result := Open + Done;
  end;
end;

function TAtlasTrackerVersionCounts.Shares(AWidth: Integer): TArray<Integer>;
var
  mParts: TArray<Integer>;
  mBlocked, mLargest, mIndex, mRest, mMissing: Integer;
begin
  Result := TArray<Integer>.Create(0, 0, 0);
  if (Total = 0) or (AWidth <= 0) then
  begin
    Exit;
  end;
  mBlocked := EnsureRange(Blocked, 0, Open);
  mParts := TArray<Integer>.Create(Done, Open - mBlocked, mBlocked);
  mLargest := LargestOf(mParts);
  mRest := AWidth;
  for mIndex := 0 to cShareCount - 1 do
  begin
    Result[mIndex] := Integer(Int64(mParts[mIndex]) * AWidth div Total);
    Dec(mRest, Result[mIndex]);
  end;
  Inc(Result[mLargest], mRest);
  // Kleine Teile auf Kosten des größten verbreitern, solange auch der sichtbar bleibt.
  for mIndex := 0 to cShareCount - 1 do
  begin
    mMissing := cMinShare - Result[mIndex];
    if (mIndex <> mLargest) and (mParts[mIndex] > 0) and (mMissing > 0) and
      (Result[mLargest] - mMissing >= cMinShare) then
    begin
      Inc(Result[mIndex], mMissing);
      Dec(Result[mLargest], mMissing);
    end;
  end;
end;

{ TAtlasTrackerVersionSnapshot }

function TAtlasTrackerVersionSnapshot.IndexOf(const AId: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Versions) do
  begin
    if Versions[mIndex].Id = AId then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

end.
