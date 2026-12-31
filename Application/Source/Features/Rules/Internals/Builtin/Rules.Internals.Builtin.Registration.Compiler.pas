/// <summary>Anmeldung der eingebauten Prüfregeln für Compiler und Quelltext.</summary>
/// <remarks>
/// Anmeldung der eingebauten Prüfregeln für Compiler und Quelltext (Fallen, die dcc anders liest als gemeint, Hinweise
/// des
/// Compilers, Delphi-Semantik, Zeilenumbrüche, Merge-Konflikte, Migration nach Win64 und Unicode, Zeichen im
/// Quelltext, unsicherer Code, Assembler). Rules.Internals.Builtin ruft die Registration-Units
/// nacheinander auf; eine je Thema.
/// </remarks>
unit Rules.Internals.Builtin.Registration.Compiler;

interface

uses
  Rules.Internals.Registry;

/// <summary>Meldet die Regeln für Compiler und Quelltext in ARegistry an.</summary>
procedure RegisterBuiltinCompilerRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Internals.Builtin.CompilerTraps,
  Rules.Internals.Builtin.CompilerTraps.Rtl,
  Rules.Internals.Builtin.CompilerTraps.Scopes,
  Rules.Internals.Builtin.CompilerTraps.MethodRefs,
  Rules.Internals.Builtin.CompilerHints,
  Rules.Internals.Builtin.DelphiSemantics,
  Rules.Internals.Builtin.InactiveBranches,
  Rules.Internals.Builtin.LineBreaks,
  Rules.Internals.Builtin.MergeConflicts,
  Rules.Internals.Builtin.Migration,
  Rules.Internals.Builtin.Unicode,
  Rules.Internals.Builtin.UnsafeCode,
  Rules.Internals.Builtin.Assembler;

procedure RegisterBuiltinCompilerRules(const ARegistry: TRuleRegistry);
begin
  RegisterCompilerTrapRules(ARegistry);
  RegisterCompilerTrapRtlRules(ARegistry);
  RegisterCompilerTrapScopeRules(ARegistry);
  RegisterCompilerTrapMethodRefRules(ARegistry);
  RegisterCompilerHintRules(ARegistry);
  RegisterDelphiSemanticsRules(ARegistry);
  RegisterInactiveBranchRules(ARegistry);
  RegisterLineBreakRules(ARegistry);
  RegisterMergeConflictRules(ARegistry);
  RegisterMigrationRules(ARegistry);
  RegisterUnicodeRules(ARegistry);
  RegisterUnsafeCodeRules(ARegistry);
  RegisterAssemblerRules(ARegistry);
end;

end.
