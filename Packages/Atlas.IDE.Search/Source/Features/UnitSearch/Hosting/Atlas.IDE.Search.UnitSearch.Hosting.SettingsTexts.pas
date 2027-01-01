/// <summary>Texte des Abschnitts „Units suchen“ im Optionsdialog auf Deutsch und Englisch.</summary>
/// <remarks>Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Search.UnitSearch.Hosting.SettingsTexts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasUnitSearchPageTextId = (
    Enabled, Replace, PathStyle, PathRelative, PathCompact, PathAbsolute, GroupBy, RememberCollapsed, Filters,
    DefaultScope, FilterSyntax, FormCaptions, Preview, PreviewForm, PreviewUsedBy, PreviewAutoCollapse,
    MultiSelect, Actions, AddUses, Key, ReplaceUseUnit, ReplaceForms, Recent);

  TAtlasUnitSearchPageStrings = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasUnitSearchPageTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasUnitSearchPageTextId] of string = (
    ('Fenster „Units suchen“ von Atlas',
     'Strg+F12 und Ansicht › Units öffnen das Atlas-Fenster',
     'Pfadanzeige',
     'relativ zur Projektgruppe',
     'relativ, in der Mitte gekürzt',
     'absolut',
     'Gruppierung',
     'Eingeklappte Gruppen je Projektgruppe merken',
     'Chipzeile Herkunft und Art',
     'Vorgewählte Herkunft',
     'Tippsyntax p: und t: im Suchfeld',
     'Auch nach der Caption von Formularen suchen',
     'Vorschau',
     'Formularskizze in der Vorschau',
     '„Verwendet von“ in der Vorschau',
     'Abschnitte der Vorschau einklappen, wenn sie nicht passen',
     'Häkchen und Mehrfachauswahl',
     'Aktionsleiste',
     'Aktion „In uses aufnehmen“',
     'Units suchen (Atlas), eigenes Kürzel',
     'Alt+F11 und Datei › Unit verwenden öffnen das Atlas-Fenster',
     'Umschalt+F12 und Ansicht › Formulare öffnen das Atlas-Fenster',
     'Zuletzt benutzte Units oben (Anzahl, 0 = aus; derselbe Verlauf wie „Schnell öffnen“)'),
    ('Atlas window “Search units”',
     'Ctrl+F12 and View › Units open the Atlas window',
     'Path display',
     'relative to project group',
     'relative, shortened in the middle',
     'absolute',
     'Grouping',
     'Remember collapsed groups per project group',
     'Chip row origin and kind',
     'Preselected origin',
     'Typed filters p: and t: in the search field',
     'Also search the caption of forms',
     'Preview',
     'Form sketch in the preview',
     '“Used by” in the preview',
     'Collapse preview sections that do not fit',
     'Check marks and multiple selection',
     'Action bar',
     'Action “Add to uses”',
     'Search units (Atlas), own shortcut',
     'Alt+F11 and File › Use Unit open the Atlas window',
     'Shift+F12 and View › Forms open the Atlas window',
     'Recently used units on top (count, 0 = off; same history as Quick Open)'));

{ TAtlasUnitSearchPageStrings }

class function TAtlasUnitSearchPageStrings.Text(AId: TAtlasUnitSearchPageTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
