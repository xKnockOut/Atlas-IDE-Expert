/// <summary>Texte von „Umschließung entfernen“ im Editor auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte von „Umschließung entfernen“ im Editor (#3093) auf Deutsch und Englisch. Die Sprache bestimmt
/// `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Editor.Unwrap.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasUnwrapUiTextId = (
    UnwrapNothing, UnwrapFailed, UnwrapDone, UnwrapChanged, UnwrapAccept, UnwrapCancel, UnwrapLine, UnwrapIfElse,
    UnwrapKeepFinally, UnwrapDropFinally, UnwrapKeepBranch, UnwrapRaiseNote, UnwrapLoopNote, UnwrapWithNote,
    UnwrapBeginEnd, UnwrapTryFinally, UnwrapTryExcept, UnwrapIfThen, UnwrapWith, UnwrapFor, UnwrapWhile, UnwrapRepeat,
    UnwrapIfDef, UnwrapRegion, UnwrapKeepThen, UnwrapKeepElse, UnwrapKeepFirst, UnwrapKeepIfDefElse);

  TAtlasUnwrapUiTexts = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasUnwrapUiTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasUnwrapUiTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasUnwrapUiTextId] of string = (
    ('Umschließung entfernen: Am Cursor steht kein Konstrukt, das sich entfernen lässt.',
     'Umschließung entfernen fehlgeschlagen: %s',
     'Umschließung entfernt: %s',
     'Umschließung entfernen: Der Text hat sich geändert, nichts übernommen.',
     'Entfernen (Enter)',
     'Abbrechen (Esc)',
     'Zeile %d',
     'if … then … else',
     'finally-Teil behalten',
     'finally-Teil verwerfen',
     '%d. Zweig behalten',
     'Achtung: Der except-Teil enthält %s raise.',
     'Bezüge auf die Schleifenvariable %s bleiben stehen.',
     'with lässt sich nicht auflösen: %s',
     'begin … end',
     'try … finally … end',
     'try … except … end',
     'if … then',
     'with … do',
     'for … do',
     'while … do',
     'repeat … until',
     '{$IFDEF} … {$ENDIF}',
     '{$REGION} … {$ENDREGION}',
     'then-Zweig behalten',
     'else-Zweig behalten',
     'ersten Zweig behalten',
     '{$ELSE}-Zweig behalten'),
    ('Remove surrounding construct: nothing removable at the cursor.',
     'Remove surrounding construct failed: %s',
     'Removed surrounding construct: %s',
     'Remove surrounding construct: the text changed, nothing applied.',
     'Remove (Enter)',
     'Cancel (Esc)',
     'line %d',
     'if … then … else',
     'keep the finally part',
     'drop the finally part',
     'keep branch %d',
     'Caution: the except part contains %s raise statements.',
     'References to the loop variable %s stay.',
     'with cannot be resolved: %s',
     'begin … end',
     'try … finally … end',
     'try … except … end',
     'if … then',
     'with … do',
     'for … do',
     'while … do',
     'repeat … until',
     '{$IFDEF} … {$ENDIF}',
     '{$REGION} … {$ENDREGION}',
     'keep the then branch',
     'keep the else branch',
     'keep the first branch',
     'keep the {$ELSE} branch'));

{ TAtlasUnwrapUiTexts }

class function TAtlasUnwrapUiTexts.Text(AId: TAtlasUnwrapUiTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasUnwrapUiTexts.Fmt(AId: TAtlasUnwrapUiTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
