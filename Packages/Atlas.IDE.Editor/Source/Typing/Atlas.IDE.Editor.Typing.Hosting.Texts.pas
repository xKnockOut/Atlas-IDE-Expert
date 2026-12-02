unit Atlas.IDE.Editor.Typing.Hosting.Texts;

// Texte von „Blockkommentar und Einfügen mit uses“ im Editor (#3093) auf Deutsch und Englisch. Die Sprache bestimmt
// `TAtlasStrings.Language`; jeder Aufruf liest sie neu.

interface

{$SCOPEDENUMS ON}

type
  TAtlasTypingUiTextId = (
    SmartPasteName, SmartPasteNone, SmartPasteOne, SmartPasteTitle, SmartPasteNoUnit, SmartPasteAccept,
    SmartPasteCancel, ToggleBlockCommentRefused);

  TAtlasTypingUiTexts = class
  public
    class function Text(AId: TAtlasTypingUiTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTypingUiTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasTypingUiTextId] of string = (
    ('Einfügen mit uses-Ergänzung',
     'Keine Unit ergänzen',
     'Unit ergänzen: %s',
     '%d Units ergänzen: %s',
     'keine',
     'Übernehmen (Enter)',
     'Verwerfen (Esc)',
     'Blockkommentar: Die Markierung enthält } und *), nichts geändert.'),
    ('Paste with uses completion',
     'Add no unit',
     'Add unit: %s',
     'Add %d units: %s',
     'none',
     'Accept (Enter)',
     'Discard (Esc)',
     'Block comment: the selection contains } and *), nothing changed.'));

{ TAtlasTypingUiTexts }

class function TAtlasTypingUiTexts.Text(AId: TAtlasTypingUiTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasTypingUiTexts.Fmt(AId: TAtlasTypingUiTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
