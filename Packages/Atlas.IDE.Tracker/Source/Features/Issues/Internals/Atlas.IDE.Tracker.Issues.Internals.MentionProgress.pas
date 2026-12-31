/// <summary>Reihenfolge, in der die Nennungen offener Issues entstehen: Datei, Tracker, Server.</summary>
/// <remarks>
/// Je Tracker ein Stand (#2139), ohne IDE und ohne Uhr: Next sagt, was als
/// Nächstes im Hintergrund zu tun ist, Take… trägt das Ergebnis ein.
/// - Load: Stand von der Platte (Atlas.IDE.Tracker.Issues.Internals.MentionStore).
/// - Fetch: offene Issues beim Tracker holen, wenn der Stand älter als eine Stunde
///   ist, Kommentare fehlen oder Expire sie verlangt („Jetzt abfragen“). Nach einem
///   Fehler bleibt der alte Stand, der nächste Versuch wartet cRetryMinutes; die
///   Zuordnung läuft mit dem alten Stand weiter. Ein Stand von der Platte wird
///   vorher einmal zugeordnet, auch wenn er alt ist: Bis tausend Issues geholt
///   sind, vergehen Minuten, so lange stünde sonst nichts da.
/// - Names: Namen vom Server zuordnen lassen, nach jedem neuen Stand und für jedes
///   andere aktive Projekt. War sein Index noch nicht fertig, kennt der Server das
///   Projekt noch nicht oder läuft er nicht, nach cNamesRetrySeconds noch einmal,
///   danach in doppelten Abständen bis zu cNamesDoublings-mal (gut fünf Minuten).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.MentionProgress;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.MentionStore;

type
{$SCOPEDENUMS ON}
  /// <summary>Nächste Arbeit im Hintergrund.</summary>
  TAtlasMentionStep = (
    /// <summary>Nichts zu tun.</summary>
    None,
    /// <summary>Stand von der Platte lesen.</summary>
    Load,
    /// <summary>Offene Issues beim Tracker holen.</summary>
    Fetch,
    /// <summary>Namen vom Server zuordnen lassen und die Nennungen neu bilden.</summary>
    Names);
{$SCOPEDENUMS OFF}

  /// <summary>Stand eines Trackers.</summary>
  TAtlasMentionProgress = record
  public const
    /// <summary>Wartezeit nach einem Fehler des Trackers.</summary>
    cRetryMinutes = 10;
    /// <summary>Wartezeit, bis der Server noch einmal gefragt wird.</summary>
    cNamesRetrySeconds = 20;
    /// <summary>So oft verdoppelt sich diese Wartezeit höchstens.</summary>
    cNamesDoublings = 4;
  public
    /// <summary>Der Stand von der Platte ist gelesen.</summary>
    Loaded: Boolean;
    /// <summary>Auszüge der offenen Issues.</summary>
    Issues: TAtlasOpenIssues;
    /// <summary>Grund des letzten Fehlschlags; None nach einem Erfolg.</summary>
    Error: TAtlasCiFetchError;
    /// <summary>„Jetzt abfragen“: neu holen, auch wenn der Stand frisch ist; bis zum nächsten Erfolg.</summary>
    Wanted: Boolean;
    /// <summary>Vorher keine neue Abfrage (UTC); 0 = keine Wartezeit.</summary>
    FetchAfter: TDateTime;
    /// <summary>Vorher für NamesProject keine neue Frage nach Namen (UTC); 0 = keine Wartezeit.</summary>
    NamesAfter: TDateTime;
    /// <summary>Aktives Projekt, für das die Namen zugeordnet sind.</summary>
    NamesProject: string;
    /// <summary>Die Namen sind für Issues und NamesProject vollständig zugeordnet.</summary>
    NamesKnown: Boolean;
    /// <summary>Unvollständige Antworten hintereinander für NamesProject.</summary>
    NamesTries: Integer;
  private
    /// <summary>Es gibt einen Stand, zu dem noch nie Namen gefragt wurden.</summary>
    function StoredUnseen: Boolean;
  public
    /// <summary>Anfang: noch nichts gelesen.</summary>
    class function Start: TAtlasMentionProgress; static;
    /// <summary>Was jetzt zu tun ist; AProject ist das aktive Projekt, AComments: Kommentare durchsuchen.</summary>
    function Next(ANowUtc: TDateTime; const AProject: string; AComments: Boolean): TAtlasMentionStep;
    /// <summary>Kommt für AProject noch eine Zuordnung? False, wenn sie steht oder noch nie Issues ankamen und die
    /// Abfrage scheiterte.</summary>
    function Expects(const AProject: string): Boolean;
    /// <summary>Stand von der Platte.</summary>
    procedure TakeStored(const AIssues: TAtlasOpenIssues);
    /// <summary>Neuer Stand vom Tracker.</summary>
    procedure TakeFetched(const AIssues: TAtlasOpenIssues);
    /// <summary>Abfrage gescheitert; der alte Stand bleibt.</summary>
    procedure TakeFailure(AError: TAtlasCiFetchError; ANowUtc: TDateTime);
    /// <summary>Namen für AProject zugeordnet; AComplete False: Der Server antwortete nicht oder war nicht fertig.
    /// </summary>
    procedure TakeNames(const AProject: string; AComplete: Boolean; ANowUtc: TDateTime);
    /// <summary>Beim nächsten Mal neu holen, ohne Wartezeit.</summary>
    procedure Expire;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.DateUtils;

{ TAtlasMentionProgress }

class function TAtlasMentionProgress.Start: TAtlasMentionProgress;
begin
  Result := Default(TAtlasMentionProgress);
  Result.Issues := TAtlasOpenIssues.Empty;
end;

function TAtlasMentionProgress.Next(ANowUtc: TDateTime; const AProject: string;
  AComments: Boolean): TAtlasMentionStep;
begin
  Result := TAtlasMentionStep.None;
  if not Loaded then
  begin
    Result := TAtlasMentionStep.Load;
  end
  else if StoredUnseen then
  begin
    Result := TAtlasMentionStep.Names;
  end
  else if (Wanted or Issues.Due(ANowUtc, AComments)) and (ANowUtc >= FetchAfter) then
  begin
    Result := TAtlasMentionStep.Fetch;
  end
  else if (Issues.Fetched > 0) and (not SameText(NamesProject, AProject) or
    (not NamesKnown and (ANowUtc >= NamesAfter))) then
  begin
    Result := TAtlasMentionStep.Names;
  end;
end;

function TAtlasMentionProgress.StoredUnseen: Boolean;
begin
  Result := (Issues.Fetched > 0) and not NamesKnown and (NamesProject = '') and (NamesTries = 0);
end;

function TAtlasMentionProgress.Expects(const AProject: string): Boolean;
begin
  Result := not (NamesKnown and SameText(NamesProject, AProject)) and
    ((Error = TAtlasCiFetchError.None) or (Issues.Fetched > 0));
end;

procedure TAtlasMentionProgress.TakeStored(const AIssues: TAtlasOpenIssues);
begin
  Loaded := True;
  Issues := AIssues;
end;

procedure TAtlasMentionProgress.TakeFetched(const AIssues: TAtlasOpenIssues);
begin
  Issues := AIssues;
  Error := TAtlasCiFetchError.None;
  Wanted := False;
  FetchAfter := 0;
  NamesKnown := False;
  NamesTries := 0;
  NamesAfter := 0;
end;

procedure TAtlasMentionProgress.TakeFailure(AError: TAtlasCiFetchError; ANowUtc: TDateTime);
begin
  Error := AError;
  FetchAfter := IncMinute(ANowUtc, cRetryMinutes);
end;

procedure TAtlasMentionProgress.TakeNames(const AProject: string; AComplete: Boolean; ANowUtc: TDateTime);
begin
  if AComplete or not SameText(NamesProject, AProject) then
  begin
    NamesTries := 0;
  end;
  NamesProject := AProject;
  NamesKnown := AComplete;
  NamesAfter := 0;
  if not AComplete then
  begin
    NamesAfter := IncSecond(ANowUtc, cNamesRetrySeconds shl Min(NamesTries, cNamesDoublings));
    Inc(NamesTries);
  end;
end;

procedure TAtlasMentionProgress.Expire;
begin
  Wanted := True;
  FetchAfter := 0;
end;

end.
