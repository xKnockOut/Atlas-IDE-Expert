/// <summary>Anmeldung der eingebauten Prüfregeln für Bibliotheken und Plattform.</summary>
/// <remarks>
/// Anmeldung der eingebauten Prüfregeln für Bibliotheken und Plattform (RTL, Listen, Exceptions,
/// Threads, Komponenten, Formulare, Datenbank, Dateien, Sicherheit, Open Tools API, Packages, Tests).
/// Rules.Builtin ruft die Registration-Units nacheinander auf; nach Themen aufgeteilt, damit
/// keine Unit zu viele Units einbindet (metric-uses-count).
/// </remarks>
unit Rules.Builtin.Registration.Frameworks;

interface

uses
  Rules.Registry;

/// <summary>Meldet die Regeln für Bibliotheken und Plattform in ARegistry an.</summary>
procedure RegisterBuiltinFrameworkRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Builtin.Concurrency,
  Rules.Builtin.Components,
  Rules.Builtin.FormFields,
  Rules.Builtin.Security,
  Rules.Builtin.RtlPatterns,
  Rules.Builtin.RtlTypePatterns,
  Rules.Builtin.Exceptions,
  Rules.Builtin.PaletteIcons,
  Rules.Builtin.DataBinding,
  Rules.Builtin.DfmProperties,
  Rules.Builtin.SlashCommands,
  Rules.Builtin.FreeFields,
  Rules.Builtin.Flow.FieldOverwrittenWithoutFree,
  Rules.Builtin.Packages,
  Rules.Builtin.ProjectFiles,
  Rules.Builtin.ProjectUnits,
  Rules.Builtin.SbomComponents,
  Rules.Builtin.SbomLicenses,
  Rules.Builtin.SbomVulnerabilities,
  Rules.Builtin.ProjectSourceLayout,
  Rules.Builtin.ProjectFormComment,
  Rules.Builtin.ProjectStartup,
  Rules.Builtin.ProjectDefineScope,
  Rules.Builtin.UndefinedConditional,
  Rules.Builtin.ObsoleteVersionBranch,
  Rules.Builtin.ProjectBuildConfig,
  Rules.Builtin.ProjectBuildEvents,
  Rules.Builtin.OpenTools.ModalInCallback,
  Rules.Builtin.OpenTools.WindowsHook,
  Rules.Builtin.PackageKind,
  Rules.Builtin.OpenTools,
  Rules.Builtin.Testing,
  Rules.Builtin.Events,
  Rules.Builtin.Database,
  Rules.Builtin.Database.VariantNull,
  Rules.Builtin.Database.FieldNames,
  Rules.Builtin.Credentials,
  Rules.Builtin.DllExports,
  Rules.Builtin.Files,
  Rules.Builtin.Forms,
  Rules.Builtin.ControlWithoutParent,
  Rules.Builtin.SenderCasts,
  Rules.Builtin.SharedState,
  Rules.Builtin.Platform,
  Rules.Builtin.Collections,
  Rules.Builtin.Automation,
  Rules.Builtin.ForbiddenSymbols;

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
