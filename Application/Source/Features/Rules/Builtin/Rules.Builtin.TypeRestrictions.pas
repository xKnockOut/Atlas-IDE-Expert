/// <summary>Feste Sprachregeln für Typdeklarationen, die der Parser allein erkennt.</summary>
/// <remarks>
/// Feste Sprachregeln für Typdeklarationen (#909, Gruppe Compiler vorab), die der Parser allein erkennt. Jede Regel
/// steht in einer eigenen Unit; RegisterTypeRestrictionRules meldet alle an:
///   operator-declaration-invalid  TypeRestrictions.Operators
///   generic-declaration-invalid   TypeRestrictions.Generics
///   type-restriction-violated     TypeRestrictions.Records
///   attribute-usage-invalid       TypeRestrictions.Attributes
///   typeinfo-invalid              TypeRestrictions.TypeInfo
/// Gemeinsame Hilfen: TypeRestrictions.Heads (Kopf einer Routine, Typen der Datei) und TypeRestrictions.Symbols.
/// </remarks>
unit Rules.Builtin.TypeRestrictions;

interface

uses
  Rules.Internals.Registry;

/// <summary>Trägt die 5 Regeln dieses Bereichs in ARegistry ein.</summary>
procedure RegisterTypeRestrictionRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Builtin.TypeRestrictions.Operators,
  Rules.Builtin.TypeRestrictions.Generics,
  Rules.Internals.Builtin.TypeRestrictions.Records,
  Rules.Builtin.TypeRestrictions.Attributes,
  Rules.Builtin.TypeRestrictions.TypeInfo;

procedure RegisterTypeRestrictionRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TOperatorDeclarationInvalidRule.Create);
  ARegistry.Register(TGenericDeclarationInvalidRule.Create);
  ARegistry.Register(TTypeRestrictionViolatedRule.Create);
  ARegistry.Register(TAttributeUsageInvalidRule.Create);
  ARegistry.Register(TTypeInfoInvalidRule.Create);
end;

end.
