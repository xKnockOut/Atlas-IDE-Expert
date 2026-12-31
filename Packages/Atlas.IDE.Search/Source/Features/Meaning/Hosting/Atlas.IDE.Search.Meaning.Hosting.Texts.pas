/// <summary>Texte der Suche nach Bedeutung auf Deutsch und Englisch.</summary>
/// <remarks>Palette, Ergebnisliste und Hinweise der Suche nach Bedeutung (#2294). Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder
/// Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Search.Meaning.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasMeaningTextId = (
    Title, Status, Empty, Path, ListTitle, NoWords, NoHits, NoServer, NoResults);

  TAtlasMeaningStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasMeaningTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasMeaningTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasMeaningTextId] of string = (
    ('Suche nach Bedeutung',
     'Enter: passende Routinen und Typen im Ergebnisfenster · ohne KI',
     'Frage nach dem „?“ eingeben, etwa „?wo wird der Rabatt berechnet“',
     'Suche',
     'Bedeutung „%s“ · %d Stellen · ohne KI',
     'Suche nach Bedeutung: Die Frage enthält keine Wörter mit Inhalt.',
     'Suche nach Bedeutung: keine Treffer für „%s“. Andere Wörter versuchen oder Synonyme in ' +
       'navigation.meaningSynonyms eintragen.',
     'Suche nach Bedeutung: Der Atlas-Server läuft nicht.',
     'Suche nach Bedeutung: Das Ergebnisfenster ist nicht verfügbar.'),
    ('Search by meaning',
     'Enter: matching routines and types in the results window · without AI',
     'Type a question after the “?”, e.g. “?where is the discount calculated”',
     'Search',
     'Meaning “%s” · %d places · without AI',
     'Search by meaning: the question contains no words with content.',
     'Search by meaning: no matches for “%s”. Try other words or add synonyms in navigation.meaningSynonyms.',
     'Search by meaning: the Atlas server is not running.',
     'Search by meaning: the results window is not available.'));

{ TAtlasMeaningStrings }

class function TAtlasMeaningStrings.Text(AId: TAtlasMeaningTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasMeaningStrings.Fmt(AId: TAtlasMeaningTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
