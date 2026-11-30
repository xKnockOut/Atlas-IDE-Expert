unit Atlas.IDE.CodeInsight.Composition.HostAdapters;

// Adapters, Providers und Compositions der Core-Features für die Kompositionswurzel: Serverprozess,
// Ordnerbeobachter, Quellen von Vervollständigung und Parameter-Hint, Code-Aktionen für den Klick auf eine Marke,
// Ziel und Sicherung des Änderungsprotokolls und die Update-Quelle. Nur diese
// Unit erzeugt sie; die Features bekommen sie über
// Schnittstellen und Fabriken. Die Adapter der IDE- und UI-Features legt
// Atlas.IDE.CodeInsight.Composition.IdeAdapters an.

interface

uses
  System.SysUtils,
  Atlas.Core.Updates.Contract,
  Atlas.Core.Completion.Contract,
  Atlas.IDE.CodeInsight.Manager.State;

/// <summary>Serverprozess, Ordnerbeobachter und Quellen von Vervollständigung und Parameter-Hint aus dem Kern,
/// Code-Aktionen für den Klick auf die Marke „braucht kein Self“.</summary>
function CodeInsightAdapters: TAtlasCodeInsightAdapters;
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
  Atlas.Core.Lsp.Session,
  Atlas.Plugin.Lsp.Providers.ServerProcess,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Files.WatchedChanges,
  Atlas.Plugin.Files.Providers.FolderWatcher,
  Atlas.Core.Signature.Contract,
  Atlas.Core.Signature.Providers.Server,
  Atlas.Core.Completion.Snippets,
  Atlas.Core.Completion.Providers.Server,
  Atlas.Core.Completion.Providers.Snippets,
  Atlas.Core.Completion.Providers.XmlDoc,
  Atlas.Core.Completion.Providers.Expression,
  Atlas.Core.Undo.Contract,
  Atlas.Core.Undo.Providers.DiskTarget,
  Atlas.Core.Undo.Providers.FileStore,
  Atlas.Core.Updates.Providers.HttpSource,
  Atlas.IDE.Completion.Editor,
  Atlas.IDE.Commands.Editor,
  Atlas.IDE.Undo.Changes,
  Atlas.IDE.Undo.Adapters.Target,
  Atlas.IDE.Foundation.Host,
  Atlas.IDE.CodeInsight.Composition.Sources;

/// <summary>Quellen der Vervollständigung: Server, XML-Doku und Snippets, mit Abbau und Schaltern.</summary>
function CompletionSources(const ASession: TAtlasSessionFunc; const ALog: TAtlasLogProc): TAtlasCompletionSources;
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
  Result.SnippetList :=
    function: TAtlasSnippetList
    begin
      Result := mSnippets.Snippets;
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
  Result.NewSignatureSource :=
    function(ASession: TAtlasSessionFunc): IAtlasSignatureSource
    begin
      Result := TAtlasServerSignatureProvider.Create(ASession);
    end;
  Result.NewCompletionSources :=
    function(const ASession: TAtlasSessionFunc; const ALog: TAtlasLogProc): TAtlasCompletionSources
    begin
      Result := CompletionSources(ASession, ALog);
    end;
  // Quellen des Managers in der Registry (#2935).
  Result.ProvideSources := ProvideEditorSources;
  // Klick auf die Marke „braucht kein Self“ (#686): dieselbe Auswahl wie Strg+.
  Result.OpenCodeActions :=
    procedure
    begin
      TAtlasIdeEditorCommands.CodeActions;
    end;
  // Enter auf einem nicht sichtbaren Mitglied der Vervollständigung (#2108): Sichtbarkeit anheben, Eigenschaft
  // anlegen.
  Result.OfferActions :=
    procedure(const AActions: TArray<TLspCodeAction>)
    begin
      TAtlasIdeEditorCommands.OfferActions(AActions);
    end;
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
