/// <summary>Oberflächentexte des Fensters „Atlas-Selbsttest“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Fensters „Atlas-Selbsttest“ (#3638) auf Deutsch und Englisch (#1455). Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher keine eigene Meldung.
/// Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`. Ohne VCL.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.Texts;

interface

uses
  Atlas.Plugin.Localization.Strings;

{$SCOPEDENUMS ON}

type
  TAtlasSelfTestHostingTextId = (
    Caption, RunAll, RunFailed, RunSelected, SaveReport, Stop, OnlyFailed, SearchHint, SetField, SetEntry, AreaEntry,
    ScenarioEntry, Empty, NoMatch, KeyLine, NotReady, SummaryPassed, SummaryFailed, SummaryInvalid, SummaryManual,
    SummaryNotRun, SummaryNothing, Today, AtlasVersion, DurationMs, DurationSeconds, DurationMinutes, StatusRunning,
    StatusWaiting, StatusStopped, ReportSaved, ReportFailed, ReportNothing, ReportFilter, DetailNone, DetailFile,
    DetailFileOnly, DetailNotRun, DetailRunning, DetailRunningStep, DetailPassed, DetailManual, DetailManualEmpty,
    DetailInvalid, DetailStep, DetailProbe, DetailExpected, DetailActual, DetailLog, FailMismatch, FailNotReady,
    FailTooSlow, FailLogException, FailStepFailed, FailAborted, FailFallback);

  TAtlasSelfTestHostingTexts = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche (bei jedem Aufruf neu gelesen).</summary>
    class function Text(AId: TAtlasSelfTestHostingTextId): string; static;
    /// <summary>Text in einer bestimmten Sprache, etwa um Knopfbreiten für beide Sprachen zu messen.</summary>
    class function TextIn(ALanguage: TAtlasLanguage; AId: TAtlasSelfTestHostingTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasSelfTestHostingTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils;

const
  cTexts: array[TAtlasLanguage, TAtlasSelfTestHostingTextId] of string = (
    ('Atlas-Selbsttest',
     'Alle ausführen',
     'Fehlgeschlagene ausführen',
     'Ausgewählte ausführen',
     'Bericht speichern …',
     'Anhalten',
     'Nur fehlgeschlagene',
     'Szenarien durchsuchen',
     'Szenariensatz',
     '%s (%d)',
     '%s (%d)',
     '%s %s',
     'Keine Szenarien gefunden. Die Szenarien werden aus Tests\Ide\Scenarios\*.json neben ' +
     'der Projektgruppe gelesen.',
     'Kein Szenario passt zum Filter.',
     'Enter zur Stelle · Strg+R Ausgewählte ausführen · Strg+F Fehlgeschlagene ausführen ·' +
     ' F4 Szenariodatei öffnen · ←/→ zu- und aufklappen',
     'Atlas ist nicht bereit: %s. Der Selbsttest beginnt, sobald es so weit ist.',
     '%d bestanden',
     '%d fehlgeschlagen',
     '%d ungültig',
     '%d von Hand',
     '%d nicht gelaufen',
     'Noch nichts gelaufen',
     'heute',
     'Atlas %s',
     '%d ms',
     '%d s',
     '%d min %d s',
     'Läuft %d von %d · %s',
     'Wartet auf Atlas · %s',
     'Angehalten · %s',
     'Bericht gespeichert: %s',
     'Der Bericht konnte nicht gespeichert werden: %s',
     'Es gibt noch kein Ergebnis zum Speichern.',
     'Selbsttest-Bericht (*.json)|*.json',
     'Wähle ein Szenario, um Einzelheiten zu sehen.',
     'Datei: %s:%d',
     'Datei: %s',
     'Noch nicht gelaufen.',
     'Läuft …',
     'Läuft, Schritt %d von %d: %s …',
     'Bestanden in %d ms.',
     'Von Hand: %s',
     'Dieses Szenario wird von Hand geprüft.',
     'Ungültiges Szenario: %s',
     'Schritt %d von %d: %s',
     'Prüfpunkt: %s',
     'Erwartet: %s',
     'Erhalten: %s',
     'Auszug aus atlas.log:',
     'Der Prüfpunkt lieferte einen anderen Wert.',
     'Der Prüfpunkt war nicht rechtzeitig bereit.',
     'Zu langsam: %d ms, erlaubt waren %d ms.',
     'Im atlas.log steht eine Ausnahme.',
     'Ein Schritt ist gescheitert.',
     'Vom Benutzer angehalten.',
     'Das Szenario ist gescheitert.'),
    ('Atlas Self-test',
     'Run all',
     'Run failed',
     'Run selected',
     'Save report …',
     'Stop',
     'Only failed',
     'Search scenarios',
     'Scenario set',
     '%s (%d)',
     '%s (%d)',
     '%s %s',
     'No scenarios found. Scenarios are read from Tests\Ide\Scenarios\*.json next to the ' +
     'project group.',
     'No scenario matches the filter.',
     'Enter go to location · Ctrl+R run selected · Ctrl+F run failed · F4 open scenario ' +
     'file · ←/→ collapse and expand',
     'Atlas is not ready: %s. The self-test starts when it is done.',
     '%d passed',
     '%d failed',
     '%d invalid',
     '%d manual',
     '%d not run',
     'Nothing run yet',
     'today',
     'Atlas %s',
     '%d ms',
     '%d s',
     '%d min %d s',
     'Running %d of %d · %s',
     'Waiting for Atlas · %s',
     'Stopped · %s',
     'Report saved: %s',
     'The report could not be saved: %s',
     'There is no result to save yet.',
     'Self-test report (*.json)|*.json',
     'Select a scenario to see its details.',
     'File: %s:%d',
     'File: %s',
     'Not run yet.',
     'Running …',
     'Running step %d of %d: %s …',
     'Passed in %d ms.',
     'Manual step: %s',
     'This scenario is checked by hand.',
     'Invalid scenario: %s',
     'Step %d of %d: %s',
     'Probe: %s',
     'Expected: %s',
     'Actual: %s',
     'Log excerpt:',
     'The probe returned a different value.',
     'The probe was not ready in time.',
     'Too slow: %d ms, %d ms allowed.',
     'An exception was logged in atlas.log.',
     'A step failed.',
     'Stopped by the user.',
     'The scenario failed.'));

{ TAtlasSelfTestHostingTexts }

class function TAtlasSelfTestHostingTexts.Text(AId: TAtlasSelfTestHostingTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasSelfTestHostingTexts.TextIn(ALanguage: TAtlasLanguage; AId: TAtlasSelfTestHostingTextId): string;
begin
  Result := cTexts[ALanguage, AId];
end;

class function TAtlasSelfTestHostingTexts.Fmt(AId: TAtlasSelfTestHostingTextId; const AArgs: array of const):
  string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
