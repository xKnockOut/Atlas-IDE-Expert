/// <summary>Eine gemeinsame Stelle für Start und Ende der Prozesse im Debugger der IDE, statt eines Notifiers je Modul
/// (#2300).</summary>
/// <remarks>
/// Anfang und Ende der Prozesse im Debugger der IDE (IOTADebuggerNotifier.ProcessCreated und ProcessDestroyed), eine
/// Stelle statt eines eigenen Notifiers je Modul (#2300: Aufgabe nach dem Ende des Programms). Die Zuhörer bekommen die
/// Prozesskennung; sie laufen im Hauptthread der IDE, mitten in der Meldung des Debuggers: Wer mehr tut als etwas
/// vormerken, reiht es ein. Ein Fehler eines Zuhörers erreicht die IDE nie. Beim Freigeben meldet sich der Notifier
/// ab und löst die Zuhörer, danach erreicht ihn nichts mehr (Modulregel 3). Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Debugger.ProcessEvents;

interface

uses
  ToolsAPI;

type
  /// <summary>Ein Prozess im Debugger ist entstanden bzw. beendet; APid ist seine Kennung.</summary>
  TAtlasDebugProcessEvent = reference to procedure(APid: Cardinal);

  TAtlasIdeDebugProcessEvents = class
  private type
    TNotifier = class(TNotifierObject, IOTADebuggerNotifier)
    private
      FOwner: TAtlasIdeDebugProcessEvents;
    public
      /// <summary>Notifier für AOwner; der Besitzer löst die Verbindung beim Freigeben (FOwner nil).</summary>
      constructor Create(AOwner: TAtlasIdeDebugProcessEvents);
      { IOTADebuggerNotifier }
      /// <summary>Gibt den neuen Prozess an OnCreated des Besitzers weiter; nichts nach dem Lösen.</summary>
      procedure ProcessCreated(const Process: IOTAProcess);
      /// <summary>Gibt den beendeten Prozess an OnDestroyed des Besitzers weiter; nichts nach dem Lösen.</summary>
      procedure ProcessDestroyed(const Process: IOTAProcess);
      /// <summary>Leer: Haltepunkte gehen diese Stelle nichts an.</summary>
      procedure BreakpointAdded(const Breakpoint: IOTABreakpoint);
      /// <summary>Leer: Haltepunkte gehen diese Stelle nichts an.</summary>
      procedure BreakpointDeleted(const Breakpoint: IOTABreakpoint);
    end;
  private
    FOnCreated: TAtlasDebugProcessEvent;
    FOnDestroyed: TAtlasDebugProcessEvent;
    FNotifier: TNotifier;
    /// <summary>Hält den Notifier am Leben, solange dieser Besitzer ihn braucht
    /// (FNotifier zählt keine Verweise).</summary>
    FHold: IOTADebuggerNotifier;
    FIndex: Integer;
    /// <summary>Ruft AEvent mit der Kennung von AProcess auf; nichts ohne Zuhörer oder Prozess. Ein Fehler des Zuhörers
    /// landet mit AWhat im Protokoll und erreicht die IDE nie.</summary>
    procedure Report(const AEvent: TAtlasDebugProcessEvent; const AProcess: IOTAProcess; const AWhat: string);
  public
    /// <summary>Meldet den Notifier beim Debugger an; ohne Debugger-Dienst kommt nie ein Ereignis. Beide Zuhörer
    /// dürfen nil sein.</summary>
    constructor Create(const AOnCreated, AOnDestroyed: TAtlasDebugProcessEvent);
    destructor Destroy; override;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Debugger.Services;

{ TAtlasIdeDebugProcessEvents.TNotifier }

constructor TAtlasIdeDebugProcessEvents.TNotifier.Create(AOwner: TAtlasIdeDebugProcessEvents);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugProcessEvents.TNotifier.ProcessCreated(const Process: IOTAProcess);
begin
  if FOwner <> nil then
  begin
    FOwner.Report(FOwner.FOnCreated, Process, 'ProcessCreated');
  end;
end;

procedure TAtlasIdeDebugProcessEvents.TNotifier.ProcessDestroyed(const Process: IOTAProcess);
begin
  if FOwner <> nil then
  begin
    FOwner.Report(FOwner.FOnDestroyed, Process, 'ProcessDestroyed');
  end;
end;

procedure TAtlasIdeDebugProcessEvents.TNotifier.BreakpointAdded(const Breakpoint: IOTABreakpoint);
begin
  // Haltepunkte gehen diese Stelle nichts an.
end;

procedure TAtlasIdeDebugProcessEvents.TNotifier.BreakpointDeleted(const Breakpoint: IOTABreakpoint);
begin
  // Haltepunkte gehen diese Stelle nichts an.
end;

{ TAtlasIdeDebugProcessEvents }

constructor TAtlasIdeDebugProcessEvents.Create(const AOnCreated, AOnDestroyed: TAtlasDebugProcessEvent);
var
  mServices: IOTADebuggerServices;
begin
  inherited Create;
  FOnCreated := AOnCreated;
  FOnDestroyed := AOnDestroyed;
  FIndex := -1;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  FNotifier := TNotifier.Create(Self);
  FHold := FNotifier;
  FIndex := mServices.AddNotifier(FHold);
end;

destructor TAtlasIdeDebugProcessEvents.Destroy;
var
  mServices: IOTADebuggerServices;
begin
  FOnCreated := nil;
  FOnDestroyed := nil;
  if FNotifier <> nil then
  begin
    FNotifier.FOwner := nil;
  end;
  if FIndex >= 0 then
  begin
    mServices := TAtlasIdeDebugger.Services;
    if mServices <> nil then
    begin
      mServices.RemoveNotifier(FIndex);
    end;
    FIndex := -1;
  end;
  FHold := nil;
  FNotifier := nil;
  inherited Destroy;
end;

procedure TAtlasIdeDebugProcessEvents.Report(const AEvent: TAtlasDebugProcessEvent; const AProcess: IOTAProcess;
  const AWhat: string);
begin
  if not Assigned(AEvent) or (AProcess = nil) then
  begin
    Exit;
  end;
  try
    AEvent(Cardinal(AProcess.ProcessId));
  except
    on E: Exception do
      TAtlasGuard.Log(Format('Debugger %s: listener failed: %s', [AWhat, E.ClassName]));
  end;
end;

end.
