/// <summary>Texte von „Mehrere Einfügemarken“ und der Leiste „Fortlaufende Werte“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte von „Mehrere Einfügemarken“ im Editor (#3093) und der Leiste „Fortlaufende Werte“ (#2559) auf Deutsch und
/// Englisch. Die Sprache bestimmt
/// `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Editor.MultiCursor.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasMultiCursorUiTextId = (
    MultiCursorStatus, MultiCursorStatusHint, SequenceTitle, SequenceStart, SequenceStep, SequenceFormat,
    SequenceFormatHint, SequenceReverse, SequenceApply, SequenceApplyHint, SequencePreview, SequenceInvalid,
    SequenceNeedsCarets);

  TAtlasMultiCursorUiTexts = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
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
     'Mehrere Einfügemarken aktiv; Esc oder ein Klick beendet sie',
     'Fortlaufende Werte',
     'Start',
     'Schritt',
     'Format',
     '0 dezimal, 00 mit führenden Nullen, $00 hexadezimal, A oder a Buchstaben, # im Muster (cProfile#) wird die Zahl',
     'umgekehrt',
     'Übernehmen',
     'An allen Marken einsetzen (Enter); Esc schließt ohne Änderung',
     'Vorschau: %s',
     'Ungültig: unbekanntes Format, negativer Wert für $ bzw. Buchstaben oder Überlauf',
     'Atlas: Fortlaufende Werte brauchen mehrere Einfügemarken.'),
    ('%d cursors',
     'Multiple cursors active; Esc or a click ends them',
     'Sequence',
     'Start',
     'Step',
     'Format',
     '0 decimal, 00 with leading zeros, $00 hexadecimal, A or a letters, # in a pattern (cProfile#) becomes the number',
     'reverse',
     'Apply',
     'Insert at all cursors (Enter); Esc closes without changes',
     'Preview: %s',
     'Invalid: unknown format, negative value for $ or letters, or overflow',
     'Atlas: A sequence needs multiple cursors.'));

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
