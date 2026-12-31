/// <summary>Oberflächentexte zum Weg zwischen Symbolen auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Analyse auf Deutsch und Englisch (#1455): Weg zwischen Symbolen (#1117). Die Sprache
/// bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher keine eigene
/// Meldung. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Analysis.SymbolPath.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasSymbolPathSearchTextId = (
    SymbolPathNoProject, SymbolPathNoServer, SymbolPathCaption, SymbolPathFrom, SymbolPathTo, SymbolPathInputHint,
    SymbolPathAll, SymbolPathMaxSteps, SymbolPathSearch, SymbolPathCancel, SymbolPathMissing, SymbolPathTitle,
    SymbolPathSearching, SymbolPathFailed, SymbolPathDisabled);

  TAtlasSymbolPathSearchTexts = class
  public
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasSymbolPathSearchTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasSymbolPathSearchTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasSymbolPathSearchTextId] of string = (
    ('Kein Projekt geöffnet.',
     'Der Atlas-Server läuft nicht.',
     'Weg zwischen Symbolen',
     '&Von',
     '&Nach',
     'Typ, Methode (TFoo.Bar), Routine, Feld, Property oder Unit',
     '&Alle gleich kurzen Wege (höchstens 5)',
     'Höchstens &Schritte',
     'Suchen',
     'Abbrechen',
     'Bitte „Von“ und „Nach“ angeben.',
     'Weg von %s nach %s',
     'Suche Weg von %s nach %s …',
     'Der Weg ließ sich nicht berechnen.',
     'Weg zwischen Symbolen ist ausgeschaltet (navigation.symbolPath).'),
    ('No project open.',
     'The Atlas server is not running.',
     'Path between symbols',
     '&From',
     '&To',
     'Type, method (TFoo.Bar), routine, field, property or unit',
     '&All equally short paths (up to 5)',
     'Maximum &steps',
     'Search',
     'Cancel',
     'Please enter “From” and “To”.',
     'Path from %s to %s',
     'Searching path from %s to %s …',
     'The path could not be calculated.',
     'Path between symbols is switched off (navigation.symbolPath).'));

class function TAtlasSymbolPathSearchTexts.Text(AId: TAtlasSymbolPathSearchTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasSymbolPathSearchTexts.Fmt(AId: TAtlasSymbolPathSearchTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
