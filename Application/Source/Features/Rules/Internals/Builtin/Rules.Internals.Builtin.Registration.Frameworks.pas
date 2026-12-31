/// <summary>Anmeldung der eingebauten Prüfregeln für Bibliotheken und Plattform.</summary>
/// <remarks>
/// Anmeldung der eingebauten Prüfregeln für Bibliotheken und Plattform (RTL, Listen, Exceptions,
/// Threads, Komponenten, Formulare, Datenbank, Dateien, Sicherheit, Open Tools API, Packages, Projektdateien und
/// -einstellungen, SBOM, Tests).
/// Rules.Internals.Builtin ruft die Registration-Units nacheinander auf; nach Themen aufgeteilt, damit
/// keine Unit zu viele Units einbindet (metric-uses-count).
/// </remarks>
unit Rules.Internals.Builtin.Registration.Frameworks;

interface

uses
  Rules.Internals.Registry;

/// <summary>Meldet die Regeln für Bibliotheken und Plattform in ARegistry an.</summary>
procedure RegisterBuiltinFrameworkRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Internals.Builtin.Concurrency,
  Rules.Internals.Builtin.Components,
  Rules.Internals.Builtin.FormFields,
  Rules.Internals.Builtin.Security,
  Rules.Internals.Builtin.RtlPatterns,
  Rules.Internals.Builtin.RtlTypePatterns,
  Rules.Internals.Builtin.Exceptions,
  Rules.Internals.Builtin.PaletteIcons,
  Rules.Internals.Builtin.DataBinding,
  Rules.Internals.Builtin.DfmProperties,
  Rules.Internals.Builtin.SlashCommands,
  Rules.Internals.Builtin.FreeFields,
  Rules.Internals.Builtin.Flow.FieldOverwrittenWithoutFree,
  Rules.Internals.Builtin.Packages,
  Rules.Internals.Builtin.ProjectFiles,
  Rules.Internals.Builtin.ProjectUnits,
  Rules.Internals.Builtin.SbomComponents,
  Rules.Internals.Builtin.SbomLicenses,
  Rules.Internals.Builtin.SbomVulnerabilities,
  Rules.Internals.Builtin.ProjectSourceLayout,
  Rules.Internals.Builtin.ProjectFormComment,
  Rules.Internals.Builtin.ProjectStartup,
  Rules.Internals.Builtin.ProjectDefineScope,
  Rules.Internals.Builtin.UndefinedConditional,
  Rules.Internals.Builtin.ObsoleteVersionBranch,
  Rules.Internals.Builtin.ProjectBuildConfig,
  Rules.Internals.Builtin.ProjectBuildEvents,
  Rules.Internals.Builtin.OpenTools.ModalInCallback,
  Rules.Internals.Builtin.OpenTools.WindowsHook,
  Rules.Internals.Builtin.PackageKind,
  Rules.Internals.Builtin.OpenTools,
  Rules.Internals.Builtin.Testing,
  Rules.Internals.Builtin.Events,
  Rules.Internals.Builtin.Database,
  Rules.Internals.Builtin.Database.VariantNull,
  Rules.Internals.Builtin.Database.FieldNames,
  Rules.Internals.Builtin.Credentials,
  Rules.Internals.Builtin.DllExports,
  Rules.Internals.Builtin.Files,
  Rules.Internals.Builtin.Forms,
  Rules.Internals.Builtin.ControlWithoutParent,
  Rules.Internals.Builtin.SenderCasts,
  Rules.Internals.Builtin.SharedState,
  Rules.Internals.Builtin.Platform,
  Rules.Internals.Builtin.Collections,
  Rules.Internals.Builtin.Automation,
  Rules.Internals.Builtin.ForbiddenSymbols;

procedure RegisterBuiltinFrameworkRules(const ARegistry: TRuleRegistry);
begin
  RegisterConcurrencyRules(ARegistry);
  RegisterComponentRules(ARegistry);
  RegisterFormFieldRules(ARegistry);
  RegisterSecurityRules(ARegistry);
  RegisterCredentialRules(ARegistry);
  RegisterRtlPatternRules(ARegistry);
  RegisterRtlTypePatternRules(ARegistry);
  RegisterExceptionRules(ARegistry);
  RegisterPaletteIconRules(ARegistry);
  RegisterDataBindingRules(ARegistry);
  RegisterDfmPropertyRules(ARegistry);
  RegisterSlashCommandRules(ARegistry);
  RegisterFreeFieldRules(ARegistry);
  RegisterFieldOverwrittenRules(ARegistry);
  RegisterPackageRules(ARegistry);
  RegisterProjectFileRules(ARegistry);
  RegisterProjectUnitRules(ARegistry);
  RegisterSbomComponentRules(ARegistry);
  RegisterSbomLicenseRules(ARegistry);
  RegisterSbomVulnerabilityRules(ARegistry);
  RegisterProjectSourceLayoutRules(ARegistry);
  RegisterProjectFormCommentRules(ARegistry);
  RegisterProjectStartupRules(ARegistry);
  RegisterProjectDefineScopeRules(ARegistry);
  RegisterUndefinedConditionalRules(ARegistry);
  RegisterObsoleteVersionBranchRules(ARegistry);
  RegisterProjectBuildConfigRules(ARegistry);
  RegisterProjectBuildEventRules(ARegistry);
  RegisterPackageKindRules(ARegistry);
  RegisterOpenToolsRules(ARegistry);
  RegisterModalInIdeCallbackRules(ARegistry);
  RegisterWindowsHookRules(ARegistry);
  RegisterTestingRules(ARegistry);
  RegisterEventRules(ARegistry);
  RegisterDatabaseRules(ARegistry);
  RegisterVariantNullRules(ARegistry);
  RegisterFieldNameRules(ARegistry);
  RegisterDllExportRules(ARegistry);
  RegisterFileRules(ARegistry);
  RegisterFormRules(ARegistry);
  RegisterControlWithoutParentRules(ARegistry);
  RegisterSenderCastRules(ARegistry);
  RegisterSharedStateRules(ARegistry);
  RegisterPlatformRules(ARegistry);
  RegisterCollectionRules(ARegistry);
  RegisterAutomationRules(ARegistry);
  RegisterForbiddenSymbolRules(ARegistry);
end;

end.
