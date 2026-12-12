unit Rules.Builtin.Style;

// Stilregeln (#104), jede einzeln abschaltbar:
//   bool-compare             X = True / X = False bei Boolean (nicht LongBool, WordBool, ByteBool)
//   redundant-assigned-free  if Assigned(X) then X.Free; Free prüft selbst auf nil
//   raise-in-finally         raise in einem finally-Block überdeckt die laufende Ausnahme
//   redundant-parens         Klammern um die ganze Bedingung bzw. rechte Seite (Standard aus)
//   redundant-begin-end      begin/end um eine einzelne Anweisung (Standard aus)
//   with-statement           with verdeckt, zu welchem Objekt ein Bezeichner gehört (#94)
//   boolean-assign-if        if B then X := True else X := False bzw. if B then Exit(True); Exit(False);
//                            Korrektur X := B, X := not B bzw. Exit(B) (#935)
//   case-insensitive-compare UpperCase(A) = UpperCase(B), LowerCase(A) = 'x', A.ToUpper = B.ToUpper …;
//                            Korrektur SameText bzw. AnsiSameText (#936)
//   magic-number             Zahlenliteral in Anweisungen außerhalb von const, Typen und Array-Grenzen,
//                            nicht in der Option "allowed" (Standard aus, niedrige Konfidenz); Korrektur
//                            „Konstante einführen“ aus #50 (#937). Still bei Zahlen, die für sich sprechen: DPI-Basis
//                            96 in MulDiv, volle Bitmasken ($FF, $FFFF, $FFFFFFFF), Zeiteinheiten 24, 60, 1000, 3600
//                            in *, /, div, mod und Argumente von Aufrufen in einem Array-Literal, deren Argumente
//                            alle Zahlen sind (Punktlisten wie [P(3.5, 1.5), P(9.5, 1.5)])
//   line-length, public-field, global-variable, missing-begin-end und method-order stehen in Style.LineLength,
//                            Style.Declarations, Style.BeginEnd und Style.MethodOrder; RegisterStyleRules meldet
//                            auch sie an.
// Exit, Break und Continue aus einem finally-Block lehnt der Compiler selbst ab;
// dafür gibt es keine eigene Regel.

interface

uses
  Rules.Contract,
  Rules.Registry;

/// <summary>Registriert die Stilregeln, auch die aus Style.LineLength, Style.Declarations und Style.BeginEnd.
/// </summary>
procedure RegisterStyleRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Rules.Builtin.Style.LineLength,
  Rules.Builtin.Style.Declarations,
  Rules.Builtin.Style.BeginEnd,
  Rules.Builtin.Style.MethodOrder,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Builtin.Style.BoolCompare,
  Rules.Builtin.Style.RedundantAssignedFree,
  Rules.Builtin.Style.RaiseInFinally,
  Rules.Builtin.Style.RedundantParens,
  Rules.Builtin.Style.RedundantBeginEnd,
  Rules.Builtin.Style.WithStatement,
  Rules.Builtin.Style.BooleanAssignIf,
  Rules.Builtin.Style.CaseInsensitiveCompare,
  Rules.Builtin.Style.MagicNumber,
  Rules.Builtin.Style.Shared;

procedure RegisterStyleRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TBoolCompareRule.Create);
  ARegistry.Register(TRedundantAssignedFreeRule.Create);
  ARegistry.Register(TRaiseInFinallyRule.Create);
  ARegistry.Register(TRedundantParensRule.Create);
  ARegistry.Register(TRedundantBeginEndRule.Create);
  ARegistry.Register(TWithStatementRule.Create);
  ARegistry.Register(TBooleanAssignIfRule.Create);
  ARegistry.Register(TCaseInsensitiveCompareRule.Create);
  ARegistry.Register(TMagicNumberRule.Create);
  ARegistry.Register(TLineLengthRule.Create);
  ARegistry.Register(TPublicFieldRule.Create);
  ARegistry.Register(TGlobalVariableRule.Create);
  ARegistry.Register(TMissingBeginEndRule.Create);
  ARegistry.Register(TMethodOrderRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.Style', cTexts);

end.
