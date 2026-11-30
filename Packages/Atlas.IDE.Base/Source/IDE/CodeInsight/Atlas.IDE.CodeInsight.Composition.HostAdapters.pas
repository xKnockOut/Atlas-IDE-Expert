unit Atlas.IDE.CodeInsight.Composition.HostAdapters;

// Adapters, Providers und Compositions der Core-Features für die Kompositionswurzel: Serverprozess,
// Ordnerbeobachter, Quellen von Vervollständigung und Parameter-Hint (für Composition.Sources),
// Ziel und Sicherung des Änderungsprotokolls und die Update-Quelle. Nur diese
// Unit erzeugt sie; die Features bekommen sie über
// Schnittstellen und Fabriken. Die Adapter der IDE- und UI-Features legt
// Atlas.IDE.CodeInsight.Composition.IdeAdapters an.

interface

uses
  System.SysUtils,
  Atlas.Core.Updates.Contract,
  Atlas.Core.Lsp.Session,
  Atlas.Core.Completion.Contract,
  Atlas.Core.Signature.Contract,
  Atlas.IDE.Completion.Editor,
  Atlas.IDE.CodeInsight.Manager.State;

/// <summary>Serverprozess und Ordnerbeobachter aus dem Kern; die Anmeldungen ergänzt
/// Composition.EditorServices.</summary>
function CodeInsightAdapters: TAtlasCodeInsightAdapters;
/// <summary>Quellen der Vervollständigung: Server, XML-Doku und Snippets, mit Abbau und Schaltern.</summary>
function EditorCompletionSources(const ASession: TAtlasSessionFunc; const ALog: TAtlasLogProc):
  TAtlasCompletionSources;
/// <summary>Quelle des Parameter-Hints: der Server.</summary>
function EditorSignatureSource(const ASession: TAtlasSessionFunc): IAtlasSignatureSource;
/// <summary>Ziel auf der Platte und Sicherung des Änderungsprotokolls (#721) in TAtlasIdeUndoTarget und
/// TAtlasIdeUndo einsetzen.</summary>
procedure InstallUndoAdapters;
/// <summary>Quelle der Update-Prüfung (#495) über HTTP.</summary>
function UpdateSource: IAtlasVersionSource;
/// <summary>Quelle der Vervollständigung in Eingabefeldern (#538): AHistory oder atlas/expressionCompletion an
/// den laufenden Server; ACaption beschriftet die Verlaufseinträge.</summary>
function ExpressionProvider(const AHistory: TFunc<TArray<string>>; const ACaption: string):
  IAtlasCompletionProvider;

implementation

uses
  System.JSON,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Providers.ServerProcess,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Files.WatchedChanges,
  Atlas.Plugin.Files.Providers.FolderWatcher,
  Atlas.Core.Signature.Providers.Server,
  Atlas.Core.Completion.Snippets,
  Atlas.Plugin.Completion.Snippets,
  Atlas.Core.Completion.Providers.Server,
  Atlas.Core.Completion.Providers.Snippets,
  Atlas.Core.Completion.Providers.XmlDoc,
  Atlas.Core.Completion.Providers.Expression,
  Atlas.Core.Undo.Contract,
  Atlas.Core.Undo.Providers.DiskTarget,
  Atlas.Core.Undo.Providers.FileStore,
  Atlas.Core.Updates.Providers.HttpSource,
  Atlas.IDE.Undo.Changes,
  Atlas.IDE.Undo.Adapters.Target,
  Atlas.IDE.Foundation.Host;

function EditorCompletionSources(const ASession: TAtlasSessionFunc; const ALog: TAtlasLogProc):
  TAtlasCompletionSources;
var
  mServer: TAtlasServerCompletionProvider;
  mSnippets: TAtlasSnippetCompletionProvider;
begin
  mServer := TAtlasServerCompletionProvider.Create(ASession);
  mServer.OnLog :=
    procedure(const AMessage: string)
    begin
      ALog(AMessage);
    end;
  mSnippets := TAtlasSnippetCompletionProvider.Create(TAtlasSnippets.BuiltIn);
  // Die Schnittstellen halten die Quellen; die Funktionen greifen über die Objekte zu.
  Result.Server := mServer;
  Result.XmlDoc := TAtlasXmlDocCompletionProvider.Create;
  Result.Snippets := mSnippets;
  Result.Shutdown :=
    procedure
    begin
      mServer.Shutdown;
      mSnippets.Shutdown;
    end;
  Result.SetSnippetsEnabled :=
    procedure(AEnabled: Boolean)
    begin
      mSnippets.Enabled := AEnabled;
      mServer.Snippets := AEnabled;
    end;
  Result.SetSnippetList :=
    procedure(AList: TAtlasSnippetList)
    begin
      mSnippets.SetSnippets(AList);
    end;
end;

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

function EditorSignatureSource(const ASession: TAtlasSessionFunc): IAtlasSignatureSource;
begin
  Result := TAtlasServerSignatureProvider.Create(ASession);
end;

function ExpressionProvider(const AHistory: TFunc<TArray<string>>; const ACaption: string):
  IAtlasCompletionProvider;
var
  mProvider: TAtlasExpressionCompletionProvider;
begin
  mProvider := TAtlasExpressionCompletionProvider.Create(
    function: TLspSession
    begin
      // Startet keinen Server.
      Result := TAtlasIdeHost.RunningSession;
    end, AHistory,
    function(AResponse: TJSONValue): TAtlasCompletionItems
    begin
      Result := TAtlasServerCompletionProvider.ItemsFromLsp(AResponse);
    end, TAtlasExpressionCompletionProvider.cDefaultTimeoutMs);
  mProvider.HistoryCaption := ACaption;
  Result := mProvider;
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
