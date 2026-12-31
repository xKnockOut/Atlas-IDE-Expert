/// <summary>Kompositions-Unit des Moduls Prüfregeln (#1455): meldet das Modul an und stellt seine Beiträge
/// bereit.</summary>
/// <remarks>Baseline des Projekts aktualisieren (#97) und Compilermeldungen in die Baseline (#530)
/// (Atlas.IDE.Rules.Baseline.Providers.Update), Eigenschaftsregeln anwenden (#309,
/// Atlas.IDE.Rules.DfmRules.Hosting.Apply)
/// und die Sammelkorrektur in „Atlas-Prüfung“ (#1352, Atlas.IDE.Rules.BulkFix.Adapters.Fixer) und „Fehlalarm melden …“
/// (#2604, Atlas.IDE.Rules.FalseAlarm.Adapters.Reporter) und „Muster erkennen …“ auf der Seite Prüfregeln (#2614,
/// Atlas.IDE.Rules.Patterns.Providers.Runner) und die Ansicht „Baseline“ (#2606,
/// Atlas.IDE.Rules.Shell.BaselineViewServices). Modulklasse und Menüeintrag stehen in Atlas.IDE.Rules.Adapters.Module,
/// die Befehle in Atlas.IDE.Rules.Shell.Commands, die Dienste von Base für die Features in
/// Atlas.IDE.Rules.Shell.Services. Sie meldet in ihrer Initialisierung das Modul „atlas.rules“ (Modulschalter
/// ruleChecks, #1454) bei der Registry von Base an und stellt über dessen Scope bereit:
/// - Befehle (Palette),
/// - die Sammelkorrektur (IAtlasBulkFixer) für das Fenster „Atlas-Prüfung“ und die sichere Korrektur einer
///   Compilermeldung (IAtlasCompilerFixer, #2618) für den Dialog „Erklären“,
/// - „Folgen prüfen …“ im Regel-Editor der Einstellungsdateien (#2602): Dienste ab der Anmeldung, zurückgenommen beim
///   Abmelden (Atlas.IDE.Rules.Shell.RulePreviewServices),
/// - „Regel daraus …“ im Kontextmenü des Editors und in der Palette (#2609, Atlas.IDE.Rules.Shell.RuleFromExample),
/// - Regel einstellen, unterdrücken und abschalten am Befund
///   (IAtlasRuleActions, #1755) für Fenster, Befund-Hover und Serverfenster,
/// - „Fehlalarm melden …“ (IAtlasFalseAlarmReporter, #2604) an derselben Stelle,
/// - den Dialog der Einstellungsdateien mit Regel-Editor
///   (IAtlasSettingsDialogProvider, #1755),
/// - die Abschnitte „Prüfregeln“ (mit Wegen zu den Regeln, Baseline,
///   Unterdrückungen, „Muster erkennen …“ und der Baseline-Ansicht) und „Editor“ im Optionsdialog,
/// - das Fenster „Atlas-Baseline“ (#2606): Befehl, Atlas-Menü, Ansicht und das IDE-Thema,
/// - das Aktualisieren der Baseline (IAtlasBaselineSource) für die
///   Einrichtung der Willkommensseite (#759),
/// - die Fehler der IDE aus Error Insight (IAtlasIdeErrors, #1819,
///   Atlas.IDE.Rules.Adapters.IdeErrors) für das Fenster „Atlas-Prüfung“,
/// - den Assistenten „Eigene Prüfregel“ in Datei › Neu › Weitere (#1821):
///   neue Schicht in forbidden-uses der Projektdatei
///   (Atlas.IDE.Rules.CustomRule.Providers.Command), danach der Regel-Editor bei der Regel,
/// - die Marke „Wer gibt das frei?“ an jedem Create (#1877,
///   Atlas.IDE.Rules.Shell.OwnershipHints) als Teil „OwnershipHints“ der
///   Feature-Tabelle,
/// - den Abschnitt „Befunde“ des Reiters „Atlas“ unter dem Editor (#2654,
///   IAtlasUnitProfileSection, Atlas.IDE.Rules.UnitProfile.Adapters.Section).
/// Prüfen selbst, Fenster „Atlas-Prüfung“ mit Erklären, Inline-Hinweise,
/// Übersichtsleiste, der Hinweis bei abgeschaltetem Modul (#1454) sowie Stand
/// und Format der Baseline-Datei bleiben in Base: Sie zeigen auch
/// Syntaxfehler und Compilermeldungen (ohne Prüfregeln gibt es nur keine
/// Regeltreffer). Abmelden in der Finalisierung, solange Base läuft (Regel 5);
/// passt die Vertragsversion von Base nicht, meldet sich das Modul nicht an
/// (Regel 7).</remarks>
unit Atlas.IDE.Rules.Shell.Composition;

interface

implementation

uses
  System.SysUtils,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Base.Foundation.Rules,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Rules.UnitProfile.Adapters.Section,
  Atlas.IDE.Rules.Baseline.Contract,
  Atlas.IDE.Rules.Baseline.Adapters.Source,
  Atlas.IDE.Rules.Baseline.Providers.Update,
  Atlas.IDE.Rules.BulkFix.Adapters.Fixer,
  Atlas.IDE.Rules.RuleEditor.Contract,
  Atlas.IDE.Rules.RuleEditor.Providers.Table,
  Atlas.IDE.Rules.RuleEditor.Adapters.FindingActions,
  Atlas.IDE.Rules.Adapters.IdeErrors,
  Atlas.IDE.Rules.Shell.BaselineViewServices,
  Atlas.IDE.Rules.Shell.Commands,
  Atlas.IDE.Rules.Shell.OwnershipHints,
  Atlas.IDE.Rules.Shell.RuleFromExample,
  Atlas.IDE.Rules.Shell.RulePreviewServices,
  Atlas.IDE.Rules.Shell.ServerServices,
  Atlas.IDE.Rules.Shell.Services,
  Atlas.IDE.Rules.Shell.SettingsProvider,
  Atlas.IDE.Rules.Adapters.DialogProvider,
  Atlas.IDE.Rules.Shell.SettingsDialog,
  Atlas.IDE.Rules.Shell.SettingsSection,
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Rules.Adapters.Module;

var
  GScope: IAtlasModuleScope;
  /// <summary>Befehle zur Baseline, solange das Modul angemeldet ist.</summary>
  GBaseline: IAtlasBaselineCommands;

/// <summary>Marke „Wer gibt das frei?“ (#1877) mit dem Scope des Moduls starten.</summary>
procedure StartOwnershipHints;
begin
  TAtlasRulesOwnershipHints.Start(GScope);
end;

/// <summary>Ansicht „Baseline“ (#2606) für das aktive Projekt öffnen.</summary>
procedure OpenBaselineView;
begin
  TAtlasRulesBaselineViewServices.Open(GScope);
end;

/// <summary>Neues IDE-Thema an das Fenster „Atlas-Baseline“.</summary>
procedure ApplyBaselineViewTheme;
begin
  TAtlasRulesBaselineViewServices.ThemeChanged;
end;

/// <summary>„Regel daraus …“ (#2609) an der Stelle des Cursors.</summary>
procedure RuleFromExample;
begin
  TAtlasRuleFromExampleHost.Run(GScope);
end;

/// <summary>Befehle des Moduls in der Sprache der IDE.</summary>
function RulesCommands: TArray<TAtlasModuleCommand>;
var
  mHost: TAtlasRulesCommandHost;
begin
  mHost := Default(TAtlasRulesCommandHost);
  mHost.OpenBaselineView := OpenBaselineView;
  mHost.RuleFromExample := RuleFromExample;
  mHost.Baseline := GBaseline;
  Result := TAtlasRulesCommands.All(mHost);
end;

/// <summary>Einträge im Atlas-Menü und unter Ansicht.</summary>
function RulesMenu: TArray<TAtlasMenuEntry>;
begin
  Result := TAtlasRulesCommands.MenuEntries;
end;

/// <summary>Neuer Abschnitt „Prüfregeln“ mit den Diensten von „Fehlalarm melden …“.</summary>
function NewChecksSection: IAtlasSettingsSection;
begin
  Result := TAtlasIdeRulesSettings.NewSection(TAtlasRulesServerServices.FalseAlarm(GScope), OpenBaselineView);
end;

/// <summary>Abschnitte des Moduls im Optionsdialog (#1456): ab der Anmeldung, damit sich das Modul auch
/// ausgeschaltet einstellen lässt.</summary>
procedure ProvideSettingsSections;
begin
  GScope.Provide(IAtlasSettingsSectionProvider,
    TAtlasSettingsSectionSource.Create(NewChecksSection) as IAtlasSettingsSectionProvider);
  TAtlasRulesEditorSection.ProvideIn(GScope);
end;

{ Reiter „Atlas“ (#2654) }

/// <summary>Problemspeicher von Base; nil ohne.</summary>
function ProblemStore: IAtlasProblemStore;
var
  mItem: IInterface;
begin
  Result := nil;
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasProblemStore, mItem) then
  begin
    Supports(mItem, IAtlasProblemStore, Result);
  end;
end;

/// <summary>Befehle des Fensters „Atlas-Prüfung“; nil ohne.</summary>
function ProblemsCommands: IAtlasProblemsCommands;
var
  mItem: IInterface;
begin
  Result := nil;
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasProblemsCommands, mItem) then
  begin
    Supports(mItem, IAtlasProblemsCommands, Result);
  end;
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasRulesModule;
  mRef: IInterface;
  mFixer: IAtlasBulkFixer;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasRulesModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  mModule := TAtlasRulesModule.Create(TAtlasRulesCommands.ModuleName,
    RulesCommands, RulesMenu, TAtlasRulesOwnershipHints.ApplySettings,
    ApplyBaselineViewTheme);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  GBaseline := TAtlasRulesBaselineUpdate.Create(TAtlasRulesServerServices.Baseline(GScope));
  TAtlasRulesServices.UseMaintenance;
  TAtlasRulePreviewWiring.Install(GScope);
  GScope.Provide(IAtlasCommandSource, mRef);
  GScope.Provide(IAtlasMenuSource, mRef);
  GScope.Provide(IAtlasBaselineSource, TAtlasRulesBaselineSource.Create(GBaseline));
  GScope.Provide(IAtlasAppliesSettings, mRef);
  GScope.Provide(IAtlasFollowsTheme, mRef);
  // Das Fenster früh bei der IDE anmelden, damit der Desktop es speichert und wiederherstellt (#879).
  TAtlasRulesBaselineViewServices.Prepare;
  // Teil der Feature-Tabelle: Base startet die Marke mit dem Modul und stoppt sie davor (Regel 1, 5).
  GScope.Provide(IAtlasFeaturePart, TAtlasFeaturePart.AtLevel('OwnershipHints', TAtlasSafeLevel.Safe,
    TAtlasRulesOwnershipHints.Started, StartOwnershipHints, TAtlasRulesOwnershipHints.Stop));
  mFixer := TAtlasIdeRulesBulkFix.Create(TAtlasRulesServerServices.BulkFix(GScope));
  GScope.Provide(IAtlasBulkFixer, mFixer);
  GScope.Provide(IAtlasCompilerFixer, mFixer as IAtlasCompilerFixer);
  GScope.Provide(IAtlasRuleActions, TAtlasIdeRuleActions.Create(TAtlasRuleTableProvider.Create as IAtlasRuleTable,
    TAtlasRulesServices.RuleActions) as IAtlasRuleActions);
  GScope.Provide(IAtlasFalseAlarmReporter, TAtlasRulesServices.FalseAlarmReporter(GScope));
  GScope.Provide(IAtlasIdeErrors, TAtlasIdeRulesIdeErrors.Create as IAtlasIdeErrors);
  GScope.Provide(IAtlasSettingsDialogProvider, TAtlasRulesDialogProvider.Create(TAtlasRulesSettingsDialog)
    as IAtlasSettingsDialogProvider);
  GScope.Provide(IAtlasUnitProfileSection, TAtlasRulesFindingsSection.Create(ProblemStore, ProblemsCommands)
    as IAtlasUnitProfileSection);
  ProvideSettingsSections;
  Result := True;
end;

/// <summary>Modulspezifische Schritte nach dem Abmelden aus der Registry.</summary>
procedure ReleaseModule;
begin
  TAtlasRulesOwnershipHints.Stop;
  TAtlasRulesBaselineViewServices.Release;
  TAtlasRulesServices.ReleaseMaintenance;
  TAtlasRulePreviewWiring.Uninstall;
  GBaseline := nil;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasRulesModule.cModuleId, HInstance, ReleaseModule);
end;

initialization
  TAtlasModuleHost.Load(TAtlasRulesModule.cModuleId, RegisterModule, UnregisterModule);

finalization
  TAtlasModuleHost.Unload(TAtlasRulesModule.cModuleId, HInstance, UnregisterModule);

end.
