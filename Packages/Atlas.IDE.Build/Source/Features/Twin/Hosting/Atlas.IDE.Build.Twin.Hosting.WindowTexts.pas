/// <summary>Texte des Fensters „Bau-Zwilling“ und seines Statusfelds auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte des Fensters „Bau-Zwilling“ und seines Statusfelds (#2303), auf Deutsch und Englisch; Meldungen des Ablaufs
/// stehen in Atlas.IDE.Build.Twin.Internals.Texts. Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf
/// liest sie neu.</remarks>
unit Atlas.IDE.Build.Twin.Hosting.WindowTexts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Kennung eines Textes; die Reihenfolge ist die der Tabelle cTexts.</summary>
  TAtlasTwinWindowTextId = (
    Caption, BuildNow, CancelRun, Options, OnlyNotable, SearchHint, ColProject, ColTarget, ColResult, ColDuration,
    ColKind, ColFile, ColLine, ColText, OpenInIde, CopyMessages, Keys, Empty, NoMatch, NoProject, StateRevision,
    StateSaved, StateNotBuilt, StateChangedOne, StateChangedMany, StateUnsaved, StateProfile, StateMsBuild,
    StepCopying, StepCopyInUse, StepWaiting, StepTarget, StepProject, StepTests, StepActive, TestsOf, ResultFailed,
    ResultNotBuilt, ResultSkipped, ResultCancelled, ResultPending, ResultBuilding, ResultTesting, ResultTests,
    ResultNoTests, MessagesTitle, MessagesOf, NoMessages, NoResultYet, SkippedBecause, NotBuiltBecause,
    NoTestsBecause, KindError, KindWarning, KindHint, KindTest, StatusNone, StatusRunning, StatusFree, StatusBuilt,
    StatusCancelled, AgeNow, AgeMinutes, AgeHours, CountClean, CountErrorsOne, CountErrorsMany, CountSkipped,
    CountNotBuilt, CountCancelled, TestsPassed, TestsRed, TestsNoResult, FieldRunning, FieldStep, FieldOk, FieldBad,
    FieldNoResult, FieldHint);

  /// <summary>Texte des Fensters „Bau-Zwilling“.</summary>
  TAtlasTwinWindowStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasTwinWindowTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTwinWindowTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  /// <summary>Texte je Sprache in der Reihenfolge der Kennungen.</summary>
  cTexts: array[TAtlasLanguage, TAtlasTwinWindowTextId] of string = (
    ('Atlas-Bau-Zwilling',
     'Jetzt bauen',
     'Abbrechen',
     'Optionen …',
     'Nur Auffälliges',
     'Projekt oder Meldung suchen',
     'Projekt',
     'Plattform',
     'Ergebnis',
     'Dauer',
     'Art',
     'Datei',
     'Zeile',
     'Meldung',
     'In meiner IDE öffnen',
     'Meldungen kopieren',
     'Enter In meiner IDE öffnen · F5 Jetzt bauen · Strg+C Meldungen kopieren',
     'Noch kein Ergebnis. „Jetzt bauen“ baut die Projektgruppe aus einer Kopie des Arbeitsstands im ' +
     'Hintergrund; hier geht die Arbeit weiter.',
     'Kein Projekt passt zum Filter.',
     'kein Projekt geöffnet',
     'Stand %s',
     'gespeicherter Stand',
     'noch nicht gebaut',
     '%d geänderte Datei',
     '%d geänderte Dateien',
     '%d ungespeichert',
     'Profil %s',
     'MSBuild',
     'Arbeitsstand kopieren …',
     'Wartet, bis eine andere IDE die Kopie des Arbeitsstands freigibt …',
     'Ziel %d von %d: %s, wartet auf den eigenen Build …',
     'Ziel %d von %d: %s …',
     'Projekt %d von %d: %s, %s …',
     'Tests: %s, %s …',
     'eingestellte Plattform',
     'Tests: %s',
     'fehlgeschlagen',
     'nicht gebaut',
     'übersprungen',
     'abgebrochen',
     'wartet',
     'baut …',
     'läuft …',
     '%s von %s bestanden',
     'kein Ergebnis',
     'Meldungen',
     'Meldungen von %s',
     'Keine Meldungen.',
     'Noch kein Ergebnis.',
     'Nicht gebaut: %s braucht %s, und das ist fehlgeschlagen.',
     'Nicht gebaut: %s',
     'Kein Testergebnis: %s',
     'Fehler',
     'Warnung',
     'Hinweis',
     'Test',
     'Kein Lauf in dieser Sitzung',
     'Läuft seit %s',
     'die eigene IDE bleibt frei',
     'Gebaut um %s (%s) in %s',
     'Abgebrochen um %s (%s) nach %s',
     'gerade eben',
     'vor %d min',
     'vor %d h',
     '%d von %d mit 0/0/0',
     '%d Fehler',
     '%d Fehler',
     '%d übersprungen',
     '%d nicht gebaut',
     '%d abgebrochen',
     'Tests: %s bestanden',
     'Tests: %s von %s rot',
     'Tests: kein Ergebnis',
     'Zwilling: %d/%d %s',
     'Zwilling: %s',
     'Zwilling ✓ · %s',
     'Zwilling ✗ %d · %s',
     'Zwilling ✗ · %s',
     'Bau-Zwilling: %s. Klick öffnet das Fenster.'),
    ('Atlas build twin',
     'Build now',
     'Cancel',
     'Options …',
     'Only problems',
     'Search project or message',
     'Project',
     'Platform',
     'Result',
     'Duration',
     'Kind',
     'File',
     'Line',
     'Message',
     'Open in my IDE',
     'Copy messages',
     'Enter Open in my IDE · F5 Build now · Ctrl+C Copy messages',
     'No result yet. "Build now" builds the project group from a copy of the working state in the ' +
     'background; work goes on here.',
     'No project matches the filter.',
     'no project open',
     'state %s',
     'saved state',
     'not built yet',
     '%d changed file',
     '%d changed files',
     '%d unsaved',
     'profile %s',
     'MSBuild',
     'Copying the working state …',
     'Waiting until another IDE frees the copy of the working state …',
     'Target %d of %d: %s, waiting for your own build …',
     'Target %d of %d: %s …',
     'Project %d of %d: %s, %s …',
     'Tests: %s, %s …',
     'active platform',
     'Tests: %s',
     'failed',
     'not built',
     'skipped',
     'cancelled',
     'waiting',
     'building …',
     'running …',
     '%s of %s passed',
     'no result',
     'Messages',
     'Messages of %s',
     'No messages.',
     'No result yet.',
     'Not built: %s needs %s, and that failed.',
     'Not built: %s',
     'No test result: %s',
     'Error',
     'Warning',
     'Hint',
     'Test',
     'No run in this session',
     'Running for %s',
     'your own IDE stays free',
     'Built at %s (%s) in %s',
     'Cancelled at %s (%s) after %s',
     'just now',
     '%d min ago',
     '%d h ago',
     '%d of %d with 0/0/0',
     '%d error',
     '%d errors',
     '%d skipped',
     '%d not built',
     '%d cancelled',
     'Tests: %s passed',
     'Tests: %s of %s failed',
     'Tests: no result',
     'Twin: %d/%d %s',
     'Twin: %s',
     'Twin ✓ · %s',
     'Twin ✗ %d · %s',
     'Twin ✗ · %s',
     'Build twin: %s. A click opens the window.'));

{ TAtlasTwinWindowStrings }

class function TAtlasTwinWindowStrings.Text(AId: TAtlasTwinWindowTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasTwinWindowStrings.Fmt(AId: TAtlasTwinWindowTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
