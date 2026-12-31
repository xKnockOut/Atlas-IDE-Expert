/// <summary>Dienste, die Status, Fehlerbericht und Diagnosepaket von der Komposition bekommen.</summary>
/// <remarks>
/// Internals-Rolle Shell: Dienste, die Status, Fehlerbericht und Diagnosepaket (Shell.Composition.Status) von der
/// Komposition bekommen. Eigene Unit, damit die Verdrahtung die Dienste füllen kann, ohne den Statusbericht
/// selbst zu kennen.</remarks>
unit Shell.Composition.Status.Contract;

interface

uses
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.RecentSink,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Scheduler,
  Atlas.Common.JsonRpc.Statistics,
  Atlas.Common.JsonRpc.Providers.TracingTransport,
  Atlas.Common.Diagnostics.Anonymizer,
  Atlas.Common.JsonRpc.ServerStatus,
  Core.Workspace,
  Shell.Composition.Contract,
  Lsp.Contract.Diagnostics;

type
  TShellStatusTextFunc = reference to function: string;
  TShellStatusSelectedFunc = reference to function(AWorkspace: TCoreWorkspace): Boolean;
  TShellStatusRecentLogFunc = reference to function: IRecentLogLines;
  TShellStatusTracingFunc = reference to function: TJsonRpcTracingTransport;
  TShellStatusAnonymizerFunc = reference to function: ILogAnonymizer;
  TShellStatusCompilerProc = reference to procedure(var AStatus: TServerStatus);
  TShellStatusCheckProc = reference to procedure(var AStatus: TServerStatus; out AQueue: TWorkspaceCheckQueue);
  TShellStatusIndexQueueFunc = reference to function: TIndexSchedulerQueue;
  /// <summary>Stand des Namensindex der Bibliothek (#4020).</summary>
  TShellStatusLibraryNamesFunc = reference to function: TLibraryNameStage;

  /// <summary>Was Status, Fehlerbericht und Diagnosepaket von der Komposition brauchen.</summary>
  TShellStatusServices = record
    Logger: ILogger;
    Index: ISymbolIndex;
    Documents: IDocumentStore;
    Statistics: IJsonRpcStatistics;
    /// <summary>Ruft AVisit mit allen Arbeitsbereichen unter deren Sperre auf.</summary>
    VisitWorkspaces: TShellVisitWorkspacesProc;
    /// <summary>Einstellungen des Editors (Text der Schichtung).</summary>
    EditorSettings: TShellStatusTextFunc;
    /// <summary>Aktives Projekt der IDE.</summary>
    ActiveProject: TShellStatusTextFunc;
    IsSelectedProject: TShellStatusSelectedFunc;
    /// <summary>Letzte Logzeilen; nil ohne Protokoll im Speicher.</summary>
    RecentLog: TShellStatusRecentLogFunc;
    /// <summary>Mitschnitt der Nachrichten; nil ohne.</summary>
    Tracing: TShellStatusTracingFunc;
    /// <summary>Anonymisierung von Namen; nil ohne.</summary>
    Anonymizer: TShellStatusAnonymizerFunc;
    CompilerStatus: TShellStatusCompilerProc;
    /// <summary>Profil des Prüflaufs in AStatus und dessen Warteschlange.</summary>
    CheckStatus: TShellStatusCheckProc;
    IndexQueue: TShellStatusIndexQueueFunc;
    /// <summary>Stand des Namensindex der Bibliothek (#4020) im Projekt, das ohne Datei gilt; nil = ohne Angabe.
    /// </summary>
    LibraryNames: TShellStatusLibraryNamesFunc;
  end;

implementation

end.
