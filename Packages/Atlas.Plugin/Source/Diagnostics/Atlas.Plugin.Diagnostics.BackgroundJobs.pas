/// <summary>Aufträge im Hintergrund mit Ergebnis im Hauptthread, die sich beim Entladen sofort beenden
/// lassen.</summary>
/// <remarks>
/// Aufträge im Hintergrund mit Ergebnis im Hauptthread, vor allem Aufrufe der
/// Versionsverwaltung (#571): Run startet die Arbeit in einem eigenen Thread und
/// reicht das Ergebnis über TThread.Queue in den Hauptthread. Der Prozessläufer
/// prüft TThread.CheckTerminated; Stop beendet darum laufende git- bzw.
/// svn-Prozesse sofort, entfernt noch nicht zugestellte Ergebnisse und wartet
/// höchstens AMs auf die Threads.
/// Nutzung (Willkommensseite, Projektzustand …):
///   Jobs.Run(
///     procedure begin Outcome := Vcs.Head(Head); end,     // Hintergrund
///     procedure begin Zeigen(Outcome, Head); end);         // Hauptthread
/// Die Arbeit fängt ihre Fehler selbst; eine Ausnahme verwirft der Auftrag und
/// ruft ADone trotzdem. ADone läuft unter der Sicherung (TAtlasGuard) des
/// Features aus dem Konstruktor: Eine Ausnahme darin zählt für dieses Feature
/// und erreicht nie die IDE (wie bei TAtlasMainThread).
/// Threads, die nach Stop noch laufen, gehen an TAtlasOverdueThreads, zusammen
/// mit dem Package, in dem der Code der Arbeit liegt (AModule, im Package
/// HInstance): Die Liste gibt sie nach ihrem Ende frei, und die Modulverwaltung
/// hält das Package fest, solange sie laufen. Ein Ergebnis, das ein solcher
/// Thread noch einreiht, verwirft IAtlasBackgroundJobsAlive, ohne das Objekt
/// oder den Aufrufer zu berühren.
/// Anders als TAtlasThreadList gibt Run beendete Threads nicht frei: Ihr
/// Ergebnis steht womöglich noch in der Warteschlange, und Freigeben entfernt
/// es. Freigegeben wird nach der Zustellung oder in Stop.
/// Liegt unter Diagnostics, nicht unter VersionControl: Atlas.Core.VersionControl.*
/// übersetzt auch der Server mit, und der kennt weder Hauptthread noch Module.
/// </remarks>
unit Atlas.Plugin.Diagnostics.BackgroundJobs;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.Guard;

type
  /// <summary>Merker, ob die Aufträge noch Ergebnisse zustellen; eingereihte Ergebnisse halten ihn selbst.</summary>
  IAtlasBackgroundJobsAlive = interface
    ['{206DF1A8-5D82-40D8-AA37-2CC34C747183}']
    /// <summary>Stellen die Aufträge noch Ergebnisse zu?</summary>
    function Alive: Boolean;
    /// <summary>Zustellung beenden; danach eingereihte Ergebnisse werden verworfen.</summary>
    procedure Kill;
  end;

  TAtlasBackgroundJobs = class
  public const
    /// <summary>Wartezeit von Stop beim Freigeben.</summary>
    cDestroyStopMs = 1000;
  private
    FModule: HMODULE;
    FFeature: TAtlasFeature;
    FLock: TCriticalSection;
    FThreads: TList<TThread>;
    FStopped: Boolean;
    FAlive: IAtlasBackgroundJobsAlive;
    /// <summary>Im Hauptthread nach dem Zustellen: AThread aus der Liste nehmen, auf sein Ende warten und
    /// freigeben.</summary>
    procedure Finished(AThread: TThread);
    /// <summary>Thread aus der Liste nehmen; False, wenn er nicht (mehr) darin steht.</summary>
    function Take(AThread: TThread): Boolean;
    /// <summary>Die Threads der Liste; AClear leert sie dabei.</summary>
    function Snapshot(AClear: Boolean): TArray<TThread>;
    /// <summary>Was im Hauptthread nach dem Ende von AThread läuft: ADone unter der Sicherung von AFeature, dann
    /// AOwner.Finished; nichts mehr, sobald AAlive nach Stop nicht mehr lebt.</summary>
    class function Delivery(const AAlive: IAtlasBackgroundJobsAlive; AOwner: TAtlasBackgroundJobs;
      AFeature: TAtlasFeature; AThread: TThread; const ADone: TProc): TThreadProcedure; static;
  public
    /// <summary>AModule: Package, in dem der Code der Arbeit (AWork, ADone) liegt (im Package HInstance);
    /// AFeature: Sicherung, unter der ADone läuft.</summary>
    constructor Create(AModule: HMODULE; AFeature: TAtlasFeature);
    /// <summary>Stop mit cDestroyStopMs; Threads, die dann noch laufen, gibt TAtlasOverdueThreads nach ihrem Ende frei.
    /// </summary>
    destructor Destroy; override;
    /// <summary>AWork im Hintergrund, danach ADone im Hauptthread (nicht nach Stop). Aus dem Hauptthread
    /// aufrufen; nach Stop wirkungslos. False, wenn nichts gestartet wurde (dann kommt auch ADone nie).</summary>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <summary>Keine weiteren Ergebnisse; laufende Prozesse abbrechen und höchstens AMs auf die Threads warten.
    /// True, wenn alle beendet sind. Überfällige gehen an TAtlasOverdueThreads.</summary>
    function Stop(AMs: Cardinal): Boolean;
    /// <summary>Laufende oder noch nicht zugestellte Aufträge.</summary>
    function Pending: Integer;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Diagnostics.WorkerSlot;

type
  TJobsAlive = class(TInterfacedObject, IAtlasBackgroundJobsAlive)
  private
    FAlive: Boolean;
  public
    constructor Create;
    function Alive: Boolean;
    procedure Kill;
  end;

{ TJobsAlive }

constructor TJobsAlive.Create;
begin
  inherited Create;
  FAlive := True;
end;

function TJobsAlive.Alive: Boolean;
begin
  Result := FAlive;
end;

procedure TJobsAlive.Kill;
begin
  FAlive := False;
end;

{ TAtlasBackgroundJobs }

constructor TAtlasBackgroundJobs.Create(AModule: HMODULE; AFeature: TAtlasFeature);
begin
  inherited Create;
  FModule := AModule;
  FFeature := AFeature;
  FLock := TCriticalSection.Create;
  FThreads := TList<TThread>.Create;
  FAlive := TJobsAlive.Create;
end;

destructor TAtlasBackgroundJobs.Destroy;
begin
  Stop(cDestroyStopMs);
  FThreads.Free;
  FLock.Free;
  inherited;
end;

function TAtlasBackgroundJobs.Snapshot(AClear: Boolean): TArray<TThread>;
begin
  FLock.Enter;
  try
    Result := FThreads.ToArray;
    if AClear then
    begin
      FThreads.Clear;
    end;
  finally
    FLock.Leave;
  end;
end;

function TAtlasBackgroundJobs.Take(AThread: TThread): Boolean;
begin
  FLock.Enter;
  try
    Result := FThreads.Remove(AThread) >= 0;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasBackgroundJobs.Finished(AThread: TThread);
begin
  // Im Hauptthread, aus dem zugestellten Ergebnis: Der Thread ist am Ende seiner Arbeit.
  if Take(AThread) then
  begin
    AThread.WaitFor;
    AThread.Free;
  end;
end;

class function TAtlasBackgroundJobs.Delivery(const AAlive: IAtlasBackgroundJobsAlive; AOwner: TAtlasBackgroundJobs;
  AFeature: TAtlasFeature; AThread: TThread; const ADone: TProc): TThreadProcedure;
begin
  Result :=
    procedure
    begin
      // Nach Stop gehört der Thread nicht mehr diesem Objekt, und der Aufrufer ist womöglich schon frei.
      if not AAlive.Alive then
      begin
        Exit;
      end;
      try
        if Assigned(ADone) then
        begin
          // Eingereiht über TThread.Queue mit dem eigenen Thread (Stop entfernt es), darum hier die Sicherung.
          TAtlasGuard.Run(AFeature, ADone);
        end;
      finally
        AOwner.Finished(AThread);
      end;
    end;
end;

function TAtlasBackgroundJobs.Run(const AWork, ADone: TProc): Boolean;
var
  mThread: TThread;
  mWork, mDone: TProc;
  mAlive: IAtlasBackgroundJobsAlive;
  mOwner: TAtlasBackgroundJobs;
  mFeature: TAtlasFeature;
begin
  Result := False;
  if FStopped then
  begin
    Exit;
  end;
  mWork := AWork;
  mDone := ADone;
  mAlive := FAlive;
  mOwner := Self;
  mFeature := FFeature;
  mThread := TThread.CreateAnonymousThread(
    procedure
    var
      mCurrent: TThread;
    begin
      try
        mWork();
      except
        // Die Arbeit meldet ihre Fehler selbst; ADone kommt trotzdem.
        on E: Exception do
          TAtlasGuard.Log('Hintergrundarbeit: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      end;
      if TThread.CheckTerminated then
      begin
        Exit;
      end;
      mCurrent := TThread.Current;
      TThread.Queue(mCurrent, Delivery(mAlive, mOwner, mFeature, mCurrent, mDone));
    end);
  mThread.FreeOnTerminate := False;
  FLock.Enter;
  try
    FThreads.Add(mThread);
  finally
    FLock.Leave;
  end;
  mThread.Start;
  Result := True;
end;

function TAtlasBackgroundJobs.Stop(AMs: Cardinal): Boolean;
var
  mThreads: TArray<TThread>;
  mThread: TThread;
begin
  FStopped := True;
  FAlive.Kill;
  mThreads := Snapshot(True);
  for mThread in mThreads do
  begin
    mThread.Terminate;
    // Noch nicht zugestellte Ergebnisse verwerfen.
    TThread.RemoveQueuedEvents(mThread);
  end;
  Result := TAtlasShutdown.WaitForThreads(mThreads, AMs);
  for mThread in mThreads do
  begin
    // Ein Ergebnis kann zwischen RemoveQueuedEvents und dem Ende noch eingereiht worden sein.
    TThread.RemoveQueuedEvents(mThread);
    if mThread.Finished then
    begin
      mThread.Free;
    end
    else
    begin
      TAtlasOverdueThreads.Adopt(mThread, FModule);
    end;
  end;
end;

function TAtlasBackgroundJobs.Pending: Integer;
begin
  Result := Length(Snapshot(False));
end;

end.
