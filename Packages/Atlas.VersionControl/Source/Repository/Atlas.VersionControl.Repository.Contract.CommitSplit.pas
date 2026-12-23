/// <summary>Nicht übertragene Änderungen auf mehrere Commits bzw. Änderungslisten verteilen und zurücknehmen (#2589).
/// </summary>
/// <remarks>
/// Ohne VCL und Open Tools API. Der Plan nennt je geänderter Datei alle Änderungsblöcke und zu jedem den Commit; er
/// kommt aus dem Vorschlag des Servers (atlas.server.commitSplit) und dem, was der Benutzer daran geändert hat. Git
/// legt Commits an, SVN Änderungslisten je Datei. Dateien im Arbeitsverzeichnis ändert keine der Methoden.</remarks>
unit Atlas.VersionControl.Repository.Contract.CommitSplit;

interface

uses
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Ein Änderungsblock: im Ausgangsstand (Git: Index, SVN: BASE) ab OldStart OldCount Zeilen, auf der Platte
  /// ab NewStart NewCount Zeilen, 0-basiert.</summary>
  TAtlasVcsSplitBlock = record
    /// <summary>Erste Zeile im Ausgangsstand.</summary>
    OldStart: Integer;
    /// <summary>Zeilen im Ausgangsstand.</summary>
    OldCount: Integer;
    /// <summary>Erste Zeile auf der Platte.</summary>
    NewStart: Integer;
    /// <summary>Zeilen auf der Platte.</summary>
    NewCount: Integer;
    /// <summary>Index des Commits; cNoCommit: bleibt übrig.</summary>
    Commit: Integer;
  public const
    /// <summary>Der Block wird nicht übernommen.</summary>
    cNoCommit = -1;
  end;

  /// <summary>Eine geänderte Datei mit allen Blöcken, aufsteigend. Eine Datei ohne Zeilen (binär, nur Zeilenenden) hat
  /// einen Block mit 0 Zeilen.</summary>
  TAtlasVcsSplitFile = record
    /// <summary>Vollständiger Pfad.</summary>
    Path: string;
    /// <summary>Bisheriger vollständiger Pfad einer umbenannten Datei, sonst ''.</summary>
    OldPath: string;
    /// <summary>Alle Blöcke der Datei.</summary>
    Blocks: TArray<TAtlasVcsSplitBlock>;
    /// <summary>Kennung des Inhalts auf der Platte, aus dem die Blöcke stammen (TAtlasVcsSplitContent.Stamp); ''
    /// ohne: gelöschte Dateien und Submodule.</summary>
    Stamp: string;
  end;

  /// <summary>Verteilung der Änderungen.</summary>
  TAtlasVcsSplitPlan = record
    /// <summary>Nachrichten der Commits in ihrer Reihenfolge, Zeilen durch LF getrennt.</summary>
    Messages: TArray<string>;
    /// <summary>Der erste Commit ist der Index, wie er ist (nur Git); er hat keine Blöcke in Files.</summary>
    StagedFirst: Boolean;
    /// <summary>Kennung des ausgewählten Teils, aus dem die Verteilung entstand (IAtlasVcsStaging.StagedStamp). Ist
    /// inzwischen etwas anderes ausgewählt, legt Apply nichts an; '' prüft nur, ob überhaupt etwas ausgewählt ist.
    /// </summary>
    StagedStamp: string;
    /// <summary>Geänderte Dateien gegenüber dem Index bzw. BASE.</summary>
    Files: TArray<TAtlasVcsSplitFile>;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Warum nichts angelegt bzw. zurückgenommen wurde. None: gelungen. Changed: Die Dateien passen nicht mehr
  /// zum Plan. Busy: Merge, Rebase oder ein anderer Vorgang läuft. NoCommit: Das Repository hat noch keinen Commit.
  /// Rejected: git bzw. svn hat abgelehnt, etwa ein Hook. HookChanged: Ein Hook hat den Inhalt eines Commits geändert.
  /// NotRestored: abgelehnt, und auch der alte Stand ließ sich nicht wiederherstellen; er steht in der Sicherung.
  /// NotLatest: Seit dem Aufteilen gibt es einen neueren Commit. Published: Ein Commit ist schon übertragen.
  /// IndexChanged: Seit dem Aufteilen wurde etwas ausgewählt (git add). Nothing: Es gibt nichts zurückzunehmen.
  /// Interrupted: Ein Aufteilen oder Zurücknehmen brach mittendrin ab (IDE beendet, Datei gesperrt); Undo stellt den
  /// Stand davor her. HeadMoved: Während des Anlegens kam ein fremder Commit dazu, oder der Branch wechselte; Commits
  /// und Index bleiben, wie sie sind, weil das Zurücknehmen fremde Arbeit verwürfe.</summary>
  TAtlasVcsSplitProblem = (None, Changed, Busy, NoCommit, Rejected, HookChanged, NotRestored, NotLatest, Published,
    IndexChanged, Nothing, Interrupted, HeadMoved);
{$SCOPEDENUMS OFF}

  /// <summary>Ergebnis von Apply und Undo.</summary>
  TAtlasVcsSplitResult = record
    /// <summary>Je Commit des Plans der Hash bzw. unter SVN der Name der Änderungsliste; '', wenn keine Datei
    /// hineinkam oder für den Commit nichts übrig blieb, weil ein früherer die Änderung schon enthält (Datei durch einen
    /// gleichnamigen Ordner ersetzt). Leer mit Problem und nach Undo.</summary>
    Commits: TArray<string>;
    /// <summary>Grund, wenn nichts angelegt bzw. zurückgenommen wurde; außer bei NotRestored, HeadMoved und mit
    /// ChangedFiles ist dann alles wie vorher.</summary>
    Problem: TAtlasVcsSplitProblem;
    /// <summary>Index des Commits, an dem es scheiterte; -1 ohne.</summary>
    FailedCommit: Integer;
    /// <summary>Meldung von git bzw. svn bei Rejected, bei Changed die Datei; gehört nie ins Protokoll.</summary>
    Details: string;
    /// <summary>SVN: Dateien, die außen vor blieben: nicht versioniert oder schon in einer eigenen Änderungsliste.
    /// Vollständige Pfade.</summary>
    Skipped: TArray<string>;
    /// <summary>SVN: Dateien, die in keine Liste kamen, weil sich eine Liste mit ihnen nicht übertragen ließe: Ein Ordner
    /// darüber ist selbst neu, verschoben oder gelöscht, oder die Datei fehlt ohne svn delete. Vollständige Pfade.
    /// </summary>
    NeedFolder: TArray<string>;
    /// <summary>Git: Dateien, die jetzt anders sind als vor dem Aufteilen, weil ein Hook oder der Benutzer sie geändert
    /// hat; ihr Stand davor liegt in Backup. Vollständige Pfade.</summary>
    ChangedFiles: TArray<string>;
    /// <summary>Git: Referenz mit dem Arbeitsverzeichnis samt neuer Dateien vor dem Aufteilen; Eltern sind HEAD und der
    /// Index von vorher. Nur gesetzt, wenn sie gebraucht wird: bei NotRestored, HeadMoved und mit ChangedFiles.
    /// </summary>
    Backup: string;
    /// <summary>Git: Dateien und Ordner, die git nicht lesen konnte und die deshalb in Backup fehlen, etwa ein Ordner mit
    /// eigenem Repository ohne Commit. Nur mit Backup gesetzt. Vollständige Pfade.</summary>
    NotInBackup: TArray<string>;
  end;

  /// <summary>Verteilen und zurücknehmen. Git und SVN bieten diese Schnittstelle zusätzlich zu IAtlasVersionControl
  /// (Supports). Jede Methode startet Prozesse, Apply auch Hooks: nur aus einem Hintergrund-Thread aufrufen. Outcome
  /// ist nur dann nicht Ok, wenn git bzw. svn fehlt oder nicht antwortet; alles andere steht im Problem.</summary>
  IAtlasVcsCommitSplit = interface
    ['{4F1B7A92-3C5E-4D0B-A6F8-9E27D1C3B054}']
    /// <summary>Legt die Commits bzw. Änderungslisten zu APlan an. Git sichert vorher Index und Arbeitsverzeichnis
    /// samt neuer Dateien unter einer eigenen Referenz und stellt nach einem Fehler HEAD und Index wieder her, auch
    /// wenn der Lauf abgebrochen wird.</summary>
    function Apply(const APlan: TAtlasVcsSplitPlan; out AResult: TAtlasVcsSplitResult): TAtlasVcsOutcome;
    /// <summary>Ob sich das letzte Aufteilen zurücknehmen lässt: None oder Interrupted, sonst der Grund.</summary>
    function UndoState(out AProblem: TAtlasVcsSplitProblem): TAtlasVcsOutcome;
    /// <summary>Nimmt das letzte Aufteilen zurück. Git: HEAD und Index wie vorher, nur unter den Bedingungen von
    /// UndoState; Dateien bleiben, wie sie sind, und ChangedFiles nennt, was seitdem anders ist. SVN: entfernt die
    /// angelegten Änderungslisten.</summary>
    function Undo(out AResult: TAtlasVcsSplitResult): TAtlasVcsOutcome;
  end;

implementation

end.
