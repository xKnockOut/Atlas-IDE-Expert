unit Atlas.IDE.Editor.MultiCursor.Hosting.Texts;

// Texte von „Mehrere Einfügemarken“ im Editor (#3093) auf Deutsch und Englisch. Die Sprache bestimmt
// `TAtlasStrings.Language`; jeder Aufruf liest sie neu.

interface

{$SCOPEDENUMS ON}

type
  TAtlasMultiCursorUiTextId = (
    MultiCursorStatus, MultiCursorStatusHint);

  TAtlasMultiCursorUiTexts = class
  public
    class function Text(AId: TAtlasMultiCursorUiTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasMultiCursorUiTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasMultiCursorUiTextId] of string = (
    ('%d Einfügemarken',
     'Mehrere Einfügemarken aktiv; Esc oder ein Klick beendet sie'),
    ('%d cursors',
     'Multiple cursors active; Esc or a click ends them'));

{ TAtlasMultiCursorUiTexts }

class function TAtlasMultiCursorUiTexts.Text(AId: TAtlasMultiCursorUiTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasMultiCursorUiTexts.Fmt(AId: TAtlasMultiCursorUiTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
