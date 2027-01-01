/// <summary>Modul Editor: einzige Unit, die die Editor-Funktionen bei der Registry von Base anmeldet
/// (#2929).</summary>
/// <remarks>
/// Sie meldet in ihrer Initialisierung das Modul „atlas.editor“ bei der Registry von Base an und stellt über dessen
/// Scope die Teile der Feature-Tabelle und die Beiträge zu den Abläufen von Base bereit
/// (Atlas.IDE.Editor.Shell.Composition.Start); die Dienste von Base erreicht das Modul über dessen Verträge. Abmelden
/// in der Finalisierung, solange Base läuft (Regel 5): Der Scope löst alle Anmeldungen rückwärts, danach gibt
/// StopEditorComposition frei, was das Modul von Base hält. Passt die Vertragsversion von Base nicht, meldet sich das
/// Modul nicht an (Regel 7).</remarks>
unit Atlas.IDE.Editor.Shell.Composition;

interface

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Editor.Completion.Hosting.Settings,
  Atlas.IDE.Editor.Folds.Hosting.Settings,
  Atlas.IDE.Editor.Hover.Hosting.Settings,
  Atlas.IDE.Editor.MultiCursor.Hosting.Settings,
  Atlas.IDE.Editor.Overview.Hosting.Settings,
  Atlas.IDE.Editor.Folds.Hosting.Blocks.Settings,
  Atlas.IDE.Editor.Structure.Hosting.Settings,
  Atlas.IDE.Editor.Toolbar.Contract,
  Atlas.IDE.Editor.Toolbar.Composition,
  Atlas.IDE.Editor.Shell.Composition.Start,
  Atlas.IDE.Editor.Shell.Composition.CompletionStores,
  Atlas.IDE.Editor.Shell.Composition.Probes,
  Atlas.IDE.Editor.Shell.SettingsSection,
  Atlas.IDE.Editor.Shell.SettingsSection.Completion,
  Atlas.IDE.Editor.Shell.SettingsProvider,
  Atlas.IDE.Editor.Shell.SettingsSection.Code,
  Atlas.IDE.Editor.Adapters.Module,
  Atlas.IDE.Editor.Toolbar.Hosting.Settings,
  Atlas.IDE.Editor.Typing.Hosting.Settings,
  Atlas.IDE.Editor.Typing.Hosting.Suggestions.Settings;

var
  GScope: IAtlasModuleScope;

/// <summary>„Leiste anpassen …“ der Optionsseite: Dialog der Editorleiste (#1101).</summary>
function ToolbarCustomizer: TAtlasToolbarCustomizeFunc;
begin
  Result :=
    function(var ALayout: TAtlasToolbarArrangement): Boolean
    begin
      Result := TAtlasToolbarComposition.Customize(ALayout);
    end;
end;

/// <summary>Editor-Teile abbauen, danach die Prüfpunkte für den Selbsttest (#3638).</summary>
procedure StopEditor;
begin
  StopEditorComposition;
  StopEditorProbes;
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: IAtlasModule;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasEditorModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  mModule := TAtlasEditorModule.Create;
  GScope := mRegistry.RegisterModule(mModule);
  GScope.Own(TAtlasEditorToolbarSettings.AddRule);
  GScope.Own(TAtlasOverviewSettings.AddRule);
  GScope.Own(TAtlasHoverSettings.AddRule);
  GScope.Own(TAtlasStructureSettings.AddRule);
  GScope.Own(TAtlasMultiCursorSettings.AddRule);
  GScope.Own(TAtlasSuggestionsSettings.AddRule);
  GScope.Own(TAtlasTypingSettings.AddRule);
  GScope.Own(TAtlasFoldsSettings.AddRule);
  GScope.Own(TAtlasCompletionListSettings.AddRule);
  GScope.Own(TAtlasBlockFoldsSettings.AddRule);
  StartEditorComposition(GScope);
  StartEditorProbes(GScope);
  // Ab der Anmeldung, damit sich die Einstellungen des Moduls auch ausgeschaltet einstellen lassen (#3412). Reiter
  // „Vervollständigung“ und auf „Editor“ zuerst Anzeige, dann Bearbeiten, dann Mausrad und Vorlagen.
  GScope.Provide(IAtlasSettingsSectionProvider,
    TAtlasSettingsSectionSource.Create(TAtlasEditorCompletionSection.Sections(EditorCompletionHistory,
    EditorCompletionFavorites)) as IAtlasSettingsSectionProvider);
  GScope.Provide(IAtlasSettingsSectionProvider,
    TAtlasSettingsSectionSource.Create(TAtlasEditorViewSettings.Sections(ToolbarCustomizer())) as
    IAtlasSettingsSectionProvider);
  TAtlasEditorCodeSection.ProvideIn(GScope);
  TAtlasEditorSettingsSection.ProvideIn(GScope);
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasEditorModule.cModuleId, HInstance, StopEditor);
end;

initialization
  TAtlasModuleHost.Load(TAtlasEditorModule.cModuleId, RegisterModule, UnregisterModule);

finalization
  TAtlasModuleHost.Unload(TAtlasEditorModule.cModuleId, HInstance, UnregisterModule);

end.
