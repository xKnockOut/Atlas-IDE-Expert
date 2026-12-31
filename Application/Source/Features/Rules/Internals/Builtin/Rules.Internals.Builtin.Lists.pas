/// <summary>Anmeldung der Prüfregeln für Listen und Indizes.</summary>
/// <remarks>
/// Anmeldung der Prüfregeln für Listen und Indizes (#3385 bis #3389, Gruppe Fehler finden): Zugriffe hinter dem Ende
/// einer Liste, die sicher bekannt ist (Rules.Internals.Builtin.Lists.Shared liefert den gemeinsamen Lauf).
/// </remarks>
unit Rules.Internals.Builtin.Lists;

interface

uses
  Rules.Internals.Registry;

/// <summary>Meldet die Regeln für Listen und Indizes in ARegistry an.</summary>
procedure RegisterListRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Internals.Builtin.Lists.BeyondKnownCount,
  Rules.Internals.Builtin.Lists.EqualsCount,
  Rules.Internals.Builtin.Lists.IndexOfUnchecked,
  Rules.Internals.Builtin.Lists.NegativeCheck,
  Rules.Internals.Builtin.Lists.SortedModify;

procedure RegisterListRules(const ARegistry: TRuleRegistry);
begin
  RegisterIndexBeyondKnownCountRules(ARegistry);
  RegisterIndexEqualsCountRules(ARegistry);
  RegisterAccessAfterNegativeCheckRules(ARegistry);
  RegisterIndexOfUncheckedRules(ARegistry);
  RegisterSortedListModifyRules(ARegistry);
end;

end.
