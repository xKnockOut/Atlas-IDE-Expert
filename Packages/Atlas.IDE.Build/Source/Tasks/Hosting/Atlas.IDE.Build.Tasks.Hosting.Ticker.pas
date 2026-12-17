/// <summary>Takt der Projektaufgaben: ein Zeitgeber im Hauptthread.</summary>
/// <remarks>
/// Takt der Projektaufgaben (#900): ein Zeitgeber im Hauptthread. Alle 2 s fragt er den Läufer
/// (Atlas.IDE.Build.Tasks.Runner.Tick), ob sich Projekt oder Dateien geändert haben (OnRefresh); alle 500 ms, ob
/// vorgemerkte Aufgaben nach dem Speichern fällig sind (OnSave, #2299: das Entprellen dauert 2 s). Die Shell legt ihn
/// mit dem Läufer an und gibt ihn vor ihm frei. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Tasks.Hosting.Ticker;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls;

type
  TAtlasIdeTaskTicker = class
  public const
    /// <summary>Grundtakt: OnSave kommt alle cTickMs.</summary>
    cTickMs = 500;
    /// <summary>OnRefresh kommt bei jedem cRefreshTicks-ten Takt, also alle 2 s.</summary>
    cRefreshTicks = 4;
  private
    FTimer: TTimer;
    FOnRefresh: TProc;
    FOnSave: TProc;
    FTicks: Integer;
    /// <summary>Takt: fragt jedes Mal nach fälligen Aufgaben nach dem Speichern und seltener nach Änderungen.</summary>
    procedure TimerTick(Sender: TObject);
  public
    /// <summary>Startet den Zeitgeber mit AOnRefresh (Projekt und Dateien) und AOnSave (Aufgaben nach dem
    /// Speichern).</summary>
    constructor Create(const AOnRefresh, AOnSave: TProc);
    destructor Destroy; override;
  end;

implementation

{ TAtlasIdeTaskTicker }

constructor TAtlasIdeTaskTicker.Create(const AOnRefresh, AOnSave: TProc);
begin
  inherited Create;
  FOnRefresh := AOnRefresh;
  FOnSave := AOnSave;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
end;

destructor TAtlasIdeTaskTicker.Destroy;
begin
  FreeAndNil(FTimer);
  FOnRefresh := nil;
  FOnSave := nil;
  inherited Destroy;
end;

procedure TAtlasIdeTaskTicker.TimerTick(Sender: TObject);
var
  mOnSave, mOnRefresh: TProc;
begin
  Inc(FTicks);
  mOnSave := FOnSave;
  mOnRefresh := FOnRefresh;
  if Assigned(mOnSave) then
  begin
    mOnSave();
  end;
  if (FTicks mod cRefreshTicks = 0) and Assigned(mOnRefresh) then
  begin
    mOnRefresh();
  end;
end;

end.
