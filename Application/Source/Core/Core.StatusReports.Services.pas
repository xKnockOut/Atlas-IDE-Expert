/// <summary>Dienste, die Status, Fehlerbericht und Diagnosepaket von der Komposition bekommen.</summary>
/// <remarks>
/// Host-Rolle Core: Dienste, die Status, Fehlerbericht und Diagnosepaket (Core.StatusReports) von der
/// Komposition bekommen. Eigene Unit, damit die Verdrahtung die Dienste füllen kann, ohne den Statusbericht
/// selbst zu kennen.</remarks>
unit Core.StatusReports.Services;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Scheduler,
  Atlas.Common.JsonRpc.Statistics,
  Atlas.Common.Diagnostics.Anonymizer,
  Atlas.Common.JsonRpc.ServerStatus,
  Core.Workspace,
  Core.Workspace.Visits;

type
  TCoreStatusTextFunc = reference to function: string;
  TCoreStatusSelectedFunc = reference to function(AWorkspace: TCoreWorkspace): Boolean;
  TCoreStatusRecentLogFunc = reference to function: TArray<string>;
  /// <summary>Mitgeschnittene Nachrichten der letzten AMinutes; False ohne Mitschnitt.</summary>
  TCoreStatusTraceLinesFunc = reference to function(AMinutes: Integer; out ALines: TArray<string>): Boolean;
  TCoreStatusAnonymizerFunc = reference to function: ILogAnonymizer;
  TCoreStatusCompilerProc = reference to procedure(var AStatus: TServerStatus);
  TCoreStatusCheckProc = reference to procedure(var AStatus: TServerStatus);
  TCoreStatusIndexQueueFunc = reference to function: TIndexSchedulerQueue;
  /// <summary>Stand des Namensindex der Bibliothek (#4020).</summary>
  TCoreStatusLibraryNamesFunc = reference to function: TLibraryNameStage;

  /// <summary>Was Status, Fehlerbericht und Diagnosepaket von der Komposition brauchen.</summary>
  TCoreStatusServices = record
    Logger: ILogger;
    Index: ISymbolIndex;
    Documents: IDocumentStore;
    /// <summary>Vorgabe-Kodierungen für nicht geöffnete Dateien; nil = UTF-8.</summary>
    Encodings: IFileEncodings;
    Statistics: IJsonRpcStatistics;
    /// <summary>Ruft AVisit mit allen Arbeitsbereichen unter deren Sperre auf.</summary>
    VisitWorkspaces: TCoreVisitWorkspacesProc;
    /// <summary>Einstellungen des Editors (Text der Schichtung).</summary>
    EditorSettings: TCoreStatusTextFunc;
    /// <summary>Aktives Projekt der IDE.</summary>
    ActiveProject: TCoreStatusTextFunc;
    IsSelectedProject: TCoreStatusSelectedFunc;
    /// <summary>Letzte Logzeilen; leer ohne Protokoll im Speicher.</summary>
    RecentLog: TCoreStatusRecentLogFunc;
    /// <summary>Mitschnitt der Nachrichten für das Diagnosepaket.</summary>
    TraceLines: TCoreStatusTraceLinesFunc;
    /// <summary>Anonymisierung von Namen; nil ohne.</summary>
    Anonymizer: TCoreStatusAnonymizerFunc;
    CompilerStatus: TCoreStatusCompilerProc;
    /// <summary>Profil des Prüflaufs und dessen Warteschlange (Queue.Check…, OldestWaitMs) in AStatus.</summary>
    CheckStatus: TCoreStatusCheckProc;
    IndexQueue: TCoreStatusIndexQueueFunc;
    /// <summary>Stand des Namensindex der Bibliothek (#4020) im Projekt, das ohne Datei gilt; nil = ohne Angabe.
    /// </summary>
    LibraryNames: TCoreStatusLibraryNamesFunc;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
  end;

implementation

end.
