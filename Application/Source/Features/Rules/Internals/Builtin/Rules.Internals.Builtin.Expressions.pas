/// <summary>Regeln für Ausdrücke, die anders gebunden oder ausgewertet werden als gemeint.</summary>
/// <remarks>
/// Regeln für Ausdrücke, die anders gebunden werden als gemeint (#909):
///   operator-precedence   not bindet stärker als in und Vergleiche (#911):
///                         "not X in Menge" ist "(not X) in Menge", "not A = B"
///                         ist "(not A) = B", bei Ganzzahlen bitweise. "not X is T" ist "(not X) is T" und
///                         übersetzt in Delphi nie (E2015); das meldet die Regel bei jedem Typ.
/// Gemeldet wird nur, wenn der Typ des Operanden in der Datei deklariert und
/// kein Boolean ist (Atlas.Common.Pascal.DeclaredTypes); unbekannte Typen und
/// Variants bleiben stumm.
///   duplicate-condition   (#928) steht in Rules.Internals.Builtin.Expressions.DuplicateConditions und
///                         wird hier mit angemeldet.
///   string-index-base     Copy(S, 0, N), Delete(S, 0, N), Insert(T, S, 0) auf Strings (deklarierter Typ,
///                         Literal, .Text/.Caption) und Pos(…) verglichen mit -1 bzw. >= 0 (#951); umgekehrt
///                         S.IndexOf(…) > 0 bzw. &lt; 1 (nullbasiert, -1 bei keinem Treffer; LastIndexOf nicht,
///                         dort ist "> 0" meist bewusst).
///   null-compare          X = Null bzw. X &lt;> Null (#953): Das Ergebnis hängt von NullEqualityRule ab (Vorgabe
///                         ncrLoose vergleicht wie erwartet, ncrStrict liefert nie wahr, ncrError eine Exception).
///                         Korrektur: Feld.IsNull bei X.Value auf FieldByName/FindField/Fields[…]/Params bzw.
///                         einem Feld vom Typ T…Field/T…Param, sonst VarIsNull(X); bei &lt;> mit not.
///   pos-arguments-swapped Pos(Text, ';') statt Pos(';', Text), ebenso PosEx, StartsText, EndsText (…Str, Ansi…) und
///                         umgekehrt ContainsText(';', Text) (#1045): an der Stelle des Textes ein kurzes Literal
///                         (bis maxLiteralLength Zeichen, Vorgabe 3), an der Stelle des Teils sicher ein String
///                         (deklarierter Typ, .Text/.Caption, String-Funktion, Verkettung). Zeichen bleiben stumm:
///                         Pos(C, ';,') prüft bewusst, ob C einer der Trenner ist.
///   integer-division-to-float
///                         Schnitt := Summe div Anzahl mit Schnitt: Double (#1046): div schneidet ab, bevor zugewiesen
///                         wird; auch Teil div Gesamt * 100, Result und var X: Double := …. Gesucht wird durch Klammern
///                         und + - * / hindurch, nicht in Aufrufen (Round(A div B)). Ziel mit in der Datei deklariertem
///                         Gleitkommatyp; TDateTime bleibt stumm (ganze Tage sind dort meist gewollt), ebenso with
///                         und Trunc(A) div Trunc(B) (ausdrücklich gewandelt, also gewollt ganzzahlig).
///   conditional-expression-version
///                         Bedingungsausdruck X := if C then A else B in einem Projekt, das mit Delphi 12 oder älter
///                         übersetzen muss (#684, Gruppe Compiler, wie E2029): gemeldet wird der äußerste Ausdruck,
///                         nicht in Zweigen von {$IF}, die nach CompilerVersion, RTLVersion, VERnnn oder Declared
///                         fragen. Korrektur „In if-Anweisung umwandeln“ (TConditionalExpression), auch als
///                         Sammelkorrektur. Ohne bekannte Version still.
/// </remarks>
unit Rules.Internals.Builtin.Expressions;

interface

uses
  Rules.Internals.Registry;

/// <summary>Trägt die 7 Regeln dieses Bereichs in ARegistry ein.</summary>
procedure RegisterExpressionRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  Atlas.Common.Semantics.ConditionalExpression,
  Rules.Internals.Builtin.Expressions.DuplicateConditions,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Expressions.OperatorPrecedence,
  Rules.Internals.Builtin.Expressions.StringIndexBase,
  Rules.Internals.Builtin.Expressions.NullCompare,
  Rules.Internals.Builtin.Expressions.PosArgumentsSwapped,
  Rules.Internals.Builtin.Expressions.IntegerDivisionToFloat,
  Rules.Internals.Builtin.Expressions.ConditionalExpressionVersion,
  Rules.Internals.Builtin.Expressions.Shared;

procedure RegisterExpressionRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TOperatorPrecedenceRule.Create);
  ARegistry.Register(TDuplicateConditionRule.Create);
  ARegistry.Register(TStringIndexBaseRule.Create);
  ARegistry.Register(TNullCompareRule.Create);
  ARegistry.Register(TPosArgumentsSwappedRule.Create);
  ARegistry.Register(TIntegerDivisionToFloatRule.Create);
  ARegistry.Register(TConditionalExpressionVersionRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Expressions', cTexts);

end.
