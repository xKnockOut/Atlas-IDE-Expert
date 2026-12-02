unit Atlas.IDE.Base.Shell.Composition.IdeAdapters;

// Adapter der IDE-Features von Base für die Kompositionswurzel: Einstellungsspeicher in der Registry, aktiver
// Editor und offene Puffer, Sicht des Planers, Puffer der Editoransicht, Palette als Befehlsziel, Einrichtung,
// Schattentext aus dem Index und Statuszeilen des Atlas-Felds. Nur diese Unit erzeugt sie; die Features bekommen
// sie über Fabriken an ihrer Wurzel, über TAtlasIdeHost oder als Parameter. Server und IDE für den Ablauf der
// Probleme setzt Atlas.IDE.Base.Shell.Composition.ProblemsAdapters ein; die Adapter der Editor-Funktionen
// Atlas.IDE.Editor.Shell.Composition.EditorAdapters.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Setup.Checklist,
  Atlas.Plugin.Files.Contract,
  Atlas.IDE.Commands.Palette,
  Atlas.IDE.Base.Setup.Hosting.Checklist,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Setup.Contract,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.FieldFlow;

/// <summary>Fabriken der IDE-Adapter einsetzen: Einstellungsspeicher in der Registry, Sicht des Planers, Puffer
/// der Editoransicht, die Verträge von Base für die Editor-Funktionen (ProvideBaseContracts, #2929), dazu die
/// Adapter der Probleme (InstallProblemsAdapters). Ab der Unit-Initialisierung, vor dem
/// ersten Lesen der Einstellungen.</summary>
procedure InstallIdeAdapters;
/// <summary>Die Verträge von Base für die Editor-Funktionen zurücknehmen (#2929); nach deren Abbau.</summary>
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
  Atlas.Plugin.Undo.Contract,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Foundation.Settings,
  Atlas.IDE.Foundation.Adapters.ActiveEditor,
  Atlas.IDE.Foundation.Adapters.EditorFiles,
  Atlas.IDE.Foundation.Adapters.RegistryStore,
  Atlas.IDE.EditorServices.WorkspaceEdit,
  Atlas.IDE.EditorServices.Rename,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Platform.Results.Commands,
  Atlas.ToolsApi.Editor.Surfaces,
  Atlas.IDE.EditorServices.Adapters.EditEnvironment,
  Atlas.IDE.EditorServices.Adapters.EditSurface,
  Atlas.IDE.Commands.Adapters.PaletteRegistry,
  Atlas.IDE.Base.Setup.Hosting.Environment,
  Atlas.IDE.Commands.KeyMap,
  Atlas.IDE.Foundation.StructureSwitch,
  Atlas.IDE.Base.Adapters.Status.FieldSurface,
  Atlas.IDE.Base.Shell.Composition.ProblemsAdapters,
  Atlas.IDE.Base.Shell.Composition.BaseContracts,
  Atlas.Plugin.Editor.Contract;

/// <summary>Text und Abgleich der Puffer für die Befehle des Ergebnisfensters (TAtlasIdeResults.UseEditing).
/// </summary>
function ResultsEditing: TAtlasResultsEditing;
begin
  Result.CurrentText :=
    function(AFileName: string): string
    begin
      Result := TAtlasIdeWorkspaceEdit.CurrentText(AFileName);
    end;
  Result.SyncOpenBuffers :=
    procedure(ASession: TLspSession)
    begin
      TAtlasIdeRename.SyncOpenBuffers(ASession);
    end;
end;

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
  TAtlasIdeResults.UseEditing(ResultsEditing);
  ProvideBaseContracts;
  InstallProblemsAdapters;
end;

procedure RevokeIdeAdapters;
begin
  RevokeBaseContracts;
  TAtlasIdeResults.UseEditing(Default(TAtlasResultsEditing));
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

/// <summary>Was die Einrichtung aus anderen Features von Base braucht: Tastenbelegung (Commands) und Error Insight
/// (Strukturansicht).</summary>
procedure AddIdeHooks(var AHooks: TAtlasSetupHooks);
begin
  AHooks.Keys :=
    function: TArray<TAtlasSetupKey>
    begin
      Result := TAtlasIdeKeyMap.SetupKeys;
    end;
  AHooks.ErrorInsight :=
    function: Boolean
    begin
      Result := TAtlasIdeStructureSwitch.ErrorInsight;
    end;
  AHooks.ErrorInsightChanged :=
    function: Boolean
    begin
      Result := TAtlasIdeStructureSwitch.ErrorInsightChanged;
    end;
  AHooks.SetErrorInsight :=
    function(AEnabled: Boolean): Boolean
    begin
      Result := TAtlasIdeStructureSwitch.SetErrorInsight(AEnabled);
    end;
end;

function SetupEnvironment(const AHooks: TAtlasSetupHooks; out AForgetKeys: TProc;
  out ASnapshot: TAtlasSetupSnapshot): IAtlasSetupEnvironment;
var
  mHooks: TAtlasSetupHooks;
  mEnvironment: TAtlasIdeSetupEnvironment;
begin
  mHooks := AHooks;
  AddIdeHooks(mHooks);
  mEnvironment := TAtlasIdeSetupEnvironment.Create(mHooks);
  Result := mEnvironment;
  AForgetKeys := ForgetKeysOf(mEnvironment);
  ASnapshot := SnapshotOf(mEnvironment);
end;

end.
