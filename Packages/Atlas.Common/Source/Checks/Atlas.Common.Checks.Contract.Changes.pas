/// <summary>Prüfung der nicht eingecheckten Änderungen im Server (#2585): Anfrage, Antwort je Scheibe und
/// Fehler.</summary>
/// <remarks>
/// Contract zwischen dem Befehl atlas.server.checkChanges (Lsp.Adapters.ChangesCheck, liest und schreibt JSON) und dem
/// Ablauf im Host-Core (Core.ChangesCheck). Ein Lauf besteht aus Scheiben: Die erste (From = 0) beginnt ihn, jede weitere nennt
/// die Kennung aus der Antwort und deren Next. Die ersten Scheiben ermitteln die geänderten Dateien; bis das fertig
/// ist, sind Total und Files leer. Fehler, die der Aufrufer unterscheidet, stehen im Ergebnis; nur ein Abbruch kommt
/// als Ausnahme.</remarks>
unit Atlas.Common.Checks.Contract.Changes;

interface

uses
  Atlas.Common.Findings.Contract,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.JsonRpc.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Warum es keine Antwort gibt: NoWorkingCopy = keine Arbeitskopie nach vcs.provider, ToolMissing = git bzw.
  /// svn fehlt, IndexLoading = der Symbolindex ist noch nicht fertig (später noch einmal fragen, ein Lauf bleibt),
  /// Expired = der Lauf ist abgelaufen oder unbekannt (von vorn beginnen), Failed = alles andere.</summary>
  TChangesCheckError = (None, NoWorkingCopy, ToolMissing, IndexLoading, Failed, Expired);
{$SCOPEDENUMS OFF}

  /// <summary>Text einer Datei im Editor; er gilt vor dem auf der Platte.</summary>
  TChangesCheckText = record
    /// <summary>Voller Pfad.</summary>
    FileName: string;
    Text: string;
  end;

  /// <summary>Anfrage für eine Scheibe.</summary>
  TChangesCheckRequest = record
    /// <summary>Ordner oder Datei in der Arbeitskopie; die atlas.json dort oder darüber gilt.</summary>
    Folder: string;
    /// <summary>Nur Treffer in geänderten Zeilen.</summary>
    ChangedLines: Boolean;
    /// <summary>Next aus der letzten Antwort; 0 beginnt einen neuen Lauf.</summary>
    From: Integer;
    /// <summary>Zeitgrenze der Scheibe; mindestens ein Schritt (eine Datei) wird getan.</summary>
    BudgetMs: Integer;
    /// <summary>Kennung des Laufs aus der ersten Antwort; mit From = 0 der Lauf, den der neue ersetzt.</summary>
    Run: string;
    /// <summary>Nur den Lauf Run freigeben, weil niemand mehr sein Ergebnis will; From und Texts zählen dann nicht.
    /// </summary>
    Release: Boolean;
    /// <summary>Texte des Editors; nur mit From = 0.</summary>
    Texts: TArray<TChangesCheckText>;
  end;

  /// <summary>Eine geänderte oder davon betroffene Datei mit ihren Treffern.</summary>
  TChangesCheckFile = record
    /// <summary>Voller Pfad.</summary>
    FileName: string;
    /// <summary>Art der Änderung; Modified auch für eine Unit, die nur wegen ihres Formulars oder einer Include-Datei
    /// geprüft wird.</summary>
    Kind: THotspotChangeKind;
    /// <summary>Wurde die Datei geprüft? Nicht bei gelöschten, ausgeschlossenen und anderen als Delphi-Dateien.
    /// </summary>
    Checked: Boolean;
    /// <summary>Treffer ohne die der Baseline.</summary>
    Findings: TArray<TRuleFinding>;
  end;

  /// <summary>Antwort auf eine Scheibe.</summary>
  TChangesCheckAnswer = record
    /// <summary>None = geprüft; sonst gilt nur Message.</summary>
    Error: TChangesCheckError;
    Message: string;
    /// <summary>Kennung des Laufs für die nächste Scheibe.</summary>
    Run: string;
    Vcs: THotspotVcsKind;
    /// <summary>Wurzel der Arbeitskopie.</summary>
    Root: string;
    /// <summary>Dateien des Laufs; 0, solange sie noch ermittelt werden.</summary>
    Total: Integer;
    /// <summary>Stelle im Lauf, an der diese Scheibe beginnt.</summary>
    From: Integer;
    /// <summary>From der nächsten Anfrage, immer größer als From, außer der Lauf ist fertig: Jede geprüfte Datei zählt
    /// eins, jede Scheibe ohne Datei auch.</summary>
    Next: Integer;
    /// <summary>Sind alle Dateien geprüft? Dann ist der Lauf freigegeben.</summary>
    Done: Boolean;
    /// <summary>Geänderte Projekt- und Konfigurationsdateien relativ zu Root mit "/", wegen derer --check alle Dateien
    /// prüfen würde.</summary>
    Widened: TArray<string>;
    /// <summary>Dateien dieser Scheibe.</summary>
    Files: TArray<TChangesCheckFile>;
  end;

  /// <summary>Prüft eine Scheibe; ACancellation (nil = nie) wird zwischen den Dateien gefragt.</summary>
  TChangesCheckFunc = reference to function(const ARequest: TChangesCheckRequest;
    const ACancellation: IJsonRpcCancellationToken): TChangesCheckAnswer;

implementation

end.
