/// <summary>Feste Sprachregeln für Typdeklarationen, die der Parser allein erkennt.</summary>
/// <remarks>
/// Feste Sprachregeln für Typdeklarationen (#909, Gruppe Compiler vorab), die der Parser allein erkennt. Jede Regel
/// steht in einer eigenen Unit; RegisterTypeRestrictionRules meldet alle an:
///   operator-declaration-invalid  TypeRestrictions.Operators
///   generic-declaration-invalid   TypeRestrictions.Generics
///   type-restriction-violated     TypeRestrictions.TypeRestrictionViolated
///   attribute-usage-invalid       TypeRestrictions.Attributes
///   typeinfo-invalid              TypeRestrictions.TypeInfo
/// Gemeinsame Hilfen: TypeRestrictions.Heads (Kopf einer Routine), TypeRestrictions.FileTypes (Typen der Datei) und
/// TypeRestrictions.Symbols.
/// </remarks>
unit Rules.Internals.Builtin.TypeRestrictions;

interface

uses
  Rules.Internals.Registry;

/// <summary>Trägt die 5 Regeln dieses Bereichs in ARegistry ein.</summary>
procedure RegisterTypeRestrictionRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Internals.Builtin.TypeRestrictions.Operators,
  Rules.Internals.Builtin.TypeRestrictions.Generics,
  Rules.Internals.Builtin.TypeRestrictions.TypeRestrictionViolated,
  Rules.Internals.Builtin.TypeRestrictions.Attributes,
  Rules.Internals.Builtin.TypeRestrictions.TypeInfo;

procedure RegisterTypeRestrictionRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TOperatorDeclarationInvalidRule.Create);
  ARegistry.Register(TGenericDeclarationInvalidRule.Create);
  ARegistry.Register(TTypeRestrictionViolatedRule.Create);
  ARegistry.Register(TAttributeUsageInvalidRule.Create);
  ARegistry.Register(TTypeInfoInvalidRule.Create);
end;

end.
