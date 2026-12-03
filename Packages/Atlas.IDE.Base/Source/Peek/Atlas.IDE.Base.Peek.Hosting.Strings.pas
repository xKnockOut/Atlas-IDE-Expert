unit Atlas.IDE.Base.Peek.Hosting.Strings;

// Oberflächentexte des Features „Definition und Referenzen einblenden“ (#505) auf Deutsch und Englisch. Die Sprache
// bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu.

interface

{$SCOPEDENUMS ON}

type
  TAtlasPeekTextId = (
    ImplementationAt, KeysHint, TitleDefinition, TitleReferences, NoDefinition, NoReferences, Failed);

  TAtlasPeekStrings = class
  public
    class function Text(AId: TAtlasPeekTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasPeekTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasPeekTextId] of string = (
    ('Implementierung · %s:%d',
     'Esc schließt · Enter öffnet · Bild auf/ab scrollt',
     'Definition: %s',
     'Referenzen auf %s (%d)',
     'Keine Definition für „%s“ gefunden.',
     'Keine Referenzen auf „%s“ gefunden.',
     'Atlas: Suche fehlgeschlagen: %s'),
    ('Implementation · %s:%d',
     'Esc closes · Enter opens · Page Up/Down scrolls',
     'Definition: %s',
     'References to %s (%d)',
     'No definition found for "%s".',
     'No references to "%s" found.',
     'Atlas: Search failed: %s'));

{ TAtlasPeekStrings }

class function TAtlasPeekStrings.Text(AId: TAtlasPeekTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasPeekStrings.Fmt(AId: TAtlasPeekTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
