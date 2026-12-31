/// <summary>Startverbünde: Port und Hauptfenster eines Prozesses im Hintergrund prüfen.</summary>
/// <remarks>
/// Startverbünde (#867): Ein Hintergrundthread prüft alle cIntervalMs, ob localhost:Port Verbindungen annimmt bzw. ob
/// der Prozess ein sichtbares Hauptfenster hat (Atlas.IDE.Debugger.Debug.Internals.LaunchPrograms). Die Ergebnisse
/// liest der Hauptthread aus PortOpen und WindowFound (nur gesetzt, nie zurück). Die Freigabe wartet auf das Ende des
/// Threads; der Besitzer gibt die Probe frei, bevor das Modul geht.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.LaunchProbe;

interface

uses
  System.Classes,
  System.SyncObjs,
  Atlas.IDE.Debugger.Debug.Contract.Launch;

type
  /// <summary>Probe mit eigenem Hintergrundthread.</summary>
  TAtlasLaunchProbe = class(TInterfacedObject, IAtlasLaunchProbe)
  public const
    cIntervalMs = 250;
    cConnectMs = 200;
  private type
    TWatcher = class(TThread)
    private
      FPort: Integer;
      FPid: Cardinal;
      FWake: TEvent;
      FPortOpen: Integer;
      FWindowFound: Integer;
    protected
      /// <summary>Prüft im Takt, bis das Ende verlangt wird.</summary>
      procedure Execute; override;
      /// <summary>Weckt den Thread aus der Pause, damit er gleich endet.</summary>
      procedure TerminatedSet; override;
    public
      /// <summary>Prüft APort (0 = nicht) und das Hauptfenster von APid (0 = nicht) und startet gleich.</summary>
      constructor Create(APort: Integer; APid: Cardinal);
      /// <summary>Wartet auf das Ende des Threads.</summary>
      destructor Destroy; override;
    end;
  private
    FWatcher: TWatcher;
  public
    /// <summary>Prüft APort (0 = nicht) und das Hauptfenster von APid (0 = nicht).</summary>
    constructor Create(APort: Integer; APid: Cardinal);
    /// <summary>Beendet den Hintergrundthread und wartet auf ihn.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function PortOpen: Boolean;
    /// <inheritdoc/>
    function WindowFound: Boolean;
    /// <inheritdoc/>
    procedure SetPid(APid: Cardinal);
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.LaunchPrograms,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasLaunchProbe.TWatcher }

constructor TAtlasLaunchProbe.TWatcher.Create(APort: Integer; APid: Cardinal);
begin
  FPort := APort;
  FPid := APid;
  FWake := TEvent.Create(nil, True, False, '');
  inherited Create(False);
end;

destructor TAtlasLaunchProbe.TWatcher.Destroy;
begin
  Terminate;
  inherited Destroy;
  FWake.Free;
end;

procedure TAtlasLaunchProbe.TWatcher.Execute;
var
  mPid: Cardinal;
begin
  // Ein Fehler der Probe wird protokolliert; die Probe meldet danach nichts mehr (Zeitüberschreitung des Starts).
  try
    while not Terminated do
    begin
      if (FPort > 0) and (FPortOpen = 0) and TAtlasLaunchPrograms.PortAccepts(FPort, TAtlasLaunchProbe.cConnectMs) then
      begin
        TInterlocked.Exchange(FPortOpen, 1);
      end;
      mPid := Cardinal(TInterlocked.CompareExchange(Integer(FPid), 0, 0));
      if (mPid <> 0) and (FWindowFound = 0) and TAtlasLaunchPrograms.HasMainWindow(mPid) then
      begin
        TInterlocked.Exchange(FWindowFound, 1);
      end;
      if FWake.WaitFor(TAtlasLaunchProbe.cIntervalMs) = wrSignaled then
      begin
        Exit;
      end;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

procedure TAtlasLaunchProbe.TWatcher.TerminatedSet;
begin
  inherited;
  FWake.SetEvent;
end;

{ TAtlasLaunchProbe }

constructor TAtlasLaunchProbe.Create(APort: Integer; APid: Cardinal);
begin
  inherited Create;
  FWatcher := TWatcher.Create(APort, APid);
end;

destructor TAtlasLaunchProbe.Destroy;
begin
  FWatcher.Free;
  inherited Destroy;
end;

function TAtlasLaunchProbe.PortOpen: Boolean;
begin
  Result := TInterlocked.CompareExchange(FWatcher.FPortOpen, 0, 0) <> 0;
end;

function TAtlasLaunchProbe.WindowFound: Boolean;
begin
  Result := TInterlocked.CompareExchange(FWatcher.FWindowFound, 0, 0) <> 0;
end;

procedure TAtlasLaunchProbe.SetPid(APid: Cardinal);
begin
  TInterlocked.Exchange(Integer(FWatcher.FPid), Integer(APid));
end;

end.
