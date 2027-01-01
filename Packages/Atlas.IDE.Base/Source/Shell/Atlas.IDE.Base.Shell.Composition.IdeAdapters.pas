/// <summary>Adapter der IDE-Features von Base für die Kompositionswurzel.</summary>
/// <remarks>Einstellungsspeicher in der Registry, aktiver Editor und offene Puffer, Sicht des Planers, Palette als
/// Befehlsziel und Assistenten der Objektgalerie. Nur diese Unit erzeugt sie (die Statuszeilen des Atlas-Felds
/// Atlas.IDE.Base.Shell.Composition.Status); die
/// Features bekommen sie über Fabriken an ihrer Wurzel, über TAtlasIdeHost oder als
/// Parameter. Server und IDE für den Ablauf der Probleme erzeugt Atlas.IDE.Base.Shell.Composition.ProblemsAdapters;
/// die Adapter der Editor-Funktionen Atlas.IDE.Editor.Shell.Composition.EditorAdapters, die der Einrichtung
/// Atlas.IDE.Base.Shell.Composition.SetupAdapters.</remarks>
unit Atlas.IDE.Base.Shell.Composition.IdeAdapters;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Files.Contract,
  Atlas.IDE.Base.Commands.Hosting.Palette,
  Atlas.IDE.Base.Core.Generate.Gallery,
  Atlas.Plugin.Commands.Contract;

/// <summary>Fabriken der IDE-Adapter einsetzen: Einstellungsspeicher in der Registry, Sicht des Planers, die
/// Verträge von Base für die Editor-Funktionen (ProvideBaseContracts, #2929), die
/// Werkzeuge des Servers für Module (ProvideServerTools, #3932), die
/// Dienste der Optionsseiten (ProvideSettingsServices, #3093), dazu F1 im Fenster „Atlas-Prüfung“
/// (InstallProblemsHelp). Ab der Unit-Initialisierung, vor dem ersten Lesen der Einstellungen.</summary>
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
/// <summary>Assistenten in der Galerie der IDE (#1821); nil ohne.</summary>
function Gallery: TAtlasIdeGallery;
/// <summary>Kategorie Atlas in der Galerie der IDE (Datei › Neu › Weitere, #1821) anlegen bzw. lösen.</summary>
procedure StartGallery;
/// <summary>Kategorie Atlas in der Galerie der IDE (#1821) lösen.</summary>
procedure StopGallery;
/// <summary>Kategorie Atlas angelegt.</summary>
function GalleryStarted: Boolean;

implementation

uses
  Atlas.IDE.Base.Shell.Composition.PluginSettings,
  Atlas.IDE.Base.Adapters.ActiveEditor,
  Atlas.IDE.Base.Adapters.EditorFiles,
  Atlas.IDE.Base.Foundation.Gallery,
  Atlas.IDE.Base.Adapters.GalleryWizards,
  Atlas.IDE.Base.Adapters.CommandRegistry,
  Atlas.IDE.Base.Shell.Composition.ProblemsAdapters,
  Atlas.IDE.Base.Shell.Composition.BaseContracts,
  Atlas.IDE.Base.Shell.Composition.Commands,
  Atlas.IDE.Base.Shell.Composition.ServerTools,
  Atlas.IDE.Base.Shell.Composition.SettingsServices,
  Atlas.IDE.Base.Shell.Composition.WorkspaceEdits;

var
  GalleryInstance: TAtlasIdeGallery;

procedure InstallIdeAdapters;
begin
  CreatePluginSettings;
  InstallWorkspaceEdits;
  ProvideBaseContracts;
  ProvideServerTools;
  ProvideSettingsServices;
  InstallProblemsHelp(ElementHelp);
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

function Gallery: TAtlasIdeGallery;
begin
  Result := GalleryInstance;
end;

procedure StartGallery;
var
  mIde: IAtlasGalleryIde;
begin
  mIde := TAtlasIdeGalleryWizards.Create;
  GalleryInstance := TAtlasIdeGallery.Create(mIde);
end;

procedure StopGallery;
begin
  FreeAndNil(GalleryInstance);
end;

function GalleryStarted: Boolean;
begin
  Result := GalleryInstance <> nil;
end;

end.
