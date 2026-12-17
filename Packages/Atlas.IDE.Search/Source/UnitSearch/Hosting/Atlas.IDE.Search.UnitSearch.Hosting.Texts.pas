/// <summary>Texte von „Units suchen“, „Unit verwenden“ und „Formulare“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte von „Units suchen“, „Unit verwenden“ und „Formulare“ (#777, #786), auf Deutsch und Englisch (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht
/// daher keine eigene Meldung. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Search.UnitSearch.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasUnitSearchTextId = (
    UnitSearchPrompt, UnitSearchKindUnit, UnitSearchKindForm, UnitSearchKindFrame, UnitSearchKindDataModule,
    UnitSearchKindTest, UnitSearchKindInclude, UnitSearchNoProject, UnitSearchRootFolder, UnitSearchCount,
    UnitSearchMarked, UnitSearchHints, UnitSearchOpen, UnitSearchOpenForm, UnitSearchAddUses, UnitSearchOpenTests,
    UnitSearchCopyPaths, UnitSearchShowProject, UnitSearchShowExplorer, UnitSearchPreviewLines,
    UnitSearchPreviewModified, UnitSearchPreviewTypes, UnitSearchPreviewUsedBy, UnitSearchPreviewNone,
    UnitSearchPreviewPath, UnitSearchPreviewHeader, UnitSearchPreviewForm, UnitSearchPreviewUses,
    UnitSearchPreviewMore, UnitSearchPreviewAutoCollapsed, UnitSearchLoading, UnitSearchNoServer,
    UnitSearchGitClean, UnitSearchGitModified, UnitSearchGitAdded, UnitSearchGitUntracked, UnitSearchGitDeleted,
    UnitSearchGitRenamed, UnitSearchGitConflict, UnitSearchUsesAdded, UnitSearchUsesNone, UnitSearchNoTests,
    UnitSearchNoForm, UnitSearchProjectOf, UseUnitTitle, UseUnitTitleNone, FormsTitle, UseUnitInUses, UseUnitCycle,
    UseUnitCycleWarning, UseUnitCycleHint, UseUnitHints, FormsHints, UseUnitNothing, UnitSearchGroupProject,
    UnitSearchGroupFolder, UnitSearchGroupNone, UnitSearchOriginActive, UnitSearchOriginGroup,
    UnitSearchOriginSearchPath, UnitSearchOriginLibrary, UnitSearchRecentGroup, UnitSearchAgeJustNow,
    UnitSearchAgeMinutes, UnitSearchAgeHours, UnitSearchAgeYesterday, UnitSearchAgeDays, UnitSearchRecentHint);

  TAtlasUnitSearchStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasUnitSearchTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasUnitSearchTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasUnitSearchTextId] of string = (
    ('Unit suchen …  p:Projekt  t:form  -t:test',
     'Unit',
     'Formular',
     'Frame',
     'Datenmodul',
     'Test',
     'Include',
     '(ohne Projekt)',
     '(Wurzel)',
     '%d von %d',
     '%d markiert',
     '↑↓ wählen · Enter öffnen · Leertaste markieren · Strg+←/→ Gruppe · Strg+G Gruppierung · F4 Vorschau · Esc',
     'Öffnen',
     'Formular öffnen',
     'In uses aufnehmen',
     'Testunits öffnen',
     'Pfade kopieren',
     'Im Projektmanager zeigen',
     'Im Explorer zeigen',
     '%d Zeilen',
     'geändert %s',
     'Exportierte Typen (%d)',
     'Verwendet von (%d)',
     'Keine Vorschau',
     'Pfad',
     'Kopfkommentar',
     'Formular',
     'Uses (%d)',
     '+ %d weitere',
     'automatisch eingeklappt',
     'Units werden geladen …',
     'Units suchen: Der Atlas-Server läuft nicht.',
     'Git: unverändert',
     'Git: geändert',
     'Git: hinzugefügt',
     'Git: nicht versioniert',
     'Git: gelöscht',
     'Git: umbenannt',
     'Git: Konflikt',
     '%d Units in uses von %s aufgenommen',
     'Units suchen: Keine aktive Unit für uses.',
     'Keine Testunit zu %s',
     '%s hat kein Formular',
     '%s gehört zu %s',
     'Unit verwenden in %s',
     'Unit verwenden',
     'Formulare suchen',
     'schon in uses',
     'Kreis über %s',
     'Kreisbezug, den der Compiler ablehnt (F2047): %s',
     'Erlaubter Kreis (nur ein Hinweis): %s',
     'Enter einfügen · Strg+I interface/implementation · Leertaste markieren · Esc schließt',
     'Enter öffnet den Designer · Umschalt+Enter öffnet den Quelltext · Esc schließt',
     'Die gewählten Units stehen schon in uses',
     'Projekt',
     'Ordner',
     'Flach',
     'Aktives Projekt',
     'Projektgruppe',
     'Suchpfad',
     'Bibliothek',
     'Zuletzt',
     'gerade eben',
     'vor %d Min.',
     'vor %d Std.',
     'gestern',
     'vor %d Tagen',
     'Entf entfernt aus „Zuletzt“'),
    ('Search unit …  p:project  t:form  -t:test',
     'Unit',
     'Form',
     'Frame',
     'Data module',
     'Test',
     'Include',
     '(no project)',
     '(root)',
     '%d of %d',
     '%d marked',
     '↑↓ select · Enter open · Space mark · Ctrl+←/→ group · Ctrl+G grouping · F4 preview · Esc',
     'Open',
     'Open form',
     'Add to uses',
     'Open test units',
     'Copy paths',
     'Show in Project Manager',
     'Show in Explorer',
     '%d lines',
     'changed %s',
     'Exported types (%d)',
     'Used by (%d)',
     'No preview',
     'Path',
     'Header comment',
     'Form',
     'Uses (%d)',
     '+ %d more',
     'collapsed automatically',
     'Loading units …',
     'Search units: the Atlas server is not running.',
     'Git: unchanged',
     'Git: modified',
     'Git: added',
     'Git: untracked',
     'Git: deleted',
     'Git: renamed',
     'Git: conflict',
     '%d units added to uses of %s',
     'Search units: no active unit for uses.',
     'No test unit for %s',
     '%s has no form',
     '%s belongs to %s',
     'Use unit in %s',
     'Use unit',
     'Find forms',
     'already in uses',
     'Cycle via %s',
     'Circular reference the compiler rejects (F2047): %s',
     'Allowed cycle (only a hint): %s',
     'Enter adds · Ctrl+I interface/implementation · Space marks · Esc closes',
     'Enter opens the designer · Shift+Enter opens the source · Esc closes',
     'The selected units are already in uses',
     'Project',
     'Folder',
     'Flat',
     'Active project',
     'Project group',
     'Search path',
     'Library',
     'Recent',
     'just now',
     '%d min ago',
     '%d h ago',
     'yesterday',
     '%d days ago',
     'Del removes from “Recent”'));

{ TAtlasUnitSearchStrings }

class function TAtlasUnitSearchStrings.Text(AId: TAtlasUnitSearchTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasUnitSearchStrings.Fmt(AId: TAtlasUnitSearchTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
