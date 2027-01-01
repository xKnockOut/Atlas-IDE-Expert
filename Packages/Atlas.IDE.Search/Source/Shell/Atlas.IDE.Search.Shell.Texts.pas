/// <summary>Texte des Moduls Suche für Befehle und Menü auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte des Moduls Suche, die Modulklasse und Composition brauchen: Befehle und Menü,
/// auf Deutsch und Englisch (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht
/// daher keine eigene Meldung. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Search.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasSearchTextId = (
    UnitSearchIdeDialog, SearchClearCommand, UseUnitCommand, FormsCommand, UseUnitIdeDialog, FormsIdeDialog,
    QueryCommand, MenuGroupUnits, SearchKeepCommand, SearchKeptCommand, BookmarkHitsCommand, ActivitySearch,
    OutputCommand, ModuleName);

  TAtlasSearchStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasSearchTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasSearchTextId] of string = (
    ('IDE-Dialog Units suchen',
     'Suchmarkierungen entfernen',
     'Unit verwenden (Atlas)',
     'Formulare suchen (Atlas)',
     'IDE-Dialog Unit verwenden',
     'IDE-Dialog Formulare',
     'Code abfragen',
     'Units und Abfragen',
     'Atlas-Suche: Trefferliste festhalten',
     'Atlas-Suche: festgehaltene Trefferlisten …',
     'Atlas-Suche: Treffer als Lesezeichengruppe',
     'Suche',
     'Atlas-Suche: Herkunft einer Ausgabe …',
     'Suche'),
    ('IDE dialog Search units',
     'Clear search highlights',
     'Use unit (Atlas)',
     'Find forms (Atlas)',
     'IDE dialog Use Unit',
     'IDE dialog Forms',
     'Query code',
     'Units and queries',
     'Atlas Search: keep results',
     'Atlas Search: kept result lists …',
     'Atlas Search: matches as bookmark group',
     'Search',
     'Atlas Search: find source of output …',
     'Search'));

{ TAtlasSearchStrings }

class function TAtlasSearchStrings.Text(AId: TAtlasSearchTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
