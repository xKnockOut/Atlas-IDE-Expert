/// <summary>Oberflächentexte der Hilfe bei internen Compilerfehlern auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte der Hilfe bei internen Compilerfehlern (#566) auf Deutsch und Englisch: Dialog, Schritte und
/// Meldungen in der Meldungsansicht. Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.
/// </remarks>
unit Atlas.IDE.Build.InternalErrors.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasInternalTextId = (
    Title, NoteInternal, NoteMemory, NoteUnit, StepDelete, StepDeleteNoUnit, StepClean, StepRestart, LastHelped,
    Report, Close, NameDelete, NameClean, NameRestart, MsgDeleted, MsgNoDcu, MsgNoServer, MsgRebuildNotStarted,
    MsgStillBroken, MsgHelped, MsgReportDone, MsgReportFailed, MsgRestartCancelled, AskSave, MsgNoError, MsgBuildBusy);

  TAtlasInternalStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasInternalTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasInternalTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasInternalTextId] of string = (
    ('Interner Compilerfehler',
     'Der Compiler ist mit einem internen Fehler abgebrochen: %s. Die Ursache liegt nicht im Quelltext, sondern im ' +
     'Compiler oder in veralteten Zwischendateien. Meist hilft einer dieser Schritte. Atlas baut danach neu und ' +
     'merkt sich, welcher geholfen hat.',
     'Der Compiler hatte nicht genug Speicher: %s. Die 32-Bit-IDE und der Compiler füllen ihren Adressraum bei großen ' +
     'Projekten schnell. Meist hilft einer dieser Schritte; ein Neustart der IDE gibt den Speicher frei.',
     'Betroffene Unit: %s.',
     'DCUs von %s und den abhängigen Units löschen und neu bauen',
     'DCUs der betroffenen Unit löschen und neu bauen (Unit unbekannt)',
     'Projekt bereinigen und vollständig neu bauen',
     'IDE neu starten (das Projekt bleibt offen)',
     ' – hat zuletzt geholfen',
     'Fehlerbericht vorbereiten …',
     'Schließen',
     'DCUs löschen und neu bauen',
     'Bereinigen und neu bauen',
     'IDE neu starten',
     'Atlas: %d .dcu-Dateien gelöscht: %s',
     'Atlas: Keine .dcu-Datei der Unit und ihrer abhängigen Units gefunden; es wurde nichts gelöscht.',
     'Atlas: Die abhängigen Units sind unbekannt (der Server läuft nicht); gelöscht wird nur die .dcu der Unit selbst.',
     'Atlas: Der Neubau startet nicht: %s',
     'Atlas: Der interne Compilerfehler besteht weiter. Wähle einen anderen Schritt (Befehl „Atlas: Hilfe bei ' +
     'internem Compilerfehler“).',
     'Atlas: Der Schritt „%s“ hat geholfen; Atlas bietet ihn bei diesem Projekt beim nächsten Mal zuerst an.',
     'Atlas: Fehlerbericht vorbereitet: %s',
     'Atlas: Der Ordner für den Fehlerbericht konnte nicht angelegt werden.',
     'Atlas: Der Neustart der IDE wurde abgebrochen.',
     'Es gibt ungespeicherte Dateien. Atlas speichert sie vor dem Neustart der IDE. Fortfahren?',
     'Atlas: Seit dem Start der IDE gab es keinen internen Compilerfehler.',
     'Es läuft schon ein Build.'),
    ('Internal compiler error',
     'The compiler stopped with an internal error: %s. The cause is not in the source code but in the compiler or in ' +
     'stale intermediate files. Usually one of these steps helps. Atlas then rebuilds and remembers which one ' +
     'helped.',
     'The compiler ran out of memory: %s. The 32-bit IDE and the compiler fill their address space quickly in large ' +
     'projects. Usually one of these steps helps; restarting the IDE frees the memory.',
     'Affected unit: %s.',
     'Delete the DCUs of %s and the dependent units and rebuild',
     'Delete the DCUs of the affected unit and rebuild (unit unknown)',
     'Clean the project and rebuild everything',
     'Restart the IDE (the project stays open)',
     ' – helped last time',
     'Prepare an error report …',
     'Close',
     'Delete DCUs and rebuild',
     'Clean and rebuild',
     'Restart the IDE',
     'Atlas: deleted %d .dcu files: %s',
     'Atlas: No .dcu file of the unit and its dependent units found; nothing was deleted.',
     'Atlas: The dependent units are unknown (the server is not running); only the .dcu of the unit itself is deleted.',
     'Atlas: The rebuild does not start: %s',
     'Atlas: The internal compiler error persists. Choose another step (command "Atlas: Help with an internal ' +
     'compiler error").',
     'Atlas: The step "%s" helped; Atlas offers it first for this project the next time.',
     'Atlas: Error report prepared: %s',
     'Atlas: The folder for the error report could not be created.',
     'Atlas: The restart of the IDE was cancelled.',
     'There are unsaved files. Atlas saves them before restarting the IDE. Continue?',
     'Atlas: There has been no internal compiler error since the IDE started.',
     'A build is already running.'));

class function TAtlasInternalStrings.Text(AId: TAtlasInternalTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasInternalStrings.Fmt(AId: TAtlasInternalTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
