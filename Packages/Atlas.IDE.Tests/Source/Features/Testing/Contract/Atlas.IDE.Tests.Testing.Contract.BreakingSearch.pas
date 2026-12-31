/// <summary>Ergebnis der Suche nach dem verursachenden Commit bzw. der verursachenden Änderung für das Fenster.
/// </summary>
/// <remarks>
/// Ergebnis der Suche nach dem Commit (#3932) bzw. dem Änderungsblock (#4003), der einen Test rot macht, für das
/// Fenster; Texte, Zeilen und Knöpfe bereitet der Ablauf vor (Atlas.IDE.Tests.Testing.BreakingReport), das Fenster
/// zeigt sie nur.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.BreakingSearch;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Was gesucht wird.</summary>
  TAtlasBreakingKind = (
    /// <summary>Der Commit seit dem letzten guten Stand (find_breaking_commit).</summary>
    Commit,
    /// <summary>Der Block unter den nicht eingecheckten Änderungen (find_breaking_change).</summary>
    Change);

  /// <summary>Wahl im Fenster mit dem Ergebnis.</summary>
  TAtlasBreakingChoice = (
    /// <summary>Geschlossen.</summary>
    Close,
    /// <summary>Dateien des Commits zeigen.</summary>
    Open,
    /// <summary>Unterschiede des Commits bzw. der Blöcke zeigen.</summary>
    Compare,
    /// <summary>Anderen guten Stand angeben und erneut suchen.</summary>
    ChooseGood,
    /// <summary>Verursachende Blöcke zurücknehmen.</summary>
    Revert);
{$SCOPEDENUMS OFF}

  /// <summary>Zeile der Liste.</summary>
  TAtlasBreakingRow = record
    /// <summary>Nummer.</summary>
    Step: string;
    /// <summary>Commit, Zahl der zurückgenommenen Blöcke oder Stelle eines Blocks.</summary>
    Subject: string;
    /// <summary>Ergebnis des Laufs bzw. Inhalt des Blocks.</summary>
    Outcome: string;
    /// <summary>In der Fehlerfarbe?</summary>
    Failed: Boolean;
    /// <summary>Die Zeile, die beim Öffnen ausgewählt ist (Verursacher).</summary>
    Selected: Boolean;
  end;

  /// <summary>Knopf unter der Liste; der erste ist die Vorgabe (Enter).</summary>
  TAtlasBreakingAction = record
    /// <summary>Beschriftung.</summary>
    Caption: string;
    /// <summary>Was der Knopf wählt.</summary>
    Choice: TAtlasBreakingChoice;
  end;

  /// <summary>Was das Fenster zeigt.</summary>
  TAtlasBreakingInfo = record
    /// <summary>Titel des Fensters.</summary>
    Title: string;
    /// <summary>Aussage, z. B. „Verursacher: c57e8c4 …“.</summary>
    Summary: string;
    /// <summary>Ist die Aussage ein Fehler (Suche ohne Ergebnis)?</summary>
    IsError: Boolean;
    /// <summary>Überschriften der drei Spalten.</summary>
    Columns: TArray<string>;
    /// <summary>Zeilen der Liste; leer = keine Liste.</summary>
    Rows: TArray<TAtlasBreakingRow>;
    /// <summary>„3 Stände gebaut (23 Commits im Bereich) · 7 min“; '' = keine Zeile.</summary>
    Stats: string;
    /// <summary>Knöpfe vor „Schließen“.</summary>
    Actions: TArray<TAtlasBreakingAction>;
  end;

  /// <summary>Fenster der Suchen; die Shell stellt sie bereit. Nur im Hauptthread.</summary>
  IAtlasBreakingWindows = interface
    ['{5B1E0C7A-3D42-4F0B-9A16-7E8C2D94F1B3}']
    /// <summary>Ergebnis AInfo zeigen; Close ohne Fenster.</summary>
    function Report(const AInfo: TAtlasBreakingInfo): TAtlasBreakingChoice;
    /// <summary>Unter dem Titel ATitle mit APrompt nach einem anderen guten Stand fragen, vorbelegt mit ARevision;
    /// False beim Abbrechen.</summary>
    function AskGoodState(const ATitle, APrompt: string; var ARevision: string): Boolean;
    /// <summary>Unterschiede ALines unter dem Titel ATitle zeigen.</summary>
    procedure ShowDiff(const ATitle: string; const ALines: TArray<string>);
  end;

implementation

end.
