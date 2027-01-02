/// <summary>Zugriff auf Versionen (YouTrack) und Meilensteine (GitHub) eines Tracker-Projekts.</summary>
/// <remarks>
/// - TAtlasTrackerVersionSnapshot: alle nicht veröffentlichten Versionen eines Projekts samt Versionsfeld.
/// - IAtlasTrackerVersions: lesen, offene Issues nennen, als veröffentlicht markieren; umgesetzt in
///   Atlas.IDE.Tracker.Issues.Internals.YouTrackVersions und …GitHubVersions. Reine Regeln (Feldwahl, Reihenfolge)
///   stehen in Atlas.IDE.Tracker.Issues.Internals.VersionsPlan.
/// - TAtlasTrackerVersionCount: Zählen über den Anbieter des Trackers; ohne ist jede Zahl aus YouTrack unbekannt.
/// - TAtlasTrackerVersionMover: Verschieben über die Befehle des Anbieters; ohne ist es gesperrt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.VersionsAccess;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Versions;

type
{$SCOPEDENUMS ON}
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
    /// <summary>Werte in der Antwort des Servers, auch unlesbare; nur beim Laden gefüllt.</summary>
    Listed: Integer;
    /// <summary>Name, den der Server in Abfragen angenommen hat; '' = noch nicht probiert.</summary>
    Query: string;
    /// <summary>Anzeigename: LocalName, sonst Name.</summary>
    function Caption: string;
    /// <summary>Heißt das Feld AName (Name oder LocalName, ohne Groß-/Kleinschreibung)?</summary>
    function Matches(const AName: string): Boolean;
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
    /// <summary>Weitere offene Versionen, ungezählt: nur Ziele beim Verschieben.</summary>
    Later: TArray<TAtlasTrackerVersion>;
    /// <summary>Grund fehlender Zahlen; None = alle da oder nicht gezählt.</summary>
    CountsError: TAtlasCiFetchError;
    /// <summary>Abgerufen (UTC).</summary>
    Fetched: TDateTime;
    /// <summary>Platz der Version AId; -1 ohne.</summary>
    function IndexOf(const AId: string): Integer;
    /// <summary>So viele weitere Versionen zeigt die Ansicht nicht (Later).</summary>
    function More: Integer;
  end;

  /// <summary>Zählt die Treffer von AQuery, ohne sie zu laden. AQuery ist vollständig (mit „project: …“), nichts wird
  /// angehängt; höchstens ACall.TimeoutMs samt Wiederholungen. True mit ACount ≥ 0 oder cAtlasCountUnknown, wenn der
  /// Tracker die Abfrage annimmt, aber noch zählt. False mit AError; lehnt er sie ab (HTTP 400), ist es Invalid. Im
  /// Hintergrund.</summary>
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

  /// <summary>Ändert höchstens cAtlasBulkMaxIssues Issues wie in AMove, ohne Rückfrage (die Liste ist bestätigt), und
  /// liefert je Kennung einen Eintrag in der Reihenfolge der Kennungen. ACancelled wird mindestens zwischen zwei Issues
  /// gefragt; nicht begonnene Issues bleiben Open. Im Hintergrund.</summary>
  TAtlasTrackerVersionMover = reference to function(const ACall: TAtlasTrackerCall;
    const AMove: TAtlasTrackerVersionMove; const ACancelled: TFunc<Boolean>;
    const AProgress: TAtlasTrackerVersionProgress): TArray<TAtlasTrackerVersionMoveItem>;

  /// <summary>Versionen bzw. Meilensteine eines Trackers. Zustandslos; Load, OpenIssues und MarkReleased laufen im
  /// Hintergrund.</summary>
  IAtlasTrackerVersions = interface
    ['{C1B3E263-B0F4-4591-9CD5-594502922C2E}']
    /// <summary>Nicht veröffentlichte Versionen mit Zahlen. True auch ohne Zahlen (CountsError nennt den Grund);
    /// False mit AError ohne Liste. NotFound heißt nur: das Projekt hat kein Versionsfeld; ein unbekanntes oder
    /// verborgenes Projekt ist Unauthorized.</summary>
    function Load(const ARequest: TAtlasTrackerVersionRequest; out ASnapshot: TAtlasTrackerVersionSnapshot;
      out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Abfrage „offene Issues der Version“ ohne Projekt, für TAtlasTrackerTarget.Query; '', wenn sich ihr
    /// Name in der Suchsprache nicht schreiben lässt (dann Version.Page).</summary>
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

function TAtlasTrackerVersionSnapshot.More: Integer;
begin
  Result := Length(Later);
end;

end.
