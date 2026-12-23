/// <summary>Contract des Features Symbolgeschichte (#2641): Geschichte einer Routine oder eines Typs über Commits,
/// Umbenennen und Verschieben.</summary>
/// <remarks>
/// Contract des Features Symbolgeschichte (#2641): Geschichte einer Routine oder eines Typs über die Commits, die
/// ihre Zeilen geändert haben, und über Umbenennen und Verschieben hinweg.
///
/// ISymbolHistoryVcs ist die Sicht des Features auf die Versionsverwaltung; der Host (Core.Hotspots) setzt sie mit
/// git bzw. svn um, das Feature startet selbst keine Prozesse. Pfade sind relativ zur Wurzel der Arbeitskopie mit
/// "/", Zeitpunkte in UTC. Mit SVN gibt es nur die Zeilengeschichte im heutigen Stand.</remarks>
unit Atlas.Common.History.Contract;

interface

uses
  System.SysUtils,
  Atlas.Common.Hotspots.Contract;

type
  /// <summary>Commit, der einen Zeilenbereich geändert hat, mit seinem Unterschied am Bereich.</summary>
  TSymbolLineCommit = record
    /// <summary>Git: Commit; SVN: Revisionsnummer.</summary>
    Revision: string;
    Author: string;
    /// <summary>UTC.</summary>
    Date: TDateTime;
    /// <summary>Ganze Nachricht.</summary>
    Message: string;
    /// <summary>Zeilen des Unified-Diffs (Git: nur der verfolgte Bereich, SVN: die ganze Datei).</summary>
    Patch: TArray<string>;
  end;

  /// <summary>Versionsverwaltung der Symbolgeschichte. Jede Methode der Umsetzung startet einen Prozess: nur aus
  /// einem Arbeitsthread aufrufen.</summary>
  ISymbolHistoryVcs = interface
    ['{4E2B9C71-8D3A-4F06-B5E1-7A9C2D4F6B83}']
    /// <summary>Art der Versionsverwaltung (Git oder Svn) dieser Umsetzung.</summary>
    function Kind: THotspotVcsKind;
    /// <summary>Wurzel der Arbeitskopie ohne abschließenden Trenner.</summary>
    function Root: string;
    /// <summary>Stand der Arbeitskopie (Git HEAD, SVN Revision); '' unbekannt.</summary>
    function Head: string;
    /// <summary>Commits, die die Zeilen AFirstLine..ALastLine (1-basiert) von APath im Stand ARevision ('' =
    /// heutiger Stand) geändert haben, neueste zuerst, höchstens AMaxCount; folgt Dateiumbenennungen. False, wenn git
    /// bzw. svn scheitert oder ARevision nicht unterstützt wird (SVN).</summary>
    function LineLog(const APath, ARevision: string; AFirstLine, ALastLine, AMaxCount: Integer;
      out ACommits: TArray<TSymbolLineCommit>): Boolean;
    /// <summary>Geänderte Dateien des Commits ARevision, Umbenennungen als Renamed mit OldPath. False ohne
    /// Unterstützung (SVN) oder wenn git scheitert.</summary>
    function CommitFiles(const ARevision: string; out AFiles: TArray<THotspotFileChange>): Boolean;
    /// <summary>Inhalt von APath im Stand ARevision bzw. mit ABefore im Stand davor; ARevision '' = übernommener
    /// Stand der Arbeitskopie (Git HEAD, SVN BASE). SVN kennt nur ''.</summary>
    function TextAt(const APath, ARevision: string; ABefore: Boolean; out AText: string): THotspotTextState;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Was ein Commit mit dem Symbol gemacht hat.</summary>
  TSymbolEventKind = (Changed, Introduced, Renamed, Moved);

  /// <summary>Warum die Suche vor der Einführung des Symbols endete: None = vollständig.</summary>
  TSymbolHistoryStop = (None, Limit, TimeLimit, Cancelled, Hops, NoHistory, Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Eintrag der Geschichte.</summary>
  TSymbolEvent = record
    Kind: TSymbolEventKind;
    Revision: string;
    Author: string;
    /// <summary>UTC.</summary>
    Date: TDateTime;
    /// <summary>Erste Zeile der Nachricht.</summary>
    Summary: string;
    /// <summary>Geänderte Zeilen im Bereich; -1 unbekannt.</summary>
    Added: Integer;
    Deleted: Integer;
    /// <summary>Kennungen aus der Nachricht (#123, owner/repo#123, ABC-123 am Anfang) ohne den Pull Request.
    /// </summary>
    Issues: TArray<string>;
    /// <summary>Teil von Issues, den die Nachricht mit Closes, Fixes oder Resolves schließt (#2588).</summary>
    Closes: TArray<string>;
    /// <summary>Pull Request aus der Nachricht (Merge-Commit, „(#418)“ am Ende des Titels); 0 ohne (#2588).
    /// </summary>
    PullRequest: Integer;
    /// <summary>Name des Symbols in diesem Commit (nach der Änderung).</summary>
    Symbol: string;
    /// <summary>Datei in diesem Commit; '' unbekannt (SVN).</summary>
    Path: string;
    /// <summary>Bei Renamed und Moved: Name und Datei davor.</summary>
    FromSymbol: string;
    FromPath: string;
    /// <summary>Bei Renamed und Moved: Ähnlichkeit der Rümpfe (0–1).</summary>
    Similarity: Double;
  end;

  /// <summary>Anfrage: Symbol, sein Bereich im heutigen Stand und die Grenzen.</summary>
  TSymbolHistoryRequest = record
    /// <summary>Name wie in der Datei (TFoo.Bar, Bar oder TFoo).</summary>
    Symbol: string;
    /// <summary>Datei relativ zur Wurzel der Arbeitskopie mit "/".</summary>
    Path: string;
    /// <summary>Bereich 1-basiert im heutigen Stand.</summary>
    FirstLine: Integer;
    LastLine: Integer;
    /// <summary>Routine (Umbenennen und Verschieben folgen nur Routinen).</summary>
    IsRoutine: Boolean;
    /// <summary>Höchstzahl der Einträge (1–200).</summary>
    Limit: Integer;
    FollowMoves: Boolean;
    /// <summary>Zeitlimit in ms; 0 = ohne.</summary>
    TimeoutMs: Integer;
    /// <summary>Abbruch durch den Client; nil = nie.</summary>
    Cancelled: TFunc<Boolean>;
    /// <summary>Schlüssel des Zwischenspeichers ohne Stand.</summary>
    function Key: string;
  end;

  TSymbolHistoryResult = record
    Symbol: string;
    Path: string;
    Kind: THotspotVcsKind;
    Head: string;
    /// <summary>Neueste zuerst.</summary>
    Events: TArray<TSymbolEvent>;
    Stop: TSymbolHistoryStop;
    /// <summary>Umbenennen und Verschieben verfolgt (Git und followMoves).</summary>
    FollowedMoves: Boolean;
    /// <summary>Aus dem Zwischenspeicher.</summary>
    Cached: Boolean;
  end;

  /// <summary>Dienst der Symbolgeschichte; merkt Ergebnisse je Stand. Threadsicher.</summary>
  ISymbolHistoryService = interface
    ['{9B1D4E62-3C7F-4A58-8E20-5F6A7B3C1D94}']
    /// <summary>Geschichte des Symbols nach ARequest; bei bekanntem Stand von AVcs aus dem Zwischenspeicher (Cached),
    /// abgebrochene und gescheiterte Läufe werden nicht gemerkt. Startet Prozesse: nur aus einem Arbeitsthread
    /// aufrufen.</summary>
    function Run(const AVcs: ISymbolHistoryVcs; const ARequest: TSymbolHistoryRequest): TSymbolHistoryResult;
    /// <summary>Gemerkte Ergebnisse.</summary>
    function CachedCount: Integer;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Art der Suche im Verlauf (#2289): Text, ganzes Wort oder regulärer Ausdruck.</summary>
  TTextHistoryMode = (Text, Word, Regex);
{$SCOPEDENUMS OFF}

  /// <summary>Suche im Verlauf (#2289): Commits, in denen ein Text dazukam oder verschwand.</summary>
  TTextHistoryQuery = record
    Text: string;
    Mode: TTextHistoryMode;
    IgnoreCase: Boolean;
    /// <summary>Datei relativ zur Wurzel der Arbeitskopie mit "/"; '' = ganzes Repository.</summary>
    Path: string;
    /// <summary>Höchstzahl der Commits (1–200).</summary>
    Limit: Integer;
    /// <summary>Nur die erste Elternlinie: Ein Merge zählt mit seinem Unterschied zum Hauptzweig („seit welchem
    /// Pull Request“) statt der Commits des Branchs.</summary>
    FirstParent: Boolean;
    /// <summary>Commit, ab dem die Suche rückwärts läuft; '' = heutiger Stand. Zum Fortsetzen Start des Ergebnisses.
    /// </summary>
    Start: string;
    /// <summary>So viele Commits ab Start sind schon geprüft; zum Fortsetzen Checked des Ergebnisses.</summary>
    Skip: Integer;
    /// <summary>Zeitgrenze in ms, danach kommt das bisherige Ergebnis; 0 = nur das Zeitlimit der
    /// Versionsverwaltung. Ein Stück der Suche wird immer fertig.</summary>
    TimeLimitMs: Integer;
    /// <summary>Nach so vielen ms muss die Antwort fertig sein, sonst bräche die Anfrage ohne Ergebnis ab: Kein
    /// Aufruf von git läuft darüber hinaus; 0 = ohne.</summary>
    RequestLimitMs: Integer;
    /// <summary>Commits im ersten Stück; 0 = Vorgabe. Zum Fortsetzen PartSize des Ergebnisses.</summary>
    PartSize: Integer;
    /// <summary>Abbruch durch den Client; nil = nie.</summary>
    Cancelled: TFunc<Boolean>;
  end;

  /// <summary>Zu prüfender Commit der Suche im Verlauf.</summary>
  TTextHistoryRevision = record
    Id: string;
    /// <summary>Name der gesuchten Datei nach diesem Commit; '' bei der Suche im ganzen Repository.</summary>
    Path: string;
    /// <summary>Ihr Name davor, wenn der Commit sie umbenannt hat; '' sonst.</summary>
    OldPath: string;
  end;

  /// <summary>Vorkommen des Suchtexts, die ein Commit in einer Datei hinzugefügt bzw. entfernt hat.</summary>
  TTextHistoryFile = record
    /// <summary>Pfad relativ zur Wurzel mit "/" (nach dem Commit; bei gelöschten Dateien davor).</summary>
    Path: string;
    Added: Integer;
    Removed: Integer;
  end;

  /// <summary>Commit, der die Zahl der Vorkommen geändert hat.</summary>
  TTextHistoryCommit = record
    Revision: string;
    Author: string;
    /// <summary>UTC.</summary>
    Date: TDateTime;
    /// <summary>Erste Zeile der Nachricht.</summary>
    Summary: string;
    /// <summary>Summe über alle Dateien.</summary>
    Added: Integer;
    Removed: Integer;
    Files: TArray<TTextHistoryFile>;
    /// <summary>Nicht alle Vorkommen gezählt: Unterschied zu groß, Binärdatei oder Muster zu aufwendig. Added und
    /// Removed sind dann zu klein.</summary>
    Uncounted: Boolean;
    /// <summary>Vorkommen nur zwischen Dateien verschoben: in Summe gleich viele dazu wie weg, in einer Datei
    /// nicht.</summary>
    function Moved: Boolean;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Warum die Suche im Verlauf vor dem ältesten Commit endete: None = alle geprüft, Failed = git ist
  /// unterwegs gescheitert.</summary>
  TTextHistoryStop = (None, Limit, TimeLimit, Cancelled, Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Ergebnis der Suche im Verlauf, auch ein Teil davon (Stop).</summary>
  TTextHistoryResult = record
    /// <summary>Treffer, neueste zuerst.</summary>
    Commits: TArray<TTextHistoryCommit>;
    /// <summary>Commit, ab dem gesucht wurde; '' ohne Commit.</summary>
    Start: string;
    /// <summary>Geprüfte Commits ab Start, samt den übersprungenen der Anfrage.</summary>
    Checked: Integer;
    /// <summary>Commits ab Start, die zur Anfrage gehören (ohne Merges bzw. erste Elternlinie, bei einem Pfad nur
    /// dessen Commits).</summary>
    Total: Integer;
    ElapsedMs: Int64;
    Stop: TTextHistoryStop;
    /// <summary>Flacher Klon: Commits vor seiner Grenze fehlen.</summary>
    Shallow: Boolean;
    /// <summary>Der Suchtext enthält Umlaute, und in den geprüften Commits ließen sich nicht alle ANSI-Units danach
    /// durchsuchen; UTF-8-Units schon.</summary>
    AnsiMissed: Boolean;
    /// <summary>Commits im nächsten Stück, zum Fortsetzen; 0, wenn alle geprüft sind.</summary>
    PartSize: Integer;
    /// <summary>Grund, wenn die Suche scheiterte: Meldung von git oder was am Suchtext nicht geht; '' ohne.</summary>
    Error: string;
  end;

  /// <summary>Versionsverwaltung der Suche im Verlauf (#2289); nur Git (git log -S bzw. -G). Die Umsetzung des
  /// Hosts bietet sie zusätzlich zu ISymbolHistoryVcs an (Supports). Startet Prozesse: nur aus einem Arbeitsthread
  /// aufrufen.</summary>
  ITextHistoryVcs = interface
    ['{7C3E9A14-5B2D-4F81-9E60-2A8D4C1B7F35}']
    /// <summary>Commits zu AQuery, neueste zuerst, mit den Vorkommen je Datei; an einer Grenze oder nach einem
    /// Abbruch die bis dahin gefundenen (AResult.Stop). False ohne Git, bei ungültiger Anfrage oder wenn git
    /// scheitert, bevor ein Commit geprüft ist (AResult.Error).</summary>
    function TextLog(const AQuery: TTextHistoryQuery; out AResult: TTextHistoryResult): Boolean;
  end;

  TSymbolHistory = record
  public
    /// <summary>"changed", "introduced", "renamed", "moved".</summary>
    class function EventKey(AKind: TSymbolEventKind): string; static;
    /// <summary>"", "limit", "timeLimit", "cancelled", "hops", "noHistory", "failed".</summary>
    class function StopKey(AStop: TSymbolHistoryStop): string; overload; static;
    /// <summary>"", "limit", "timeLimit", "cancelled", "failed".</summary>
    class function StopKey(AStop: TTextHistoryStop): string; overload; static;
  end;

implementation

{ TTextHistoryCommit }

function TTextHistoryCommit.Moved: Boolean;
var
  mFile: TTextHistoryFile;
begin
  Result := False;
  if Added <> Removed then
  begin
    Exit;
  end;
  for mFile in Files do
  begin
    if mFile.Added <> mFile.Removed then
    begin
      Exit(True);
    end;
  end;
end;

{ TSymbolHistoryRequest }

function TSymbolHistoryRequest.Key: string;
begin
  Result := LowerCase(Symbol) + #1 + LowerCase(Path) + #1 + IntToStr(FirstLine) + #1 + IntToStr(LastLine) + #1 +
    IntToStr(Limit) + #1 + BoolToStr(FollowMoves, True);
end;

{ TSymbolHistory }

class function TSymbolHistory.EventKey(AKind: TSymbolEventKind): string;
begin
  case AKind of
    TSymbolEventKind.Introduced:
      Result := 'introduced';
    TSymbolEventKind.Renamed:
      Result := 'renamed';
    TSymbolEventKind.Moved:
      Result := 'moved';
  else
    Result := 'changed';
  end;
end;

class function TSymbolHistory.StopKey(AStop: TSymbolHistoryStop): string;
begin
  case AStop of
    TSymbolHistoryStop.Limit:
      Result := 'limit';
    TSymbolHistoryStop.TimeLimit:
      Result := 'timeLimit';
    TSymbolHistoryStop.Cancelled:
      Result := 'cancelled';
    TSymbolHistoryStop.Hops:
      Result := 'hops';
    TSymbolHistoryStop.NoHistory:
      Result := 'noHistory';
    TSymbolHistoryStop.Failed:
      Result := 'failed';
  else
    Result := '';
  end;
end;

class function TSymbolHistory.StopKey(AStop: TTextHistoryStop): string;
begin
  Result := '';
  case AStop of
    TTextHistoryStop.None:
      ;
    TTextHistoryStop.Limit:
      Result := StopKey(TSymbolHistoryStop.Limit);
    TTextHistoryStop.TimeLimit:
      Result := StopKey(TSymbolHistoryStop.TimeLimit);
    TTextHistoryStop.Cancelled:
      Result := StopKey(TSymbolHistoryStop.Cancelled);
    TTextHistoryStop.Failed:
      Result := StopKey(TSymbolHistoryStop.Failed);
  end;
end;

end.
