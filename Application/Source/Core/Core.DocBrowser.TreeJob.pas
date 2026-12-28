/// <summary>Baum des Doku-Fensters (atlas/docTree) im Hintergrund, weil die Abdeckung jede Datei des Projekts
/// liest.</summary>
/// <remarks>
/// Host-Rolle Core: Baum des Doku-Fensters (atlas/docTree, #2430) im Hintergrund. Die Abdeckung je Unit liest und
/// parst jede Datei des Projekts (Doku am Rumpf); in einer Projektgruppe mit Tausenden Units dauert das länger als
/// das Zeitlimit einer Anfrage (requestTimeoutMs). Wie bei den Hotspots antwortet die Anfrage deshalb sofort:
/// - Fresh: Ergebnis zum Schlüssel (Index-Generation, Einstellungen, Dateien) ist da.
/// - Stale: Es gibt nur ein älteres Ergebnis zum selben Umfang (Projekte, Dateien, Einstellungen); es kommt mit, die
///   neue Rechnung läuft. Einen Baum eines anderen Umfangs (anderes Projekt geöffnet) gibt es nie als Stale: Er
///   zeigte die Units des vorigen Projekts.
/// - Pending: Noch kein Ergebnis; die Rechnung läuft.
/// Es rechnet höchstens ein Arbeiter; ein Fehler kommt einmal als Ausnahme. Beim Freigeben bricht die laufende
/// Rechnung ab (ACancelled) und der Arbeiter wird abgewartet.</remarks>
unit Core.DocBrowser.TreeJob;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Text.TestSeam;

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
    /// <summary>Schlüssel und Umfang des fertigen Baums; '' = keiner.</summary>
    FDoneKey: string;
    FDoneScope: string;
    FDone: string;
    FError: string;
    FJobs: Integer;
    /// <summary>Arbeit des Hintergrund-Threads: rechnet mit ACompute den Baum zu AScope und AKey und meldet ihn an
    /// Finish.</summary>
    function JobProc(const AScope, AKey: string; const ACompute: TDocTreeCompute): TProc;
    /// <summary>Abbruchabfrage für die Berechnung: True, sobald der Auftrag anhält.</summary>
    function CancelProc: TFunc<Boolean>;
    /// <summary>Übernimmt Ergebnis AJson bzw. Fehler AError des Laufs zu AScope und AKey.</summary>
    procedure Finish(const AScope, AKey, AJson, AError: string);
    /// <summary>True, sobald der Auftrag anhält.</summary>
    function Stopping: Boolean;
    /// <summary>Startet den Hintergrund-Thread für AScope und AKey; der Aufrufer hält die Sperre.</summary>
    procedure StartJob(const AScope, AKey: string; const ACompute: TDocTreeCompute);
    /// <summary>Fertiger, älterer oder kein Baum zu AScope und AKey; der Aufrufer hält die Sperre.</summary>
    function OutcomeOf(const AScope, AKey: string): TDocTreeOutcome;
  public
    /// <summary>Auftrag ohne Lauf.</summary>
    constructor Create;
    /// <summary>Bricht eine laufende Rechnung ab und wartet auf sie.</summary>
    destructor Destroy; override;
    /// <summary>Bricht eine laufende Rechnung ab und wartet auf sie; Take startet danach keine mehr.</summary>
    procedure Stop;
    /// <summary>Baum zu AKey: fertig, älter oder noch keiner; startet ACompute, wenn nichts zu AKey da ist und kein
    /// Arbeiter läuft. AScope ist der Teil von AKey, ohne den ein älterer Baum nicht passt (Projekte, Dateien):
    /// Nur ein Baum desselben Umfangs kommt als Stale. EDocTreeJob, wenn die letzte Rechnung scheiterte (einmal).
    /// </summary>
    function Take(const AScope, AKey: string; const ACompute: TDocTreeCompute): TDocTreeOutcome;
    /// <summary>Wie Take, startet aber nie eine Rechnung und meldet keinen Fehler (der bleibt für Take); für
    /// Aufrufer, die gerade nicht rechnen lassen wollen (Pause, Indexaufbau).</summary>
    function Peek(const AScope, AKey: string): TDocTreeOutcome;
    /// <summary>Wartet, bis kein Arbeiter mehr rechnet (Tests).</summary>
    [TestSeam]
    procedure WaitIdle;
    /// <summary>Wie oft gerechnet wurde (Tests).</summary>
    [TestSeam]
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

procedure TDocTreeJob.Stop;
begin
  System.TMonitor.Enter(FLock);
  try
    FStopping := True;
  finally
    System.TMonitor.Exit(FLock);
  end;
  WaitIdle;
end;

destructor TDocTreeJob.Destroy;
begin
  Stop;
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

procedure TDocTreeJob.Finish(const AScope, AKey, AJson, AError: string);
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
      FDoneScope := AScope;
      FDone := AJson;
    end;
    FRunning := False;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TDocTreeJob.JobProc(const AScope, AKey: string; const ACompute: TDocTreeCompute): TProc;
var
  mScope: string;
  mKey: string;
  mCompute: TDocTreeCompute;
begin
  // Eigene Routine: Die anonyme Methode fängt nur diese Kopien ein.
  mScope := AScope;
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
      Finish(mScope, mKey, mJson, mError);
    end;
end;

procedure TDocTreeJob.StartJob(const AScope, AKey: string; const ACompute: TDocTreeCompute);
begin
  // Aufrufer hält FLock; der vorige Arbeiter ist fertig (FRunning = False), WaitFor kehrt sofort zurück.
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  FRunning := True;
  Inc(FJobs);
  FWorker := TThread.CreateAnonymousThread(JobProc(AScope, AKey, ACompute));
  FWorker.FreeOnTerminate := False;
  FWorker.Start;
end;

function TDocTreeJob.OutcomeOf(const AScope, AKey: string): TDocTreeOutcome;
begin
  Result := Default(TDocTreeOutcome);
  if (FDone <> '') and (FDoneKey = AKey) then
  begin
    Result.State := TDocTreeState.Fresh;
    Result.Json := FDone;
  end
  // Nur ein Baum desselben Umfangs: Nach einem Projektwechsel zeigte der alte das vorige Projekt.
  else if (FDone <> '') and (FDoneScope = AScope) then
  begin
    Result.State := TDocTreeState.Stale;
    Result.Json := FDone;
  end;
end;

function TDocTreeJob.Take(const AScope, AKey: string; const ACompute: TDocTreeCompute): TDocTreeOutcome;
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
    else
    begin
      Result := OutcomeOf(AScope, AKey);
      if (Result.State <> TDocTreeState.Fresh) and not FRunning and not FStopping then
      begin
        StartJob(AScope, AKey, ACompute);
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

function TDocTreeJob.Peek(const AScope, AKey: string): TDocTreeOutcome;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := OutcomeOf(AScope, AKey);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TDocTreeJob.WaitIdle;
begin
  // Nur Take startet und gibt Arbeiter frei, und nur nach FRunning = False; warten ohne Sperre.
  TTextLocked.WaitForWorker(FLock, FWorker);
end;

function TDocTreeJob.Jobs: Integer;
begin
  Result := TTextLocked.ReadMonitored<Integer>(FLock, FJobs);
end;

end.
