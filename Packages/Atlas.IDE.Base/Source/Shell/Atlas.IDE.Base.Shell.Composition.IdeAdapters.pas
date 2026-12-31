/// <summary>Adapter der IDE-Features von Base für die Kompositionswurzel.</summary>
/// <remarks>Einstellungsspeicher in der Registry, aktiver Editor und offene Puffer, Sicht des Planers, Puffer der
/// Editoransicht, Palette als Befehlsziel, Assistenten der Objektgalerie und Statuszeilen des Atlas-Felds. Nur
/// diese Unit erzeugt sie; die Features bekommen sie über Fabriken an ihrer Wurzel, über TAtlasIdeHost oder als
/// Parameter. Server und IDE für den Ablauf der Probleme setzt Atlas.IDE.Base.Shell.Composition.ProblemsAdapters ein;
/// die Adapter der Editor-Funktionen Atlas.IDE.Editor.Shell.Composition.EditorAdapters, die der Einrichtung
/// Atlas.IDE.Base.Shell.Composition.SetupAdapters.</remarks>
unit Atlas.IDE.Base.Shell.Composition.IdeAdapters;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Files.Contract,
  Atlas.IDE.Base.Commands.Hosting.Palette,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.FieldFlow;

/// <summary>Fabriken der IDE-Adapter einsetzen: Einstellungsspeicher in der Registry, Sicht des Planers, Puffer
/// der Editoransicht, die Verträge von Base für die Editor-Funktionen (ProvideBaseContracts, #2929), die
/// Werkzeuge des Servers für Module (ProvideServerTools, #3932), die
/// Dienste der Optionsseiten (ProvideSettingsServices, #3093), dazu die Adapter der Probleme
/// (InstallProblemsAdapters, InstallProblemsHelp). Ab der Unit-Initialisierung, vor dem ersten Lesen der
/// Einstellungen.</summary>
procedure InstallIdeAdapters;
/// <summary>Die Verträge von Base für die Editor-Funktionen (#2929) und die Dienste der Optionsseiten zurücknehmen;
/// nach deren Abbau.</summary>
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
/// <summary>Kategorie Atlas in der Galerie der IDE (Datei › Neu › Weitere, #1821) anlegen bzw. lösen.</summary>
procedure StartGallery;
/// <summary>Kategorie Atlas in der Galerie der IDE (#1821) lösen.</summary>
procedure StopGallery;
/// <summary>Kategorie Atlas angelegt.</summary>
function GalleryStarted: Boolean;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Adapters.ActiveEditor,
  Atlas.IDE.Base.Adapters.EditorFiles,
  Atlas.IDE.Base.Core.Generate.Gallery,
  Atlas.IDE.Base.Core.Generate.GalleryWizards,
  Atlas.IDE.Base.Adapters.RegistryStore,
  Atlas.ToolsApi.Editor.Surfaces,
  Atlas.IDE.Base.Adapters.EditSurface,
  Atlas.IDE.Base.Adapters.CommandRegistry,
  Atlas.IDE.Base.Adapters.StatusFieldSurface,
  Atlas.IDE.Base.Shell.Composition.ProblemsAdapters,
  Atlas.IDE.Base.Shell.Composition.BaseContracts,
  Atlas.IDE.Base.Shell.Composition.ServerTools,
  Atlas.IDE.Base.Shell.Composition.SettingsServices,
  Atlas.IDE.Base.Shell.Composition.WorkspaceEdits,
  Atlas.Plugin.Editor.Contract;

procedure InstallIdeAdapters;
begin
  TAtlasIdeSettings.StoreFactory :=
    function(AWrite: Boolean): IAtlasSettingsStore
    begin
      Result := TAtlasRegistrySettingsStore.Create(AWrite);
    end;
  InstallWorkspaceEdits;
  TAtlasIdeEditSurfaces.Factory :=
    function(const AView: IOTAEditView): IAtlasEditSurface
    begin
      Result := TAtlasIdeEditSurface.Create(AView);
    end;
  ProvideBaseContracts;
  ProvideServerTools;
  ProvideSettingsServices;
  InstallProblemsAdapters;
  InstallProblemsHelp;
end;

procedure RevokeIdeAdapters;
begin
  RevokeSettingsServices;
  RevokeServerTools;
  RevokeBaseContracts;
  RevokeWorkspaceEdits;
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
  Result := TAtlasPaletteCommandRegistry.Create(
    procedure(const AId, ACaption, ADescription: string; const AProc: TProc; const AVisible: TFunc<Boolean>)
    begin
      APalette.RegisterCommand(AId, ACaption, ADescription, AProc, AVisible);
    end);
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

procedure StartGallery;
begin
  TAtlasIdeGallery.Install(TAtlasIdeGalleryWizards.Ide);
end;

procedure StopGallery;
begin
  TAtlasIdeGallery.Uninstall;
end;

function GalleryStarted: Boolean;
begin
  Result := TAtlasIdeGallery.Installed;
end;

end.
