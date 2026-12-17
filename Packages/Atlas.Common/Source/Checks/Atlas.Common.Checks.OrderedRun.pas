/// <summary>Verteilt Arbeit an vielen Einträgen auf mehrere Threads und liefert die Ergebnisse in der Reihenfolge der
/// Einträge (#2952).</summary>
/// <remarks>
/// Arbeit an vielen Einträgen (Dateien eines Prüflaufs) auf mehreren Threads, Ergebnisse in der Reihenfolge der
/// Einträge (#2952).
///
/// Execute verteilt die Einträge 0 bis ACount - 1 auf Arbeitsthreads. AWork läuft gleichzeitig für verschiedene
/// Einträge und schreibt nur in den eigenen Platz des Eintrags (ein Feld je Index in einem vorher angelegten Array).
/// ADeliver übernimmt das Ergebnis im Thread des Aufrufers, in aufsteigender Reihenfolge und nie gleichzeitig: Alles,
/// was die Ausgabe bestimmt (Ergebnislisten, Fehlermeldungen, Fortschritt), bleibt damit gleich, egal wie viele
/// Threads arbeiten. Mit einem Thread läuft alles im Thread des Aufrufers, Eintrag für Eintrag: AWork, dann ADeliver.
///
/// Speicher: Die Arbeitsthreads laufen höchstens cAheadPerThread Einträge je Thread vor dem zuletzt übernommenen
/// voraus; so liegen nicht die Texte und Befunde aller Dateien einer großen Prüfung zugleich im Speicher, auch wenn
/// eine Datei lange braucht.
///
/// Fehler: Löst AWork für einen Eintrag eine Ausnahme aus, nehmen die Threads keine weiteren Einträge mehr an. Der
/// Aufrufer bekommt die Ausnahme erst, nachdem er alle Einträge davor übernommen hat, wie im Lauf mit einem Thread.
/// Alle Arbeitsthreads sind beendet, bevor Execute zurückkehrt, auch bei einer Ausnahme in ADeliver.</remarks>
unit Atlas.Common.Checks.OrderedRun;

interface

uses
  System.SysUtils,
  System.Classes;

type
  /// <summary>Arbeit an Eintrag AIndex; läuft auf einem Arbeitsthread, gleichzeitig mit anderen Einträgen.</summary>
  TOrderedWork = reference to procedure(AIndex: Integer);
  /// <summary>Übernimmt das Ergebnis von Eintrag AIndex; im Thread des Aufrufers, aufsteigend, nie gleichzeitig.
  /// </summary>
  TOrderedDeliver = reference to procedure(AIndex: Integer);

  TOrderedRun = class
  public const
    /// <summary>Obergrenze der Arbeitsthreads.</summary>
    cMaxThreads = 64;
    /// <summary>Einträge je Arbeitsthread, die er dem zuletzt übernommenen voraus sein darf.</summary>
    cAheadPerThread = 8;
  private type
    TWorker = class(TThread)
    private
      FRun: TOrderedRun;
    protected
      procedure Execute; override;
    public
      /// <summary>Startet den Arbeitsthread sofort; er nimmt Einträge von ARun, bis nichts mehr zu tun ist.</summary>
      constructor Create(ARun: TOrderedRun);
    end;
  private
    FLock: TObject;
    FCount: Integer;
    FWindow: Integer;
    FWork: TOrderedWork;
    // Alles Folgende unter FLock.
    FNext: Integer;
    FDelivered: Integer;
    FStopped: Boolean;
    FDone: TArray<Boolean>;
    FFailures: TArray<TObject>;
    // Ausnahme eines Arbeitsthreads außerhalb von AWork (Take, Finish), die keinem Eintrag gehört.
    FAbortFailure: TObject;
    /// <summary>Lauf über ACount Einträge, bei dem die Arbeitsthreads höchstens AWindow Einträge vor dem zuletzt
    /// übergebenen liegen.</summary>
    constructor Create(ACount, AWindow: Integer; const AWork: TOrderedWork);
    /// <summary>Nimmt den nächsten Eintrag; wartet, solange die Arbeitsthreads zu weit vorn liegen. False, wenn
    /// nichts mehr zu tun ist oder der Lauf anhält.</summary>
    function Take(out AIndex: Integer): Boolean;
    /// <summary>Meldet Eintrag AIndex fertig, mit seiner Ausnahme AFailure (Besitz geht an den Lauf) oder nil; eine
    /// Ausnahme hält den Lauf an.</summary>
    procedure Finish(AIndex: Integer; AFailure: TObject);
    /// <summary>Hält den Lauf nach einer Ausnahme außerhalb von AWork an; AIndex ist der genommene, noch nicht
    /// fertige Eintrag oder -1. AFailure geht in den Besitz des Laufs.</summary>
    procedure Abort(AIndex: Integer; AFailure: TObject);
    /// <summary>Wartet auf Eintrag AIndex; liefert seine Ausnahme (Besitz geht an den Aufrufer) oder nil.</summary>
    function Await(AIndex: Integer): TObject;
    /// <summary>Merkt, dass ACount Einträge übergeben sind, und weckt wartende Arbeitsthreads.</summary>
    procedure Delivered(ACount: Integer);
    /// <summary>Hält den Lauf an: Take liefert danach False, Wartende werden geweckt.</summary>
    procedure Stop;
    /// <summary>Lässt AThreads Arbeitsthreads arbeiten und übergibt im Thread des Aufrufers jedes Ergebnis in
    /// Reihenfolge an ADeliver; die Ausnahme eines Eintrags wird dort erneut ausgelöst. Wartet am Ende auf alle
    /// Threads.</summary>
    procedure Parallel(AThreads: Integer; const ADeliver: TOrderedDeliver);
  public
    destructor Destroy; override;
    /// <summary>Arbeitsthreads für AConfigured (0 = automatisch: Kerne - 1, mindestens 1; über cMaxThreads
    /// gekappt) bei ACount Einträgen; nie mehr als Einträge, nie weniger als 1.</summary>
    class function ThreadsFor(AConfigured, ACount: Integer): Integer; static;
    /// <summary>Führt AWork für 0 bis ACount - 1 aus und übergibt jedes Ergebnis in Reihenfolge an ADeliver.
    /// AThreads: Arbeitsthreads (über ThreadsFor); bis 1 läuft alles im Thread des Aufrufers.</summary>
    class procedure Execute(ACount, AThreads: Integer; const AWork: TOrderedWork;
      const ADeliver: TOrderedDeliver); static;
  end;

implementation

{ TOrderedRun.TWorker }

constructor TOrderedRun.TWorker.Create(ARun: TOrderedRun);
begin
  FRun := ARun;
  inherited Create(False);
end;

procedure TOrderedRun.TWorker.Execute;
var
  mIndex: Integer;
  mFailure: TObject;
begin
  mIndex := -1;
  try
    while FRun.Take(mIndex) do
    begin
      mFailure := nil;
      try
        FRun.FWork(mIndex);
      except
        mFailure := AcquireExceptionObject;
      end;
      FRun.Finish(mIndex, mFailure);
      mIndex := -1;
    end;
  except
    // Ausnahme in Take oder Finish: Lauf anhalten, sonst wartet Await ewig auf den Eintrag.
    FRun.Abort(mIndex, AcquireExceptionObject);
  end;
end;

{ TOrderedRun }

constructor TOrderedRun.Create(ACount, AWindow: Integer; const AWork: TOrderedWork);
begin
  inherited Create;
  FLock := TObject.Create;
  FCount := ACount;
  FWindow := AWindow;
  FWork := AWork;
  SetLength(FDone, ACount);
  SetLength(FFailures, ACount);
end;

destructor TOrderedRun.Destroy;
var
  mFailure: TObject;
begin
  // Ausnahmen, die niemand abgeholt hat (Lauf vorher abgebrochen).
  for mFailure in FFailures do
  begin
    mFailure.Free;
  end;
  FFailures := nil;
  FAbortFailure.Free;
  FDone := nil;
  FWork := nil;
  FLock.Free;
  inherited Destroy;
end;

function TOrderedRun.Take(out AIndex: Integer): Boolean;
begin
  AIndex := -1;
  System.TMonitor.Enter(FLock);
  try
    while not FStopped and (FNext < FCount) and (FNext >= FDelivered + FWindow) do
    begin
      System.TMonitor.Wait(FLock, 1000);
    end;
    Result := not FStopped and (FNext < FCount);
    if Result then
    begin
      AIndex := FNext;
      Inc(FNext);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TOrderedRun.Finish(AIndex: Integer; AFailure: TObject);
begin
  System.TMonitor.Enter(FLock);
  try
    FFailures[AIndex] := AFailure;
    FDone[AIndex] := True;
    if AFailure <> nil then
    begin
      FStopped := True;
    end;
    System.TMonitor.PulseAll(FLock);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TOrderedRun.Abort(AIndex: Integer; AFailure: TObject);
begin
  System.TMonitor.Enter(FLock);
  try
    if (AIndex >= 0) and not FDone[AIndex] then
    begin
      FFailures[AIndex] := AFailure;
      FDone[AIndex] := True;
    end
    else if FAbortFailure = nil then
    begin
      FAbortFailure := AFailure;
    end
    else
    begin
      AFailure.Free;
    end;
    FStopped := True;
    System.TMonitor.PulseAll(FLock);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TOrderedRun.Await(AIndex: Integer): TObject;
begin
  System.TMonitor.Enter(FLock);
  try
    // Angehalten und nie genommen: Kein Arbeitsthread meldet den Eintrag mehr.
    while not FDone[AIndex] and not (FStopped and (AIndex >= FNext)) do
    begin
      System.TMonitor.Wait(FLock, 1000);
    end;
    if FDone[AIndex] then
    begin
      Result := FFailures[AIndex];
      FFailures[AIndex] := nil;
    end
    else
    begin
      Result := FAbortFailure;
      FAbortFailure := nil;
      if Result = nil then
      begin
        Result := Exception.Create('Paralleler Lauf angehalten, bevor Eintrag ' + IntToStr(AIndex) + ' lief');
      end;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TOrderedRun.Delivered(ACount: Integer);
begin
  System.TMonitor.Enter(FLock);
  try
    FDelivered := ACount;
    System.TMonitor.PulseAll(FLock);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TOrderedRun.Stop;
begin
  System.TMonitor.Enter(FLock);
  try
    FStopped := True;
    System.TMonitor.PulseAll(FLock);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TOrderedRun.Parallel(AThreads: Integer; const ADeliver: TOrderedDeliver);
var
  mWorkers: TArray<TWorker>;
  mWorker: TWorker;
  mIndex: Integer;
  mFailure: TObject;
begin
  mWorkers := nil;
  try
    SetLength(mWorkers, AThreads);
    for mIndex := 0 to AThreads - 1 do
    begin
      mWorkers[mIndex] := TWorker.Create(Self);
    end;
    for mIndex := 0 to FCount - 1 do
    begin
      mFailure := Await(mIndex);
      if mFailure <> nil then
      begin
        raise mFailure;
      end;
      ADeliver(mIndex);
      Delivered(mIndex + 1);
    end;
  finally
    Stop;
    for mWorker in mWorkers do
    begin
      if mWorker <> nil then
      begin
        mWorker.WaitFor;
        mWorker.Free;
      end;
    end;
  end;
end;

class function TOrderedRun.ThreadsFor(AConfigured, ACount: Integer): Integer;
begin
  Result := AConfigured;
  if Result <= 0 then
  begin
    Result := TThread.ProcessorCount - 1;
  end;
  if Result > cMaxThreads then
  begin
    Result := cMaxThreads;
  end;
  if Result > ACount then
  begin
    Result := ACount;
  end;
  if Result < 1 then
  begin
    Result := 1;
  end;
end;

class procedure TOrderedRun.Execute(ACount, AThreads: Integer; const AWork: TOrderedWork;
  const ADeliver: TOrderedDeliver);
var
  mRun: TOrderedRun;
  mIndex: Integer;
begin
  if ACount <= 0 then
  begin
    Exit;
  end;
  if (AThreads <= 1) or (ACount = 1) then
  begin
    for mIndex := 0 to ACount - 1 do
    begin
      AWork(mIndex);
      ADeliver(mIndex);
    end;
    Exit;
  end;
  if AThreads > cMaxThreads then
  begin
    AThreads := cMaxThreads;
  end;
  if AThreads > ACount then
  begin
    AThreads := ACount;
  end;
  mRun := TOrderedRun.Create(ACount, AThreads * cAheadPerThread, AWork);
  try
    mRun.Parallel(AThreads, ADeliver);
  finally
    mRun.Free;
  end;
end;

end.
