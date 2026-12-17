unit Atlas.IDE.Bookmarks.Todos.Hosting.Texts;

// Texte des Filterdialogs der TODO-Liste (#68) auf Deutsch und Englisch.
// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher
// keine eigene Meldung.

interface

type
  TAtlasTodosViewTextId = (
    TodoFilterTitle, TodoFilterCategory, TodoFilterOwner, TodoFilterUnit, TodoFilterKeyword, TodoFilterDone,
    TodoFilterHint, TodoFilterOk, TodoFilterCancel, TodoFilterReset);

  TAtlasTodosViewTexts = class
  public
    class function Text(AId: TAtlasTodosViewTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasTodosViewTextId] of string = (
    ('TODOs filtern',
     'Kategorie (-c):',
     'Person (-o):',
     'Unit:',
     'Marke:',
     'Erledigte zeigen (DONE)',
     'Leere Felder filtern nicht; die Vorschläge stammen aus der letzten Liste.',
     'Anzeigen',
     'Abbrechen',
     'Zurücksetzen'),
    ('Filter TODOs',
     'Category (-c):',
     'Owner (-o):',
     'Unit:',
     'Keyword:',
     'Show done entries (DONE)',
     'Empty fields do not filter; suggestions come from the last list.',
     'Show',
     'Cancel',
     'Reset'));

{ TAtlasTodosViewTexts }

class function TAtlasTodosViewTexts.Text(AId: TAtlasTodosViewTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
