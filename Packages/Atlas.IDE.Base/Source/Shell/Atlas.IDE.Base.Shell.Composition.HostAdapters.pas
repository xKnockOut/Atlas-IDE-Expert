unit Atlas.IDE.Base.Shell.Composition.HostAdapters;

// Adapters, Providers und Compositions der Core-Features für die Kompositionswurzel: Serverprozess,
// Ordnerbeobachter, Ziel und Sicherung des Änderungsprotokolls und die Update-Quelle. Die Quellen der
// Editor-Funktionen legt Composition.EditorAdapters an. Nur diese
// Unit erzeugt sie; die Features bekommen sie über
// Schnittstellen und Fabriken. Die Adapter der IDE- und UI-Features legt
// Atlas.IDE.Base.Shell.Composition.IdeAdapters an.

interface

uses
  Atlas.Core.Updates.Contract,
  Atlas.IDE.CodeInsight.Manager.State;

/// <summary>Serverprozess und Ordnerbeobachter aus dem Kern; die Anmeldungen ergänzt
/// Composition.EditorServices.</summary>
function CodeInsightAdapters: TAtlasCodeInsightAdapters;
/// <summary>Ziel auf der Platte und Sicherung des Änderungsprotokolls (#721) in TAtlasIdeUndoTarget und
/// TAtlasIdeUndo einsetzen.</summary>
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
  Atlas.Core.Updates.Providers.HttpSource,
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

procedure InstallUndoAdapters;
begin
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
