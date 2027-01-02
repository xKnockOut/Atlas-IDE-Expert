/// <summary>Vertrag des Features „Änderungen prüfen“ (#2585): Anfrage, Antwort und Stand der Prüfung aller nicht
/// eingecheckten Änderungen.</summary>
/// <remarks>
/// Geprüft wird im laufenden Server mit atlas.server.checkChanges, in Scheiben: Nur so zählen ungespeicherte Puffer,
/// und der Index ist schon da. Das JSON dazu steht in Atlas.IDE.VersionControl.ChangesCheck.Internals.Protocol; Zählung
/// und die Frage, ob ein Ergebnis noch gilt, beantwortet IAtlasChangesCheckPlan (Providers.Plan). Der Ablauf
/// (Contract.Flow, Providers.Flow) bekommt beides aus der Shell. Nur Typen, kein Code.</remarks>
unit Atlas.IDE.VersionControl.ChangesCheck.Contract;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Schwere eines Befunds.</summary>
  TAtlasChangesCheckSeverity = (Error, Warning, Info, Hint);

  /// <summary>Art einer Änderung.</summary>
  TAtlasChangesCheckKind = (Modified, Added, Renamed, Deleted);

  /// <summary>Fehler einer Antwort.</summary>
  TAtlasChangesCheckError = (
    /// <summary>Kein Fehler.</summary>
    None,
    /// <summary>Der Ordner liegt in keiner Arbeitskopie von Git oder SVN.</summary>
    NoWorkingCopy,
    /// <summary>git bzw. svn fehlt.</summary>
    ToolMissing,
    /// <summary>Projekte oder Index laden noch; dieselbe Scheibe später noch einmal.</summary>
    IndexLoading,
    /// <summary>Alles andere, auch eine Antwort, die sich nicht lesen lässt.</summary>
    Failed,
    /// <summary>Der Server kennt den Lauf nicht mehr; von vorn beginnen.</summary>
    Expired);

  /// <summary>Stand der Prüfung.</summary>
  TAtlasChangesCheckState = (
    /// <summary>Kein gültiges Ergebnis.</summary>
    Idle,
    /// <summary>Wartet auf den Server.</summary>
    WaitingForServer,
    /// <summary>Wartet auf Projekte und Index des Servers.</summary>
    WaitingForIndex,
    /// <summary>Prüft.</summary>
    Running,
    /// <summary>Geprüft, nichts gefunden.</summary>
    Clean,
    /// <summary>Geprüft, mit Befunden.</summary>
    Findings);

  /// <summary>Befund in einer geänderten Datei.</summary>
  TAtlasChangesCheckFinding = record
    /// <summary>Kennung der Prüfregel.</summary>
    Rule: string;
    Severity: TAtlasChangesCheckSeverity;
    /// <summary>Zeile ab 0.</summary>
    Line: Integer;
    /// <summary>Meldung in der Sprache des Servers.</summary>
    Message: string;
  end;

  /// <summary>Geänderte Datei mit ihren Befunden.</summary>
  TAtlasChangesCheckFile = record
    /// <summary>Voller Pfad.</summary>
    FileName: string;
    Kind: TAtlasChangesCheckKind;
    /// <summary>False: Atlas prüft solche Dateien nicht (.md), oder es gibt sie nicht mehr.</summary>
    Checked: Boolean;
    Findings: TArray<TAtlasChangesCheckFinding>;
  end;

  /// <summary>Ungespeicherter Text einer Datei.</summary>
  TAtlasChangesCheckText = record
    /// <summary>Voller Pfad.</summary>
    FileName: string;
    Text: string;
  end;

  /// <summary>Anfrage nach einer Scheibe.</summary>
  TAtlasChangesCheckRequest = record
    /// <summary>Datei oder Ordner in der Arbeitskopie.</summary>
    Folder: string;
    /// <summary>Nur Befunde in geänderten Zeilen (vcs.checkChanges.changedLinesOnly).</summary>
    ChangedLines: Boolean;
    /// <summary>Nummer der ersten Datei; 0 beginnt einen neuen Lauf.</summary>
    From: Integer;
    /// <summary>Kennung des Laufs; mit From 0 der Lauf, den der neue ersetzt. '' ohne.</summary>
    Run: string;
    /// <summary>Gibt nur den Lauf Run im Server frei, ohne zu prüfen.</summary>
    Release: Boolean;
    /// <summary>Texte, die der Server nicht kennt; gelten nur mit From 0.</summary>
    Texts: TArray<TAtlasChangesCheckText>;
  end;

  /// <summary>Antwort auf eine Anfrage.</summary>
  TAtlasChangesCheckAnswer = record
    Error: TAtlasChangesCheckError;
    /// <summary>Grund eines Fehlers in Worten; '' unbekannt.</summary>
    Reason: string;
    /// <summary>Kennung des Laufs.</summary>
    Run: string;
    /// <summary>Wurzel der Arbeitskopie.</summary>
    Root: string;
    /// <summary>Anzahl der Dateien des Laufs.</summary>
    Total: Integer;
    /// <summary>Nummer der nächsten Datei.</summary>
    Next: Integer;
    /// <summary>Letzte Scheibe; der Server hat den Lauf freigegeben.</summary>
    Done: Boolean;
    /// <summary>Geänderte Projekt- und Konfigurationsdateien relativ zu Root, wegen derer die Kommandozeile alle Units
    /// prüft.</summary>
    Widened: TArray<string>;
    /// <summary>Dateien dieser Scheibe.</summary>
    Files: TArray<TAtlasChangesCheckFile>;
  end;

  /// <summary>Ergebnis eines Laufs, während der Prüfung das bisherige.</summary>
  TAtlasChangesCheckResult = record
    /// <summary>Nur geänderte Zeilen geprüft.</summary>
    ChangedLines: Boolean;
    /// <summary>Wurzel der Arbeitskopie; '' vor der ersten Antwort.</summary>
    Root: string;
    /// <summary>Anzahl der Dateien des Laufs.</summary>
    Total: Integer;
    /// <summary>Wie in TAtlasChangesCheckAnswer.</summary>
    Widened: TArray<string>;
    /// <summary>Geprüfte Dateien bis jetzt.</summary>
    Files: TArray<TAtlasChangesCheckFile>;
  end;

  /// <summary>Stand für die Statuszeile.</summary>
  TAtlasChangesCheckStatus = record
    State: TAtlasChangesCheckState;
    /// <summary>Bisher durchgesehene Dateien.</summary>
    Position: Integer;
    /// <summary>Anzahl der Dateien des Laufs; 0 vor der ersten Antwort.</summary>
    Total: Integer;
    /// <summary>Anzahl der Befunde.</summary>
    Findings: Integer;
    /// <summary>Ist ein Befund ein Fehler?</summary>
    HasErrors: Boolean;
  end;

  /// <summary>Anfrage und Antwort des Servers, Zählung und die Frage, ob ein Ergebnis noch gilt; ohne VCL und Open
  /// Tools API, ohne Zustand.</summary>
  IAtlasChangesCheckPlan = interface
    ['{B7D1F3A8-6C25-4E90-8A4F-35C9E2071BD6}']
    /// <summary>Name des Serverbefehls: atlas.server.checkChanges.</summary>
    function Command: string;
    /// <summary>Argumente von atlas.server.checkChanges zu ARequest.</summary>
    function Arguments(const ARequest: TAtlasChangesCheckRequest): string;
    /// <summary>Antwort AJson des Servers; Failed, wenn sie sich nicht lesen lässt.</summary>
    function Read(const AJson: string): TAtlasChangesCheckAnswer;
    /// <summary>Anfrage nach der Scheibe hinter AAnswer.</summary>
    function FollowUp(const ARequest: TAtlasChangesCheckRequest; const AAnswer: TAtlasChangesCheckAnswer):
      TAtlasChangesCheckRequest;
    /// <summary>AResult mit den Dateien aus AAnswer.</summary>
    function Joined(const AResult: TAtlasChangesCheckResult; const AAnswer: TAtlasChangesCheckAnswer):
      TAtlasChangesCheckResult;
    /// <summary>Clean oder Findings zum fertigen AResult; Idle, wenn keine Datei geprüft wurde.</summary>
    function StatusOf(const AResult: TAtlasChangesCheckResult): TAtlasChangesCheckStatus;
    /// <summary>Ungespeicherte Dateien aus AModified, deren Text in die Anfrage gehört: Quelltexte und Formulare, die
    /// der Server nicht schon mit ASynced kennt.</summary>
    function Unsent(const AModified, ASynced: TArray<string>): TArray<string>;
    /// <summary>Liegt AFileName in der geprüften Arbeitskopie?</summary>
    function Covers(const AResult: TAtlasChangesCheckResult; const AFileName: string): Boolean;
    /// <summary>Größe und Schreibzeit aller Dateien von AResult als Vergleichstext; '' ohne Dateien. Liest die Platte:
    /// im Hintergrund.</summary>
    function Stamp(const AResult: TAtlasChangesCheckResult): string;
    /// <summary>Wurde AFileName nach AUtc geschrieben?</summary>
    function WrittenSince(const AFileName: string; const AUtc: TDateTime): Boolean;
    /// <summary>Wurde eine der Dateien von AResult nach AUtc geschrieben? Liest die Platte: im Hintergrund.</summary>
    function AnyWrittenSince(const AResult: TAtlasChangesCheckResult; const AUtc: TDateTime): Boolean;
  end;

implementation

end.
