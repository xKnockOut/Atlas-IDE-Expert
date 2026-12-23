/// <summary>Liest Unit-Dateikataloge (#4019) im Hintergrund: Anfragen warten höchstens kurz, auch wenn ein
/// Netzlaufwerk nicht antwortet.</summary>
/// <remarks>
/// Lesen der Unit-Dateikataloge im Hintergrund (#4019):
/// - Files antwortet mit dem gelesenen Katalog sofort. Sonst startet das Lesen und Files wartet höchstens AWaitMs:
///   Lokale Ordner sind meist in dieser Zeit gelesen, bei einem Netzlaufwerk kommt die Antwort leer, und der Aufrufer
///   zeigt bis dahin nur, was er ohne den Katalog kennt. Ist die Wartezeit einmal abgelaufen, antwortet Files für
///   diesen Katalog bis zum Ende des Lesens sofort: Sonst stockte bei einem hängenden Laufwerk jeder Tastendruck.
/// - Load liest vor und meldet die fertige Liste im Hintergrund-Thread.
/// - Ein Arbeiter, der die Aufträge nacheinander erledigt und danach endet; jeder Katalog steht höchstens einmal für
///   Files in der Schlange. Freigeben bricht nach dem Ordner ab, der gerade gelesen wird, und wartet darauf.
/// Protokoll je gelesenem Katalog: index stage=unitFiles units=… ms=….</remarks>
unit Atlas.Common.Projects.UnitFileLoader;

interface

uses
  System.Classes,
  System.Generics.Collections,
  Atlas.Common.Projects.Contract.UnitLookup;

type
  /// <summary>Meldet den gelesenen Katalog.</summary>
  TUnitFilesReady = reference to procedure(const AFiles: TArray<TUnitFileEntry>);
  /// <summary>Meldet eine Zeile fürs Protokoll.</summary>
  TUnitFileLoaderLog = reference to procedure(const AMessage: string);

  /// <summary>Liest Unit-Dateikataloge nacheinander in einem Hintergrund-Thread.</summary>
  TUnitFileLoader = class
  private type
    /// <summary>Ein Katalog, der gelesen werden soll.</summary>
    TJob = record
      Catalog: IUnitFileCatalog;
      /// <summary>Optional; auch dann gerufen, wenn der Katalog schon gelesen war.</summary>
      OnReady: TUnitFilesReady;
    end;
  private
    FLog: TUnitFileLoaderLog;
    /// <summary>Schützt alle Felder darunter; PulseAll nach jedem Auftrag.</summary>
    FLock: TObject;
    FJobs: TList<TJob>;
    /// <summary>Katalog, den der Arbeiter gerade liest; nil ohne.</summary>
    FCurrent: IUnitFileCatalog;
    /// <summary>Anstehende Kataloge, auf die schon eine Anfrage vergeblich gewartet hat.</summary>
    FWaitedFor: TList<IUnitFileCatalog>;
    FWorker: TThread;
    FRunning: Boolean;
    FStopped: Boolean;
    /// <summary>Soll der Arbeiter aufhören?</summary>
    function Stopped: Boolean;
    /// <summary>Wird ACatalog gerade gelesen oder steht er an? Der Aufrufer hält FLock.</summary>
    function PendingLocked(const ACatalog: IUnitFileCatalog): Boolean;
    /// <summary>Hängt den Auftrag an und startet den Arbeiter, wenn keiner läuft; der Aufrufer hält FLock.</summary>
    procedure AddLocked(const ACatalog: IUnitFileCatalog; const AOnReady: TUnitFilesReady);
    /// <summary>Wartet, bis ACatalog gelesen ist, höchstens AWaitMs und nur, wenn darauf noch keine Anfrage
    /// vergeblich gewartet hat; der Aufrufer hält FLock.</summary>
    procedure AwaitLocked(const ACatalog: IUnitFileCatalog; AWaitMs: Cardinal);
    /// <summary>Beendet den vorigen Auftrag und holt den nächsten; False = der Arbeiter ist fertig.</summary>
    function NextJob(out AJob: TJob): Boolean;
    /// <summary>Liest den Katalog aus AJob und meldet ihn; Fehler gehen ins Protokoll.</summary>
    procedure Run(const AJob: TJob);
    /// <summary>Arbeitet die Aufträge ab (Hintergrund-Thread).</summary>
    procedure Work;
  public
    /// <summary>ALog darf nil sein.</summary>
    constructor Create(const ALog: TUnitFileLoaderLog);
    /// <summary>Verwirft die Aufträge, bricht den laufenden ab und wartet auf ihn.</summary>
    destructor Destroy; override;
    /// <summary>Unit-Dateien aus ACatalog; leer, wenn er nicht binnen AWaitMs gelesen ist oder nil ist. Lief die
    /// Wartezeit für ihn schon einmal ab, wartet die Anfrage bis zum Ende des Lesens nicht mehr.</summary>
    function Files(const ACatalog: IUnitFileCatalog; AWaitMs: Cardinal): TArray<TUnitFileEntry>;
    /// <summary>Liest ACatalog im Hintergrund und ruft danach dort AOnReady; wartet nicht.</summary>
    procedure Load(const ACatalog: IUnitFileCatalog; const AOnReady: TUnitFilesReady);
    /// <summary>Wartet, bis alle Aufträge erledigt sind.</summary>
    procedure WaitIdle;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  System.Math;

const
  /// <summary>Höchstens so lange am Stück warten und dann neu nachsehen.</summary>
  cWaitSliceMs = 1000;

{ TUnitFileLoader }

constructor TUnitFileLoader.Create(const ALog: TUnitFileLoaderLog);
begin
  inherited Create;
  FLog := ALog;
  FLock := TObject.Create;
  FJobs := TList<TJob>.Create;
  FWaitedFor := TList<IUnitFileCatalog>.Create;
end;

destructor TUnitFileLoader.Destroy;
begin
  TMonitor.Enter(FLock);
  try
    FStopped := True;
    FJobs.Clear;
  finally
    TMonitor.Exit(FLock);
  end;
  WaitIdle;
  FWorker.Free;
  FWaitedFor.Free;
  FJobs.Free;
  FLock.Free;
  inherited Destroy;
end;

function TUnitFileLoader.Stopped: Boolean;
begin
  TMonitor.Enter(FLock);
  try
    Result := FStopped;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TUnitFileLoader.PendingLocked(const ACatalog: IUnitFileCatalog): Boolean;
var
  mJob: TJob;
begin
  Result := FCurrent = ACatalog;
  for mJob in FJobs do
  begin
    Result := Result or (mJob.Catalog = ACatalog);
  end;
end;

procedure TUnitFileLoader.AddLocked(const ACatalog: IUnitFileCatalog; const AOnReady: TUnitFilesReady);
var
  mJob: TJob;
begin
  mJob.Catalog := ACatalog;
  mJob.OnReady := AOnReady;
  FJobs.Add(mJob);
  if FRunning then
  begin
    Exit;
  end;
  // Der vorige Arbeiter ist fertig (FRunning = False) und braucht FLock nicht mehr: WaitFor kehrt sofort zurück.
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  FRunning := True;
  FWorker := TThread.CreateAnonymousThread(
    procedure
    begin
      Work;
    end);
  FWorker.FreeOnTerminate := False;
  FWorker.Start;
end;

function TUnitFileLoader.NextJob(out AJob: TJob): Boolean;
begin
  AJob := Default(TJob);
  TMonitor.Enter(FLock);
  try
    FWaitedFor.Remove(FCurrent);
    FCurrent := nil;
    Result := not FStopped and (FJobs.Count > 0);
    if Result then
    begin
      AJob := FJobs[0];
      FJobs.Delete(0);
      FCurrent := AJob.Catalog;
    end;
    FRunning := Result;
    TMonitor.PulseAll(FLock);
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TUnitFileLoader.Run(const AJob: TJob);
var
  mWatch: TStopwatch;
  mFiles: TArray<TUnitFileEntry>;
begin
  try
    mWatch := TStopwatch.StartNew;
    if not AJob.Catalog.TryUnitFiles(mFiles) then
    begin
      AJob.Catalog.ReadUnitFiles(
        function: Boolean
        begin
          Result := Stopped;
        end);
      if not AJob.Catalog.TryUnitFiles(mFiles) then
      begin
        Exit;
      end;
      if Assigned(FLog) then
      begin
        FLog(Format('index stage=unitFiles units=%d ms=%d', [Length(mFiles), mWatch.ElapsedMilliseconds]));
      end;
    end;
    if Assigned(AJob.OnReady) then
    begin
      AJob.OnReady(mFiles);
    end;
  except
    // Die nächste Anfrage versucht es noch einmal; die übrigen Aufträge laufen weiter.
    on E: Exception do
    begin
      if Assigned(FLog) then
      begin
        FLog('index stage=unitFiles failed: ' + E.Message);
      end;
    end;
  end;
end;

procedure TUnitFileLoader.Work;
var
  mJob: TJob;
begin
  while NextJob(mJob) do
  begin
    Run(mJob);
  end;
end;

procedure TUnitFileLoader.AwaitLocked(const ACatalog: IUnitFileCatalog; AWaitMs: Cardinal);
var
  mWatch: TStopwatch;
  mRemaining: Int64;
begin
  if (AWaitMs = 0) or FWaitedFor.Contains(ACatalog) then
  begin
    Exit;
  end;
  mWatch := TStopwatch.StartNew;
  mRemaining := AWaitMs;
  while PendingLocked(ACatalog) and (mRemaining > 0) do
  begin
    TMonitor.Wait(FLock, Cardinal(Min(mRemaining, cWaitSliceMs)));
    mRemaining := AWaitMs - mWatch.ElapsedMilliseconds;
  end;
  // Eine zweite Anfrage kann zugleich gewartet haben.
  if PendingLocked(ACatalog) and not FWaitedFor.Contains(ACatalog) then
  begin
    FWaitedFor.Add(ACatalog);
  end;
end;

function TUnitFileLoader.Files(const ACatalog: IUnitFileCatalog; AWaitMs: Cardinal): TArray<TUnitFileEntry>;
begin
  Result := nil;
  if (ACatalog = nil) or ACatalog.TryUnitFiles(Result) then
  begin
    Exit;
  end;
  TMonitor.Enter(FLock);
  try
    if not PendingLocked(ACatalog) then
    begin
      AddLocked(ACatalog, nil);
    end;
    AwaitLocked(ACatalog, AWaitMs);
  finally
    TMonitor.Exit(FLock);
  end;
  ACatalog.TryUnitFiles(Result);
end;

procedure TUnitFileLoader.Load(const ACatalog: IUnitFileCatalog; const AOnReady: TUnitFilesReady);
begin
  if ACatalog = nil then
  begin
    Exit;
  end;
  TMonitor.Enter(FLock);
  try
    AddLocked(ACatalog, AOnReady);
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TUnitFileLoader.WaitIdle;
begin
  TMonitor.Enter(FLock);
  try
    while FRunning do
    begin
      TMonitor.Wait(FLock, cWaitSliceMs);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

end.
