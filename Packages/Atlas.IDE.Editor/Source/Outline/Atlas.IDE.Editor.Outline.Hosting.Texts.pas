unit Atlas.IDE.Editor.Outline.Hosting.Texts;

// Oberflächentexte des Gliederungsfensters (#537) auf Deutsch und Englisch. Die Sprache bestimmt
// `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Getrennt von Atlas.IDE.Base.Outline.Hosting.Strings,
// weil das Fenster mit #2929 ins Editor-Modul zieht, die Brotkrumenleiste in Base bleibt (#2935).

interface

{$SCOPEDENUMS ON}

type
  TAtlasOutlineWindowTextId = (
    OutlineCaption, OutlineSearchHint, OutlineVisibilityButton, OutlineKindButton, OutlineSortSource,
    OutlineSortAlphabetical, OutlineShowAll, OutlineUnimplemented, OutlineEmpty, OutlineNoMatch,
    OutlineGoToDeclaration, OutlineGoToImplementation, OutlineFollowCursor, OutlineVisPrivate, OutlineVisProtected,
    OutlineVisPublic, OutlineVisPublished, OutlineKindTypes, OutlineKindFields, OutlineKindMethods,
    OutlineKindProperties, OutlineKindConstants, OutlineKindVariables, OutlineKindRoutines, OutlineKindEnumMembers,
    OutlineNoServer, OutlineCreateBody, OutlineCreateAllBodies, OutlineCreateAllMissing, OutlineBodiesNone,
    OutlineBodiesFailed);

  TAtlasOutlineWindowStrings = class
  public
    class function Text(AId: TAtlasOutlineWindowTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasOutlineWindowTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasOutlineWindowTextId] of string = (
    ('Gliederung',
     'Gliederung durchsuchen',
     'Sichtbarkeit',
     'Art',
     'Quelltextreihenfolge',
     'Alphabetisch',
     'Alle zeigen',
     'nicht implementiert',
     'Keine Gliederung: Unit im Editor öffnen.',
     'Kein Eintrag passt zum Filter.',
     'Zur Deklaration',
     'Zur Implementierung',
     'Cursor folgen',
     'private',
     'protected',
     'public',
     'published',
     'Typen',
     'Felder',
     'Methoden',
     'Eigenschaften',
     'Konstanten',
     'Variablen',
     'Routinen',
     'Aufzählungswerte',
     'Keine Gliederung: Der Atlas-Server läuft nicht.',
     'Rumpf anlegen',
     'Alle fehlenden Rümpfe anlegen (%d)',
     'Alle fehlenden anlegen (%d)',
     'Gliederung: Der Server bietet hier keine fehlenden Rümpfe an.',
     'Gliederung: Rümpfe nicht angelegt: %s'),
    ('Outline',
     'Search outline',
     'Visibility',
     'Kind',
     'Source order',
     'Alphabetical',
     'Show all',
     'not implemented',
     'No outline: open a unit in the editor.',
     'No entry matches the filter.',
     'Go to declaration',
     'Go to implementation',
     'Follow cursor',
     'private',
     'protected',
     'public',
     'published',
     'Types',
     'Fields',
     'Methods',
     'Properties',
     'Constants',
     'Variables',
     'Routines',
     'Enum values',
     'No outline: the Atlas server is not running.',
     'Create body',
     'Create all missing bodies (%d)',
     'Create all missing (%d)',
     'Outline: the server offers no missing bodies here.',
     'Outline: bodies not created: %s'));

{ TAtlasOutlineWindowStrings }

class function TAtlasOutlineWindowStrings.Text(AId: TAtlasOutlineWindowTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasOutlineWindowStrings.Fmt(AId: TAtlasOutlineWindowTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
