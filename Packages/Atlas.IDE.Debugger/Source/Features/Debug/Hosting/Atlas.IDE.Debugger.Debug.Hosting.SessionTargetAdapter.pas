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
  Atlas.IDE.Debugger.Debug.Contract;

type
  TAtlasIdeDebugTarget = class(TInterfacedObject, IAtlasDebugTarget)
  public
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
    Result := TAtlasIdeDebugSession.PhaseState(mCurrent.ProcessState);
  end;
end;

function TAtlasIdeDebugTarget.HasStoppedThread: Boolean;
begin
  Result := TAtlasIdeDebugSession.StoppedThread <> nil;
end;

procedure TAtlasIdeDebugTarget.RequestTick;
begin
  TAtlasIdeDebugSession.RequestTick;
end;

procedure TAtlasIdeDebugTarget.Run(const AProc: TProc);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, AProc);
end;

end.
