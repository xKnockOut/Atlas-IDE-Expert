/// <summary>Oberflächentexte der Brotkrumenleiste auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Features Gliederung (Brotkrumenleiste) auf Deutsch und Englisch;
/// die des Gliederungsfensters stehen in Atlas.IDE.Editor.Outline.Hosting.Texts (#2935). Die Sprache bestimmt
/// `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Eigene Unit, damit ein neuer Text des Features nicht
/// `Atlas.Plugin.Localization.Strings` ändert, die fast der ganze Kern verwendet; dort bleiben gemeinsame Texte.
/// </remarks>
unit Atlas.IDE.Base.Outline.Hosting.Strings;

interface

{$SCOPEDENUMS ON}

type
  TAtlasOutlineTextId = (
    OutlineNoServer, BreadcrumbsCurrent, BreadcrumbsEmpty, BreadcrumbsCrumbHint, BreadcrumbsChildrenHint,
    BreadcrumbsDisabled, BreadcrumbsMarkHint, BreadcrumbsPlaceLine, BreadcrumbsPlaceLineOnly,
    BreadcrumbsRegionUnnamed, BreadcrumbsSectionCount, BreadcrumbsSectionCountOne, BreadcrumbsSectionAppend,
    BreadcrumbsSectionCreate, BreadcrumbsOverloadsHint, BreadcrumbsOverloadsPrompt, BreadcrumbsInterfacesHint,
    BreadcrumbsInterfacesKey, BreadcrumbsInterfacesPrompt, BreadcrumbsInterfacesPath, CrumbCopyName,
    CrumbCopyWithUnit, CrumbCopySignature, CrumbCopyPath, CrumbShowComponent, CrumbFindReferences, CrumbRename,
    CrumbCopyUnitName, CrumbCopyFilePath);

  TAtlasOutlineStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasOutlineTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasOutlineTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasOutlineTextId] of string = (
    ('Keine Gliederung: Der Atlas-Server läuft nicht.',
     'aktuell',
     'Keine Gliederung an dieser Stelle',
     'Klick: Liste der Nachbarn · Strg+Klick: springen · Strg+Umschalt+Klick: zur Deklaration',
     'Klick: Inhalt (Typen, Mitglieder, lokale Routinen)',
     'Brotkrumenleiste nach Fehlern abgeschaltet – wieder einschalten über Atlas › Abgeschaltete Funktionen einschalten',
     '%s · deklariert in Zeile %d',
     '%s · Zeile %d',
     'Zeile %d',
     'Region (Z. %d)',
     '%d Mitglieder · Zeile %d',
     '1 Mitglied · Zeile %d',
     'Neue Zeile am Ende von %s',
     'Abschnitt anlegen: %s',
     'Überladungen von %s (Umschalt+↓)',
     'Überladungen von %s',
     'Erfüllt %s (%s, Z. %d)',
     'Klick oder Alt+↓ öffnet die Liste',
     'Erfüllt',
     '%s, Z. %d',
     'Namen kopieren',
     'Mit Unit kopieren',
     'Mit Signatur kopieren',
     'Pfad der Leiste kopieren',
     'Komponente im Designer zeigen',
     'Verwendungen suchen',
     'Umbenennen …',
     'Unit-Namen kopieren',
     'Dateipfad kopieren'),
    ('No outline: the Atlas server is not running.',
     'current',
     'No outline at this position',
     'Click: list of neighbours · Ctrl+click: jump · Ctrl+Shift+click: to the declaration',
     'Click: contents (types, members, local routines)',
     'Breadcrumbs switched off after errors – switch on again via Atlas › Re-enable switched-off features',
     '%s · declared in line %d',
     '%s · line %d',
     'line %d',
     'Region (l. %d)',
     '%d members · line %d',
     '1 member · line %d',
     'New line at the end of %s',
     'Create section: %s',
     'Overloads of %s (Shift+↓)',
     'Overloads of %s',
     'Implements %s (%s, line %d)',
     'Click or Alt+↓ opens the list',
     'Implements',
     '%s, line %d',
     'Copy name',
     'Copy with unit',
     'Copy with signature',
     'Copy bar path',
     'Show component in designer',
     'Find references',
     'Rename …',
     'Copy unit name',
     'Copy file path'));

{ TAtlasOutlineStrings }

class function TAtlasOutlineStrings.Text(AId: TAtlasOutlineTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasOutlineStrings.Fmt(AId: TAtlasOutlineTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
