/// <summary>Texte von „Typ des Ausdrucks“ im Editor auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte von „Ausdruckstyp“ im Editor (#3093) auf Deutsch und Englisch. Die Sprache bestimmt `TAtlasStrings.Language`;
/// jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Editor.ExpressionType.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasExpressionTypeUiTextId = (
    ExpressionTypeValue, ExpressionTypeWiden, ExpressionTypeConvert, ExpressionTypeOverload,
    ExpressionTypeNoExpression, ExpressionTypeUnknownName, ExpressionTypeOperator, ExpressionTypeOperatorUnary,
    ExpressionTypeNoResult, ExpressionTypeUnknown, ExpressionTypeExpand, ExpressionTypeFailed,
    ExpressionTypeInsertValue, ExpressionTypeAppendComment);

  TAtlasExpressionTypeUiTexts = class
  public
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasExpressionTypeUiTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasExpressionTypeUiTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasExpressionTypeUiTextId] of string = (
    ('= %s',
     '%s: %s wird zu %s erweitert',
     '%s: %s wird zu %s umgewandelt',
     'Überladung: %s',
     'Kein Ausdruck an dieser Stelle',
     'Kein Typ: unbekannter Name %s',
     'Kein Typ: %s passt nicht zu %s und %s',
     'Kein Typ: %s passt nicht zu %s',
     'Kein Typ: %s liefert keinen Wert',
     'Kein Typ: %s nicht auflösbar',
     '%s erneut: umschließender Ausdruck',
     'Typ des Ausdrucks: %s',
     'Wert einsetzen',
     'Als Kommentar anhängen'),
    ('= %s',
     '%s: %s is widened to %s',
     '%s: %s is converted to %s',
     'Overload: %s',
     'No expression here',
     'No type: unknown name %s',
     'No type: %s does not fit %s and %s',
     'No type: %s does not fit %s',
     'No type: %s returns no value',
     'No type: cannot resolve %s',
     '%s again: enclosing expression',
     'Expression type: %s',
     'Insert value',
     'Append as comment'));

{ TAtlasExpressionTypeUiTexts }

class function TAtlasExpressionTypeUiTexts.Text(AId: TAtlasExpressionTypeUiTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasExpressionTypeUiTexts.Fmt(AId: TAtlasExpressionTypeUiTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
