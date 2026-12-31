/// <summary>Meldungen und Gründe des Bau-Zwillings auf Deutsch und Englisch (#2303).</summary>
/// <remarks>Zeilen für das Meldungsfenster und Gründe im Ergebnis; die Texte des Fensters stehen in
/// Atlas.IDE.Build.Twin.Hosting.WindowTexts. Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf
/// liest sie neu.</remarks>
unit Atlas.IDE.Build.Twin.Internals.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasTwinTextId = (
    MsgNoProject, MsgNoScript, MsgBusy, MsgRunning, MsgStarted, MsgStartFailed, MsgBadResult, MsgCancelRequested,
    MsgStopFailed, MsgRestart, MsgDone, MsgDoneCancelled, MsgSnapshot, MsgSnapshotMissing, MsgSnapshotForeign,
    MsgSnapshotFixed, MsgSnapshotOutside, MsgSnapshotWholeDrive, MsgSnapshotFailed, MsgSnapshotAborted, MsgCopyInUse,
    MsgCopyWaits, MsgProjectMissing, MsgProjectUnsaved, MsgTested, MsgTestsNoResult, MsgException, NoReason,
    TestsNoProgram, TestsMissing, TestsTimeout, TestsStopped, TestsNoReport, TestsEmpty);

  TAtlasTwinStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasTwinTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTwinTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasTwinTextId] of string = (
    ('Kein Projekt oder keine Projektgruppe geöffnet.',
     'Das Skript Tools\Build-Ide.ps1 wurde nicht gefunden (Einstellung build.twin.script).',
     'Bau-Zwilling: In der eigenen IDE läuft gerade ein Build, der Zwilling wartet auf sein Ende.',
     'Der Bau-Zwilling läuft schon.',
     'Bau-Zwilling: %s wird im Hintergrund gebaut (%d Ziele).',
     'Der Bau-Zwilling startet nicht: %s',
     'Der Bau-Zwilling lieferte kein Ergebnis: %s',
     'Bau-Zwilling: Abbruch angefordert, der laufende Bau wird beendet.',
     'Bau-Zwilling: Der laufende Bau lässt sich nicht beenden: %s. Er läuft weiter; „Abbrechen“ ' +
     'versucht es noch einmal.',
     'Bau-Zwilling: neuer Stand der Arbeitskopie, der laufende Bau beginnt neu.',
     'Bau-Zwilling: %d von %d ohne Fehler gebaut (%s)',
     'Bau-Zwilling abgebrochen: %d von %d gebaut, %d ohne Fehler (%s)',
     'Bau-Zwilling: gebaut wird eine Kopie des Arbeitsstands (%d Dateien, davon %d neu kopiert, %d ungespeichert).',
     ' Nicht in der Kopie: %d gesperrte Dateien, %d Verknüpfungen auf Ordner.',
     ' Außerhalb des kopierten Ordners: %d ungespeicherte Dateien, für sie gilt der gespeicherte Stand.',
     ' Fester Ausgabeordner außerhalb der Kopie, dorthin schreiben Zwilling und eigene IDE dieselben Dateien: %s',
     'Bau-Zwilling: gebaut wird im Arbeitsordner statt in einer Kopie, weil das Projekt einen Pfad nennt, der in ' +
     'der Kopie nicht gilt: %s',
     'Bau-Zwilling: gebaut wird im Arbeitsordner statt in einer Kopie, weil das Projekt ohne Versionsverwaltung ' +
     'direkt im Hauptordner von %s liegt; kopiert würde das ganze Laufwerk.',
     'Der Bau-Zwilling startet nicht, der Arbeitsstand lässt sich nicht kopieren: %s',
     'Der Bau-Zwilling startet nicht: Die Kopie des Arbeitsstands wurde nicht fertig.',
     'Der Bau-Zwilling startet nicht: Eine andere IDE baut gerade eine Kopie derselben Arbeitskopie (%s). Bitte nach ' +
     'ihrem Ende noch einmal starten.',
     'Bau-Zwilling: Eine andere IDE baut gerade eine Kopie derselben Arbeitskopie, der Zwilling wartet auf ihr Ende.',
     'Der Bau-Zwilling startet nicht: Die Datei %s gibt es nicht (Projekt noch nicht gespeichert?).',
     'Bau-Zwilling: %s hat ungespeicherte Änderungen; Optionen und Dateiliste nimmt der Zwilling vom ' +
     'gespeicherten Stand.',
     'Bau-Zwilling: %d von %d Tests bestanden (%s)',
     'Bau-Zwilling: kein Testergebnis von %s: %s',
     'Der Bau-Zwilling endete mit einem Fehler: %s',
     'AtlasServer endete ohne Begründung (Exit-Code %d).',
     'Der Bau nannte kein Testprogramm. Wird in der zweiten IDE gebaut: einmal Tools\Build-Ide.ps1 -Setup ' +
     'ausführen, damit sie das neue Plugin lädt.',
     'Das Testprogramm fehlt oder startet nicht: %s',
     'Die Tests liefen länger als %d Minuten und wurden beendet.',
     'Der Testlauf wurde abgebrochen.',
     'Das Testprogramm hinterließ keinen Bericht (Exit-Code %d).',
     'Der Bericht enthält keine Tests.'),
    ('No project or project group is open.',
     'The script Tools\Build-Ide.ps1 was not found (setting build.twin.script).',
     'Build twin: a build is running in your own IDE, the twin waits until it ends.',
     'The build twin is already running.',
     'Build twin: %s is built in the background (%d targets).',
     'The build twin does not start: %s',
     'The build twin gave no result: %s',
     'Build twin: cancel requested, the running build is ended.',
     'Build twin: the running build cannot be ended: %s. It goes on; “Cancel” tries again.',
     'Build twin: the working copy changed, the running build starts over.',
     'Build twin: %d of %d built without errors (%s)',
     'Build twin cancelled: %d of %d built, %d without errors (%s)',
     'Build twin: a copy of the working state is built (%d files, %d of them newly copied, %d unsaved).',
     ' Not in the copy: %d locked files, %d links to folders.',
     ' Outside the copied folder: %d unsaved files, their saved state counts.',
     ' Fixed output folder outside the copy, the twin and your own IDE write the same files there: %s',
     'Build twin: the working folder is built instead of a copy because the project names a path that is not valid ' +
     'in the copy: %s',
     'Build twin: the working folder is built instead of a copy because the project lies without version control ' +
     'directly in the root folder of %s; the whole drive would be copied.',
     'The build twin does not start, the working state cannot be copied: %s',
     'The build twin does not start: the copy of the working state was not completed.',
     'The build twin does not start: another IDE is building a copy of the same working copy (%s). Please start ' +
     'again after it has ended.',
     'Build twin: another IDE is building a copy of the same working copy, the twin waits until it ends.',
     'The build twin does not start: the file %s does not exist (project not saved yet?).',
     'Build twin: %s has unsaved changes; the twin takes options and file list from the saved state.',
     'Build twin: %d of %d tests passed (%s)',
     'Build twin: no test result from %s: %s',
     'The build twin ended with an error: %s',
     'AtlasServer ended without a reason (exit code %d).',
     'The build named no test program. If it runs in the second IDE: run Tools\Build-Ide.ps1 -Setup once so that ' +
     'it loads the new plugin.',
     'The test program is missing or does not start: %s',
     'The tests ran longer than %d minutes and were ended.',
     'The test run was cancelled.',
     'The test program left no report (exit code %d).',
     'The report contains no tests.'));

{ TAtlasTwinStrings }

class function TAtlasTwinStrings.Text(AId: TAtlasTwinTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasTwinStrings.Fmt(AId: TAtlasTwinTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
