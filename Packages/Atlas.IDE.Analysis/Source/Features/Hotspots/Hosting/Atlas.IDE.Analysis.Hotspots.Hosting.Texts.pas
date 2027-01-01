/// <summary>Oberflächentexte des Fensters „Atlas-Hotspots“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Analyse auf Deutsch und Englisch (#1455): Hotspots (#1354). Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher keine eigene Meldung.
/// Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Analysis.Hotspots.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasHotspotsTextId = (
    HotspotsCaption, HotspotsRefresh, HotspotsSaveReport, HotspotsLevelUnits, HotspotsLevelMethods,
    HotspotsFilterHint, HotspotsTabHotspots, HotspotsTabCoupling, HotspotsTabHistory, HotspotsColRank,
    HotspotsColUnit, HotspotsColMethod, HotspotsColScore, HotspotsColChanges, HotspotsColAuthors,
    HotspotsColComplexity, HotspotsColLines, HotspotsColTrend, HotspotsColLast, HotspotsColFirst, HotspotsColSecond,
    HotspotsColShared, HotspotsColRatio, HotspotsColRevision, HotspotsColDate, HotspotsColAuthor, HotspotsColSummary,
    HotspotsTrendRising, HotspotsTrendSteady, HotspotsTrendFalling, HotspotsTrendNew, HotspotsMenuOpen,
    HotspotsMenuHistory, HotspotsMenuImpact, HotspotsHistoryOf, HotspotsHistoryNone, HotspotsStatus, HotspotsRange,
    HotspotsLoading, HotspotsNoProject, HotspotsNoServer, HotspotsFailed, HotspotsDisabled, HotspotsNoVcs,
    HotspotsSaved, HotspotsSaveFilter, HotspotsChartHint, HotspotsBubbleHint, HotspotsNoEntries,
    HotspotsLevelCaption,
    // Einstellungen.
    SettingsHotspots, SettingsHotspotsMonths, SettingsHotspotsMinCommits);

  TAtlasHotspotsStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasHotspotsTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasHotspotsTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasHotspotsTextId] of string = (
    ('Atlas-Hotspots',
     'Neu berechnen',
     'Bericht speichern …',
     'Units',
     'Methoden',
     'Unit oder Methode filtern',
     'Hotspots',
     'Änderungskopplung',
     'Verlauf',
     '#',
     'Unit',
     'Methode',
     'Wert',
     'Änderungen',
     'Autoren',
     'Komplexität',
     'Zeilen',
     'Trend',
     'Zuletzt',
     'Unit',
     'Gekoppelt mit',
     'Gemeinsam',
     'Anteil',
     'Revision',
     'Datum',
     'Autor',
     'Betreff',
     'steigend',
     'gleich',
     'fallend',
     'neu',
     'Springen',
     'Verlauf zeigen',
     'Auswirkungen anzeigen',
     'Verlauf von %s: %d Commits im Zeitraum',
     'Eine Zeile wählen und „Verlauf zeigen“',
     '%s · %d Units, %d Methoden, %d Kopplungen',
     '%s, %d Monate seit %s, %d Commits',
     'Lese den Verlauf und berechne die Hotspots …',
     'Kein Projekt geöffnet',
     'Atlas-Server läuft nicht',
     'Hotspots konnten nicht berechnet werden',
     'Hotspots sind ausgeschaltet (hotspots.enabled)',
     'Keine Versionsverwaltung: %s. Hotspots brauchen ein Git-Repository oder eine SVN-Arbeitskopie (vcs.provider).',
     'Bericht gespeichert: %s',
     'HTML-Seite (*.html)|*.html|Markdown (*.md)|*.md|Daten (*.json)|*.json',
     'x = Änderungen, y = Komplexität, Größe = Zeilen; Doppelklick springt',
     '%s: %d Änderungen, kognitiv %d, %d Zeilen, Wert %s',
     'Keine geänderten Units im Zeitraum',
     'Ebene',
     'Hotspots aus Änderungshäufigkeit und Komplexität (Fenster „Atlas-Hotspots“, Bericht, MCP get_hotspots)',
     'Ausgewerteter Zeitraum in Monaten (1–60)',
     'Mindestzahl gemeinsamer Commits für die Änderungskopplung'),
    ('Atlas Hotspots',
     'Recalculate',
     'Save report …',
     'Units',
     'Methods',
     'Filter by unit or method',
     'Hotspots',
     'Change coupling',
     'History',
     '#',
     'Unit',
     'Method',
     'Score',
     'Changes',
     'Authors',
     'Complexity',
     'Lines',
     'Trend',
     'Last change',
     'Unit',
     'Coupled with',
     'Shared',
     'Ratio',
     'Revision',
     'Date',
     'Author',
     'Summary',
     'rising',
     'steady',
     'falling',
     'new',
     'Go to',
     'Show history',
     'Show impact',
     'History of %s: %d commits in the period',
     'Select a row and choose “Show history”',
     '%s · %d units, %d methods, %d couplings',
     '%s, %d months since %s, %d commits',
     'Reading the history and computing hotspots …',
     'No project open',
     'Atlas server is not running',
     'Hotspots could not be computed',
     'Hotspots are switched off (hotspots.enabled)',
     'No version control: %s. Hotspots need a Git repository or an SVN working copy (vcs.provider).',
     'Report saved: %s',
     'HTML page (*.html)|*.html|Markdown (*.md)|*.md|Data (*.json)|*.json',
     'x = changes, y = complexity, size = lines; double-click jumps',
     '%s: %d changes, cognitive %d, %d lines, score %s',
     'No changed units in the period',
     'Level',
     'Hotspots from change frequency and complexity (window “Atlas Hotspots”, report, MCP get_hotspots)',
     'Period in months (1–60)',
     'Minimum shared commits for change coupling'));

class function TAtlasHotspotsStrings.Text(AId: TAtlasHotspotsTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasHotspotsStrings.Fmt(AId: TAtlasHotspotsTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
