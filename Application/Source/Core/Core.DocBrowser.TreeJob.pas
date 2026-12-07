unit Core.DocBrowser.TreeJob;

// Host-Rolle Core: Baum des Doku-Fensters (atlas/docTree, #2430) im Hintergrund. Die Abdeckung je Unit liest und
// parst jede Datei des Projekts (Doku am Rumpf); in einer Projektgruppe mit Tausenden Units dauert das länger als
// das Zeitlimit einer Anfrage (requestTimeoutMs). Wie bei den Hotspots antwortet die Anfrage deshalb sofort:
// - Fresh: Ergebnis zum Schlüssel (Index-Generation, Einstellungen, Dateien) ist da.
// - Stale: Es gibt nur ein älteres Ergebnis; es kommt mit, die neue Rechnung läuft.
// - Pending: Noch kein Ergebnis; die Rechnung läuft.
// Es rechnet höchstens ein Arbeiter; ein Fehler kommt einmal als Ausnahme. Beim Freigeben bricht die laufende
// Rechnung ab (ACancelled) und der Arbeiter wird abgewartet.

interface

uses
  System.SysUtils,
  System.Classes;

type
{$SCOPEDENUMS ON}
  TDocTreeState = (Pending, Stale, Fresh);
{$SCOPEDENUMS OFF}

  TDocTreeOutcome = record
    State: TDocTreeState;
    /// <summary>Baum als JSON-Text; '' bei Pending.</summary>
    Json: string;
  end;

  /// <summary>Rechnet den Baum als JSON-Text; ACancelled sagt, dass niemand mehr auf das Ergebnis wartet.
  /// </summary>
  TDocTreeCompute = reference to function(const ACancelled: TFunc<Boolean>): string;

  EDocTreeJob = class(Exception);

  TDocTreeJob = class
  private
    /// <summary>Schützt alle Felder darunter.</summary>
    FLock: TObject;
    FWorker: TThread;
    FRunning: Boolean;
    FStopping: Boolean;
    /// <summary>Schlüssel des fertigen Baums; '' = keiner.</summary>
    FDoneKey: string;
    FDone: string;
    FError: string;
    FJobs: Integer;
    function JobProc(const AKey: string; const ACompute: TDocTreeCompute): TProc;
    function CancelProc: TFunc<Boolean>;
    procedure Finish(const AKey, AJson, AError: string);
    function Stopping: Boolean;
    procedure StartJob(const AKey: string; const ACompute: TDocTreeCompute);
  public
    constructor Create;
    /// <summary>Bricht eine laufende Rechnung ab und wartet auf sie.</summary>
    destructor Destroy; override;
    /// <summary>Baum zu AKey: fertig, älter oder noch keiner; startet ACompute, wenn nichts zu AKey da ist und kein
    /// Arbeiter läuft. EDocTreeJob, wenn die letzte Rechnung scheiterte (einmal).</summary>
    function Take(const AKey: string; const ACompute: TDocTreeCompute): TDocTreeOutcome;
    /// <summary>Wartet, bis kein Arbeiter mehr rechnet (Tests).</summary>
    procedure WaitIdle;
    /// <summary>Wie oft gerechnet wurde (Tests).</summary>
    function Jobs: Integer;
  end;

implementation

uses
  Atlas.Text.Locked;

constructor TDocTreeJob.Create;
begin
  inherited Create;
  FLock := TAtlasSharedLock.New;
end;

destructor TDocTreeJob.Destroy;
begin
  System.TMonitor.Enter(FLock);
  try
    FStopping := True;
  finally
    System.TMonitor.Exit(FLock);
  end;
  WaitIdle;
  FreeAndNil(FWorker);
  FLock.Free;
  inherited Destroy;
end;

function TDocTreeJob.Stopping: Boolean;
begin
  Result := TTextLocked.ReadMonitored<Boolean>(FLock, FStopping);
end;

function TDocTreeJob.CancelProc: TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := Stopping;
    end;
end;

procedure TDocTreeJob.Finish(const AKey, AJson, AError: string);
begin
  System.TMonitor.Enter(FLock);
  try
    if AError <> '' then
    begin
      FError := AError;
    end
    else if not FStopping then
    begin
      FDoneKey := AKey;
      FDone := AJson;
    end;
    FRunning := False;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TDocTreeJob.JobProc(const AKey: string; const ACompute: TDocTreeCompute): TProc;
var
  mKey: string;
  mCompute: TDocTreeCompute;
begin
  // Eigene Routine: Die anonyme Methode fängt nur diese Kopien ein.
  mKey := AKey;
  mCompute := ACompute;
  Result :=
    procedure
    var
      mJson, mError: string;
    begin
      mJson := '';
      mError := '';
      try
        mJson := mCompute(CancelProc());
      except
        on E: Exception do
          mError := E.Message;
      end;
      Finish(mKey, mJson, mError);
    end;
end;

procedure TDocTreeJob.StartJob(const AKey: string; const ACompute: TDocTreeCompute);
begin
  // Aufrufer hält FLock; der vorige Arbeiter ist fertig (FRunning = False), WaitFor kehrt sofort zurück.
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  FRunning := True;
  Inc(FJobs);
  FWorker := TThread.CreateAnonymousThread(JobProc(AKey, ACompute));
  FWorker.FreeOnTerminate := False;
  FWorker.Start;
end;

function TDocTreeJob.Take(const AKey: string; const ACompute: TDocTreeCompute): TDocTreeOutcome;
var
  mError: string;
begin
  Result := Default(TDocTreeOutcome);
  mError := '';
  System.TMonitor.Enter(FLock);
  try
    if (FError <> '') and not FRunning then
    begin
      mError := FError;
      FError := '';
    end
    else if (FDone <> '') and (FDoneKey = AKey) then
    begin
      Result.State := TDocTreeState.Fresh;
      Result.Json := FDone;
    end
    else
    begin
      if not FRunning and not FStopping then
      begin
        StartJob(AKey, ACompute);
      end;
      Result.Json := FDone;
      if FDone <> '' then
      begin
        Result.State := TDocTreeState.Stale;
      end;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
  if mError <> '' then
  begin
    raise EDocTreeJob.Create(mError);
  end;
end;

procedure TDocTreeJob.WaitIdle;
var
  mWorker: TThread;
begin
  System.TMonitor.Enter(FLock);
  try
    mWorker := FWorker;
  finally
    System.TMonitor.Exit(FLock);
  end;
  // Nur Take startet und gibt Arbeiter frei, und nur nach FRunning = False; warten ohne Sperre.
  if mWorker <> nil then
  begin
    mWorker.WaitFor;
  end;
end;

function TDocTreeJob.Jobs: Integer;
begin
  Result := TTextLocked.ReadMonitored<Integer>(FLock, FJobs);
end;

end.
