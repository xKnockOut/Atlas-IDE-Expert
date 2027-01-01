/// <summary>Der Debugger der IDE für die Phasen der Debug-Sitzung (IAtlasDebugTarget).</summary>
/// <remarks>
/// Der Debugger der IDE für die Phasen der Debug-Sitzung (IAtlasDebugTarget aus
/// Atlas.IDE.Debugger.Debug.Contract): Prozesse und Zustand über IOTADebuggerServices,
/// der Tick über den Zeitgeber der Sitzung, Zuhörer und Filter unter der
/// Sicherung (Feature Debugger, #493). Erzeugt nur die Komposition des Moduls,
/// die das Ziel mit TAtlasIdeDebugSession.UseAdapters setzt. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.SessionTargetAdapter;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugTarget = class(TInterfacedObject, IAtlasDebugTarget)
  private
    FDebug: TAtlasDebugContext;
  public
    /// <summary>Merkt sich die übergebenen Teile; sie gehören der Composition.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <inheritdoc/>
    function ProcessCount: Integer;
    /// <inheritdoc/>
    function CurrentState: TAtlasDebugProcessState;
    /// <inheritdoc/>
    function HasStoppedThread: Boolean;
    /// <inheritdoc/>
    procedure RequestTick;
    /// <inheritdoc/>
    procedure Run(const AProc: TProc);
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.IDE.Debugger.Debug.Hosting.Session;

{ TAtlasIdeDebugTarget }

constructor TAtlasIdeDebugTarget.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

function TAtlasIdeDebugTarget.ProcessCount: Integer;
var
  mServices: IOTADebuggerServices;
begin
  Result := 0;
  mServices := TAtlasIdeDebugger.Services;
  if mServices <> nil then
  begin
    Result := mServices.ProcessCount;
  end;
end;

function TAtlasIdeDebugTarget.CurrentState: TAtlasDebugProcessState;
var
  mCurrent: IOTAProcess;
begin
  Result := TAtlasDebugProcessState.Other;
  mCurrent := TAtlasIdeDebugSession.Process;
  if mCurrent <> nil then
  begin
    Result := DebugPhaseState(mCurrent.ProcessState);
  end;
end;

function TAtlasIdeDebugTarget.HasStoppedThread: Boolean;
begin
  Result := TAtlasIdeDebugSession.StoppedThread <> nil;
end;

procedure TAtlasIdeDebugTarget.RequestTick;
begin
  FDebug.Session.RequestTick;
end;

procedure TAtlasIdeDebugTarget.Run(const AProc: TProc);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, AProc);
end;

end.
