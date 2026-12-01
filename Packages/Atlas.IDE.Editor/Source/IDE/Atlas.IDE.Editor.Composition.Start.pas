unit Atlas.IDE.Editor.Composition.Start;

// Startpunkt der Editor-Funktionen im Modul Atlas.IDE.Editor (#2935, #2929): Hier melden sich seine Teile über den
// Scope des Moduls bei Base an; die Editor-Features des CodeInsight-Managers über IAtlasEditorFeatureSource. Die
// Anmeldung des Moduls (Atlas.IDE.Editor.Composition) ruft StartEditorComposition, sein Abmelden
// StopEditorComposition; Base kennt keine Editor-Unit.

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Editor-Teile über AScope anmelden: Fabriken der Fenster-Adapter, die Quelle der Editor-Features,
/// Werkzeuge und Zeichnungen als Teile der Feature-Tabelle und die Beiträge zu den Abläufen von Base samt
/// Palettenbefehlen. Beim Anmelden des Moduls; zuerst die Einstellungen (IAtlasPluginSettings) für
/// TAtlasEditorSettings.</summary>
procedure StartEditorComposition(const AScope: IAtlasModuleScope);

/// <summary>Editor-Teile abbauen: Anmeldungen rückwärts zurücknehmen (der Scope hat sie meist schon gelöst),
/// gemerkte Favoriten der Vervollständigung und die Dienste von Base freigeben. Nach dem Abmelden des Moduls.
/// </summary>
procedure StopEditorComposition;

implementation

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.EditorCommands,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.PluginSettings,
  Atlas.Plugin.Completion.SavedFavorites,
  Atlas.IDE.EditorSettings.Reader,
  Atlas.IDE.EditorElements.Access,
  Atlas.IDE.CodeEdits.Access,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Foundation.Undo,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.Navigation,
  Atlas.IDE.Base.Foundation.DebugValues,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Base.Foundation.EditorMenu,
  Atlas.IDE.Workbench.Access,
  Atlas.IDE.CodeInsight.Manager.Editors,
  Atlas.IDE.Editor.Adapters.EditorContributions,
  Atlas.IDE.Editor.Adapters.EditorCommands,
  Atlas.IDE.Editor.Composition.EditorAdapters,
  Atlas.IDE.Editor.Composition.EditorAppearance,
  Atlas.IDE.Editor.Composition.EditorDrawing,
  Atlas.IDE.Editor.Composition.EditorPalette,
  Atlas.IDE.Editor.Composition.EditorTools,
  Atlas.IDE.Editor.Composition.Sources;

var
  GFeatureSource: IAtlasRegistration;
  /// <summary>Beiträge zu den Abläufen von Base in Anmeldereihenfolge.</summary>
  GContributions: TArray<IAtlasRegistration>;

/// <summary>Befehle von Base für Rückgängig, Ergebnisfenster und „Atlas-Prüfung“ samt Befunden der Dateien,
/// Sprünge, Navigationsfenster, Kontextmenü, Änderungsmarken und Debugwerte.</summary>
procedure UseWorkbench;
var
  mItem: IInterface;
begin
  for mItem in AtlasModuleRegistry.FindAll(IAtlasUndoCommands) do
  begin
    TAtlasUndoCommands.Use(mItem as IAtlasUndoCommands);
  end;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasResultsCommands) do
  begin
    TAtlasResultsCommands.Use(mItem as IAtlasResultsCommands);
  end;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasProblemsCommands) do
  begin
    TAtlasProblemsCommands.Use(mItem as IAtlasProblemsCommands);
  end;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasProblemStore) do
  begin
    TAtlasEditorProblems.Use(mItem as IAtlasProblemStore);
  end;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasNavigationCommands) do
  begin
    TAtlasNavigationCommands.Use(mItem as IAtlasNavigationCommands);
  end;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasNavigationWindows) do
  begin
    TAtlasNavigationWindows.Use(mItem as IAtlasNavigationWindows);
  end;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasEditorMenuState) do
  begin
    TAtlasEditorMenuState.Use(mItem as IAtlasEditorMenuState);
  end;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasLineChangesLookup) do
  begin
    TAtlasEditorLineChanges.Use(mItem as IAtlasLineChangesLookup);
  end;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasDebugValueLookup) do
  begin
    TAtlasDebugValues.Use(mItem as IAtlasDebugValueLookup);
  end;
end;

function ContributionHooks: TAtlasEditorContributionHooks;
begin
  Result := Default(TAtlasEditorContributionHooks);
  Result.ApplySettings := ApplyEditorSettings;
  Result.ThemeChanged := EditorThemeChanged;
  Result.Commands := EditorPaletteCommands;
end;

/// <summary>Fabrik der Editor-Features: meldet sie über AScope an.</summary>
function FeaturesFactory(const AScope: IAtlasModuleScope): TAtlasEditorFeaturesFactory;
begin
  Result :=
    function(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeatureParts
    begin
      Result := ProvideEditorSources(AScope, AHooks);
    end;
end;

procedure StartEditorComposition(const AScope: IAtlasModuleScope);
var
  mContributions: TAtlasEditorContributionsAdapter;
  mItem: IInterface;
begin
  // Einstellungen, Elemente und Code-Änderungen zuerst: Adapter und Teile nutzen sie schon beim Anmelden.
  for mItem in AtlasModuleRegistry.FindAll(IAtlasPluginSettings) do
  begin
    TAtlasEditorSettings.Use(mItem as IAtlasPluginSettings);
  end;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasEditorElements) do
  begin
    TAtlasEditorElements.Use(mItem as IAtlasEditorElements);
  end;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasCodeEdits) do
  begin
    TAtlasCodeEdits.Use(mItem as IAtlasCodeEdits);
  end;
  UseWorkbench;
  InstallEditorAdapters;
  if GFeatureSource = nil then
  begin
    GFeatureSource := AScope.Provide(IAtlasEditorFeatureSource,
      TAtlasEditorFeatureSource.Create(FeaturesFactory(AScope)) as IAtlasEditorFeatureSource);
  end;
  // Teile der Feature-Tabelle in Startreihenfolge: Editorwerkzeuge, dann Zeichnungen.
  ProvideEditorTools(AScope);
  ProvideEditorDrawing(AScope);
  // Ein Adapter für alle Beiträge: Einstellungen, Thema und Befehle für Palette und Tasten.
  if GContributions = nil then
  begin
    mContributions := TAtlasEditorContributionsAdapter.Create(ContributionHooks);
    GContributions := [
      AScope.Provide(IAtlasAppliesSettings, mContributions as IAtlasAppliesSettings),
      AScope.Provide(IAtlasFollowsTheme, mContributions as IAtlasFollowsTheme),
      AScope.Provide(IAtlasCommandSource, mContributions as IAtlasCommandSource),
      // Befehle am Editor für andere Module (Symbolpfad, Suche, Testunit).
      AScope.Provide(IAtlasEditorCommands, TAtlasEditorCommandsAdapter.Create as IAtlasEditorCommands)];
  end;
end;

procedure StopEditorComposition;
var
  mIndex: Integer;
begin
  for mIndex := High(GContributions) downto 0 do
  begin
    GContributions[mIndex].Revoke;
  end;
  GContributions := nil;
  RevokeEditorDrawing;
  RevokeEditorTools;
  if GFeatureSource <> nil then
  begin
    GFeatureSource.Revoke;
    GFeatureSource := nil;
  end;
  TAtlasIdeFavorites.Release;
  TAtlasDebugValues.Use(nil);
  TAtlasEditorLineChanges.Use(nil);
  TAtlasEditorMenuState.Use(nil);
  TAtlasNavigationWindows.Use(nil);
  TAtlasNavigationCommands.Use(nil);
  TAtlasEditorProblems.Use(nil);
  TAtlasProblemsCommands.Use(nil);
  TAtlasResultsCommands.Use(nil);
  TAtlasUndoCommands.Use(nil);
  TAtlasCodeEdits.Use(nil);
  TAtlasEditorElements.Use(nil);
  TAtlasEditorSettings.Use(nil);
end;

end.
