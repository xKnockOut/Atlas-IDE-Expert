/// <summary>Oberflächentexte von „Definition und Referenzen einblenden“ und des Gegenstücks auf Deutsch und
/// Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Features „Definition und Referenzen einblenden“ (#505) und des Gegenstücks (#2564) auf
/// Deutsch und Englisch. Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Base.Peek.Hosting.Strings;

interface

{$SCOPEDENUMS ON}

type
  TAtlasPeekTextId = (
    ImplementationAt, KeysHint, TitleDefinition, TitleReferences, NoDefinition, NoReferences, Failed,
    CounterpartBody, CounterpartDeclaration, CounterpartNoBody, CounterpartNoDeclaration, CounterpartEmpty,
    CounterpartHint);

  TAtlasPeekStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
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
     'Atlas: Suche fehlgeschlagen: %s',
     'Gegenstück · Implementierung von %s',
     'Gegenstück · Deklaration von %s',
     '%s hat keine Implementierung (abstract, Interface oder external).',
     '%s steht nur im implementation-Abschnitt und hat keine eigene Deklaration.',
     'Cursor in eine Methode setzen, um ihr Gegenstück zu sehen.',
     'Doppelklick springt hin'),
    ('Implementation · %s:%d',
     'Esc closes · Enter opens · Page Up/Down scrolls',
     'Definition: %s',
     'References to %s (%d)',
     'No definition found for "%s".',
     'No references to "%s" found.',
     'Atlas: Search failed: %s',
     'Counterpart · implementation of %s',
     'Counterpart · declaration of %s',
     '%s has no implementation (abstract, interface or external).',
     '%s exists only in the implementation section and has no separate declaration.',
     'Place the cursor in a method to see its counterpart.',
     'Double-click jumps there'));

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
