/// <summary>Vertrag der Rechnung hinter dem Fenster „Atlas-Lokaler Verlauf“: Zeitleiste, Dateien eines Stands und
/// Rücknahme.</summary>
/// <remarks>
/// #4005: Das Fenster zeigt oben die Stände, darunter die Dateien des gewählten Stands. Zu jeder Datei steht,
/// was sich vom Stand bis jetzt geändert hat; als „jetzt“ zählt der ungespeicherte Puffer vor der Platte. Die Rücknahme
/// ist ein Workspace-Edit: Eine Datei bekommt den Text des Stands, eine seitdem gelöschte entsteht neu. Atlas löscht
/// dabei nichts; Dateien, deren damaligen Inhalt der Verlauf nicht kennt, bleiben unangetastet und stehen in Skipped.
/// </remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Contract.Plan;

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits;

type
{$SCOPEDENUMS ON}
  /// <summary>Auswahl über der Zeitleiste.</summary>
  TAtlasLocalHistoryShow = (
    /// <summary>Alle Stände.</summary>
    All,
    /// <summary>Nur Marken.</summary>
    Marks,
    /// <summary>Marken der Builds.</summary>
    Build,
    /// <summary>Marken der Testläufe.</summary>
    Tests,
    /// <summary>Marken vor Atlas-Umbauten, Befehlen der Versionsverwaltung und Rücknahmen.</summary>
    Edits,
    /// <summary>Marken des Benutzers.</summary>
    Own);

  /// <summary>Datei zum Stand verglichen mit jetzt.</summary>
  TAtlasLocalHistoryDifference = (
    /// <summary>Noch nicht gemessen.</summary>
    Waiting,
    /// <summary>Gleicher Text.</summary>
    Same,
    /// <summary>Anderer Text; Added und Removed zählen die Zeilen.</summary>
    Changed,
    /// <summary>Es gab sie zum Stand, jetzt nicht mehr.</summary>
    Missing,
    /// <summary>Es gab sie weder zum Stand noch gibt es sie jetzt.</summary>
    Gone,
    /// <summary>Es gab sie zum Stand nicht, jetzt schon.</summary>
    Created,
    /// <summary>Es gibt sie, aber der Verlauf kennt ihren damaligen Inhalt nicht.</summary>
    Unknown,
    /// <summary>Der Inhalt von damals oder jetzt ist nicht lesbar; Error nennt den Grund.</summary>
    Unreadable);

  /// <summary>Warum die Rücknahme eine Datei nicht anfasst.</summary>
  TAtlasLocalHistorySkip = (
    /// <summary>Zum Stand gab es sie nicht; Atlas löscht nichts.</summary>
    Created,
    /// <summary>Der Verlauf kennt ihren damaligen Inhalt nicht.</summary>
    Unknown,
    /// <summary>Der Inhalt von damals oder jetzt ist nicht lesbar.</summary>
    Unreadable,
    /// <summary>Die Datei steht nur noch unverändert im Editor: Speichern legt sie wieder an.</summary>
    Unsaved,
    /// <summary>Die Datei ist jetzt anders kodiert, und Zeichen von damals gingen dabei verloren.</summary>
    Encoding,
    /// <summary>Der Verlauf hält sie nach den jetzigen Regeln nicht mehr fest (Maske, Ausgabeordner): Die Marke „vor
    /// Rücknahme“ bekäme ihren jetzigen Inhalt nicht mit.</summary>
    Excluded,
    /// <summary>Sie ist jetzt größer, als der Verlauf festhält; sonst wie Excluded.</summary>
    TooLarge);
{$SCOPEDENUMS OFF}

  /// <summary>Text eines Stands, wie ihn die Zeitleiste zeigt; die Suche nimmt denselben.</summary>
  TAtlasLocalHistoryCaption = reference to function(const AEntry: TAtlasLocalHistoryEntry): string;

  /// <summary>Was die Zeitleiste zeigt.</summary>
  TAtlasLocalHistoryQuery = record
    /// <summary>Auswahl nach Art.</summary>
    Show: TAtlasLocalHistoryShow;
    /// <summary>Teil des gezeigten Textes oder eines Dateinamens mit Pfad ab dem Ordner; '' = alles.</summary>
    Search: string;
  end;

  /// <summary>Zahlen der Statuszeile.</summary>
  TAtlasLocalHistoryTotals = record
    /// <summary>Alle Stände, auch die Marken.</summary>
    Stands: Integer;
    /// <summary>Davon Marken.</summary>
    Marks: Integer;
    /// <summary>Kalendertage vom ältesten Stand bis heute, beide mitgezählt; 0 ohne Stand.</summary>
    Days: Integer;
    /// <summary>Platz der gepackten Inhalte.</summary>
    Bytes: Int64;
  end;

  /// <summary>Gemessener Unterschied einer Datei.</summary>
  TAtlasLocalHistoryMeasure = record
    /// <summary>Art.</summary>
    Difference: TAtlasLocalHistoryDifference;
    /// <summary>Zeilen, die seit dem Stand dazukamen (nur Changed).</summary>
    Added: Integer;
    /// <summary>Zeilen, die seit dem Stand wegfielen (nur Changed).</summary>
    Removed: Integer;
    /// <summary>Grund in der Sprache der Oberfläche (nur Unreadable).</summary>
    Error: string;
  end;

  /// <summary>Eine Datei des gewählten Stands.</summary>
  TAtlasLocalHistoryFileRow = record
    /// <summary>Voller Pfad.</summary>
    FileName: string;
    /// <summary>Pfad ab dem Ordner des Verlaufs.</summary>
    Relative: string;
    /// <summary>Kennt der Verlauf die Datei zum Stand?</summary>
    Known: Boolean;
    /// <summary>Version zum Stand; ohne Known leer.</summary>
    Version: TAtlasLocalHistoryVersion;
    /// <summary>Ohne Known: Die erste Version ist ein Ausgangsstand, es gab die Datei also vielleicht schon.</summary>
    Baseline: Boolean;
    /// <summary>Die Datei änderte sich mit diesem Stand; sonst erst danach.</summary>
    OfEntry: Boolean;
    /// <summary>Kennzeichen des jetzigen Inhalts: Gleiche Datei, gleiche Version und gleiches Kennzeichen haben
    /// denselben Unterschied.</summary>
    NowKey: string;
    /// <summary>Unterschied zu jetzt.</summary>
    Measure: TAtlasLocalHistoryMeasure;
  end;

  /// <summary>Auftrag für eine Rücknahme.</summary>
  TAtlasLocalHistoryRestoreRequest = record
    /// <summary>Kennung des Stands.</summary>
    EntryId: Integer;
    /// <summary>Nur diese Datei; '' = alle Dateien des Verlaufs.</summary>
    FileName: string;
    /// <summary>Texte aller offenen Puffer des Ordners.</summary>
    Buffers: TArray<TAtlasLocalHistoryBuffer>;
  end;

  /// <summary>Text einer Datei, von dem die Rücknahme ausgeht.</summary>
  TAtlasLocalHistoryBase = record
    /// <summary>Voller Pfad.</summary>
    FileName: string;
    /// <summary>Text im Puffer bzw. auf der Platte; '' für eine Datei, die neu entsteht.</summary>
    Text: string;
  end;

  /// <summary>Datei, die die Rücknahme nicht anfasst.</summary>
  TAtlasLocalHistorySkipped = record
    /// <summary>Voller Pfad.</summary>
    FileName: string;
    /// <summary>Pfad ab dem Ordner des Verlaufs.</summary>
    Relative: string;
    /// <summary>Grund.</summary>
    Reason: TAtlasLocalHistorySkip;
    /// <summary>Einzelheit in der Sprache der Oberfläche (nur Unreadable).</summary>
    Error: string;
  end;

  /// <summary>Geplante Rücknahme.</summary>
  TAtlasLocalHistoryRestore = record
    /// <summary>Der Stand; Id 0, wenn es ihn nicht mehr gibt.</summary>
    Entry: TAtlasLocalHistoryEntry;
    /// <summary>Änderungen und neue Dateien; leer, wenn schon alles dem Stand entspricht.</summary>
    Edit: TLspWorkspaceEdit;
    /// <summary>Je geänderter oder neuer Datei der Text, für den Edit gilt.</summary>
    Bases: TArray<TAtlasLocalHistoryBase>;
    /// <summary>Unterschiedliche Dateien, die bleiben, wie sie sind.</summary>
    Skipped: TArray<TAtlasLocalHistorySkipped>;
  end;

  /// <summary>Rechnung hinter dem Fenster. Zustandslos; was Dateien liest, gehört in den Hintergrund.</summary>
  IAtlasLocalHistoryPlan = interface
    ['{C2E0BE5B-9A54-4C0B-8C4B-6D4B2D0F4C37}']
    /// <summary>Gezeigte Stände, der neueste zuerst. AQuery.Search trifft den Text ACaption oder eine Datei des
    /// Stands; ARoot ist der Ordner des Verlaufs.</summary>
    function Entries(const AIndex: TAtlasLocalHistoryIndex; const AQuery: TAtlasLocalHistoryQuery;
      const ARoot: string; const ACaption: TAtlasLocalHistoryCaption): TArray<TAtlasLocalHistoryEntry>;
    /// <summary>Zahlen der Statuszeile zur Zeit ANowUtc; ABytes ist der Platz der Ablage.</summary>
    function Totals(const AIndex: TAtlasLocalHistoryIndex; ABytes: Int64;
      const ANowUtc: TDateTime): TAtlasLocalHistoryTotals;
    /// <summary>Dateien des Stands AEntryId, dahinter die, die sich seitdem geändert haben, beide nach Pfad. ABuffers
    /// sind die ungespeicherten Puffer. Fragt Schreibzeiten ab: nur im Hintergrund.</summary>
    function Files(const AIndex: TAtlasLocalHistoryIndex; const ARoot: string; AEntryId: Integer;
      const ABuffers: TArray<TAtlasLocalHistoryBuffer>): TArray<TAtlasLocalHistoryFileRow>;
    /// <summary>ARow mit gemessenem Unterschied und dem Kennzeichen des dabei gelesenen Inhalts. Liest beide Inhalte:
    /// nur im Hintergrund.</summary>
    function Measure(const AHistory: IAtlasLocalHistory; const ARow: TAtlasLocalHistoryFileRow;
      const ABuffers: TArray<TAtlasLocalHistoryBuffer>): TAtlasLocalHistoryFileRow;
    /// <summary>Plant die Rücknahme ARequest. Liest alle beteiligten Inhalte: nur im Hintergrund.</summary>
    function Restore(const AHistory: IAtlasLocalHistory;
      const ARequest: TAtlasLocalHistoryRestoreRequest): TAtlasLocalHistoryRestore;
    /// <summary>Umgang mit nicht offenen Dateien, damit sich ARestore zurücknehmen lässt: AWanted nur, wenn das
    /// Änderungsprotokoll läuft (AJournal) und mehr als eine Datei aufnimmt, sonst im Editor. Mit einem Formular immer
    /// auf die Platte: Eine Unit zu öffnen lädt ihr Formular mit dem jetzigen Stand in den Designer, und der
    /// überschreibt später das Zurückgenommene.</summary>
    function Policy(const ARestore: TAtlasLocalHistoryRestore; AWanted: TAtlasUnopenedPolicy;
      AJournal: Boolean): TAtlasUnopenedPolicy;
  end;

implementation

end.
