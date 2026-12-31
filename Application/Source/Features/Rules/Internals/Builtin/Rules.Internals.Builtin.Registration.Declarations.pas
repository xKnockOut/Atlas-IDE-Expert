/// <summary>Anmeldung der eingebauten Prüfregeln für Deklarationen und Aufbau.</summary>
/// <remarks>
/// Anmeldung der eingebauten Prüfregeln für Deklarationen und Aufbau (Deklarationen, Typen, Vererbung,
/// Sichtbarkeit, Units, Direktiven, Stil, Metriken, Benennung, Dokumentation). Rules.Internals.Builtin ruft die
/// drei Registration-Units nacheinander auf; nach Themen aufgeteilt, damit keine Unit zu viele Units einbindet
/// (metric-uses-count).
/// </remarks>
unit Rules.Internals.Builtin.Registration.Declarations;

interface

uses
  Rules.Internals.Registry;

/// <summary>Meldet die Regeln für Deklarationen und Aufbau in ARegistry an.</summary>
procedure RegisterBuiltinDeclarationRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Internals.Builtin.Architecture,
  Rules.Internals.Builtin.Unused,
  Rules.Internals.Builtin.Declarations,
  Rules.Internals.Builtin.Inheritance,
  Rules.Internals.Builtin.General,
  Rules.Internals.Builtin.Style,
  Rules.Internals.Builtin.Unresolved,
  Rules.Internals.Builtin.Metrics,
  Rules.Internals.Builtin.Metrics.RoutineSpan,
  Rules.Internals.Builtin.Todos,
  Rules.Internals.Builtin.DebugDisplay,
  Rules.Internals.Builtin.Deprecated,
  Rules.Internals.Builtin.ForwardDeclarations,
  Rules.Internals.Builtin.TrivialAccessor,
  Rules.Internals.Builtin.Directives,
  Rules.Internals.Builtin.Properties,
  Rules.Internals.Builtin.Generics,
  Rules.Internals.Builtin.Constants,
  Rules.Internals.Builtin.MethodDirectives,
  Rules.Internals.Builtin.InvalidDeclarations,
  Rules.Internals.Builtin.Published,
  Rules.Internals.Builtin.Visibility,
  Rules.Internals.Builtin.TypeDeclarations,
  Rules.Internals.Builtin.Units,
  Rules.Internals.Builtin.PublicMembers,
  Rules.Internals.Builtin.DuplicateBodies,
  Rules.Internals.Builtin.DeadCode,
  Rules.Internals.Builtin.XmlDoc,
  Rules.Internals.Builtin.XmlDoc.Inherit,
  Rules.Internals.Builtin.Naming,
  Rules.Internals.Builtin.MethodWithoutSelf;

procedure RegisterBuiltinDeclarationRules(const ARegistry: TRuleRegistry);
begin
  RegisterArchitectureRules(ARegistry);
  RegisterUnusedRules(ARegistry);
  RegisterDeclarationRules(ARegistry);
  RegisterInheritanceRules(ARegistry);
  RegisterGeneralRules(ARegistry);
  RegisterStyleRules(ARegistry);
  RegisterUnresolvedRules(ARegistry);
  RegisterMetricRules(ARegistry);
  RegisterRoutineSpanRules(ARegistry);
  RegisterTodoRules(ARegistry);
  RegisterDebugDisplayRules(ARegistry);
  RegisterDeprecatedRules(ARegistry);
  RegisterForwardDeclarationRules(ARegistry);
  RegisterTrivialAccessorRules(ARegistry);
  RegisterDirectiveRules(ARegistry);
  RegisterPropertyRules(ARegistry);
  RegisterGenericRules(ARegistry);
  RegisterConstantRules(ARegistry);
  RegisterMethodDirectiveRules(ARegistry);
  RegisterInvalidDeclarationRules(ARegistry);
  RegisterPublishedRules(ARegistry);
  RegisterVisibilityRules(ARegistry);
  RegisterTypeDeclarationRules(ARegistry);
  RegisterUnitRules(ARegistry);
  RegisterPublicMemberRules(ARegistry);
  RegisterDuplicateBodyRules(ARegistry);
  RegisterDeadCodeRules(ARegistry);
  RegisterXmlDocRules(ARegistry);
  RegisterXmlDocInheritRules(ARegistry);
  RegisterNamingRules(ARegistry);
  RegisterMethodWithoutSelfRules(ARegistry);
end;

end.
