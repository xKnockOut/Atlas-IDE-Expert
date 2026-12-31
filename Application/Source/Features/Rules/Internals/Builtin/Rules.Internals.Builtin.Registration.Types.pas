/// <summary>Anmeldung der eingebauten Prüfregeln für Typen in Ausdrücken.</summary>
/// <remarks>
/// Anmeldung der eingebauten Prüfregeln für Typen in Ausdrücken (Typprüfungen, Typarten, unverträgliche Typen,
/// typabhängige
/// Ausdrücke, Einschränkungen, Casts, Umwandlungen zwischen String-, Zahl- und Zeigertypen). Rules.Internals.Builtin ruft die
/// Registration-Units
/// nacheinander auf; eine je Thema.
/// </remarks>
unit Rules.Internals.Builtin.Registration.Types;

interface

uses
  Rules.Internals.Registry;

/// <summary>Meldet die Regeln für Typen in Ausdrücken in ARegistry an.</summary>
procedure RegisterBuiltinTypeRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Internals.Builtin.TypeChecks,
  Rules.Internals.Builtin.TypeKinds,
  Rules.Internals.Builtin.TypeMismatch,
  Rules.Internals.Builtin.TypedExpressions,
  Rules.Internals.Builtin.TypeRestrictions,
  Rules.Internals.Builtin.Casts,
  Rules.Internals.Builtin.Conversions,
  Rules.Internals.Builtin.StringConversions,
  Rules.Internals.Builtin.StringAddress;

procedure RegisterBuiltinTypeRules(const ARegistry: TRuleRegistry);
begin
  RegisterTypeCheckRules(ARegistry);
  RegisterTypeKindRules(ARegistry);
  RegisterTypeMismatchRules(ARegistry);
  RegisterTypedExpressionRules(ARegistry);
  RegisterTypeRestrictionRules(ARegistry);
  RegisterCastRules(ARegistry);
  RegisterConversionRules(ARegistry);
  RegisterStringConversionRules(ARegistry);
  RegisterStringAddressRules(ARegistry);
end;

end.
