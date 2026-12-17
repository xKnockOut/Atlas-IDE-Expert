/// <summary>Beobachtet offene Konsolen von „Anmelden …“ mit einem Zeitgeber im Hauptthread und meldet ihr
/// Ende.</summary>
/// <remarks>
/// Offene Konsolen von „Anmelden …“ (#1287): Ein Zeitgeber im Hauptthread fragt alle 500 ms, ob der Prozess endete,
/// und ruft dann den Rückruf (kein wartender Thread). Die Shell setzt Add als Beobachter bei
/// TAtlasIdeVcsCore ein und gibt den Beobachter beim Stoppen frei; offene Konsolen bleiben dann offen.</remarks>
unit Atlas.IDE.VersionControl.Repository.Hosting.LoginWatch;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Vcl.ExtCtrls;

type
  TAtlasVcsLoginWatch = class
  private const
    cIntervalMs = 500;
  private
    FTimer: TTimer;
    FProcesses: TList<THandle>;
    FClosed: TList<TProc>;
    /// <summary>Alle 500 ms: schließt die Handles beendeter Prozesse, ruft ihre Rückrufe und hält den Zeitgeber nur mit
    /// offenen Prozessen an.</summary>
    procedure Tick(Sender: TObject);
  public
    /// <summary>Beobachter ohne Prozesse; der Zeitgeber läuft erst mit Add.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Beobachtet AProcess (das Handle gehört danach dem Beobachter); AClosed im Hauptthread, sobald der
    /// Prozess endet.</summary>
    procedure Add(AProcess: THandle; const AClosed: TProc);
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasVcsLoginWatch }

constructor TAtlasVcsLoginWatch.Create;
begin
  inherited Create;
  FProcesses := TList<THandle>.Create;
  FClosed := TList<TProc>.Create;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cIntervalMs;
  FTimer.OnTimer := Tick;
end;

destructor TAtlasVcsLoginWatch.Destroy;
var
  mProcess: THandle;
begin
  FTimer.Free;
  // Beim Entladen bleiben die Konsolen offen; nur die Handles schließen, ohne Rückruf.
  for mProcess in FProcesses do
  begin
    CloseHandle(mProcess);
  end;
  FProcesses.Free;
  FClosed.Free;
  inherited Destroy;
end;

procedure TAtlasVcsLoginWatch.Tick(Sender: TObject);
var
  mIndex: Integer;
  mClosed: TProc;
begin
  for mIndex := FProcesses.Count - 1 downto 0 do
  begin
    if WaitForSingleObject(FProcesses[mIndex], 0) = WAIT_OBJECT_0 then
    begin
      CloseHandle(FProcesses[mIndex]);
      mClosed := FClosed[mIndex];
      FProcesses.Delete(mIndex);
      FClosed.Delete(mIndex);
      if Assigned(mClosed) then
      begin
        TAtlasGuard.Run(TAtlasFeature.Settings, mClosed);
      end;
    end;
  end;
  FTimer.Enabled := FProcesses.Count > 0;
end;

procedure TAtlasVcsLoginWatch.Add(AProcess: THandle; const AClosed: TProc);
begin
  FProcesses.Add(AProcess);
  FClosed.Add(AClosed);
  FTimer.Enabled := True;
end;

end.
