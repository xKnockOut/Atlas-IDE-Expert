/// <summary>Gemeinsame Grundlage aller Teile des Debuggers: Dienste, Debug-Sitzung, Quelltexte und
/// Auswertung.</summary>
/// <remarks>
/// Ein Objekt je angemeldetem Modul. Die Shell legt es an, alle Teile des Hostings bekommen es im Konstruktor und geben
/// es nicht frei. Die gemeinsamen Objekte gehören dem Kontext und leben so lange wie er.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Context;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.Host,
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  Atlas.IDE.Debugger.Debug.Hosting.Services,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Sources,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.CurrentProject,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluator,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadEvaluator,
  Atlas.IDE.Debugger.Debug.Hosting.Trace,
  Atlas.IDE.Debugger.Debug.Hosting.Threads,
  Atlas.IDE.Debugger.Debug.Hosting.UnavailableFixes;

type
  /// <summary>Dienste und gemeinsame Objekte des Debuggers.</summary>
  TAtlasDebugContext = class(TAtlasDebugServices)
  private
    FSession: TAtlasIdeDebugSession;
    FSources: TAtlasIdeDebugSources;
    FBreakpoints: TAtlasIdeBreakpoints;
    FCurrentProject: TAtlasIdeDebugCurrentProject;
    FEvaluator: TAtlasIdeDebugEvaluator;
    FThreadEvaluator: TAtlasIdeInternalEvaluator;
    FTrace: TAtlasIdeDebugTrace;
    FThreads: TAtlasIdeDebugThreads;
    FUnavailableFixes: TAtlasIdeDebugUnavailableFixes;
  public
    /// <summary>Legt die gemeinsamen Objekte zu den Diensten AHost und ALogic an.</summary>
    constructor Create(const AHost: TAtlasDebugHost; const ALogic: TAtlasDebugLogicSet);
    destructor Destroy; override;
    /// <summary>Debug-Sitzung der IDE.</summary>
    property Session: TAtlasIdeDebugSession read FSession;
    /// <summary>Quelltexte zu Dateien und Aufrufen des Programms.</summary>
    property Sources: TAtlasIdeDebugSources read FSources;
    /// <summary>Haltepunkte der IDE.</summary>
    property Breakpoints: TAtlasIdeBreakpoints read FBreakpoints;
    /// <summary>Projekt der laufenden Sitzung.</summary>
    property CurrentProject: TAtlasIdeDebugCurrentProject read FCurrentProject;
    /// <summary>Auswertung ganzer Ausdrücke am Halt.</summary>
    property Evaluator: TAtlasIdeDebugEvaluator read FEvaluator;
    /// <summary>Auswertung für Ausdrücke, die Atlas selbst stellt.</summary>
    property ThreadEvaluator: TAtlasIdeInternalEvaluator read FThreadEvaluator;
    /// <summary>Taste F7 der IDE für Atlas.</summary>
    property Trace: TAtlasIdeDebugTrace read FTrace;
    /// <summary>Threads des angehaltenen Programms.</summary>
    property Threads: TAtlasIdeDebugThreads read FThreads;
    /// <summary>Abhilfen für nicht lesbare Werte.</summary>
    property UnavailableFixes: TAtlasIdeDebugUnavailableFixes read FUnavailableFixes;
  end;

implementation

{ TAtlasDebugContext }

constructor TAtlasDebugContext.Create(const AHost: TAtlasDebugHost; const ALogic: TAtlasDebugLogicSet);
begin
  inherited Create(AHost, ALogic);
  FSession := TAtlasIdeDebugSession.Create(Self);
  FSources := TAtlasIdeDebugSources.Create(Self, FSession);
  FBreakpoints := TAtlasIdeBreakpoints.Create;
  FCurrentProject := TAtlasIdeDebugCurrentProject.Create(FSession);
  FEvaluator := TAtlasIdeDebugEvaluator.Create;
  FThreadEvaluator := TAtlasIdeInternalEvaluator.Create(FSession);
  FTrace := TAtlasIdeDebugTrace.Create(FSession);
  FThreads := TAtlasIdeDebugThreads.Create(FSources);
  FUnavailableFixes := TAtlasIdeDebugUnavailableFixes.Create(Self);
end;

destructor TAtlasDebugContext.Destroy;
begin
  FUnavailableFixes.Free;
  FThreads.Free;
  FTrace.Free;
  FThreadEvaluator.Free;
  FEvaluator.Free;
  FCurrentProject.Free;
  FBreakpoints.Free;
  FSources.Free;
  FSession.Free;
  inherited Destroy;
end;

end.
