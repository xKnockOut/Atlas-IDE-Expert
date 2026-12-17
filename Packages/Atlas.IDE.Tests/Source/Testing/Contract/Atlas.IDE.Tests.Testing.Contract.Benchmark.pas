/// <summary>Zeilen und Texte der Benchmark-Messung, die Ablauf und Fenster teilen.</summary>
/// <remarks>
/// Zeilen und Texte der Benchmark-Messung (#2622), die Ablauf und Fenster teilen.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.Benchmark;

interface

type
  /// <summary>Zeile der Tabelle im Fenster „Benchmark“: je gemessenem Test eine Zeile „jetzt“ und, wenn es einen
  /// früheren Stand gibt, darunter eine Zeile „letzter Commit“.</summary>
  TAtlasBenchmarkRow = record
    /// <summary>Voller Name des Tests aus dem Bericht (Unit.Fixture.Methode[.Fall]); bei der Zeile des früheren
    /// Stands der Name des Stands („letzter Commit 3fa81c2“).</summary>
    Caption: string;
    /// <summary>„2,12 s“, „85,0 ms“.</summary>
    Median: string;
    /// <summary>„±0,05“ in der Einheit des Medians.</summary>
    Spread: string;
    /// <summary>„2,05 … 2,21“ in der Einheit des Medians.</summary>
    Range: string;
    /// <summary>Zahl der Läufe, bei Ausreißern „6 von 7“.</summary>
    Runs: string;
    /// <summary>Nur in der Zeile „jetzt“: „−12 % schneller · belastbar (Bereiche überlappen nicht)“.</summary>
    Change: string;
    /// <summary>Zeile des früheren Stands (eingerückt dargestellt).</summary>
    Before: Boolean;
  end;

  /// <summary>Inhalt des Fensters „Benchmark“.</summary>
  TAtlasBenchmarkView = record
    /// <summary>„TBenchIndex.BuildBase (1 Aufwärmlauf + 7 Läufe)“.</summary>
    Title: string;
    Rows: TArray<TAtlasBenchmarkRow>;
    /// <summary>Hinweise unter der Tabelle: verworfene Ausreißer, fehlgeschlagene Läufe, Grundlage des
    /// Vergleichs.</summary>
    Notes: TArray<string>;
  end;

  /// <summary>Texte der Auswertung (Marke, Tabelle, Hinweise) in der Sprache der Oberfläche; die Platzhalter stehen
  /// bei den Feldern.</summary>
  TAtlasBenchmarkTexts = record
    /// <summary>Marke der Testlinse: „Median %s ±%s“ (Median, Streuung).</summary>
    Mark: string;
    /// <summary>Marke an einer Fixture: „%d Benchmarks gemessen“.</summary>
    MarkFixture: string;
    /// <summary>Marke während der Messung: „Benchmark läuft … %d/%d“ (laufender Start, alle).</summary>
    MarkRunning: string;
    /// <summary>„%s schneller“ mit dem Betrag in Prozent („12 %“).</summary>
    Faster: string;
    /// <summary>„%s langsamer“.</summary>
    Slower: string;
    /// <summary>Kein Unterschied von Belang: „unverändert“.</summary>
    Unchanged: string;
    /// <summary>„belastbar (Bereiche überlappen nicht)“.</summary>
    ReliableApart: string;
    /// <summary>„belastbar (Rangtest)“.</summary>
    ReliableRank: string;
    /// <summary>„nicht belastbar“.</summary>
    NotReliable: string;
    /// <summary>„Streuung gering“.</summary>
    SpreadLow: string;
    /// <summary>„Streuung hoch“.</summary>
    SpreadHigh: string;
    /// <summary>Name des früheren Stands: „letzter Commit %s“.</summary>
    BasisCommit: string;
    /// <summary>Ohne Versionsverwaltung: „letzte Messung“.</summary>
    BasisLast: string;
    /// <summary>„kein früherer Stand“.</summary>
    BasisNone: string;
    /// <summary>Hinweis zur Grundlage ohne Versionsverwaltung: „Ohne Versionsverwaltung: Vergleich mit der letzten
    /// Messung.“</summary>
    NoteNoVcs: string;
    /// <summary>Hinweis zu Ausreißern: „Ausreißer verworfen: Lauf %d (%s)“.</summary>
    NoteOutlier: string;
    /// <summary>Hinweis zu Fehlschlägen: „%s: %d von %d Läufen fehlgeschlagen“.</summary>
    NoteFailed: string;
    /// <summary>Titel des Fensters: „%s (%d Aufwärmlauf + %d Läufe)“.</summary>
    Title: string;
    DecimalSeparator: Char;
  end;

implementation

end.
