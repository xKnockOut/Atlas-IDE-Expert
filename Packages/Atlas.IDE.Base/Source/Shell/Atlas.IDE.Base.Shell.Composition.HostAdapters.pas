/// <summary>Adapter, Anbieter und Kompositionen der Core-Features für die Kompositionswurzel.</summary>
/// <remarks>
/// Adapters, Providers und Compositions der Core-Features für die Kompositionswurzel: Serverprozess,
/// Ordnerbeobachter, Ziel und Sicherung des Änderungsprotokolls und die Update-Quelle. Die Quellen der
/// Editor-Funktionen legt Composition.EditorAdapters an. Nur diese
/// Unit erzeugt sie; die Features bekommen sie über
/// Schnittstellen und Fabriken. Die Adapter der IDE- und UI-Features legt
/// Atlas.IDE.Base.Shell.Composition.IdeAdapters an.</remarks>
unit Atlas.IDE.Base.Shell.Composition.HostAdapters;

interface

uses
  Atlas.Plugin.Updates.Contract,
  Atlas.IDE.Base.Shell.Session.State;

/// <summary>Serverprozess und Ordnerbeobachter aus dem Kern; die Anmeldungen ergänzt
/// Composition.EditorServices.</summary>
function CodeInsightAdapters: TAtlasCodeInsightAdapters;
/// <summary>Ziel auf der Platte, Designer-Haken und Sicherung des Änderungsprotokolls (#721) in TAtlasIdeUndoTarget
/// und TAtlasIdeUndo einsetzen.</summary>
procedure InstallUndoAdapters;
/// <summary>Quelle der Update-Prüfung (#495) über HTTP.</summary>
function UpdateSource: IAtlasVersionSource;

implementation

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Providers.ServerProcess,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Files.WatchedChanges,
  Atlas.Plugin.Files.Providers.FolderWatcher,
  Atlas.Plugin.Undo.Contract,
  Atlas.Plugin.Undo.Providers.DiskTarget,
  Atlas.Plugin.Undo.Providers.FileStore,
  Atlas.Plugin.Updates.Providers.HttpSource,
  Atlas.Plugin.Forms.Changes,
  Atlas.IDE.Base.Platform.FormDesigner,
  Atlas.IDE.Base.Platform.Undo.Changes,
  Atlas.IDE.Base.Adapters.UndoTarget;

function CodeInsightAdapters: TAtlasCodeInsightAdapters;
begin
  Result.NewServer :=
    function(AExeName, AArguments: string; AConnect: TAtlasLspConnect): IAtlasLspServer
    begin
      Result := TLspServerProcess.Create(AExeName, AArguments, AConnect);
    end;
  Result.NewFolderWatcher :=
    function(AChanges: TAtlasWatchedChanges): IAtlasFolderWatcher
    begin
      Result := TAtlasFolderWatcher.Create(AChanges);
    end;
end;

/// <summary>Formulare im Designer für das Änderungsprotokoll: lesen und über die Unterschiede der
/// Formulartexte ändern (#402).</summary>
function UndoFormHooks: TAtlasUndoFormHooks;
begin
  Result.CurrentText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TAtlasIdeForms.CurrentText(AFileName, AText);
    end;
  Result.Apply :=
    function(const AFileName, AOld, ANew: string; out AUnsupported: Boolean): string
    var
      mChanges: TArray<TAtlasFormEventChange>;
      mProperties: TArray<TAtlasFormPropertyChange>;
    begin
      AUnsupported := not TAtlasFormChanges.Diff(AOld, ANew, mChanges, mProperties, Result);
      if not AUnsupported then
      begin
        Result := TAtlasIdeForms.Apply(AFileName, mChanges, mProperties);
      end;
    end;
end;

procedure InstallUndoAdapters;
begin
  TAtlasIdeUndoTarget.FormHooks := UndoFormHooks;
  TAtlasIdeUndoTarget.DiskFactory :=
    function(const AHooks: TAtlasUndoDiskHooks): IAtlasUndoTarget
    var
      mDisk: TAtlasUndoDiskTarget;
    begin
      mDisk := TAtlasUndoDiskTarget.Create;
      mDisk.OnAddToProject := AHooks.OnAddToProject;
      mDisk.OnRemoveFromProject := AHooks.OnRemoveFromProject;
      mDisk.OnRecycle := AHooks.OnRecycle;
      Result := mDisk;
    end;
  TAtlasIdeUndo.TargetFactory :=
    function: IAtlasUndoTarget
    begin
      Result := TAtlasIdeUndoTarget.Create;
    end;
  TAtlasIdeUndo.StoreFactory :=
    function(const AFolder: string; AMaxBytes: Int64): IAtlasUndoStore
    begin
      Result := TAtlasUndoFileStore.Create(AFolder, AMaxBytes);
    end;
end;

function UpdateSource: IAtlasVersionSource;
begin
  Result := TAtlasHttpVersionSource.Create;
end;

end.
