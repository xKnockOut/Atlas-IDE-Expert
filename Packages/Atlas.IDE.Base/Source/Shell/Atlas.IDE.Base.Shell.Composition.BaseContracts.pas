/// <summary>Teil der Kompositionswurzel, der die Verträge von Base für die Editor-Funktionen (#2929)
/// anmeldet.</summary>
/// <remarks>
/// Verträge von Base für die Editor-Funktionen (#2929) anmelden: die Einstellungen als Quelle von TAtlasSettings
/// (Atlas.Plugin.Settings.Access, #3093; Quelle aus Atlas.IDE.Base.Shell.Composition.SettingsSource), die gezeichneten
/// Elemente als IAtlasEditorElements, die Änderungen am Code als IAtlasCodeEdits und die Befehle für Rückgängig,
/// Ergebnisfenster und „Atlas-Prüfung“ (IAtlasUndoCommands, IAtlasResultsCommands, IAtlasResultsItems,
/// IAtlasProblemsCommands) samt den Befunden der Dateien (IAtlasProblemStore), die Sprünge (IAtlasNavigationCommands,
/// IAtlasNavigationWindows), das Kontextmenü (IAtlasEditorMenuState), die Änderungsmarken (IAtlasLineChangesLookup) und
/// die Debugwerte (IAtlasDebugValueLookup), für alle Module die Dienste des Hosts (IAtlasHostServices, #3093) und den
/// Vorschautext im Editor (IAtlasEditorPreviews) und der Verlauf von „Schnell öffnen“ (IAtlasRecentFiles, #2288),
/// dazu die Verträge des Selbsttests (Atlas.IDE.Base.Shell.Composition.SelfTestContracts).
/// Atlas.IDE.Base.Shell.Composition.IdeAdapters ruft ProvideBaseContracts ab der Unit-Initialisierung und
/// RevokeBaseContracts nach dem Abbau der Editor-Funktionen.</remarks>
unit Atlas.IDE.Base.Shell.Composition.BaseContracts;

interface

/// <summary>Die Verträge in der Registry anmelden; mehrfacher Aufruf schadet nicht.</summary>
procedure ProvideBaseContracts;
/// <summary>Die Anmeldungen rückwärts zurücknehmen.</summary>
procedure RevokeBaseContracts;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.Undo,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.HostServices,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.Navigation,
  Atlas.IDE.Base.Foundation.DebugValues,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Base.Foundation.EditorMenu,
  Atlas.IDE.Base.Foundation.EditorPreview,
  Atlas.IDE.Base.Foundation.ModuleContributions,
  Atlas.IDE.Base.Foundation.RecentFiles,
  Atlas.IDE.Base.Adapters.ModuleContributions,
  Atlas.IDE.Base.Adapters.EditorPreview,
  Atlas.IDE.Base.Adapters.EditorElements,
  Atlas.IDE.Base.Adapters.CodeEdits,
  Atlas.IDE.Base.Adapters.ResultsItems,
  Atlas.IDE.Base.Adapters.Workbench,
  Atlas.IDE.Base.Adapters.NavigationWindows,
  Atlas.IDE.Base.Adapters.EditorMenuState,
  Atlas.IDE.Base.Adapters.HostServices,
  Atlas.IDE.Base.Adapters.RecentFiles,
  Atlas.IDE.Base.Commands.Hosting.QuickOpen,
  Atlas.IDE.Base.Commands.Hosting.MenuContext,
  Atlas.IDE.Base.Commands.Hosting.ShortcutTips,
  Atlas.IDE.Base.Peek.Hosting.Commands,
  Atlas.IDE.Base.Peek.Hosting.CounterpartBars,
  Atlas.IDE.Base.Outline.Hosting.Breadcrumbs,
  Atlas.IDE.Base.Outline.Hosting.SectionEdit,
  Atlas.IDE.Base.Shell.Composition.Commands,
  Atlas.IDE.Base.Shell.Composition.SelfTestContracts,
  Atlas.IDE.Base.Shell.Composition.SettingsSource;

var
  /// <summary>Anmeldung von IAtlasEditorElements bis RevokeBaseContracts.</summary>
  GEditorElements: IAtlasRegistration;
  /// <summary>Anmeldung von IAtlasCodeEdits bis RevokeBaseContracts.</summary>
  GCodeEdits: IAtlasRegistration;
  /// <summary>Anmeldung von IAtlasEditorPreviews bis RevokeBaseContracts.</summary>
  GEditorPreviews: IAtlasRegistration;
  /// <summary>Anmeldung von IAtlasModuleContributions bis RevokeBaseContracts.</summary>
  GModuleContributions: IAtlasRegistration;
  /// <summary>Anmeldungen der Befehle (Rückgängig, Ergebnisfenster, Prüfung) bis RevokeBaseContracts.</summary>
  GCommands: TArray<IAtlasRegistration>;

/// <summary>Registry von Base für IAtlasModuleContributions; bei jedem Aufruf neu gelesen.</summary>
function RegistrySource: TFunc<IAtlasModuleRegistry>;
begin
  Result :=
    function: IAtlasModuleRegistry
    begin
      Result := AtlasModuleRegistry;
    end;
end;

/// <summary>Fenster und Leisten der Navigation aus Commands, Peek und Outline.</summary>
function NavigationHooks: TAtlasNavigationWindowsHooks;
begin
  Result.ShowQuickOpen := TAtlasIdeQuickOpen.Show;
  Result.PeekDefinition := TAtlasIdePeek.PeekDefinition;
  Result.PeekReferences := TAtlasIdePeek.PeekReferences;
  Result.FocusBreadcrumbs := TAtlasIdeBreadcrumbs.Focus;
  Result.AppendSectionLine := TAtlasIdeSectionEdit.AppendAtCursor;
  Result.ToggleCounterpart := TAtlasIdeCounterpart.Toggle;
end;

/// <summary>Menülage und Tastenkürzel-Tipps aus Commands.</summary>
function MenuStateHooks: TAtlasEditorMenuStateHooks;
begin
  Result.Refresh := TAtlasIdeMenuContext.Refresh;
  Result.Applies := TAtlasIdeMenuContext.Applies;
  Result.GroupShown := TAtlasIdeMenuContext.GroupShown;
  Result.ProblemCount := TAtlasIdeMenuContext.ProblemCount;
  Result.CommandInvoked := TAtlasIdeShortcutTips.Invoked;
end;

procedure ProvideBaseContracts;
begin
  if not Assigned(TAtlasSettings.Source.Current) then
  begin
    TAtlasSettings.Use(IdeSettingsSource);
  end;
  if GEditorElements = nil then
  begin
    GEditorElements := AtlasModuleRegistry.Provide(IAtlasEditorElements,
      TAtlasIdeEditorElements.Create as IAtlasEditorElements);
  end;
  if GCodeEdits = nil then
  begin
    GCodeEdits := AtlasModuleRegistry.Provide(IAtlasCodeEdits, TAtlasIdeCodeEdits.Create as IAtlasCodeEdits);
  end;
  if GEditorPreviews = nil then
  begin
    GEditorPreviews := AtlasModuleRegistry.Provide(IAtlasEditorPreviews,
      TAtlasEditorPreviews.Create as IAtlasEditorPreviews);
  end;
  if GModuleContributions = nil then
  begin
    GModuleContributions := AtlasModuleRegistry.Provide(IAtlasModuleContributions,
      TAtlasModuleContributionsAdapter.Create(RegistrySource()) as IAtlasModuleContributions);
  end;
  if GCommands = nil then
  begin
    GCommands := [
      AtlasModuleRegistry.Provide(IAtlasUndoCommands, TAtlasIdeUndoCommands.Create as IAtlasUndoCommands),
      AtlasModuleRegistry.Provide(IAtlasResultsCommands, TAtlasIdeResultsCommands.Create as IAtlasResultsCommands),
      AtlasModuleRegistry.Provide(IAtlasResultsItems, TAtlasIdeResultsItems.Create as IAtlasResultsItems),
      AtlasModuleRegistry.Provide(IAtlasHostServices, TAtlasIdeHostServices.Create as IAtlasHostServices),
      AtlasModuleRegistry.Provide(IAtlasProblemsCommands,
        TAtlasIdeProblemsCommands.Create as IAtlasProblemsCommands),
      AtlasModuleRegistry.Provide(IAtlasProblemStore, TAtlasIdeProblemStore.Create as IAtlasProblemStore),
      AtlasModuleRegistry.Provide(IAtlasNavigationCommands,
        TAtlasIdeNavigationCommands.Create as IAtlasNavigationCommands),
      AtlasModuleRegistry.Provide(IAtlasNavigationWindows,
        TAtlasIdeNavigationWindows.Create(NavigationHooks) as IAtlasNavigationWindows),
      AtlasModuleRegistry.Provide(IAtlasEditorMenuState,
        TAtlasIdeEditorMenuState.Create(MenuStateHooks) as IAtlasEditorMenuState),
      AtlasModuleRegistry.Provide(IAtlasLineChangesLookup,
        TAtlasIdeLineChangesLookup.Create as IAtlasLineChangesLookup),
      AtlasModuleRegistry.Provide(IAtlasDebugValueLookup, TAtlasIdeDebugValueLookup.Create as IAtlasDebugValueLookup),
      AtlasModuleRegistry.Provide(IAtlasRecentFiles, TAtlasIdeRecentFiles.Create(TAtlasIdeQuickOpen.RecentFiles,
        TAtlasIdeQuickOpen.ForgetRecent) as IAtlasRecentFiles)];
    GCommands := GCommands + ProvideSelfTestContracts;
  end;
  // Dienste der Befehle und die Verträge Tasten/F1 (#3093) brauchen IAtlasModuleContributions von oben.
  InstallCommandsServices;
end;

procedure RevokeBaseContracts;
var
  mIndex: Integer;
begin
  RevokeCommandsServices;
  for mIndex := High(GCommands) downto 0 do
  begin
    GCommands[mIndex].Revoke;
  end;
  GCommands := nil;
  if GModuleContributions <> nil then
  begin
    GModuleContributions.Revoke;
    GModuleContributions := nil;
  end;
  if GEditorPreviews <> nil then
  begin
    GEditorPreviews.Revoke;
    GEditorPreviews := nil;
  end;
  if GCodeEdits <> nil then
  begin
    GCodeEdits.Revoke;
    GCodeEdits := nil;
  end;
  if GEditorElements <> nil then
  begin
    GEditorElements.Revoke;
    GEditorElements := nil;
  end;
  TAtlasSettings.Use(Default(TAtlasSettingsSource));
end;

end.
