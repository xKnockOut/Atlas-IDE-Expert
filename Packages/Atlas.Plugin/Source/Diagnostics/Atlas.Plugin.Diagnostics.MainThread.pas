/// <summary>Einreihen in den Hauptthread der IDE, ohne dass ein Eintrag das Entladen des Packages überlebt.</summary>
/// <remarks>
/// TThread.Queue(nil, …) und ForceQueue(nil, …) gehören keinem Thread: Nichts räumt sie beim Entladen weg, und
/// CheckSynchronize ruft sie danach in nicht mehr geladenem Code auf. Hier gehört jeder Eintrag einem eigenen,
/// ruhenden Besitzer-Thread. Stop (die Komposition ruft es direkt nach TAtlasShutdown.Signal) entfernt alle noch
/// wartenden Einträge und nimmt keine neuen mehr an. Nicht an den aufrufenden Arbeiter gebunden: Hover und
/// Vervollständigung geben fertige Arbeiter frei, bevor CheckSynchronize ihre Einträge ausführt; TThread.Destroy würde
/// die Ergebnisse dann entfernen. Jeder Eintrag läuft unter der Sicherung (#493): Eine Ausnahme zählt für das
/// angegebene Feature und erreicht nie TApplication.HandleException. Queue führt im Hauptthread sofort aus (wie
/// TThread.Queue), ForceQueue reiht immer ein. Beide sind aus jedem Thread aufrufbar. Einträge je Modul: Base bleibt
/// geladen, wenn ein Modul-Package einzeln entladen wird; Stop läuft dann nicht. Ein Eintrag, dessen Code im Modul
/// liegt, liefe danach in nicht mehr geladenem Code (Zugriffsverletzung in Guarded). Jeder Eintrag merkt sich daher
/// das Modul seines Codes (FindHInstance der anonymen Methode). Die Registry ruft beim Abmelden CloseModule (wartende
/// Einträge verwerfen, keine neuen annehmen), beim Anmelden OpenModule; beim Entladen jedes Packages verwirft
/// ModuleUnloaded (über AddModuleUnloadProc) als Sicherheitsnetz, was noch wartet. Nicht erfasst: Einträge, deren Code
/// in Base liegt, die aber Objekte eines Moduls einfangen.</remarks>
unit Atlas.Plugin.Diagnostics.MainThread;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.Guard;

type
  /// <summary>Gilt, solange die Instanz lebt; eingereihte Abschlüsse prüfen es im Hauptthread.</summary>
  IAtlasRequestAlive = interface
    ['{6B8E2D4A-3F1C-4E7B-9A5D-2C8F1E6B4A93}']
    /// <summary>Lebt der Besitzer noch?</summary>
    function Alive: Boolean;
    /// <summary>Besitzer abgebaut: Abschlüsse laufen danach nicht mehr.</summary>
    procedure Kill;
  end;

  /// <summary>Marke eines Besitzers; lebt bis Kill. Auch für Besitzer, die selbst etwas in den Hauptthread einreihen
  /// und vor dessen Ausführung freigegeben werden können.</summary>
  TAtlasRequestAlive = class(TInterfacedObject, IAtlasRequestAlive)
  private
    FAlive: Boolean;
  public
    /// <summary>Lebende Marke.</summary>
    constructor Create;
    /// <inheritdoc/>
    function Alive: Boolean;
    /// <inheritdoc/>
    procedure Kill;
  end;

  /// <summary>Grundlage für Objekte, die etwas einreihen, einen Dialog zeigen oder fragen und dabei freigegeben werden
  /// können: Die Marke lebt von Create bis zum Beginn der Freigabe, noch vor dem Destruktor der Ableitung.</summary>
  TAtlasAliveObject = class
  private
    FAlive: IAtlasRequestAlive;
  protected
    /// <summary>Marke dieses Objekts; wer später läuft, hält sie und fragt sie vor dem ersten Zugriff.</summary>
    property Alive: IAtlasRequestAlive read FAlive;
  public
    /// <summary>Objekt mit lebender Marke.</summary>
    constructor Create;
    /// <summary>Beendet die Marke vor dem Abbau.</summary>
    procedure BeforeDestruction; override;
  end;

  TAtlasMainThread = class
  private type
    /// <summary>Besitzer der Einträge; schläft, bis Stop ihn beendet.</summary>
    TOwner = class(TThread)
    private
      FWake: TEvent;
    protected
      procedure Execute; override;
      procedure TerminatedSet; override;
    public
      /// <summary>Ruhender Besitzer-Thread, gleich gestartet.</summary>
      constructor Create;
      destructor Destroy; override;
    end;
    /// <summary>Wartender Eintrag: Modul seines Codes und die Prozedur.</summary>
    TPending = record
      Module: NativeUInt;
      Proc: TThreadProcedure;
    end;
  private class var
    FLock: TCriticalSection;
    FOwner: TOwner;
    FStopped: Boolean;
    /// <summary>Wartende Einträge nach laufender Nummer (nicht nach Adresse: die könnte neu vergeben sein).</summary>
    FPending: TDictionary<UInt64, TPending>;
    FNextId: UInt64;
    /// <summary>Abgemeldete Module: Einträge mit Code darin werden nicht mehr angenommen.</summary>
    FClosed: TList<NativeUInt>;
    /// <summary>AProc als Prozedur, die als laufende Funktion AFeature gilt (Hänger-Sicherung) und deren Ausnahmen für
    /// AFeature zählen.</summary>
    class function Guarded(AFeature: TAtlasFeature; const AProc: TThreadProcedure): TThreadProcedure; static;
    /// <summary>AProc einreihen (AForce: auch aus dem Hauptthread), dem Modul seines Codes zugeordnet.</summary>
    class procedure Post(AFeature: TAtlasFeature; const AProc: TThreadProcedure; AForce: Boolean); static;
    /// <summary>Unter FLock: AProc als wartenden Eintrag führen; Ergebnis die Prozedur, die ihn ausführt.</summary>
    class function AddPending(AModule: NativeUInt; const AProc: TThreadProcedure): TThreadProcedure; static;
    /// <summary>Eintrag AId aus der Liste nehmen und ausführen, falls er nicht verworfen ist.</summary>
    class procedure RunPending(AId: UInt64); static;
    /// <summary>Wartende Einträge von AModule (0 = alle) aus der Liste nehmen; Ergebnis ihre Prozeduren, die der
    /// Aufrufer außerhalb von FLock freigibt.</summary>
    class function TakePending(AModule: NativeUInt): TArray<TThreadProcedure>; static;
    /// <summary>Wartende Einträge mit Code in AModule verwerfen; AClose: auch keine neuen mehr annehmen.</summary>
    class procedure DropModule(AModule: NativeUInt; AClose: Boolean); static;
  public
    /// <summary>Sperre, Besitzer-Thread und Listen anlegen.</summary>
    class constructor Create;
    /// <summary>Einreihen beenden und Listen und Sperre freigeben.</summary>
    class destructor Destroy;
    /// <summary>Im Hauptthread sofort, aus anderen Threads eingereiht. Ausnahmen zählen für AFeature.</summary>
    class procedure Queue(AFeature: TAtlasFeature; const AProc: TThreadProcedure); static;
    /// <summary>Immer eingereiht, auch aus dem Hauptthread (läuft nach dem laufenden Ereignis).
    /// Nach Stop verworfen.</summary>
    class procedure ForceQueue(AFeature: TAtlasFeature; const AProc: TThreadProcedure); static;
    /// <summary>Nach dem Laden (Register): Einträge wieder annehmen.</summary>
    class procedure Start; static;
    /// <summary>Beim Entladen, nur im Hauptthread: wartende Einträge verwerfen, keine neuen annehmen.</summary>
    class procedure Stop; static;
    /// <summary>Läuft der Aufrufer im Hauptthread?</summary>
    class function IsMain: Boolean; static;
    /// <summary>Modul (HInstance), in dem der Code der anonymen Methode AProc liegt; 0 ohne Methode.</summary>
    class function ModuleOf(const AProc: TThreadProcedure): NativeUInt; static;
    /// <summary>Modul (HInstance), in dem der Code hinter AReference liegt: eine Methodenreferenz oder eine
    /// Variable eines Interface-Typs mit eigener Methode (deren erste zählt, nicht IInterface selbst). 0 ohne.
    /// </summary>
    class function CodeModuleOf(const AReference): NativeUInt; static;
    /// <summary>Modul AModule meldet sich ab: seine wartenden Einträge verwerfen, neue nicht mehr annehmen.
    /// 0 wird übergangen.</summary>
    class procedure CloseModule(AModule: NativeUInt); static;
    /// <summary>Modul AModule meldet sich (wieder) an: seine Einträge wieder annehmen.</summary>
    class procedure OpenModule(AModule: NativeUInt); static;
    /// <summary>Package AModule wird entladen: wartende Einträge verwerfen; ein später unter demselben Handle
    /// geladenes Package beginnt offen.</summary>
    class procedure ModuleUnloaded(AModule: NativeUInt); static;
    /// <summary>Anzahl wartender, nicht verworfener Einträge (Tests, Diagnose).</summary>
    class function PendingCount: Integer; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Internals.CodeOwner,
  Atlas.Plugin.Diagnostics.Contract.LateCalls,
  Atlas.Plugin.Diagnostics.LateCalls,
  Atlas.Plugin.Diagnostics.ModuleTime,
  Atlas.Plugin.Diagnostics.RunningFeature,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Diagnostics.WorkerSlot;

const
  /// <summary>Anfangsgrößen der Tabellen wartender Einträge und geschlossener Module: So wachsen sie im üblichen
  /// Betrieb nicht, und Einreihen belegt nur den Eintrag selbst.</summary>
  cPendingCapacity = 256;
  cClosedCapacity = 32;

/// <summary>Beim Entladen jedes Packages (AddModuleUnloadProc), solange sein Code noch geladen ist.</summary>
procedure AtlasMainThreadModuleUnload(AInstance: NativeInt);
begin
  TAtlasMainThread.ModuleUnloaded(NativeUInt(AInstance));
end;

{ TAtlasRequestAlive }

constructor TAtlasRequestAlive.Create;
begin
  inherited Create;
  FAlive := True;
end;

function TAtlasRequestAlive.Alive: Boolean;
begin
  Result := FAlive;
end;

procedure TAtlasRequestAlive.Kill;
begin
  FAlive := False;
end;

{ TAtlasAliveObject }

constructor TAtlasAliveObject.Create;
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
end;

procedure TAtlasAliveObject.BeforeDestruction;
begin
  // Ohne Marke, wenn schon der Konstruktor scheitert.
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  inherited BeforeDestruction;
end;

{ TAtlasMainThread.TOwner }

constructor TAtlasMainThread.TOwner.Create;
begin
  FWake := TEvent.Create(nil, True, False, '');
  inherited Create(False);
end;

destructor TAtlasMainThread.TOwner.Destroy;
begin
  inherited Destroy;
  FWake.Free;
end;

procedure TAtlasMainThread.TOwner.Execute;
const
  cWakeMs = 1000;
begin
  NameThreadForDebugging('Atlas.MainThread');
  try
    // Der Thread führt nichts aus; er besitzt nur die Einträge (RemoveQueuedEvents in Stop).
    while not Terminated do
    begin
      FWake.WaitFor(cWakeMs);
    end;
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('TAtlasMainThread: ' + TAtlasGuard.ErrorText(E));
    end;
  end;
end;

procedure TAtlasMainThread.TOwner.TerminatedSet;
begin
  inherited;
  FWake.SetEvent;
end;

{ TAtlasMainThread }

class constructor TAtlasMainThread.Create;
begin
  FLock := TCriticalSection.Create;
  // Gleich beim Laden: Der Besitzer lebt bis Stop, und das erste Einreihen muss keinen Thread starten.
  FOwner := TOwner.Create;
  FStopped := False;
  FPending := TDictionary<UInt64, TPending>.Create(cPendingCapacity);
  FClosed := TList<NativeUInt>.Create;
  FClosed.Capacity := cClosedCapacity;
  FNextId := 0;
  AddModuleUnloadProc(AtlasMainThreadModuleUnload);
end;

class destructor TAtlasMainThread.Destroy;
begin
  RemoveModuleUnloadProc(AtlasMainThreadModuleUnload);
  Stop;
  FreeAndNil(FPending);
  FreeAndNil(FClosed);
  FreeAndNil(FLock);
end;

class function TAtlasMainThread.Guarded(AFeature: TAtlasFeature; const AProc: TThreadProcedure): TThreadProcedure;
var
  mFeature: TAtlasFeature;
  mProc: TThreadProcedure;
begin
  mFeature := AFeature;
  mProc := AProc;
  Result :=
    procedure
    var
      mRunning: Integer;
    begin
      mRunning := TAtlasRunningFeature.Enter(mFeature);
      try
        try
          mProc();
        finally
          TAtlasRunningFeature.Leave(mRunning);
        end;
      except
        on EAbort do
          ;
        on E: Exception do
          TAtlasGuard.Report(mFeature, E);
      end;
    end;
end;

class procedure TAtlasMainThread.Post(AFeature: TAtlasFeature; const AProc: TThreadProcedure; AForce: Boolean);
var
  mProc: TThreadProcedure;
  mModule: NativeUInt;
begin
  if FLock = nil then
  begin
    Exit;
  end;
  mModule := ModuleOf(AProc);
  // Unter FLock nur einreihen, nie ausführen (AForce oder Arbeiter-Thread): Kein fremder Code hält die Sperre,
  // ein Hauptthread in Stop kann nicht auf einen Arbeiter warten, der hier wartet.
  FLock.Enter;
  try
    // Nach Stop (Entladen) oder Abmelden des Moduls: verwerfen; der Code dahinter ist gleich nicht mehr geladen.
    if FStopped or (FOwner = nil) or (FClosed.IndexOf(mModule) >= 0) then
    begin
      Exit;
    end;
    mProc := Guarded(AFeature, AddPending(mModule, AProc));
    if AForce then
    begin
      TThread.ForceQueue(FOwner, mProc);
    end
    else
    begin
      TThread.Queue(FOwner, mProc);
    end;
  finally
    FLock.Leave;
  end;
end;

class function TAtlasMainThread.AddPending(AModule: NativeUInt; const AProc: TThreadProcedure): TThreadProcedure;
var
  mId: UInt64;
  mPending: TPending;
begin
  Inc(FNextId);
  mId := FNextId;
  mPending.Module := AModule;
  mPending.Proc := AProc;
  FPending.Add(mId, mPending);
  Result :=
    procedure
    begin
      RunPending(mId);
    end;
end;

class procedure TAtlasMainThread.RunPending(AId: UInt64);
var
  mPending: TPending;
  mFound: Boolean;
  mTick: TAtlasModuleTick;
begin
  if FLock = nil then
  begin
    Exit;
  end;
  FLock.Enter;
  try
    mFound := FPending.TryGetValue(AId, mPending);
    if mFound then
    begin
      FPending.Remove(AId);
    end;
  finally
    FLock.Leave;
  end;
  if mFound and Assigned(mPending.Proc) then
  begin
    TAtlasModuleTime.Start(mPending.Proc, mTick);
    try
      TAtlasLateCalls.Note(TAtlasLateCallKind.Queued, mPending.Proc);
      mPending.Proc();
    finally
      TAtlasModuleTime.Stop(mTick);
    end;
  end;
end;

class function TAtlasMainThread.TakePending(AModule: NativeUInt): TArray<TThreadProcedure>;
var
  mIds: TArray<UInt64>;
  mPair: TPair<UInt64, TPending>;
  mCount: Integer;
  mIndex: Integer;
begin
  SetLength(mIds, FPending.Count);
  SetLength(Result, FPending.Count);
  mCount := 0;
  for mPair in FPending do
  begin
    if (AModule = 0) or (mPair.Value.Module = AModule) then
    begin
      mIds[mCount] := mPair.Key;
      Result[mCount] := mPair.Value.Proc;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
  for mIndex := 0 to mCount - 1 do
  begin
    FPending.Remove(mIds[mIndex]);
  end;
end;

class procedure TAtlasMainThread.DropModule(AModule: NativeUInt; AClose: Boolean);
var
  mDropped: TArray<TThreadProcedure>;
begin
  if (AModule = 0) or (FLock = nil) then
  begin
    Exit;
  end;
  FLock.Enter;
  try
    mDropped := TakePending(AModule);
    if not AClose then
    begin
      FClosed.Remove(AModule);
    end
    else if FClosed.IndexOf(AModule) < 0 then
    begin
      FClosed.Add(AModule);
    end;
  finally
    FLock.Leave;
  end;
  if mDropped <> nil then
  begin
    TAtlasGuard.Log(Format('Atlas: dropped %d queued main thread entries of module $%x', [Length(mDropped), AModule]));
  end;
  // mDropped wird erst beim Verlassen frei, außerhalb der Sperre: Was die Einträge einfangen, darf beim Freigeben
  // wieder einreihen.
end;

class procedure TAtlasMainThread.Queue(AFeature: TAtlasFeature; const AProc: TThreadProcedure);
var
  mProc: TThreadProcedure;
  mTick: TAtlasModuleTick;
begin
  // Wie TThread.Queue: im Hauptthread sofort, auch nach Stop (das Entladen ruft noch Code im Hauptthread).
  if IsMain then
  begin
    mProc := Guarded(AFeature, AProc);
    TAtlasModuleTime.Start(AProc, mTick);
    try
      TAtlasLateCalls.Note(TAtlasLateCallKind.Queued, AProc);
      mProc();
    finally
      TAtlasModuleTime.Stop(mTick);
    end;
  end
  else
  begin
    Post(AFeature, AProc, False);
  end;
end;

class procedure TAtlasMainThread.ForceQueue(AFeature: TAtlasFeature; const AProc: TThreadProcedure);
begin
  Post(AFeature, AProc, True);
end;

class procedure TAtlasMainThread.Start;
begin
  if FLock = nil then
  begin
    Exit;
  end;
  FLock.Enter;
  try
    FStopped := False;
    if FOwner = nil then
    begin
      FOwner := TOwner.Create;
    end;
  finally
    FLock.Leave;
  end;
end;

class procedure TAtlasMainThread.Stop;
var
  mOwner: TOwner;
  mDropped: TArray<TThreadProcedure>;
begin
  if FLock = nil then
  begin
    Exit;
  end;
  FLock.Enter;
  try
    FStopped := True;
    mOwner := FOwner;
    FOwner := nil;
    // Auch Einträge, die CheckSynchronize schon aus der Warteschlange genommen hat, laufen dann leer.
    mDropped := TakePending(0);
  finally
    FLock.Leave;
  end;
  if mDropped <> nil then
  begin
    TAtlasGuard.Log(Format('Atlas: dropped %d queued main thread entries on unload', [Length(mDropped)]));
  end;
  // mDropped wird erst beim Verlassen frei, außerhalb der Sperre (wie DropModule).
  if mOwner = nil then
  begin
    Exit;
  end;
  // Ab hier kommt kein Eintrag mehr dazu (Post prüft unter FLock); alle wartenden verwerfen.
  TThread.RemoveQueuedEvents(mOwner);
  mOwner.Terminate;
  // Nicht Owner.WaitFor (arbeitet im Hauptthread die Warteschlange ab) und nicht das Handle (braucht beim
  // Prozessende die Ladersperre): auf Finished warten wie TAtlasTimeLimit.StopAll.
  if TAtlasShutdown.WaitForThreads([TThread(mOwner)], TAtlasShutdown.cStopMs) then
  begin
    mOwner.Free;
  end
  else
  begin
    // Sein Code liegt in diesem Package: SettleBeforeUnload beim Abbau von Base wartet nach bzw. hält es fest.
    TAtlasOverdueThreads.Adopt(mOwner, HInstance);
  end;
end;

class function TAtlasMainThread.IsMain: Boolean;
begin
  Result := TThread.CurrentThread.ThreadID = MainThreadID;
end;

class function TAtlasMainThread.ModuleOf(const AProc: TThreadProcedure): NativeUInt;
begin
  Result := TAtlasCodeOwner.ModuleOf(AProc);
end;

class function TAtlasMainThread.CodeModuleOf(const AReference): NativeUInt;
begin
  Result := TAtlasCodeOwner.ModuleOf(AReference);
end;

class procedure TAtlasMainThread.CloseModule(AModule: NativeUInt);
begin
  DropModule(AModule, True);
end;

class procedure TAtlasMainThread.OpenModule(AModule: NativeUInt);
begin
  if (AModule = 0) or (FLock = nil) then
  begin
    Exit;
  end;
  FLock.Enter;
  try
    FClosed.Remove(AModule);
  finally
    FLock.Leave;
  end;
end;

class procedure TAtlasMainThread.ModuleUnloaded(AModule: NativeUInt);
begin
  DropModule(AModule, False);
end;

class function TAtlasMainThread.PendingCount: Integer;
begin
  Result := 0;
  if FLock = nil then
  begin
    Exit;
  end;
  FLock.Enter;
  try
    Result := FPending.Count;
  finally
    FLock.Leave;
  end;
end;

end.
