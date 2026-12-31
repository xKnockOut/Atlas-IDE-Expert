/// <summary>Stilregeln (#104), jede einzeln abschaltbar.</summary>
/// <remarks>
/// Meldet die Stilregeln an. Jede steht in einer eigenen Unit; was sie prüft, steht in deren Kopf:
///   bool-compare              Style.BoolCompare
///   redundant-assigned-free   Style.RedundantAssignedFree
///   raise-in-finally          Style.RaiseInFinally
///   redundant-parens          Style.RedundantParens
///   redundant-begin-end       Style.RedundantBeginEnd
///   with-statement            Style.WithStatement
///   boolean-assign-if         Style.BooleanAssignIf
///   case-insensitive-compare  Style.CaseInsensitiveCompare
///   magic-number              Style.MagicNumber
///   line-length               Style.LineLength
///   public-field              Style.Declarations
///   global-variable           Style.Declarations
///   missing-begin-end         Style.BeginEnd
///   method-order              Style.MethodOrder
/// </remarks>
unit Rules.Internals.Builtin.Style;

interface

uses
  Rules.Internals.Registry;

/// <summary>Registriert alle Stilregeln.</summary>
procedure RegisterStyleRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Internals.Builtin.Style.LineLength,
  Rules.Internals.Builtin.Style.Declarations,
  Rules.Internals.Builtin.Style.BeginEnd,
  Rules.Internals.Builtin.Style.MethodOrder,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Style.BoolCompare,
  Rules.Internals.Builtin.Style.RedundantAssignedFree,
  Rules.Internals.Builtin.Style.RaiseInFinally,
  Rules.Internals.Builtin.Style.RedundantParens,
  Rules.Internals.Builtin.Style.RedundantBeginEnd,
  Rules.Internals.Builtin.Style.WithStatement,
  Rules.Internals.Builtin.Style.BooleanAssignIf,
  Rules.Internals.Builtin.Style.CaseInsensitiveCompare,
  Rules.Internals.Builtin.Style.MagicNumber,
  Rules.Internals.Builtin.Style.Shared;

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
  TAtlasTextTables.Add('Rules.Internals.Builtin.Style', cTexts);

end.
