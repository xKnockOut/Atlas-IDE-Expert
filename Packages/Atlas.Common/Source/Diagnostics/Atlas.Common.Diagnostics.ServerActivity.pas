/// <summary>Was der Server gerade tut (#1901): Art, Ziel, laufende Anfragen, Fortschritt und Zähler für seine
/// Statusdatei.</summary>
/// <remarks>
/// Was der Server gerade tut, für seine Statusdatei (#1901): Art, Befehl und Ziel des Prozesses, laufende Anfragen
/// mit Dauer (über TServerActivityObserver am Verteiler, Atlas.Common.JsonRpc.Providers.ServerActivityObserver),
/// Fortschritt eines Kommandozeilenlaufs, Zähler für Zeitüberschreitungen und Fehler, der Prozess, den der Profiler
/// gerade misst. Der LSP-Server meldet zusätzlich eine Funktion für seinen ausführlichen Status (SetDetails). Ein
/// Prozess hat genau eine Aktivität (Shared); TServerStatusHeartbeat liest sie alle paar Sekunden.
/// Alle Methoden sind threadsicher.</remarks>
unit Atlas.Common.Diagnostics.ServerActivity;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Classes,
  System.Generics.Collections,
  Atlas.Common.Diagnostics.StatusFile;

type
  /// <summary>Ausführlicher Status des LSP-Servers: Wurzeln der Arbeitsbereiche, Status (gehört dem Aufrufer, nil
  /// ohne) und Zustand (loading, ready, checking; '' = aus der Aktivität). Der MCP-Server meldet stattdessen seine
  /// Aufrufstatistik als JSON-Text (Mcp, #2611; '' ohne).</summary>
  TServerDetails = record
    Roots: TArray<string>;
    Status: TJSONObject;
    State: string;
    Mcp: string;
  end;

  TServerDetailsFunc = reference to function: TServerDetails;

  TServerActivity = class
  private type
    TRun = record
      Method: string;
      StartTicks: UInt64;
    end;
  private
    FLock: TObject;
    /// <summary>Eigene Sperre für SetDetails und Details: Das Abmelden wartet, bis eine laufende Abfrage fertig ist.
    /// </summary>
    FDetailsLock: TObject;
    FRuns: TDictionary<TThreadID, TRun>;
    FKind: string;
    FCommand: string;
    FTarget: string;
    FLogFile: string;
    FStarted: TDateTime;
    FDone: Integer;
    FTotal: Integer;
    FTimeouts: Integer;
    FErrors: Integer;
    FProfiledProcess: Cardinal;
    FEnabled: Boolean;
    FDetails: TServerDetailsFunc;
    /// <summary>Lesezugriff auf Enabled unter der Sperre.</summary>
    function GetEnabled: Boolean;
    /// <summary>Schreibzugriff auf Enabled unter der Sperre.</summary>
    procedure SetEnabled(AValue: Boolean);
    /// <summary>Die am längsten laufende Anfrage; nur unter FLock.</summary>
    procedure AddLongestRun(var AEntry: TServerStatusEntry; ANowTicks: UInt64);
  public
    /// <summary>Leere Aktivität, eingeschaltet, Startzeit jetzt.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Art (TServerStatusEntry.cKind*), Befehl und Ziel des Prozesses.</summary>
    procedure Describe(const AKind, ACommand, ATarget: string);
    /// <summary>Protokolldatei aus --log, damit AtlasMonitor sie öffnen kann.</summary>
    procedure SetLogFile(const AFileName: string);
    /// <summary>Eine Anfrage beginnt im aufrufenden Thread zum Zeitpunkt ATicks (TThread.GetTickCount64).</summary>
    procedure RequestStarted(const AMethod: string; ATicks: UInt64);
    /// <summary>Die Anfrage des aufrufenden Threads ist fertig; AFailed zählt sie als Fehler.</summary>
    procedure RequestFinished(AFailed: Boolean);
    /// <summary>Eine Anfrage hat das Zeitlimit überschritten.</summary>
    procedure CountTimeout;
    /// <summary>Fortschritt eines Laufs: ADone von ATotal (ATotal = 0: kein Fortschritt).</summary>
    procedure SetProgress(ADone, ATotal: Integer);
    /// <summary>Prozess, den der Profiler misst; 0, sobald kein Lauf mehr geht.</summary>
    procedure SetProfiledProcess(AProcessId: Cardinal);
    /// <summary>Meldet die Funktion für den ausführlichen Status an bzw. mit nil ab; das Abmelden wartet auf eine
    /// laufende Abfrage.</summary>
    procedure SetDetails(const ADetails: TServerDetailsFunc);
    /// <summary>Ausführlicher Status; Roots = [Ziel] und Status = nil ohne angemeldete Funktion. Fehler der Funktion
    /// geben ebenfalls nur das Ziel.</summary>
    function Details: TServerDetails;
    /// <summary>Stand für die Statusdatei zum Zeitpunkt ANowTicks, ohne pid, Version, Speicher und Details.</summary>
    function Snapshot(ANowTicks: UInt64): TServerStatusEntry;
    /// <summary>server.statusFile: False, wenn der Prozess keine Statusdatei schreiben soll.</summary>
    property Enabled: Boolean read GetEnabled write SetEnabled;
    /// <summary>Die Aktivität dieses Prozesses.</summary>
    class function Shared: TServerActivity; static;
  end;

implementation

uses
  Atlas.Text.Locked;

const
  /// <summary>Anfangsgröße der Tabelle laufender Anfragen: je Thread eine, gleichzeitig selten mehr als die Zahl
  /// der Arbeitsthreads. So wächst sie im üblichen Betrieb nie und belegt je Anfrage nichts.</summary>
  cRunsCapacity = 32;

var
  /// <summary>Die Aktivität des Prozesses; lebt von der Initialisierung bis zur Finalisierung der Unit.</summary>
  GShared: TServerActivity;

{ TServerActivity }

constructor TServerActivity.Create;
begin
  inherited Create;
  FLock := TAtlasSharedLock.New;
  FDetailsLock := TAtlasSharedLock.New;
  FRuns := TDictionary<TThreadID, TRun>.Create(cRunsCapacity);
  FStarted := Now;
  FEnabled := True;
end;

destructor TServerActivity.Destroy;
begin
  FRuns.Free;
  FDetailsLock.Free;
  FLock.Free;
  inherited;
end;

function TServerActivity.GetEnabled: Boolean;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := FEnabled;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TServerActivity.SetEnabled(AValue: Boolean);
begin
  System.TMonitor.Enter(FLock);
  try
    FEnabled := AValue;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TServerActivity.AddLongestRun(var AEntry: TServerStatusEntry; ANowTicks: UInt64);
var
  mPair: TPair<TThreadID, TRun>;
  mRun: TRun;
  mElapsed: Int64;
begin
  // Über die Paare statt über Values: Values legt eine Wertesammlung an, die das Wörterbuch bis zu seiner Freigabe
  // behält.
  for mPair in FRuns do
  begin
    mRun := mPair.Value;
    Inc(AEntry.Running);
    mElapsed := 0;
    if ANowTicks > mRun.StartTicks then
    begin
      mElapsed := Int64(ANowTicks - mRun.StartTicks);
    end;
    // Bei gleicher Dauer entscheidet der Name, damit das Ergebnis nicht von der Reihenfolge abhängt.
    if (AEntry.Running = 1) or (mElapsed > AEntry.RunningMs) or
      ((mElapsed = AEntry.RunningMs) and (CompareStr(mRun.Method, AEntry.RunningMethod) < 0)) then
    begin
      AEntry.RunningMs := mElapsed;
      AEntry.RunningMethod := mRun.Method;
    end;
  end;
end;

procedure TServerActivity.Describe(const AKind, ACommand, ATarget: string);
begin
  System.TMonitor.Enter(FLock);
  try
    FKind := AKind;
    FCommand := ACommand;
    FTarget := ATarget;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TServerActivity.SetLogFile(const AFileName: string);
begin
  System.TMonitor.Enter(FLock);
  try
    FLogFile := AFileName;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TServerActivity.RequestStarted(const AMethod: string; ATicks: UInt64);
var
  mRun: TRun;
begin
  mRun.Method := AMethod;
  mRun.StartTicks := ATicks;
  System.TMonitor.Enter(FLock);
  try
    FRuns.AddOrSetValue(TThread.CurrentThread.ThreadID, mRun);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TServerActivity.RequestFinished(AFailed: Boolean);
begin
  System.TMonitor.Enter(FLock);
  try
    FRuns.Remove(TThread.CurrentThread.ThreadID);
    if AFailed then
    begin
      Inc(FErrors);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TServerActivity.CountTimeout;
begin
  System.TMonitor.Enter(FLock);
  try
    Inc(FTimeouts);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TServerActivity.SetProgress(ADone, ATotal: Integer);
begin
  System.TMonitor.Enter(FLock);
  try
    FDone := ADone;
    FTotal := ATotal;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TServerActivity.SetProfiledProcess(AProcessId: Cardinal);
begin
  System.TMonitor.Enter(FLock);
  try
    FProfiledProcess := AProcessId;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TServerActivity.SetDetails(const ADetails: TServerDetailsFunc);
begin
  System.TMonitor.Enter(FDetailsLock);
  try
    FDetails := ADetails;
  finally
    System.TMonitor.Exit(FDetailsLock);
  end;
end;

function TServerActivity.Details: TServerDetails;
var
  mTarget: string;
begin
  Result := Default(TServerDetails);
  System.TMonitor.Enter(FDetailsLock);
  try
    if Assigned(FDetails) then
    try
      Result := FDetails();
    except
      // lsp-ignore: catch-all-without-raise -- Statusdatei nach Kräften; der Server arbeitet weiter
      on Exception do
        Result := Default(TServerDetails);
    end;
  finally
    System.TMonitor.Exit(FDetailsLock);
  end;
  if Result.Roots = nil then
  begin
    System.TMonitor.Enter(FLock);
    try
      mTarget := FTarget;
    finally
      System.TMonitor.Exit(FLock);
    end;
    if mTarget <> '' then
    begin
      Result.Roots := TArray<string>.Create(mTarget);
    end;
  end;
end;

function TServerActivity.Snapshot(ANowTicks: UInt64): TServerStatusEntry;
begin
  Result := Default(TServerStatusEntry);
  System.TMonitor.Enter(FLock);
  try
    Result.Kind := FKind;
    Result.Command := FCommand;
    Result.Target := FTarget;
    Result.LogFile := FLogFile;
    Result.Started := FStarted;
    Result.Done := FDone;
    Result.Total := FTotal;
    Result.Timeouts := FTimeouts;
    Result.Errors := FErrors;
    Result.ProfiledProcess := FProfiledProcess;
    AddLongestRun(Result, ANowTicks);
  finally
    System.TMonitor.Exit(FLock);
  end;
  Result.State := TServerStatusEntry.cStateReady;
  if (Result.Running > 0) or ((Result.Total > 0) and (Result.Done < Result.Total)) then
  begin
    Result.State := TServerStatusEntry.cStateWorking;
  end;
end;

class function TServerActivity.Shared: TServerActivity;
begin
  Result := GShared;
end;

initialization
  GShared := TServerActivity.Create;

finalization
  FreeAndNil(GShared);

end.
