/// <summary>Anmeldung der Prüfregeln für Listen und Indizes.</summary>
/// <remarks>
/// Anmeldung der Prüfregeln für Listen und Indizes (#3385 bis #3389, Gruppe Fehler finden): Zugriffe hinter dem Ende
/// einer Liste, die sicher bekannt ist (Rules.Builtin.Lists.Shared liefert den gemeinsamen Lauf).
/// </remarks>
unit Rules.Builtin.Lists;

interface

uses
  Rules.Registry;

/// <summary>Meldet die Regeln für Listen und Indizes in ARegistry an.</summary>
procedure RegisterListRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Builtin.Lists.BeyondKnownCount,
  Rules.Builtin.Lists.EqualsCount,
  Rules.Builtin.Lists.IndexOfUnchecked,
  Rules.Builtin.Lists.NegativeCheck,
  Rules.Builtin.Lists.SortedModify;

procedure RegisterListRules(const ARegistry: TRuleRegistry);
begin
  RegisterIndexBeyondKnownCountRules(ARegistry);
  RegisterIndexEqualsCountRules(ARegistry);
  RegisterAccessAfterNegativeCheckRules(ARegistry);
  RegisterIndexOfUncheckedRules(ARegistry);
  RegisterSortedListModifyRules(ARegistry);
end;

end.
