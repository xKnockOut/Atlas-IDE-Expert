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
  Atlas.Vcl.Options.Section,
  Atlas.IDE.Editor.Completion.Hosting.Settings,
  Atlas.IDE.Editor.Completion.Hosting.SettingsSection,
  Atlas.IDE.Editor.Folds.Hosting.Settings,
  Atlas.IDE.Editor.Hover.Hosting.Settings,
  Atlas.IDE.Editor.MultiCursor.Hosting.Settings,
  Atlas.IDE.Editor.Overview.Hosting.Settings,
  Atlas.IDE.Editor.Folds.Hosting.Blocks.Settings,
  Atlas.IDE.Editor.Structure.Hosting.Settings,
  Atlas.IDE.Editor.Settings.Contract,
  Atlas.IDE.Editor.Settings.Hosting.CodeSection,
  Atlas.IDE.Editor.Settings.Hosting.EditorSection,
  Atlas.IDE.Editor.Settings.Hosting.ViewSection,
  Atlas.IDE.Editor.Toolbar.Contract,
  Atlas.IDE.Editor.Toolbar.Composition,
  Atlas.IDE.Editor.Shell.Composition.Start,
  Atlas.IDE.Editor.Shell.Composition.CompletionStores,
  Atlas.IDE.Editor.Shell.Composition.Probes,
  Atlas.IDE.Editor.Adapters.Module,
  Atlas.IDE.Editor.Toolbar.Hosting.Settings,
  Atlas.IDE.Editor.Typing.Hosting.Settings,
  Atlas.IDE.Editor.Typing.Hosting.Suggestions.Settings;

var
  GScope: IAtlasModuleScope;

/// <summary>„Leiste anpassen …“ der Optionsseite: Dialog der Editorleiste (#1101).</summary>
function CustomizeToolbar(var AValues: TAtlasToolbarPageValues): Boolean;
var
  mLayout: TAtlasToolbarArrangement;
begin
  mLayout.Items := AValues.Items;
  mLayout.Labels := AValues.Labels;
  mLayout.Position := AValues.Position;
  Result := TAtlasToolbarComposition.Customize(mLayout);
  if Result then
  begin
    AValues.Items := mLayout.Items;
    AValues.Labels := mLayout.Labels;
    AValues.Position := mLayout.Position;
  end;
end;

/// <summary>Reiter „Vervollständigung“ einer Optionsseite, mit Verlauf und Favoriten des Moduls.</summary>
function NewCompletionSection: TAtlasOptionsSection;
begin
  Result := TAtlasEditorCompletionSection.New(EditorCompletionHistory, EditorCompletionFavorites);
end;

/// <summary>Anzeige auf dem Reiter „Editor“ einer Optionsseite.</summary>
function NewViewSection: TAtlasOptionsSection;
begin
  Result := TAtlasEditorViewSection.New(CustomizeToolbar);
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
  // Ab der Anmeldung, damit sich die Einstellungen des Moduls auch ausgeschaltet einstellen lassen (#3412).
  // Reiter „Vervollständigung“ und auf „Editor“ zuerst Anzeige, dann Bearbeiten, dann Mausrad und Vorlagen.
  TAtlasSettingsSectionAdapter.ProvideFrom(GScope, NewCompletionSection);
  TAtlasSettingsSectionAdapter.ProvideFrom(GScope, NewViewSection);
  TAtlasSettingsSectionAdapter.ProvideIn(GScope, TAtlasEditorCodeSection);
  TAtlasSettingsSectionAdapter.ProvideIn(GScope, TAtlasEditorSettingsSection);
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
