/// <summary>Hält den Namensindex der Bibliothek (#4020) und baut ihn im Hintergrund auf: Anfragen warten nie, der
/// Cache wird geteilt.</summary>
/// <remarks>
/// Namensindex der Bibliothek im Hintergrund (#4020):
/// - Current antwortet sofort mit dem fertigen Schnappschuss. Gehört er zu einer anderen Dateiliste (anderes Projekt,
///   andere Plattform), kommt er trotzdem mit: Die Namen der Bibliothek ändern sich dabei kaum, und eine leere Liste
///   hülfe niemandem. Dann startet ein neuer Aufbau, wenn AMayStart es erlaubt (der Aufrufer wartet, bis die Stufen
///   des Index durch sind) und kein Aufbau läuft. Ein laufender Aufbau zu einer anderen Liste wird abgebrochen.
/// - Ein Aufbau übernimmt den vorigen Stand, ohne ihn die Cache-Datei, und liest nur neue und geänderte Units; danach
///   schreibt er die Cache-Datei neu, wenn sich etwas geändert hat. Ein zweiter Start liest so nur den Cache.
/// - Höchstens ein Arbeiter; Freigeben bricht ihn ab und wartet auf ihn.
/// Protokoll je Aufbau: index stage=libraryNames units=… names=… scanned=… reused=… missing=… ms=… cacheKb=….
/// </remarks>
unit Atlas.Common.Index.LibraryNameStore;

interface

uses
  System.Classes,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.LibraryNames;

type
  /// <summary>Schreibt AText nach AFileName (Ordner anlegen); False bei Fehler.</summary>
  TLibraryNameWriteText = reference to function(const AFileName, AText: string): Boolean;
  /// <summary>Meldet eine Zeile fürs Protokoll.</summary>
  TLibraryNameLog = reference to procedure(const AMessage: string);

  /// <summary>Dateizugriff und Protokoll des Namensindex.</summary>
  TLibraryNameStoreSetup = record
    /// <summary>Lesen der Units und der Cache-Datei, Stand der Units.</summary>
    Io: TLibraryNameIo;
    /// <summary>Schreiben der Cache-Datei; nil = ohne Cache-Datei.</summary>
    WriteText: TLibraryNameWriteText;
    /// <summary>Optional.</summary>
    Log: TLibraryNameLog;
  end;

  TLibraryNameStore = class
  private
    FSetup: TLibraryNameStoreSetup;
    /// <summary>Schützt alle Felder darunter.</summary>
    FLock: TObject;
    FWorker: TThread;
    FRunning: Boolean;
    FRunningKey: string;
    FCancel: Boolean;
    FDoneKey: string;
    FDone: TLibraryNames;
    /// <summary>Schlüssel eines gescheiterten Aufbaus: nicht gleich noch einmal versuchen.</summary>
    FFailedKey: string;
    FBuilds: Integer;
    // Zuletzt gefragte Dateiliste und ihr Schlüssel: Die Vervollständigung fragt je Anfrage mit derselben Liste;
    // die gehaltene Referenz macht den Vergleich über die Adresse sicher.
    FKeyFiles: TArray<TLibraryNameFile>;
    FKeyOfFiles: string;
    /// <summary>Schlüssel von AFiles, gemerkt für dieselbe Liste; der Aufrufer hält FLock.</summary>
    function KeyOf(const AFiles: TArray<TLibraryNameFile>): string;
    /// <summary>Soll der laufende Aufbau aufhören?</summary>
    function Cancelled: Boolean;
    /// <summary>Bekannter Stand für einen Aufbau: der fertige Schnappschuss, sonst die Cache-Datei ACacheFile.
    /// </summary>
    function KnownUnits(const ADone: TArray<TLibraryNameUnit>; const ACacheFile: string): TArray<TLibraryNameUnit>;
    /// <summary>Aufbau zu AFiles mit Schlüssel AKey im Hintergrund.</summary>
    procedure Build(const AFiles: TArray<TLibraryNameFile>; const ACacheFile, AKey: string;
      const ADone: TArray<TLibraryNameUnit>);
    /// <summary>Übernimmt das Ergebnis eines Aufbaus (nicht nach Abbruch).</summary>
    procedure Finish(const AKey: string; const AUnits: TArray<TLibraryNameUnit>; ACancelled: Boolean);
    /// <summary>Merkt den Fehler AMessage des Aufbaus zu AKey.</summary>
    procedure Fail(const AKey, AMessage: string);
    /// <summary>Startet den Arbeiter; der Aufrufer hält FLock, es läuft keiner.</summary>
    procedure Start(const AFiles: TArray<TLibraryNameFile>; const ACacheFile, AKey: string);
  public
    /// <summary>Leerer Namensindex ohne Aufbau.</summary>
    constructor Create(const ASetup: TLibraryNameStoreSetup);
    /// <summary>Bricht einen laufenden Aufbau ab und wartet auf ihn.</summary>
    destructor Destroy; override;
    /// <summary>Fertiger Namensindex, auch zu einer früheren Dateiliste; leer vor dem ersten Aufbau. Startet den
    /// Aufbau zu AFiles (Cache-Datei ACacheFile, '' = ohne), wenn AMayStart und der fertige Stand nicht dazu
    /// gehört. Wartet nie.</summary>
    function Current(const AFiles: TArray<TLibraryNameFile>; const ACacheFile: string;
      AMayStart: Boolean): TLibraryNames;
    /// <summary>Wartet, bis kein Aufbau mehr läuft.</summary>
    procedure WaitIdle;
    /// <summary>Zahl der fertigen Aufbauten.</summary>
    function Builds: Integer;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.Index.LibraryNameCache;

{ TLibraryNameStore }

constructor TLibraryNameStore.Create(const ASetup: TLibraryNameStoreSetup);
begin
  inherited Create;
  FSetup := ASetup;
  FLock := TObject.Create;
end;

destructor TLibraryNameStore.Destroy;
begin
  TMonitor.Enter(FLock);
  try
    FCancel := True;
  finally
    TMonitor.Exit(FLock);
  end;
  WaitIdle;
  FWorker.Free;
  FLock.Free;
  inherited Destroy;
end;

function TLibraryNameStore.Cancelled: Boolean;
begin
  TMonitor.Enter(FLock);
  try
    Result := FCancel;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TLibraryNameStore.KnownUnits(const ADone: TArray<TLibraryNameUnit>;
  const ACacheFile: string): TArray<TLibraryNameUnit>;
var
  mText: string;
begin
  Result := ADone;
  if (Length(Result) = 0) and (ACacheFile <> '') and FSetup.Io.ReadText(ACacheFile, mText) and
    not TLibraryNameCache.Read(mText, Result) then
  begin
    Result := nil;
  end;
end;

procedure TLibraryNameStore.Build(const AFiles: TArray<TLibraryNameFile>; const ACacheFile, AKey: string;
  const ADone: TArray<TLibraryNameUnit>);
var
  mWatch: TStopwatch;
  mKnown, mUnits: TArray<TLibraryNameUnit>;
  mStats: TLibraryNameStats;
  mCacheText: string;
begin
  mWatch := TStopwatch.StartNew;
  mKnown := KnownUnits(ADone, ACacheFile);
  mUnits := TLibraryNameIndex.Refresh(AFiles, mKnown, FSetup.Io,
    function: Boolean
    begin
      Result := Cancelled;
    end, mStats);
  mCacheText := '';
  if not mStats.Cancelled and (ACacheFile <> '') and Assigned(FSetup.WriteText) and
    ((mStats.Scanned > 0) or (mStats.Reused <> Length(mKnown))) then
  begin
    mCacheText := TLibraryNameCache.Write(mUnits);
    FSetup.WriteText(ACacheFile, mCacheText);
  end;
  Finish(AKey, mUnits, mStats.Cancelled);
  if Assigned(FSetup.Log) and not mStats.Cancelled then
  begin
    FSetup.Log(Format('index stage=libraryNames units=%d names=%d scanned=%d reused=%d missing=%d ms=%d cacheKb=%d',
      [mStats.Units, mStats.Names, mStats.Scanned, mStats.Reused, mStats.Missing, mWatch.ElapsedMilliseconds,
      Length(mCacheText) div 1024]));
  end;
end;

procedure TLibraryNameStore.Finish(const AKey: string; const AUnits: TArray<TLibraryNameUnit>;
  ACancelled: Boolean);
var
  mNames: TLibraryNames;
begin
  // Den Schnappschuss außerhalb der Sperre bauen: Current soll nicht auf ihn warten.
  mNames := Default(TLibraryNames);
  if not ACancelled then
  begin
    mNames := TLibraryNameIndex.Snapshot(AUnits);
  end;
  TMonitor.Enter(FLock);
  try
    if not ACancelled then
    begin
      FDone := mNames;
      FDoneKey := AKey;
      Inc(FBuilds);
    end;
    FRunning := False;
    FRunningKey := '';
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TLibraryNameStore.Fail(const AKey, AMessage: string);
begin
  TMonitor.Enter(FLock);
  try
    FFailedKey := AKey;
    FRunning := False;
    FRunningKey := '';
  finally
    TMonitor.Exit(FLock);
  end;
  if Assigned(FSetup.Log) then
  begin
    FSetup.Log('index stage=libraryNames failed: ' + AMessage);
  end;
end;

procedure TLibraryNameStore.Start(const AFiles: TArray<TLibraryNameFile>; const ACacheFile, AKey: string);
var
  mFiles: TArray<TLibraryNameFile>;
  mCacheFile, mKey: string;
  mDone: TArray<TLibraryNameUnit>;
begin
  // Der vorige Arbeiter ist fertig (FRunning = False), WaitFor kehrt sofort zurück.
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  mFiles := AFiles;
  mCacheFile := ACacheFile;
  mKey := AKey;
  mDone := FDone.Units;
  FRunning := True;
  FRunningKey := AKey;
  FCancel := False;
  FWorker := TThread.CreateAnonymousThread(
    procedure
    begin
      try
        Build(mFiles, mCacheFile, mKey, mDone);
      except
        on E: Exception do
        begin
          Fail(mKey, E.Message);
        end;
      end;
    end);
  FWorker.FreeOnTerminate := False;
  FWorker.Start;
end;

function TLibraryNameStore.KeyOf(const AFiles: TArray<TLibraryNameFile>): string;
begin
  if (Pointer(AFiles) <> Pointer(FKeyFiles)) or (FKeyOfFiles = '') then
  begin
    FKeyFiles := AFiles;
    FKeyOfFiles := TLibraryNameIndex.Key(AFiles);
  end;
  Result := FKeyOfFiles;
end;

function TLibraryNameStore.Current(const AFiles: TArray<TLibraryNameFile>; const ACacheFile: string;
  AMayStart: Boolean): TLibraryNames;
var
  mKey: string;
begin
  TMonitor.Enter(FLock);
  try
    mKey := KeyOf(AFiles);
    if mKey <> '' then
    begin
      mKey := mKey + '|' + ACacheFile;
    end;
    Result := FDone;
    if (mKey = '') or (mKey = FDoneKey) or (mKey = FFailedKey) then
    begin
      Exit;
    end;
    if FRunning and (FRunningKey <> mKey) then
    begin
      FCancel := True;
    end
    else if AMayStart and not FRunning then
    begin
      Start(AFiles, ACacheFile, mKey);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TLibraryNameStore.WaitIdle;
var
  mWorker: TThread;
begin
  TMonitor.Enter(FLock);
  try
    mWorker := FWorker;
  finally
    TMonitor.Exit(FLock);
  end;
  // Nur Current startet und gibt Arbeiter frei, und nur nach FRunning = False; warten ohne Sperre.
  if mWorker <> nil then
  begin
    mWorker.WaitFor;
  end;
end;

function TLibraryNameStore.Builds: Integer;
begin
  TMonitor.Enter(FLock);
  try
    Result := FBuilds;
  finally
    TMonitor.Exit(FLock);
  end;
end;

end.
