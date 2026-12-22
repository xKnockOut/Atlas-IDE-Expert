/// <summary>Texte der Klappliste „Abfrage“ zu gespeicherten Suchen und Zusatzfilter.</summary>
/// <remarks>Deutsch und Englisch in derselben Reihenfolge (#2438, #2439).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryTexts;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Klappliste „Abfrage“.</summary>
  TAtlasQueryMenuTextId = (OwnGroup, SavedGroup, Mine, Shared, TakeOver, TakeOverHint, Narrow, NarrowPrompt,
    NarrowHint, NarrowClose);
{$SCOPEDENUMS OFF}

  /// <summary>Liest die Texte in der Sprache der Oberfläche.</summary>
  TAtlasQueryMenuStrings = class
  public
    /// <summary>Text AId.</summary>
    class function Text(AId: TAtlasQueryMenuTextId): string; static;
    /// <summary>Text AId mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasQueryMenuTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  /// <summary>Alle Texte je Sprache.</summary>
  cTexts: array[TAtlasLanguage, TAtlasQueryMenuTextId] of string = (
    ('Atlas',
     'Aus %s',
     'meine',
     'geteilt',
     'In Atlas übernehmen',
     'Kopiert die gespeicherte Suche in deine Abfragen; dort lässt sie sich ändern',
     'Zusätzlich filtern …',
     'Zusätzlich filtern, z. B. %s',
     'Grenzt die gewählte Abfrage ein, bis die IDE endet; Enter wendet an, Esc hebt auf',
     'Filter aufheben'),
    ('Atlas',
     'From %s',
     'mine',
     'shared',
     'Copy to Atlas',
     'Copies the saved search to your queries, where you can edit it',
     'Filter further …',
     'Filter further, e.g. %s',
     'Narrows the selected query until the IDE closes; Enter applies, Esc clears',
     'Clear filter'));

{ TAtlasQueryMenuStrings }

class function TAtlasQueryMenuStrings.Text(AId: TAtlasQueryMenuTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasQueryMenuStrings.Fmt(AId: TAtlasQueryMenuTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
