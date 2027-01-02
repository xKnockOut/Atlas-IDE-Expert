/// <summary>Hält den Namensindex der Bibliothek (#4020) und baut ihn im Hintergrund auf: Anfragen warten nie, der
/// Cache wird geteilt.</summary>
/// <remarks>
/// Namensindex der Bibliothek im Hintergrund (#4020):
/// - Je Symbolsatz (Plattform, Delphi-Version) gibt es einen Stand, höchstens cMaxStates; der am längsten nicht
///   gefragte weicht. Zwei Projekte verschiedener Plattformen verdrängen so einander nicht.
/// - Current antwortet sofort mit dem fertigen Schnappschuss. Gehört er zu einer anderen Dateiliste oder einem anderen
///   Symbolsatz, kommt er trotzdem mit: Die Namen der Bibliothek ändern sich dabei kaum, und eine leere Liste
///   hülfe niemandem. Dann startet ein neuer Aufbau, wenn AMayStart es erlaubt (der Aufrufer wartet, bis die Stufen
///   des Index durch sind) und kein Aufbau läuft. Ein laufender Aufbau zu einer anderen Liste desselben Symbolsatzes
///   wird abgebrochen, einer zu einem anderen Symbolsatz läuft zu Ende.
/// - Ein Aufbau übernimmt den vorigen Stand, wenn er mit denselben Symbolen gelesen ist, sonst die Cache-Datei der
///   Plattform, und liest nur neue und geänderte Units; danach schreibt er die Cache-Datei neu, wenn sich etwas
///   geändert hat. Ein zweiter Start liest so nur den Cache.
/// - Refresh gleicht einen fertigen Stand noch einmal mit den Dateien ab: Eine während der Sitzung aktualisierte
///   Komponente behält oft ihre Dateinamen, und dann ändert sich die Dateiliste nicht.
/// - Scheitert ein Aufbau oder das Lesen einzelner Units, versucht es nach RetryMs die nächste Anfrage noch einmal.
/// - Höchstens ein Arbeiter; Freigeben bricht ihn ab und wartet auf ihn.
/// Protokoll je Aufbau: index stage=libraryNames units=… names=… scanned=… reused=… missing=… ms=… cacheKb=….
/// </remarks>
unit Atlas.Common.Index.LibraryNameStore;

interface

uses
  System.Classes,
  System.Diagnostics,
  System.Generics.Collections,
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
    /// <summary>So viele Millisekunden nach einem Fehler darf eine Anfrage es noch einmal versuchen.</summary>
    RetryMs: Int64;
  end;

  /// <summary>Fertiger Stand und höchstens ein laufender Aufbau; threadsicher.</summary>
  TLibraryNameStore = class
  public const
    /// <summary>Vorschlag für RetryMs: selten genug für ein Laufwerk, das gerade fehlt.</summary>
    cRetryMs = 60000;
    /// <summary>So viele Symbolsätze bleiben im Speicher.</summary>
    cMaxStates = 3;
  private type
    /// <summary>Fertiger Stand eines Symbolsatzes.</summary>
    TState = record
      /// <summary>Symbole und Cache-Datei (BasisOf): Andere bedingte Zweige, andere Namen.</summary>
      Basis: string;
      /// <summary>Schlüssel von Dateiliste und Basis; '' = mit den Dateien abgleichen, sobald es geht.</summary>
      Key: string;
      /// <summary>False nach Forget: Nur noch Antwort, bis alles neu gelesen ist.</summary>
      Reusable: Boolean;
      Names: TLibraryNames;
    end;
  private
    FSetup: TLibraryNameStoreSetup;
    /// <summary>Schützt alle Felder darunter.</summary>
    FLock: TObject;
    FWorker: TThread;
    FRunning: Boolean;
    FRunningKey: string;
    FRunningBasis: string;
    FCancel: Boolean;
    /// <summary>Seit dem letzten Start vergessen: Der laufende Aufbau gilt nicht mehr, der nächste liest die
    /// Cache-Datei nicht.</summary>
    FForgotten: Boolean;
    /// <summary>Fertige Stände, der zuletzt gefragte zuerst.</summary>
    FStates: TArray<TState>;
    /// <summary>Schlüssel gescheiterter Aufbauten und die Zeit seitdem: nicht gleich noch einmal versuchen.</summary>
    FFailures: TDictionary<string, TStopwatch>;
    FBuilds: Integer;
    // Zuletzt gefragte Dateiliste und ihr Schlüssel: Die Vervollständigung fragt je Anfrage mit derselben Liste;
    // die gehaltene Referenz macht den Vergleich über die Adresse sicher.
    FKeyFiles: TArray<TLibraryNameFile>;
    FKeyOfFiles: string;
    /// <summary>Schlüssel von AFiles, gemerkt für dieselbe Liste; der Aufrufer hält FLock.</summary>
    function KeyOf(const AFiles: TArray<TLibraryNameFile>): string;
    /// <summary>Soll der laufende Aufbau aufhören?</summary>
    function Cancelled: Boolean;
    /// <summary>Stelle des Stands zu ABasis in FStates, -1 ohne; der Aufrufer hält FLock.</summary>
    function StateOf(const ABasis: string): Integer;
    /// <summary>Setzt den Stand AState an den Anfang von FStates, an die Stelle des bisherigen zu seiner Basis; der
    /// Aufrufer hält FLock.</summary>
    procedure PutFirst(const AState: TState);
    /// <summary>Ist der Aufbau zu AKey vor weniger als RetryMs gescheitert? Der Aufrufer hält FLock.</summary>
    function FailedRecently(const AKey: string): Boolean;
    /// <summary>Schlüssel von Dateiliste und Basis ABasis der Quelle ASource; '' ohne Dateien. Der Aufrufer hält
    /// FLock.</summary>
    function SourceKey(const ASource: TLibraryNameSource; const ABasis: string): string;
    /// <summary>Current für einen Aufrufer, der FLock hält.</summary>
    function CurrentLocked(const ASource: TLibraryNameSource; AMayStart: Boolean): TLibraryNames;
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
    /// <summary>Übernimmt das Ergebnis eines Aufbaus mit Schlüssel AKey und Basis ABasis (nicht nach Abbruch). Sind
    /// darin Units gescheitert (AStats), gilt es bis zum nächsten Versuch.</summary>
    procedure Finish(const AKey, ABasis: string; const AUnits: TArray<TLibraryNameUnit>;
      const AStats: TLibraryNameStats);
    /// <summary>Merkt den Fehler AMessage des Aufbaus zu AKey.</summary>
    procedure Fail(const AKey, AMessage: string);
    /// <summary>Startet den Arbeiter zu ASource mit Schlüssel AKey und Basis ABasis; der Aufrufer hält FLock, es läuft
    /// keiner.</summary>
    procedure Start(const ASource: TLibraryNameSource; const AKey, ABasis: string);
  public
    /// <summary>Leerer Namensindex ohne Aufbau.</summary>
    constructor Create(const ASetup: TLibraryNameStoreSetup);
    /// <summary>Bricht einen laufenden Aufbau ab und wartet auf ihn.</summary>
    destructor Destroy; override;
    /// <summary>Fertiger Namensindex, auch zu einer früheren Dateiliste; leer vor dem ersten Aufbau. Startet den
    /// Aufbau zu ASource, wenn AMayStart und der fertige Stand nicht dazu gehört. Wartet nie.</summary>
    function Current(const ASource: TLibraryNameSource; AMayStart: Boolean): TLibraryNames;
    /// <summary>Gleicht den Stand zu ASource im Hintergrund mit den Dateien ab, auch wenn er schon dazu gehört oder ein
    /// Aufbau dazu gerade gescheitert ist. Gelesen werden nur neue und geänderte Units. Wartet nie.</summary>
    procedure Refresh(const ASource: TLibraryNameSource);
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
  FFailures := TDictionary<string, TStopwatch>.Create;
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
  FFailures.Free;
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
  Finish(AKey, BasisOf(ASource), mUnits, mStats);
  if Assigned(FSetup.Log) and not mStats.Cancelled then
  begin
    if mStats.Failed > 0 then
    begin
      FSetup.Log(Format('index stage=libraryNames failed units=%d first: %s', [mStats.Failed, mStats.Error]));
    end;
    FSetup.Log(Format('index stage=libraryNames units=%d names=%d scanned=%d reused=%d missing=%d ms=%d cacheKb=%d',
      [mStats.Units, mStats.Names, mStats.Scanned, mStats.Reused, mStats.Missing, mWatch.ElapsedMilliseconds,
      mCacheChars div 1024]));
  end;
end;

function TLibraryNameStore.StateOf(const ABasis: string): Integer;
begin
  Result := High(FStates);
  while (Result >= 0) and (FStates[Result].Basis <> ABasis) do
  begin
    Dec(Result);
  end;
end;

procedure TLibraryNameStore.PutFirst(const AState: TState);
var
  mStates: TArray<TState>;
  mState: TState;
  mCount: Integer;
begin
  SetLength(mStates, cMaxStates);
  mStates[0] := AState;
  mCount := 1;
  for mState in FStates do
  begin
    if (mState.Basis <> AState.Basis) and (mCount < cMaxStates) then
    begin
      mStates[mCount] := mState;
      Inc(mCount);
    end;
  end;
  SetLength(mStates, mCount);
  FStates := mStates;
end;

function TLibraryNameStore.FailedRecently(const AKey: string): Boolean;
var
  mSince: TStopwatch;
begin
  Result := FFailures.TryGetValue(AKey, mSince) and (mSince.ElapsedMilliseconds < FSetup.RetryMs);
end;

procedure TLibraryNameStore.Finish(const AKey, ABasis: string; const AUnits: TArray<TLibraryNameUnit>;
  const AStats: TLibraryNameStats);
var
  mState: TState;
begin
  mState := Default(TState);
  // Den Schnappschuss außerhalb der Sperre bauen: Current soll nicht auf ihn warten.
  if not AStats.Cancelled then
  begin
    mState.Names := TLibraryNameIndex.Snapshot(AUnits);
  end;
  TMonitor.Enter(FLock);
  try
    // Kam Forget nach dem Lesen, gilt der Stand nicht als fertig.
    if not AStats.Cancelled and not FForgotten then
    begin
      mState.Basis := ABasis;
      mState.Key := AKey;
      mState.Reusable := True;
      FFailures.Remove(AKey);
      if AStats.Failed > 0 then
      begin
        mState.Key := '';
        FFailures.Add(AKey, TStopwatch.StartNew);
      end;
      PutFirst(mState);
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
    FFailures.AddOrSetValue(AKey, TStopwatch.StartNew);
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

procedure TLibraryNameStore.Start(const ASource: TLibraryNameSource; const AKey, ABasis: string);
var
  mSource: TLibraryNameSource;
  mKey, mKnownFile: string;
  mDone: TArray<TLibraryNameUnit>;
  mState: Integer;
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
  mKnownFile := ASource.CacheFile;
  if FForgotten then
  begin
    mKnownFile := '';
  end;
  mState := StateOf(ABasis);
  if mState >= 0 then
  begin
    if FStates[mState].Reusable then
    begin
      mDone := FStates[mState].Names.Units;
    end
    else
    begin
      // Vergessen, ehe ein Aufbau zu einem anderen Symbolsatz begann: auch hier nicht aus der Cache-Datei.
      mKnownFile := '';
    end;
  end;
  FRunning := True;
  FRunningKey := AKey;
  FRunningBasis := ABasis;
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

function TLibraryNameStore.SourceKey(const ASource: TLibraryNameSource; const ABasis: string): string;
begin
  Result := KeyOf(ASource.Files);
  if Result <> '' then
  begin
    Result := Result + '|' + ABasis;
  end;
end;

function TLibraryNameStore.CurrentLocked(const ASource: TLibraryNameSource; AMayStart: Boolean): TLibraryNames;
var
  mKey, mBasis: string;
  mState: Integer;
begin
  Result := Default(TLibraryNames);
  mBasis := BasisOf(ASource);
  mKey := SourceKey(ASource, mBasis);
  mState := StateOf(mBasis);
  if mState > 0 then
  begin
    PutFirst(FStates[mState]);
    mState := 0;
  end;
  if Length(FStates) > 0 then
  begin
    // Ohne Stand zu diesem Symbolsatz der zuletzt gefragte.
    Result := FStates[0].Names;
  end;
  if (mKey = '') or ((mState = 0) and (FStates[0].Key = mKey)) or FailedRecently(mKey) then
  begin
    Exit;
  end;
  if FRunning then
  begin
    if (FRunningKey <> mKey) and (FRunningBasis = mBasis) then
    begin
      FCancel := True;
    end;
  end
  else if AMayStart then
  begin
    Start(ASource, mKey, mBasis);
  end;
end;

function TLibraryNameStore.Current(const ASource: TLibraryNameSource; AMayStart: Boolean): TLibraryNames;
begin
  TMonitor.Enter(FLock);
  try
    Result := CurrentLocked(ASource, AMayStart);
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TLibraryNameStore.Refresh(const ASource: TLibraryNameSource);
var
  mBasis: string;
  mState: Integer;
begin
  TMonitor.Enter(FLock);
  try
    mBasis := BasisOf(ASource);
    FFailures.Remove(SourceKey(ASource, mBasis));
    mState := StateOf(mBasis);
    if mState >= 0 then
    begin
      FStates[mState].Key := '';
    end;
    CurrentLocked(ASource, True);
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TLibraryNameStore.Forget;
var
  mIndex: Integer;
begin
  TMonitor.Enter(FLock);
  try
    FCancel := True;
    FForgotten := True;
    FFailures.Clear;
    for mIndex := 0 to High(FStates) do
    begin
      FStates[mIndex].Key := '';
      FStates[mIndex].Reusable := False;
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
