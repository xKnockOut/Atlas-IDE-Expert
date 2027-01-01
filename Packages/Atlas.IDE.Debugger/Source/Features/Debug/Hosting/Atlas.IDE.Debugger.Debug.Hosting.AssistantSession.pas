/// <summary>Debug-Sitzung der IDE für die Steuerung des Debuggers durch einen Assistenten.</summary>
/// <remarks>
/// Setzt IAtlasDebugAssistantSession um (#1874), die Ansagen des Assistenten nimmt
/// Atlas.IDE.Debugger.Debug.Adapters.AssistantControl an:
///   - StartProject: Projekt (sonst das aktive) aktiv machen, ist es nicht offen, zur Projektgruppe hinzu öffnen (der
///     MCP-Server hat vorher nach mcp.openProjects gefragt, #2895), Konfiguration und Plattform umstellen und „Start“
///     der IDE auslösen. Eigene Argumente oder ein Test gelten nur für diesen Lauf
///     (TAtlasDebugHost.RunTemporary); am Ende der Sitzung stellt der Hörer sie zurück. Die Haltepunkt-Prüfung
///     zeigt bei diesem Start keinen Dialog (TAtlasIdeBreakpointCheck.QuietLaunch).
///   - Schritte über TAtlasIdeDebugSession.RunMode, „Bis Zeile“ über TAtlasIdeRunTo (Zeilen dort 0-basiert).
///   - Haltepunkte nur in der Gruppe cAtlasDebugControlGroup; die Kennungen vergibt diese Klasse. Haltepunkte des
///     Benutzers fasst sie nie an.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.AssistantSession;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  ToolsAPI,
  Atlas.Plugin.DebugControl.Contract,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Contract.AssistantControl,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Hosting.Variables,
  Atlas.IDE.Debugger.Debug.Hosting.RunTo;

type
  /// <summary>Debug-Sitzung der IDE für die Steuerung durch einen Assistenten.</summary>
  TAtlasIdeDebugAssistantSession = class(TInterfacedObject, IAtlasDebugAssistantSession)
  private
    FDebug: TAtlasDebugContext;
    FBreakpointCheck: TAtlasIdeBreakpointCheck;
    FVariables: TAtlasIdeDebugVariables;
    FRunTo: TAtlasIdeRunTo;
  private type
    /// <summary>Stellt am Ende der Sitzung vorübergehende Startparameter zurück.</summary>
    TListener = class(TAtlasDebugListener)
    private
      FSession: TAtlasIdeDebugAssistantSession;
    public
      /// <summary>Meldet das Ende der Sitzung an ASession.</summary>
      constructor Create(ASession: TAtlasIdeDebugAssistantSession);
      procedure DebugEnded; override;
    end;
  private
    /// <summary>Projekt mit vorübergehenden Parametern dieses Laufs; '' ohne.</summary>
    FTemporary: string;
    FListener: IAtlasDebugListener;
    FBreakpoints: TDictionary<Integer, IOTABreakpoint>;
    FNextId: Integer;
    /// <summary>Beendet die vorübergehende Konfiguration des Starts, falls eine gesetzt ist.</summary>
    procedure EndTemporary;
    /// <summary>Stellt AProject auf Konfiguration und Plattform aus ALaunch und startet es im Debugger; False mit
    /// Grund AReason.</summary>
    function Run(const AProject: IOTAProject; const ALaunch: TAtlasDebugControlLaunch;
      const AParameters: TFunc<string, string>; out AReason: string): Boolean;
  public
    /// <summary>Meldet sich bei der Debug-Sitzung an.</summary>
    constructor Create(ADebug: TAtlasDebugContext; ABreakpointCheck: TAtlasIdeBreakpointCheck;
      AVariables: TAtlasIdeDebugVariables; ARunTo: TAtlasIdeRunTo);
    destructor Destroy; override;
    /// <inheritdoc/>
    function ProcessAlive: Boolean;
    /// <inheritdoc/>
    function StartProject(const ALaunch: TAtlasDebugControlLaunch; const AParameters: TFunc<string, string>;
      out AReason: string): TAtlasDebugAssistantStart;
    /// <inheritdoc/>
    procedure Terminate;
    /// <inheritdoc/>
    function Resume: Boolean;
    /// <inheritdoc/>
    function Step(AKind: TAtlasDebugControlStep): Boolean;
    /// <inheritdoc/>
    function RunToEnabled: Boolean;
    /// <inheritdoc/>
    function CodeLine(const AFileName: string; ALine: Integer): Boolean;
    /// <inheritdoc/>
    procedure RunToLine(const AFileName: string; ALine: Integer);
    /// <inheritdoc/>
    function HasBreakpoint(const AFileName: string; ALine: Integer): Boolean;
    /// <inheritdoc/>
    function Locals: TArray<string>;
    /// <inheritdoc/>
    function Threads: TArray<TAtlasDebugControlThread>;
    /// <inheritdoc/>
    function TakeProblems: TArray<TAtlasDebugAssistantProblem>;
    /// <inheritdoc/>
    function AddBreakpoint(const AFileName: string; ALine: Integer; const ACondition: string;
      APassCount: Integer): Integer;
    /// <inheritdoc/>
    function RemoveBreakpoint(AId: Integer): Boolean;
    /// <inheritdoc/>
    function RemoveAllBreakpoints: Integer;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointCheckView,
  Atlas.ToolsApi.Debugger.Services;

const
  cRunModes: array[TAtlasDebugControlStep] of TOTARunMode = (ormStmtStepInto, ormStmtStepOver, ormRunUntilReturn,
    ormRun);

{ TAtlasIdeDebugAssistantSession.TListener }

constructor TAtlasIdeDebugAssistantSession.TListener.Create(ASession: TAtlasIdeDebugAssistantSession);
begin
  inherited Create;
  FSession := ASession;
end;

procedure TAtlasIdeDebugAssistantSession.TListener.DebugEnded;
begin
  FSession.EndTemporary;
end;

{ TAtlasIdeDebugAssistantSession }

constructor TAtlasIdeDebugAssistantSession.Create(ADebug: TAtlasDebugContext;
  ABreakpointCheck: TAtlasIdeBreakpointCheck; AVariables: TAtlasIdeDebugVariables; ARunTo: TAtlasIdeRunTo);
begin
  FDebug := ADebug;
  FBreakpointCheck := ABreakpointCheck;
  FVariables := AVariables;
  FRunTo := ARunTo;
  inherited Create;
  FBreakpoints := TDictionary<Integer, IOTABreakpoint>.Create;
  FListener := TListener.Create(Self);
  FDebug.Session.AddListener(FListener);
end;

destructor TAtlasIdeDebugAssistantSession.Destroy;
begin
  FDebug.Session.RemoveListener(FListener);
  FListener := nil;
  FreeAndNil(FBreakpoints);
  inherited Destroy;
end;

procedure TAtlasIdeDebugAssistantSession.EndTemporary;
var
  mChanged: Boolean;
begin
  if FTemporary = '' then
  begin
    Exit;
  end;
  FDebug.Host.EndTemporary(FTemporary, mChanged);
  FTemporary := '';
end;

function TAtlasIdeDebugAssistantSession.ProcessAlive: Boolean;
begin
  Result := TAtlasIdeBreakpoints.CurrentProcess <> nil;
end;

function TAtlasIdeDebugAssistantSession.Run(const AProject: IOTAProject; const ALaunch: TAtlasDebugControlLaunch;
  const AParameters: TFunc<string, string>; out AReason: string): Boolean;
begin
  // Kein Dialog, der auf den Benutzer wartet: Die Funde der Haltepunkt-Prüfung gehen in die Antwort (#2895).
  FBreakpointCheck.QuietLaunch(AProject.FileName);
  // Bleibt nach dem Lauf eingestellt: Der Assistent debuggt, was er gewählt hat, auch beim nächsten Start.
  if (ALaunch.Configuration <> '') and not SameText(AProject.CurrentConfiguration, ALaunch.Configuration) then
  begin
    AProject.CurrentConfiguration := ALaunch.Configuration;
  end;
  if (ALaunch.Platform <> '') and not SameText(AProject.CurrentPlatform, ALaunch.Platform) then
  begin
    AProject.CurrentPlatform := ALaunch.Platform;
  end;
  if not Assigned(AParameters) then
  begin
    FDebug.Host.MakeActive(AProject);
    Result := FDebug.Host.Execute(True, AReason);
    Exit;
  end;
  Result := FDebug.Host.RunTemporary(AProject.FileName, AParameters, True, AReason);
  if Result then
  begin
    FTemporary := AProject.FileName;
  end;
end;

function TAtlasIdeDebugAssistantSession.StartProject(const ALaunch: TAtlasDebugControlLaunch;
  const AParameters: TFunc<string, string>; out AReason: string): TAtlasDebugAssistantStart;
var
  mProject: IOTAProject;
begin
  AReason := '';
  if ALaunch.Project = '' then
  begin
    mProject := FDebug.Host.ActiveProject();
  end
  else
  begin
    mProject := FDebug.Host.OpenProject(ALaunch.Project);
  end;
  if mProject = nil then
  begin
    Exit(TAtlasDebugAssistantStart.NoProject);
  end;
  Result := TAtlasDebugAssistantStart.Failed;
  try
    if Run(mProject, ALaunch, AParameters, AReason) then
    begin
      Result := TAtlasDebugAssistantStart.Started;
    end;
  finally
    if Result <> TAtlasDebugAssistantStart.Started then
    begin
      // Abbruch beim Bauen oder Starten: Der nächste Start des Benutzers prüft wieder mit Dialog.
      FBreakpointCheck.QuietLaunch('');
    end;
  end;
end;

procedure TAtlasIdeDebugAssistantSession.Terminate;
var
  mProcess: IOTAProcess;
begin
  mProcess := TAtlasIdeBreakpoints.CurrentProcess;
  if mProcess <> nil then
  begin
    mProcess.Terminate;
  end;
end;

function TAtlasIdeDebugAssistantSession.Resume: Boolean;
begin
  Result := FDebug.Session.Resume;
end;

function TAtlasIdeDebugAssistantSession.Step(AKind: TAtlasDebugControlStep): Boolean;
begin
  Result := FDebug.Session.RunMode(cRunModes[AKind]);
end;

function TAtlasIdeDebugAssistantSession.RunToEnabled: Boolean;
begin
  Result := FRunTo.Enabled;
end;

function TAtlasIdeDebugAssistantSession.CodeLine(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := FRunTo.CodeLine(AFileName, ALine - 1);
end;

procedure TAtlasIdeDebugAssistantSession.RunToLine(const AFileName: string; ALine: Integer);
begin
  FRunTo.RunToLine(AFileName, ALine - 1, False);
end;

function TAtlasIdeDebugAssistantSession.HasBreakpoint(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := TAtlasIdeBreakpoints.Find(AFileName, ALine - 1) <> nil;
end;

function TAtlasIdeDebugAssistantSession.Locals: TArray<string>;
begin
  Result := FVariables.Locals;
end;

function TAtlasIdeDebugAssistantSession.Threads: TArray<TAtlasDebugControlThread>;
var
  mProcess: IOTAProcess;
  mCurrent, mThread: IOTAThread;
  mIndex: Integer;
begin
  Result := nil;
  mProcess := TAtlasIdeBreakpoints.CurrentProcess;
  if mProcess = nil then
  begin
    Exit;
  end;
  mCurrent := mProcess.CurrentThread;
  SetLength(Result, mProcess.ThreadCount);
  for mIndex := 0 to High(Result) do
  begin
    mThread := mProcess.Threads[mIndex];
    Result[mIndex].Id := mThread.GetOSThreadID;
    Result[mIndex].Name := TAtlasIdeDebugSession.ThreadName(mThread);
    Result[mIndex].Current := (mCurrent <> nil) and (mCurrent.GetOSThreadID = mThread.GetOSThreadID);
  end;
end;

function TAtlasIdeDebugAssistantSession.TakeProblems: TArray<TAtlasDebugAssistantProblem>;
var
  mProblems: TAtlasBreakpointProblems;
  mIndex: Integer;
begin
  Result := nil;
  mProblems := FBreakpointCheck.TakeQuietProblems;
  SetLength(Result, Length(mProblems));
  for mIndex := 0 to High(mProblems) do
  begin
    Result[mIndex].Problem := mProblems[mIndex];
    Result[mIndex].Text := TAtlasBreakpointCheckDialog.ReasonText(mProblems[mIndex]);
  end;
end;

function TAtlasIdeDebugAssistantSession.AddBreakpoint(const AFileName: string; ALine: Integer;
  const ACondition: string; APassCount: Integer): Integer;
var
  mBreakpoint: IOTABreakpoint;
begin
  mBreakpoint := TAtlasIdeBreakpoints.Add(AFileName, ALine - 1, cAtlasDebugControlGroup);
  if mBreakpoint = nil then
  begin
    Exit(0);
  end;
  mBreakpoint.Expression := ACondition;
  mBreakpoint.PassCount := APassCount;
  Inc(FNextId);
  FBreakpoints.Add(FNextId, mBreakpoint);
  Result := FNextId;
end;

function TAtlasIdeDebugAssistantSession.RemoveBreakpoint(AId: Integer): Boolean;
var
  mList: TArray<IOTABreakpoint>;
begin
  Result := FBreakpoints.ContainsKey(AId);
  if not Result then
  begin
    Exit;
  end;
  mList := [FBreakpoints[AId]];
  FBreakpoints.Remove(AId);
  TAtlasIdeBreakpoints.RemoveAll(mList);
end;

function TAtlasIdeDebugAssistantSession.RemoveAllBreakpoints: Integer;
var
  mServices: IOTADebuggerServices;
  mList: TArray<IOTABreakpoint>;
  mIndex: Integer;
  mBreakpoint: IOTASourceBreakpoint;
begin
  // Auch Haltepunkte der Gruppe aus einer früheren Sitzung (etwa vor dem Neuladen des Moduls).
  mList := nil;
  mServices := TAtlasIdeDebugger.Services;
  if mServices <> nil then
  begin
    for mIndex := 0 to mServices.SourceBkptCount - 1 do
    begin
      mBreakpoint := mServices.SourceBkpts[mIndex];
      if (mBreakpoint <> nil) and SameText(mBreakpoint.GroupName, cAtlasDebugControlGroup) then
      begin
        mList := mList + [IOTABreakpoint(mBreakpoint)];
      end;
    end;
  end;
  FBreakpoints.Clear;
  Result := Length(mList);
  TAtlasIdeBreakpoints.RemoveAll(mList);
end;

end.
