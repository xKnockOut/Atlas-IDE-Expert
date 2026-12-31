/// <summary>Anmeldung der eingebauten Prüfregeln für Anweisungen und Ausdrücke.</summary>
/// <remarks>
/// Anmeldung der eingebauten Prüfregeln für Anweisungen und Ausdrücke (Ablauf, Aufrufe, Sprünge, Schleifen,
/// Bedingungen,
/// Rekursion, eingefangene Variablen, verworfene Ergebnisse, Redewendungen, Performance, Format-Argumente).
/// Rules.Internals.Builtin ruft die Registration-Units
/// nacheinander auf; eine je Thema.
/// </remarks>
unit Rules.Internals.Builtin.Registration.Statements;

interface

uses
  Rules.Internals.Registry;

/// <summary>Meldet die Regeln für Anweisungen und Ausdrücke in ARegistry an.</summary>
procedure RegisterBuiltinStatementRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Internals.Builtin.Flow,
  Rules.Internals.Builtin.Flow.NilResults,
  Rules.Internals.Builtin.Capture,
  Rules.Internals.Builtin.Performance,
  Rules.Internals.Builtin.Recursion,
  Rules.Internals.Builtin.Expressions,
  Rules.Internals.Builtin.Statements,
  Rules.Internals.Builtin.Calls,
  Rules.Internals.Builtin.Jumps,
  Rules.Internals.Builtin.Loops,
  Rules.Internals.Builtin.IgnoredResult,
  Rules.Internals.Builtin.Conditions,
  Rules.Internals.Builtin.Idioms,
  Rules.Internals.Builtin.Inlining,
  Rules.Internals.Builtin.FormatArgs,
  Rules.Internals.Builtin.PowerArguments,
  Rules.Internals.Builtin.Lists,
  Rules.Internals.Builtin.Texts.Concat;

procedure RegisterBuiltinStatementRules(const ARegistry: TRuleRegistry);
begin
  RegisterFlowRules(ARegistry);
  RegisterFlowNilResultRules(ARegistry);
  RegisterCaptureRules(ARegistry);
  RegisterPerformanceRules(ARegistry);
  RegisterRecursionRules(ARegistry);
  RegisterExpressionRules(ARegistry);
  RegisterStatementRules(ARegistry);
  RegisterCallRules(ARegistry);
  RegisterJumpRules(ARegistry);
  RegisterLoopRules(ARegistry);
  RegisterIgnoredResultRules(ARegistry);
  RegisterConditionRules(ARegistry);
  RegisterIdiomRules(ARegistry);
  RegisterInliningRules(ARegistry);
  RegisterFormatArgsRules(ARegistry);
  RegisterPowerArgumentsRules(ARegistry);
  RegisterListRules(ARegistry);
  RegisterTextRules(ARegistry);
end;

end.
