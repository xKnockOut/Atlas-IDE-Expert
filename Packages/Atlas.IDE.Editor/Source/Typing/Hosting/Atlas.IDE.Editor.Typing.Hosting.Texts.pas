/// <summary>Texte von Blockkommentar, Einfügen mit uses und Einfügen als Delphi-Typen im Editor, deutsch und
/// englisch.</summary>
/// <remarks>
/// Texte von „Blockkommentar, Einfügen mit uses und Einfügen als Delphi-Typen“ im Editor (#3093, #2558) auf Deutsch
/// und Englisch. Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasTypingUiTextId = (
    SmartPasteName, SmartPasteNone, SmartPasteOne, SmartPasteTitle, SmartPasteNoUnit, SmartPasteAccept,
    SmartPasteCancel, ToggleBlockCommentRefused, PasteAsRootName, PasteAsEmpty, PasteAsNothing, PasteAsTooLarge,
    PasteAsNoServer);

  TAtlasTypingUiTexts = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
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
     'Blockkommentar: Die Markierung enthält } und *), nichts geändert.',
     'Name des Wurzeltyps:',
     'Einfügen als Delphi-Typen: Die Zwischenablage enthält keinen Text.',
     'Einfügen als Delphi-Typen: weder JSON noch Tabelle (CSV, TSV, Markdown) erkannt, nichts eingefügt.',
     'Einfügen als Delphi-Typen: Die Zwischenablage ist größer als 1 MB, nichts eingefügt.',
     'Einfügen als Delphi-Typen: Der Atlas-Server läuft nicht.'),
    ('Paste with uses completion',
     'Add no unit',
     'Add unit: %s',
     'Add %d units: %s',
     'none',
     'Accept (Enter)',
     'Discard (Esc)',
     'Block comment: the selection contains } and *), nothing changed.',
     'Name of the root type:',
     'Paste as Delphi types: the clipboard holds no text.',
     'Paste as Delphi types: neither JSON nor a table (CSV, TSV, Markdown) found, nothing pasted.',
     'Paste as Delphi types: the clipboard is larger than 1 MB, nothing pasted.',
     'Paste as Delphi types: the Atlas server is not running.'));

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
