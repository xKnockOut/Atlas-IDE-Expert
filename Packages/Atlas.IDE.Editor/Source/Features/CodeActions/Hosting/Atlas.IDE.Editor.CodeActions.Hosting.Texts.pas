/// <summary>Meldungen und Beschriftungen der Code-Aktionen auf Deutsch und Englisch.</summary>
/// <remarks>Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Editor.CodeActions.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasCodeActionTextId = (
    NoActions, TextCopied, KindFix, KindRefactor, KindSource, ActionDisabled, ActionNote, UsesActionMissing,
    ActionTagMissing, ActionsStale);

  TAtlasCodeActionTexts = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasCodeActionTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasCodeActionTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasCodeActionTextId] of string = (
    ('Atlas: An dieser Stelle gibt es keine Code-Aktionen.',
     'Atlas: Text in die Zwischenablage kopiert.',
     'Korrektur',
     'Umbau',
     'Quelltext',
     'Atlas: %s geht hier nicht: %s',
     'Hinweis',
     'Atlas: Das geht hier nicht sicher (Direktive oder Kommentar in der uses-Liste).',
     'Atlas: Für diesen Befund liegt gerade keine Korrektur vor (Prüfung läuft noch oder der Befund ist veraltet).',
     'Atlas: Der Text hat sich geändert, während die Code-Aktionen geladen wurden. Bitte erneut aufrufen.'),
    ('Atlas: No code actions here.',
     'Atlas: Text copied to the clipboard.',
     'Quick fix',
     'Refactoring',
     'Source',
     'Atlas: %s is not possible here: %s',
     'Note',
     'Atlas: This cannot be done safely here (directive or comment in the uses list).',
     'Atlas: No fix is available for this finding right now (check still running or finding outdated).',
     'Atlas: The text changed while the code actions were loading. Please try again.'));

{ TAtlasCodeActionTexts }

class function TAtlasCodeActionTexts.Text(AId: TAtlasCodeActionTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasCodeActionTexts.Fmt(AId: TAtlasCodeActionTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
