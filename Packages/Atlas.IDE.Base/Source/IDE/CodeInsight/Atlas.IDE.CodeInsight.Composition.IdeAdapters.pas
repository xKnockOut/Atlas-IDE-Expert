unit Atlas.IDE.CodeInsight.Composition.IdeAdapters;

// Adapter der IDE-Features von Base für die Kompositionswurzel: Einstellungsspeicher in der Registry, aktiver
// Editor und offene Puffer, Sicht des Planers, Puffer der Editoransicht, Palette als Befehlsziel, Einrichtung,
// Schattentext aus dem Index und Statuszeilen des Atlas-Felds. Nur diese Unit erzeugt sie; die Features bekommen
// sie über Fabriken an ihrer Wurzel, über TAtlasIdeHost oder als Parameter. Server und IDE für den Ablauf der
// Probleme setzt Atlas.IDE.CodeInsight.Composition.ProblemsAdapters ein; die Adapter der Editor-Funktionen
// Atlas.IDE.CodeInsight.Composition.EditorAdapters.

interface

uses
  System.SysUtils,
  Atlas.Core.Setup.Checklist,
  Atlas.Plugin.Files.Contract,
  Atlas.IDE.Commands.Palette,
  Atlas.IDE.Setup.Checklist,
  Atlas.Core.Commands.Contract,
  Atlas.Core.Setup.Contract,
  Atlas.Plugin.Status.Contract,
  Atlas.Core.Status.FieldFlow;

/// <summary>Fabriken der IDE-Adapter einsetzen: Einstellungsspeicher in der Registry, Sicht des Planers, Puffer
/// der Editoransicht, die Einstellungen als IAtlasPluginSettings (#2929), dazu die Adapter der Probleme
/// (InstallProblemsAdapters). Ab der Unit-Initialisierung, vor dem
/// ersten Lesen der Einstellungen.</summary>
procedure InstallIdeAdapters;
/// <summary>Die Einstellungen als IAtlasPluginSettings zurücknehmen (#2929); nach dem Abbau der Editor-Funktionen.
/// </summary>
procedure RevokeIdeAdapters;
/// <summary>Aktiver Editor für TAtlasIdeHost.</summary>
function ActiveEditorAdapter: IAtlasActiveEditor;
/// <summary>Puffer der offenen Dateien für TAtlasIdeHost.</summary>
function EditorFilesAdapter: IAtlasEditorFiles;
/// <summary>Die Palette als Ziel der Befehle der Teile.</summary>
function PaletteRegistry(APalette: TAtlasIdePalette): IAtlasCommandRegistry;
/// <summary>Atlas-Feld (#591) über ARegistry mit den Statuszeilen der Editorfenster als Oberfläche und den
/// Einstellungen der IDE.</summary>
function NewStatusField(const ARegistry: IAtlasStatusRegistry): TAtlasStatusFieldFlow;
/// <summary>Was die Knöpfe der Einrichtung tun; AForgetKeys liest die Tasten beim nächsten Snapshot neu.</summary>
function SetupEnvironment(const AHooks: TAtlasSetupHooks; out AForgetKeys: TProc;
  out ASnapshot: TAtlasSetupSnapshot): IAtlasSetupEnvironment;

implementation

uses
  ToolsAPI,
  Atlas.Core.Settings.Plugin,
  Atlas.Core.Undo.Contract,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Foundation.Settings,
  Atlas.IDE.Foundation.Adapters.ActiveEditor,
  Atlas.IDE.Foundation.Adapters.EditorFiles,
  Atlas.IDE.Foundation.Adapters.RegistryStore,
  Atlas.IDE.Foundation.Adapters.PluginSettings,
  Atlas.IDE.Base.Foundation.PluginSettings,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Editor.WorkspaceEdit,
  Atlas.ToolsApi.Editor.Surfaces,
  Atlas.IDE.Editor.Adapters.EditEnvironment,
  Atlas.IDE.Editor.Adapters.EditSurface,
  Atlas.IDE.Commands.Adapters.PaletteRegistry,
  Atlas.IDE.Setup.Adapters.Environment,
  Atlas.IDE.Status.Adapters.FieldSurface,
  Atlas.IDE.CodeInsight.Composition.ProblemsAdapters,
  Atlas.Plugin.Editor.Contract;

var
  /// <summary>Anmeldung von IAtlasPluginSettings bis RevokeIdeAdapters.</summary>
  GPluginSettings: IAtlasRegistration;

procedure InstallIdeAdapters;
begin
  TAtlasIdeSettings.StoreFactory :=
    function(AWrite: Boolean): IAtlasSettingsStore
    begin
      Result := TAtlasRegistrySettingsStore.Create(AWrite);
    end;
  TAtlasIdeWorkspaceEdit.EnvironmentFactory :=
    function(const ATarget: IAtlasUndoTarget): IAtlasEditEnvironment
    begin
      Result := TAtlasIdeEditEnvironment.Create(ATarget);
    end;
  TAtlasIdeEditSurfaces.Factory :=
    function(const AView: IOTAEditView): IAtlasEditSurface
    begin
      Result := TAtlasIdeEditSurface.Create(AView);
    end;
  if GPluginSettings = nil then
  begin
    GPluginSettings := AtlasModuleRegistry.Provide(IAtlasPluginSettings,
      TAtlasIdePluginSettings.Create as IAtlasPluginSettings);
  end;
  InstallProblemsAdapters;
end;

procedure RevokeIdeAdapters;
begin
  if GPluginSettings <> nil then
  begin
    GPluginSettings.Revoke;
    GPluginSettings := nil;
  end;
end;

function ActiveEditorAdapter: IAtlasActiveEditor;
begin
  Result := TAtlasIdeActiveEditor.Create;
end;

function EditorFilesAdapter: IAtlasEditorFiles;
begin
  Result := TAtlasIdeEditorFiles.Create;
end;

function PaletteRegistry(APalette: TAtlasIdePalette): IAtlasCommandRegistry;
begin
  Result := TAtlasPaletteCommandRegistry.Create(APalette);
end;

function NewStatusField(const ARegistry: IAtlasStatusRegistry): TAtlasStatusFieldFlow;
var
  mSurface: IAtlasStatusFieldSurface;
begin
  // Erst in eine Interface-Variable: direkt an den const-Parameter übergeben zählte niemand mit.
  mSurface := TAtlasIdeStatusFieldSurface.Create;
  Result := TAtlasStatusFieldFlow.Create(ARegistry, mSurface,
    function: TAtlasPluginSettings
    begin
      Result := TAtlasIdeSettings.Current;
    end);
end;

/// <summary>Eigene Routine: Die Methodenreferenz fängt nur AEnvironment ein.</summary>
function ForgetKeysOf(AEnvironment: TAtlasIdeSetupEnvironment): TProc;
begin
  Result :=
    procedure
    begin
      AEnvironment.ForgetKeys;
    end;
end;

/// <summary>Eigene Routine: Die Methodenreferenz fängt nur AEnvironment ein.</summary>
function SnapshotOf(AEnvironment: TAtlasIdeSetupEnvironment): TAtlasSetupSnapshot;
begin
  Result :=
    function: TAtlasSetupInput
    begin
      Result := AEnvironment.Snapshot;
    end;
end;

function SetupEnvironment(const AHooks: TAtlasSetupHooks; out AForgetKeys: TProc;
  out ASnapshot: TAtlasSetupSnapshot): IAtlasSetupEnvironment;
var
  mEnvironment: TAtlasIdeSetupEnvironment;
begin
  mEnvironment := TAtlasIdeSetupEnvironment.Create(AHooks);
  Result := mEnvironment;
  AForgetKeys := ForgetKeysOf(mEnvironment);
  ASnapshot := SnapshotOf(mEnvironment);
end;

end.
