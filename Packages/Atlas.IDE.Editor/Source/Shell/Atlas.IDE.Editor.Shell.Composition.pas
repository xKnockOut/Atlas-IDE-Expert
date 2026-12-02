unit Atlas.IDE.Editor.Shell.Composition;

// Modul Editor (#2929): einzige Unit, die die Editor-Funktionen anmeldet. Sie meldet in ihrer Initialisierung das
// Modul „atlas.editor“ bei der Registry von Base an und stellt über dessen Scope die Teile der Feature-Tabelle und
// die Beiträge zu den Abläufen von Base bereit (Atlas.IDE.Editor.Shell.Composition.Start); die Dienste von Base
// erreicht das Modul über dessen Verträge. Abmelden in der Finalisierung, solange Base läuft (Regel 5): Der Scope
// löst alle Anmeldungen rückwärts, danach gibt StopEditorComposition frei, was das Modul von Base hält. Passt die
// Vertragsversion von Base nicht, meldet sich das Modul nicht an (Regel 7).

interface

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Editor.Shell.Composition.Start,
  Atlas.IDE.Editor.Shell.SettingsSection,
  Atlas.IDE.Editor.Adapters.Module;

var
  GScope: IAtlasModuleScope;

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
  StartEditorComposition(GScope);
  // Ab der Anmeldung, damit sich die Einstellungen des Moduls auch ausgeschaltet einstellen lassen (#3412).
  TAtlasEditorSettingsSection.ProvideIn(GScope);
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasEditorModule.cModuleId, HInstance, StopEditorComposition);
end;

initialization
  RegisterModule;

finalization
  UnregisterModule;

end.
