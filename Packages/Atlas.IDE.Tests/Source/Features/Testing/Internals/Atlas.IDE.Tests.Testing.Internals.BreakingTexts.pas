/// <summary>Texte der Suche nach dem verursachenden Commit bzw. der verursachenden Änderung auf Deutsch und Englisch.
/// </summary>
/// <remarks>
/// Texte der Suchen „Verursachenden Commit suchen“ (#3932) und „Ursache unter meinen Änderungen suchen“ (#4003) auf
/// Deutsch und Englisch: Einstellungen, Meldungen, Statusfeld und Fenster. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.BreakingTexts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Kennungen der Texte.</summary>
  TAtlasBreakingTextId = (
    // Einstellungen tests.breakingCommit und tests.breakingChange.
    SettingCommit, SettingChange,
    // Titel des Fensters je Suche; er steht auch im Hinweis des Statusfelds.
    TitleCommit, TitleChange,
    // Meldungen: Beginn je Suche (%s Test), Schritt (%d Lauf, %d geschätzte Läufe), Zeile mit dem Ergebnis (%s Titel,
    // %s Aussage).
    StartedCommit, StartedChange, StepLine, ResultLine,
    // Statusfeld: vor dem ersten Lauf (%s Zeit), Schritt (%d, %d, %s Zeit), Hinweis (%s Titel, %s Test), Menü vor und
    // nach dem ersten Abbrechen.
    StatusPreparing, StatusStep, StatusHint, CancelItem, CancelNowItem,
    // Nichts gestartet: läuft schon, kein roter Test, kein Git-Repository (%s Ordner), Server (%s Grund), dazu der
    // Grund ohne Angabe von Base.
    Busy, NoRedTest, NoRepository, NotStarted, NoServerTools,
    // Ende ohne Antwort: abgebrochen, Server beendet, Antwort nicht lesbar; Statusfeld nach dem Abbrechen.
    Cancelled, Disconnected, NoAnswer, Cancelling,
    // Zeit (%d Minuten bzw. Sekunden).
    Minutes, Seconds,
    // Aussage: geänderte Routinen (%s), warum sie fehlen (%s Grund), weiterer guter Stand (%s gut, %s schlecht,
    // %s Abzweig), eingegrenzt (%d von %d Blöcken), ganze Dateien nimmt Atlas nicht zurück, Kodierung und
    // Zeilenenden auch nicht.
    Symbols, SymbolsError, Fork, Narrowed, WholeFilesStay, FormatStays,
    // Zahlen: %d gebaute Stände, %d Commits im Bereich, %s Zeit; %d Läufe, %s Zeit.
    StatsCommit, StatsChange,
    // Spalten je Suche und Liste.
    ColumnStep, ColumnCommit, ColumnReverted, ColumnPlace, ColumnOutcome, ColumnLines,
    // Ergebnis eines Laufs; zurückgenommen (%d von %d Blöcken); ganze, neue, gelöschte Datei; Kodierung, BOM oder
    // Zeilenenden (%s alt, %s neu).
    Green, Red, Unresolved, Reverted, WholeFile, NewFile, DeletedFile, FileFormat,
    // Meldungsansicht: Block (%s Stelle, %s Änderung), nicht genannte Blöcke (%d).
    BlockLine, BlocksMore,
    // Knöpfe.
    OpenCommit, CompareCommit, CompareChange, ChooseGood, RevertBlock, RevertBlocks,
    // Anderer guter Stand: Titel und Frage.
    GoodTitle, GoodPrompt,
    // Zurücknehmen: Titel, Hinweis und Knopf der Vorschau, Aktion im Änderungsprotokoll, erledigt (%d Blöcke, %s
    // Befehl zum Wiederherstellen), Datei inzwischen geändert (%s Datei).
    RevertTitle, RevertHint, RevertApply, RevertAction, RevertDone, RevertOutdated,
    // Commit zeigen und vergleichen: Titel des Ergebnisfensters (%s Commit, %s Titel), Eintrag je Datei (%s Commit),
    // Abfrage gescheitert (%s Commit, %s Grund), Titel des Vergleichs (%s Commit), nicht gezeigte Dateien (%d).
    CommitTitle, CommitFile, CommitFailed, CompareTitle, CompareMore);

  /// <summary>Texte der Suchen.</summary>
  TAtlasBreakingStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache von Base.</summary>
    class function Text(AId: TAtlasBreakingTextId): string; static;
    /// <summary>Text AId in der aktuellen Sprache, mit AArgs formatiert.</summary>
    class function Fmt(AId: TAtlasBreakingTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasBreakingTextId] of string = (
    ('Verursachenden Commit eines roten Tests suchen',
     'Ursache unter den eigenen Änderungen suchen',
     'Atlas: Verursachenden Commit suchen',
     'Atlas: Ursache unter meinen Änderungen suchen',
     'Tests: Verursachenden Commit suchen für %s. Gebaut wird in einer eigenen Arbeitskopie; abbrechen im ' +
       'Kontextmenü des Statusfelds oder des Fensters „Atlas-Tests“.',
     'Tests: Ursache unter den eigenen Änderungen suchen für %s. Es zählt der gespeicherte Stand; gebaut wird in ' +
       'einer eigenen Arbeitskopie.',
     'Tests: Schritt %d von etwa %d …',
     '%s: %s',
     'Suche wird vorbereitet · %s',
     'Schritt %d von etwa %d · %s',
     '%s'#13#10'%s'#13#10'Rechtsklick: Abbrechen',
     'Suche abbrechen',
     'Nicht auf das Aufräumen warten',
     'Tests: Es läuft schon eine Suche. Erst abbrechen oder ihr Ende abwarten.',
     'Tests: Kein roter Test ausgewählt. Erst den Test ausführen, dann die Suche starten.',
     'Tests: %s liegt in keinem Git-Repository; die Suche braucht Git.',
     'Tests: Der Atlas-Server ließ sich nicht starten: %s',
     'Atlas.IDE.Base stellt die Werkzeuge des Servers gerade nicht bereit',
     'Tests: Suche abgebrochen.',
     'Tests: Suche beendet, weil der Atlas-Server nicht mehr antwortet.',
     'Tests: Die Antwort des Atlas-Servers ist kein Ergebnis der Suche.',
     'Suche wird abgebrochen …',
     '%d min',
     '%d s',
     'Im Pfad des Tests geändert: %s.',
     'Geänderte Routinen im Pfad des Tests nicht ermittelt: %s',
     '%s liegt nicht auf der Linie von %s; als guter Stand diente der Abzweig %s.',
     'Bisher eingegrenzt auf %d von %d Blöcken.',
     'Neue, gelöschte und als Ganzes geänderte Dateien nimmt Atlas nicht zurück.',
     'Kodierung, BOM und Zeilenenden nimmt Atlas nicht zurück; umstellen im Atlas-Statusfeld, Zeile „Datei“.',
     '%d Stände gebaut (%d Commits im Bereich) · %s',
     '%d Läufe · %s',
     'Schritt',
     'Commit',
     'Zurückgenommen',
     'Stelle',
     'Ergebnis',
     'Änderung',
     'grün',
     'rot',
     'unbestimmt',
     '%d von %d Blöcken',
     'ganze Datei',
     'neue Datei',
     'gelöschte Datei',
     'Kodierung, BOM oder Zeilenenden: %s → %s',
     'Tests:   %s  %s',
     'Tests:   … und %d weitere Blöcke',
     'Zum Commit',
     'Vergleich',
     'Vergleichen',
     'Guten Stand wählen …',
     'Block zurücknehmen',
     'Blöcke zurücknehmen',
     'Guten Stand wählen',
     'Tag, Branch oder Commit, auf dem der Test noch grün war:',
     'Atlas: Verursachende Änderung zurücknehmen',
     'Diese Blöcke bekommen wieder ihren Text aus dem guten Stand:',
     'Zurücknehmen',
     'Verursachende Änderung zurücknehmen',
     'Tests: Zurückgenommene Änderungsblöcke: %d. „%s“ stellt sie wieder her.',
     'Tests: Nicht zurückgenommen: %s hat sich seit dem Beginn der Suche geändert.',
     '%s %s',
     'geändert in %s',
     'Tests: Commit %s lässt sich nicht lesen: %s',
     'Commit %s',
     '… und %d weitere Dateien'),
    ('Find the commit that broke a test',
     'Find the cause among your own changes',
     'Atlas: Find the breaking commit',
     'Atlas: Find the cause among my changes',
     'Tests: Searching for the commit that broke %s. Atlas builds in a working copy of its own; cancel in the ' +
       'context menu of the status field or of the "Atlas Tests" window.',
     'Tests: Searching for the cause among your own changes for %s. The saved files count; Atlas builds in a ' +
       'working copy of its own.',
     'Tests: Step %d of about %d …',
     '%s: %s',
     'Preparing the search · %s',
     'Step %d of about %d · %s',
     '%s'#13#10'%s'#13#10'Right-click: Cancel',
     'Cancel search',
     'Do not wait for the clean-up',
     'Tests: A search is already running. Cancel it or wait for its end.',
     'Tests: No red test selected. Run the test first, then start the search.',
     'Tests: %s is not in a Git repository; the search needs Git.',
     'Tests: The Atlas server could not be started: %s',
     'Atlas.IDE.Base does not provide the tools of the server at the moment',
     'Tests: Search cancelled.',
     'Tests: Search ended because the Atlas server no longer answers.',
     'Tests: The answer of the Atlas server is not a result of the search.',
     'Cancelling the search …',
     '%d min',
     '%d s',
     'Changed in the path of the test: %s.',
     'Changed routines in the path of the test could not be determined: %s',
     '%s is not on the line of %s; the fork point %s served as the good state.',
     'Narrowed down to %d of %d blocks so far.',
     'Atlas does not revert new files, deleted files and files changed as a whole.',
     'Atlas does not revert encoding, BOM and line endings; change them in the line "File" of the Atlas status field.',
     '%d states built (%d commits in the range) · %s',
     '%d runs · %s',
     'Step',
     'Commit',
     'Reverted',
     'Place',
     'Result',
     'Change',
     'green',
     'red',
     'unresolved',
     '%d of %d blocks',
     'whole file',
     'new file',
     'deleted file',
     'Encoding, BOM or line endings: %s → %s',
     'Tests:   %s  %s',
     'Tests:   … and %d more blocks',
     'Go to commit',
     'Compare',
     'Compare',
     'Choose good state …',
     'Revert block',
     'Revert blocks',
     'Choose good state',
     'Tag, branch or commit on which the test was still green:',
     'Atlas: Revert the breaking change',
     'These blocks get their text from the good state back:',
     'Revert',
     'Revert the breaking change',
     'Tests: Change blocks reverted: %d. "%s" restores them.',
     'Tests: Not reverted: %s has changed since the search began.',
     '%s %s',
     'changed in %s',
     'Tests: Commit %s cannot be read: %s',
     'Commit %s',
     '… and %d more files'));

class function TAtlasBreakingStrings.Text(AId: TAtlasBreakingTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasBreakingStrings.Fmt(AId: TAtlasBreakingTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
