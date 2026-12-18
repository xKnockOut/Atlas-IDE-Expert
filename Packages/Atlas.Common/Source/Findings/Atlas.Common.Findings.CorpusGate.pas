/// <summary>Obergrenze für parallele Prüfläufe eines Korpuslaufs (#3857): Anzahl und geschätzter Speicher.</summary>
/// <remarks>
/// Ein Lauf darf starten, solange weniger als AParallel laufen und die Summe des geschätzten Speichers (memoryMb der
/// Korpusliste) die Obergrenze nicht überschreitet. Ein Projekt, das allein schon darüber liegt, läuft allein: Ohne
/// laufende Prüfung startet jeder Lauf. Acquire wartet, bis ein Lauf starten darf; Release gibt Platz frei.
/// Threadsicher.</remarks>
unit Atlas.Common.Findings.CorpusGate;

interface

type
  TCorpusMemoryGate = class
  private
    FLock: TObject;
    FParallel: Integer;
    FBudgetMb: Integer;
    FRunning: Integer;
    FUsedMb: Integer;
    /// <summary>Wie CanStart, unter der Sperre aufzurufen.</summary>
    function Fits(AMemoryMb: Integer): Boolean;
  public
    /// <summary>Höchstens AParallel (mindestens 1) Läufe mit zusammen ABudgetMb.</summary>
    constructor Create(AParallel, ABudgetMb: Integer);
    destructor Destroy; override;
    /// <summary>Darf ein Lauf mit AMemoryMb jetzt starten?</summary>
    function CanStart(AMemoryMb: Integer): Boolean;
    /// <summary>Wartet, bis ein Lauf mit AMemoryMb starten darf, und zählt ihn mit.</summary>
    procedure Acquire(AMemoryMb: Integer);
    /// <summary>Ein Lauf mit AMemoryMb ist fertig.</summary>
    procedure Release(AMemoryMb: Integer);
    /// <summary>Laufende Prüfungen.</summary>
    function Running: Integer;
    /// <summary>Geschätzter Speicher der laufenden Prüfungen in MB.</summary>
    function UsedMb: Integer;
  end;

implementation

const
  /// <summary>Acquire prüft spätestens nach dieser Zeit erneut.</summary>
  cWaitSliceMs = 200;

constructor TCorpusMemoryGate.Create(AParallel, ABudgetMb: Integer);
begin
  inherited Create;
  FLock := TObject.Create;
  FParallel := AParallel;
  if FParallel < 1 then
  begin
    FParallel := 1;
  end;
  FBudgetMb := ABudgetMb;
end;

destructor TCorpusMemoryGate.Destroy;
begin
  FLock.Free;
  inherited;
end;

function TCorpusMemoryGate.Fits(AMemoryMb: Integer): Boolean;
begin
  Result := (FRunning = 0) or ((FRunning < FParallel) and (FUsedMb + AMemoryMb <= FBudgetMb));
end;

function TCorpusMemoryGate.CanStart(AMemoryMb: Integer): Boolean;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := Fits(AMemoryMb);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TCorpusMemoryGate.Acquire(AMemoryMb: Integer);
begin
  System.TMonitor.Enter(FLock);
  try
    while not Fits(AMemoryMb) do
    begin
      System.TMonitor.Wait(FLock, cWaitSliceMs);
    end;
    Inc(FRunning);
    Inc(FUsedMb, AMemoryMb);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TCorpusMemoryGate.Release(AMemoryMb: Integer);
begin
  System.TMonitor.Enter(FLock);
  try
    Dec(FRunning);
    Dec(FUsedMb, AMemoryMb);
    System.TMonitor.PulseAll(FLock);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCorpusMemoryGate.Running: Integer;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := FRunning;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCorpusMemoryGate.UsedMb: Integer;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := FUsedMb;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

end.
