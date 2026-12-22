/// <summary>Hält den Namensindex der Bibliothek (#4020) und baut ihn im Hintergrund auf: Anfragen warten nie, der
/// Cache wird geteilt.</summary>
/// <remarks>
/// Namensindex der Bibliothek im Hintergrund (#4020):
/// - Current antwortet sofort mit dem fertigen Schnappschuss. Gehört er zu einer anderen Dateiliste (anderes Projekt,
///   andere Plattform), kommt er trotzdem mit: Die Namen der Bibliothek ändern sich dabei kaum, und eine leere Liste
///   hülfe niemandem. Dann startet ein neuer Aufbau, wenn AMayStart es erlaubt (der Aufrufer wartet, bis die Stufen
///   des Index durch sind) und kein Aufbau läuft. Ein laufender Aufbau zu einer anderen Liste wird abgebrochen.
/// - Ein Aufbau übernimmt den vorigen Stand, wenn er mit denselben Symbolen gelesen ist, sonst die Cache-Datei der
///   Plattform, und liest nur neue und geänderte Units; danach schreibt er die Cache-Datei neu, wenn sich etwas
///   geändert hat. Ein zweiter Start liest so nur den Cache.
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

  /// <summary>Fertiger Stand und höchstens ein laufender Aufbau; threadsicher.</summary>
  TLibraryNameStore = class
  private
    FSetup: TLibraryNameStoreSetup;
    /// <summary>Schützt alle Felder darunter.</summary>
    FLock: TObject;
    FWorker: TThread;
    FRunning: Boolean;
    FRunningKey: string;
    FCancel: Boolean;
    /// <summary>Seit dem letzten Start vergessen: Der laufende Aufbau gilt nicht mehr, der nächste liest die
    /// Cache-Datei nicht.</summary>
    FForgotten: Boolean;
    FDoneKey: string;
    /// <summary>Symbole und Cache-Datei des fertigen Stands (BasisOf): Andere bedingte Zweige, andere Namen.</summary>
    FDoneBasis: string;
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
    /// <summary>Bekannter Stand für einen Aufbau: der fertige Schnappschuss ADone, sonst die Cache-Datei ACacheFile.
    /// </summary>
    function KnownUnits(const ADone: TArray<TLibraryNameUnit>; const ACacheFile: string): TArray<TLibraryNameUnit>;
    /// <summary>Kam Forget seit dem letzten Start?</summary>
    function Forgotten: Boolean;
    /// <summary>Schreibt AUnits in die Cache-Datei ACacheFile, außer nach Forget; liefert die Zahl der Zeichen.</summary>
    function WriteCache(const ACacheFile: string; const AUnits: TArray<TLibraryNameUnit>): Integer;
    /// <summary>Aufbau zu ASource mit Schlüssel AKey im Hintergrund; bekannt sind ADone, sonst die Units aus
    /// AKnownFile ('' = keine).</summary>
    procedure Build(const ASource: TLibraryNameSource; const AKey: string; const ADone: TArray<TLibraryNameUnit>;
      const AKnownFile: string);
    /// <summary>Übernimmt das Ergebnis eines Aufbaus mit Schlüssel AKey und Basis ABasis (nicht nach Abbruch).
    /// </summary>
    procedure Finish(const AKey, ABasis: string; const AUnits: TArray<TLibraryNameUnit>; ACancelled: Boolean);
    /// <summary>Merkt den Fehler AMessage des Aufbaus zu AKey.</summary>
    procedure Fail(const AKey, AMessage: string);
    /// <summary>Startet den Arbeiter; der Aufrufer hält FLock, es läuft keiner.</summary>
    procedure Start(const ASource: TLibraryNameSource; const AKey: string);
  public
    /// <summary>Leerer Namensindex ohne Aufbau.</summary>
    constructor Create(const ASetup: TLibraryNameStoreSetup);
    /// <summary>Bricht einen laufenden Aufbau ab und wartet auf ihn.</summary>
    destructor Destroy; override;
    /// <summary>Fertiger Namensindex, auch zu einer früheren Dateiliste; leer vor dem ersten Aufbau. Startet den
    /// Aufbau zu ASource, wenn AMayStart und der fertige Stand nicht dazu gehört. Wartet nie.</summary>
    function Current(const ASource: TLibraryNameSource; AMayStart: Boolean): TLibraryNames;
    /// <summary>Die Cache-Dateien werden gleich gelöscht: Der nächste Aufbau liest alle Units neu, auch wenn eine
    /// Datei liegen bleibt. Bis er fertig ist, antwortet Current mit dem alten Stand; ein laufender Aufbau wird
    /// abgebrochen und hinterlässt keine gültige Cache-Datei.</summary>
    procedure Forget;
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

/// <summary>Symbole und Cache-Datei von ASource in einem Text.</summary>
function BasisOf(const ASource: TLibraryNameSource): string;
begin
  Result := String.Join(';', ASource.Defines) + '|' + ASource.CacheFile;
end;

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

function TLibraryNameStore.Forgotten: Boolean;
begin
  TMonitor.Enter(FLock);
  try
    Result := FForgotten;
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

function TLibraryNameStore.WriteCache(const ACacheFile: string; const AUnits: TArray<TLibraryNameUnit>): Integer;
var
  mText: string;
begin
  Result := 0;
  if (ACacheFile = '') or not Assigned(FSetup.WriteText) or Forgotten then
  begin
    Exit;
  end;
  mText := TLibraryNameCache.Write(AUnits);
  FSetup.WriteText(ACacheFile, mText);
  Result := Length(mText);
  if Forgotten then
  begin
    // Während des Schreibens vergessen: Die Datei kann nach dem Löschen entstanden sein.
    FSetup.WriteText(ACacheFile, '');
  end;
end;

procedure TLibraryNameStore.Build(const ASource: TLibraryNameSource; const AKey: string;
  const ADone: TArray<TLibraryNameUnit>; const AKnownFile: string);
var
  mWatch: TStopwatch;
  mKnown, mUnits: TArray<TLibraryNameUnit>;
  mStats: TLibraryNameStats;
  mCacheChars: Integer;
begin
  mWatch := TStopwatch.StartNew;
  mKnown := KnownUnits(ADone, AKnownFile);
  mUnits := TLibraryNameIndex.Refresh(ASource, mKnown, FSetup.Io,
    function: Boolean
    begin
      Result := Cancelled;
    end, mStats);
  mCacheChars := 0;
  if not mStats.Cancelled and ((mStats.Scanned > 0) or (mStats.Reused <> Length(mKnown))) then
  begin
    mCacheChars := WriteCache(ASource.CacheFile, mUnits);
  end;
  Finish(AKey, BasisOf(ASource), mUnits, mStats.Cancelled);
  if Assigned(FSetup.Log) and not mStats.Cancelled then
  begin
    FSetup.Log(Format('index stage=libraryNames units=%d names=%d scanned=%d reused=%d missing=%d ms=%d cacheKb=%d',
      [mStats.Units, mStats.Names, mStats.Scanned, mStats.Reused, mStats.Missing, mWatch.ElapsedMilliseconds,
      mCacheChars div 1024]));
  end;
end;

procedure TLibraryNameStore.Finish(const AKey, ABasis: string; const AUnits: TArray<TLibraryNameUnit>;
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
    // Kam Forget nach dem Lesen, gilt der Stand nicht als fertig.
    if not ACancelled and not FForgotten then
    begin
      FDone := mNames;
      FDoneKey := AKey;
      FDoneBasis := ABasis;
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

procedure TLibraryNameStore.Start(const ASource: TLibraryNameSource; const AKey: string);
var
  mSource: TLibraryNameSource;
  mKey, mKnownFile: string;
  mDone: TArray<TLibraryNameUnit>;
begin
  // Der vorige Arbeiter ist fertig (FRunning = False), WaitFor kehrt sofort zurück.
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  mSource := ASource;
  mKey := AKey;
  mDone := nil;
  if FDoneBasis = BasisOf(ASource) then
  begin
    mDone := FDone.Units;
  end;
  mKnownFile := ASource.CacheFile;
  if FForgotten then
  begin
    mKnownFile := '';
  end;
  FRunning := True;
  FRunningKey := AKey;
  FCancel := False;
  FForgotten := False;
  FWorker := TThread.CreateAnonymousThread(
    procedure
    begin
      try
        Build(mSource, mKey, mDone, mKnownFile);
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

function TLibraryNameStore.Current(const ASource: TLibraryNameSource; AMayStart: Boolean): TLibraryNames;
var
  mKey: string;
begin
  TMonitor.Enter(FLock);
  try
    mKey := KeyOf(ASource.Files);
    if mKey <> '' then
    begin
      mKey := mKey + '|' + BasisOf(ASource);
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
      Start(ASource, mKey);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TLibraryNameStore.Forget;
begin
  TMonitor.Enter(FLock);
  try
    FCancel := True;
    FForgotten := True;
    FDoneKey := '';
    FDoneBasis := '';
    FFailedKey := '';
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
