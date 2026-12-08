unit Rules.Builtin.Lists;

// Anmeldung der Prüfregeln für Listen und Indizes (#3385 bis #3389, Gruppe Fehler finden): Zugriffe hinter dem Ende
// einer Liste, die sicher bekannt ist (Rules.Builtin.Lists.Shared liefert den gemeinsamen Lauf).

interface

uses
  Rules.Registry;

/// <summary>Meldet die Regeln für Listen und Indizes in ARegistry an.</summary>
procedure RegisterListRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Builtin.Lists.BeyondKnownCount;

procedure RegisterListRules(const ARegistry: TRuleRegistry);
begin
  RegisterIndexBeyondKnownCountRules(ARegistry);
end;

end.
