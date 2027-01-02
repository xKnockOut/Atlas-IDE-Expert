/// <summary>Deutsche und englische Texte des Ereignisprotokolls.</summary>
/// <remarks>
/// Texte des Ereignisprotokolls von Atlas, auf Deutsch und Englisch (#1455). Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EventLogTexts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasEventLogTextId = (
    DebugEventLogCaption, DebugEventLogFilterHint, DebugEventLogKindAll, DebugEventLogKindOutput,
    DebugEventLogKindBreakpoint, DebugEventLogKindModule, DebugEventLogKindThread, DebugEventLogKindProcess,
    DebugEventLogKindLogpoint, DebugEventLogKindOther, DebugEventLogColumnTime, DebugEventLogColumnKind,
    DebugEventLogColumnThread, DebugEventLogColumnText, DebugEventLogGoTo, DebugEventLogCopy, DebugEventLogSave,
    DebugEventLogClear, DebugEventLogRememberFilter, DebugEventLogForgetFilter, DebugEventLogEmpty,
    DebugEventLogSummary, DebugEventLogInvalidRegex, DebugEventLogNotFound, DebugEventLogFileTypes,
    DebugEventLogSessionStarted, DebugEventLogSessionEnded, DebugEventLogModuleLoaded, DebugEventLogModuleUnloaded,
    DebugEventLogThreadStarted, DebugEventLogThreadEnded, DebugEventLogSaved,
    DebugEventLogColumnSite, DebugEventLogSites, DebugEventLogMoreSites, DebugEventLogSitesLeftOut,
    DebugEventLogNoSite, DebugEventLogSiteNoServer,
    DebugEventLogSiteIndexing,
    DebugEventLogKindLog, LogFilesButton, LogFilesTitle, LogFilesProfile, LogFilesNoProfile, LogFilesTeam,
    LogFilesHint, LogFilesUnknownMacro, LogFilesChoose, LogFilesFileTypes, LogFilesSave, LogFilesCancel,
    LogFilesFollowing, LogFilesSkipped, LogFilesNoProject, LogFilesNotSaved);

  TAtlasEventLogStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasEventLogTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasEventLogTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasEventLogTextId] of string = (
    ('Atlas: Ereignisprotokoll',
     'Filtern: Wörter oder /Ausdruck/',
     'Alle Arten',
     'Ausgabe',
     'Haltepunkt',
     'Modul',
     'Thread',
     'Prozess',
     'Logpunkt',
     'Sonstiges',
     'Zeit',
     'Art',
     'Thread',
     'Text',
     'Zum Quelltext springen',
     'Zeile kopieren',
     'Als Textdatei speichern …',
     'Leeren',
     'Filter merken',
     'Gemerkten Filter entfernen',
     'Noch keine Ereignisse. Ausgaben (OutputDebugString), Module, Threads und Logpunkte der nächsten Debug-Sitzung erscheinen hier.',
     '%d von %d Einträgen',
     'Ungültiger Ausdruck: alle Einträge gezeigt',
     'Atlas: Sprungziel „%s“ nicht gefunden.',
     'Textdateien (*.txt)|*.txt|Alle Dateien (*.*)|*.*',
     'Sitzung gestartet: %s',
     'Sitzung beendet',
     'Modul geladen: %s',
     'Modul entladen: %s',
     'Thread gestartet',
     'Thread beendet',
     'Atlas: Ereignisprotokoll gespeichert: %s',
     'Stelle',
     '%d Stellen ▾',
     'mehr als %d Stellen ▾',
     'Weitere Stellen nicht gezeigt',
     'Atlas: Keine Ausgabestelle zu dieser Zeile gefunden. Eigene Ausgabe-Routinen: Einstellungen, Debuggen.',
     'Atlas: Ausgabestelle nicht gesucht, der Server läuft nicht.',
     'Atlas: Ausgabestelle noch nicht gefunden, der Server liest das Projekt noch ein.',
     'Log',
     'Logdatei mitlesen …',
     'Atlas: Logdateien mitlesen',
     'Logdateien des Programms, Startprofil „%s“:',
     'Logdateien des Programms ohne Startprofil:',
     'Dieses Profil steht in der .atlas des Projekts und lässt sich nur dort ändern (Schlüssel „logFiles“).',
     'Eine Datei je Zeile, relativ zu %s oder mit einem Makro wie $(OUTPUTDIR). UTF-8 und ANSI werden erkannt. ' +
     'Nicht geeignet sind Programme, die ihr Log exklusiv öffnen.',
     'Das Makro $(%s) ist nicht bekannt. Diese Datei wird nicht mitgelesen.',
     'Datei wählen …',
     'Logdateien (*.log;*.txt)|*.log;*.txt|Alle Dateien (*.*)|*.*',
     'Speichern',
     'Abbrechen',
     'Logdatei wird mitgelesen: %s',
     'Logdatei nicht mitgelesen, Makro $(%s) unbekannt: %s',
     'Atlas: Logdateien gehören zu einem Projekt, es ist aber keins geöffnet.',
     'Atlas: Logdateien nicht gespeichert, die Datei der Startprofile ist gesperrt oder von einer neueren Version.'),
    ('Atlas: Event log',
     'Filter: words or /expression/',
     'All kinds',
     'Output',
     'Breakpoint',
     'Module',
     'Thread',
     'Process',
     'Logpoint',
     'Other',
     'Time',
     'Kind',
     'Thread',
     'Text',
     'Go to source',
     'Copy line',
     'Save as text file …',
     'Clear',
     'Remember filter',
     'Forget remembered filter',
     'No events yet. Output (OutputDebugString), modules, threads and logpoints of the next debug session appear here.',
     '%d of %d entries',
     'Invalid expression: showing all entries',
     'Atlas: Jump target "%s" not found.',
     'Text files (*.txt)|*.txt|All files (*.*)|*.*',
     'Session started: %s',
     'Session ended',
     'Module loaded: %s',
     'Module unloaded: %s',
     'Thread started',
     'Thread ended',
     'Atlas: Event log saved: %s',
     'Site',
     '%d sites ▾',
     'more than %d sites ▾',
     'Further sites not shown',
     'Atlas: No code found that writes this line. Own output routines: settings, Debugging.',
     'Atlas: Output site not searched, the server is not running.',
     'Atlas: Output site not found yet, the server is still reading the project.',
     'Log',
     'Follow log file …',
     'Atlas: Follow log files',
     'Log files of the program, start profile “%s”:',
     'Log files of the program without a start profile:',
     'This profile is in the .atlas of the project and can only be changed there (key “logFiles”).',
     'One file per line, relative to %s or with a macro such as $(OUTPUTDIR). UTF-8 and ANSI are detected. ' +
     'Programs that open their log exclusively are not suitable.',
     'The macro $(%s) is unknown. This file is not followed.',
     'Choose file …',
     'Log files (*.log;*.txt)|*.log;*.txt|All files (*.*)|*.*',
     'Save',
     'Cancel',
     'Following log file: %s',
     'Log file not followed, macro $(%s) unknown: %s',
     'Atlas: Log files belong to a project, but none is open.',
     'Atlas: Log files not saved, the start profile file is locked or from a newer version.'));

{ TAtlasEventLogStrings }

class function TAtlasEventLogStrings.Text(AId: TAtlasEventLogTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasEventLogStrings.Fmt(AId: TAtlasEventLogTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
