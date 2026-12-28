/// <summary>Befunde je Datei mit dem Stand des Speichers: nur geänderte Dateien werden neu gebaut.</summary>
/// <remarks>
/// Befunde je Datei mit dem Stand des Speichers (#909): nur geänderte Dateien
/// werden neu gebaut. Die Zeilen ungeöffneter Dateien liest TAtlasFindingLines
/// in einem eigenen Thread, nie der Hauptthread. Ohne VCL und Open Tools API.
/// </remarks>
unit Atlas.Plugin.Problems.FindingsCache;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Problems.Store,
  Atlas.Plugin.Problems.Findings;

type
  /// <summary>Befunde je Datei mit dem Stand des Speichers (TAtlasProblemStore.Stamp): Build baut nur Dateien
  /// neu, deren Stand sich geändert hat, und meldet, ob sich an der Auswahl überhaupt etwas geändert hat. So
  /// kostet ein neuer Befund in einer Datei nicht den Neuaufbau (und das Lesen von der Platte) aller Dateien.
  /// </summary>
  TAtlasFindingsCache = class
  private type
    TItem = record
      Stamp: Integer;
      Findings: TArray<TAtlasFinding>;
    end;
  private
    FItems: TDictionary<string, TItem>;
    FLastKeys: TArray<string>;
    FLastStamps: TArray<Integer>;
    FBuilt: Boolean;
    /// <summary>Nur die Einträge zu AKeys behalten: Der Speicher bleibt so groß wie die Liste.</summary>
    procedure Keep(const AKeys: TArray<string>);
  public
    /// <summary>Leerer Zwischenspeicher.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Befunde der Dateien AFiles (nil = alle Dateien des Speichers), wie TAtlasFindings.FromStore.
    /// AChanged = False: dieselben Dateien mit demselben Stand wie beim letzten Aufruf.</summary>
    function Build(AStore: TAtlasProblemStore; const AFiles: TArray<string>;
      const AReadLines: TFunc<string, TArray<string>>; out AChanged: Boolean): TArray<TAtlasFinding>;
    /// <summary>Alles vergessen; der nächste Build baut alle Dateien neu.</summary>
    procedure Clear;
    /// <summary>AFiles beim nächsten Build neu bauen (ihre Zeilen sind angekommen); der Build meldet dann eine
    /// Änderung.</summary>
    procedure Forget(const AFiles: TArray<string>);
  end;

  /// <summary>Zeitstempel einer Datei; False, wenn sie fehlt oder nicht lesbar ist.</summary>
  TAtlasFindingLinesStamp = reference to function(const AFileName: string; out AStamp: Int64): Boolean;
  /// <summary>Zeilen einer Datei von der Platte; nil, wenn sie nicht lesbar ist.</summary>
  TAtlasFindingLinesLoad = reference to function(const AFileName: string): TArray<string>;

  /// <summary>Zeilen ungeöffneter Dateien für die Spalte „Zeile“ des Fensters „Atlas-Prüfung“, gelesen in einem
  /// eigenen Thread. Vorher las jeder Neuaufbau die Dateien im Hauptthread von der Platte (bei großen Projekten
  /// und Netzlaufwerken Hänger von mehreren Sekunden). Lines liefert, was schon da ist, und stellt die Datei zum
  /// Lesen ein; der Thread liest nur Dateien, die fehlen oder deren Zeitstempel sich geändert hat, und meldet neue
  /// Zeilen über AOnLoaded (aus seinem Thread; der Aufrufer reiht sie in den Hauptthread ein und holt die Namen mit
  /// TakeLoaded). Der Zwischenspeicher bleibt unter AMaxChars Zeichen; zuerst fallen die am längsten nicht
  /// gefragten Dateien heraus, nie neu gelesene, die noch niemand abgeholt hat.</summary>
  TAtlasFindingLines = class
  public const
    /// <summary>Vorgabe für AMaxChars: rund 16 MB Zeichen (Delphi: 2 Byte je Zeichen).</summary>
    cDefaultMaxChars = 8 * 1024 * 1024;
  private type
    TEntry = record
      Lines: TArray<string>;
      Stamp: Int64;
      Chars: Int64;
      /// <summary>Neu gelesen und noch nicht über TakeLoaded abgeholt: fällt nicht heraus.</summary>
      Fresh: Boolean;
      /// <summary>Zähler der letzten Frage (Lines) für das Herausfallen.</summary>
      Used: Int64;
    end;

    TLoader = class(TThread)
    private
      FOwner: TAtlasFindingLines;
    protected
      procedure Execute; override;
    public
      /// <summary>Lader für AOwner; startet sofort.</summary>
      constructor Create(AOwner: TAtlasFindingLines);
    end;
  private
    FStamp: TAtlasFindingLinesStamp;
    FLoad: TAtlasFindingLinesLoad;
    FOnLoaded: TProc;
    FOnError: TProc<Exception>;
    FMaxChars: Int64;
    FLock: TCriticalSection;
    FWake: TEvent;
    FIdle: TEvent;
    FEntries: TDictionary<string, TEntry>;
    FQueue: TList<string>;
    FQueued: TDictionary<string, Boolean>;
    FLoaded: TList<string>;
    FChars: Int64;
    FUseCount: Int64;
    FLoader: TLoader;
    /// <summary>Nächste Datei der Schlange; False, wenn sie leer ist (setzt dann FIdle).</summary>
    function Take(out AFileName: string): Boolean;
    /// <summary>Muss AFileName gelesen werden? AStamp: Zeitstempel auf der Platte (0 ohne Datei).</summary>
    function NeedsLoad(const AFileName: string; out AStamp: Int64): Boolean;
    /// <summary>Gelesene Zeilen ablegen. True, wenn sie die ersten seit dem letzten TakeLoaded sind: Nur dann
    /// meldet der Lader sie, der Hauptthread holt alle zusammen ab.</summary>
    function Store(const AFileName: string; AStamp: Int64; const ALines: TArray<string>): Boolean;
    /// <summary>Am längsten nicht gefragte, abgeholte Einträge entfernen, bis FChars unter FMaxChars liegt.</summary>
    procedure Trim;
    /// <summary>Eine Datei der Schlange lesen; im Thread des Laders.</summary>
    procedure LoadOne(const AFileName: string);
    /// <summary>Fehler im Thread des Laders an OnError.</summary>
    procedure Fail(AE: Exception);
  public
    /// <summary>Zeilen ungeöffneter Dateien mit eigenem Lader: AStamp liefert den Zeitstempel einer Datei, ALoad ihre
    /// Zeilen, AOnLoaded meldet gelesene Zeilen; gemerkt werden etwa AMaxChars Zeichen.</summary>
    constructor Create(const AStamp: TAtlasFindingLinesStamp; const ALoad: TAtlasFindingLinesLoad;
      const AOnLoaded: TProc; AMaxChars: Int64);
    /// <summary>Hält den Thread an; wartet höchstens auf die Datei, die er gerade liest.</summary>
    destructor Destroy; override;
    /// <summary>Zeilen von AFileName, soweit schon gelesen, sonst nil; stellt die Datei zum Lesen ein (der Thread
    /// liest sie nur neu, wenn sie fehlt oder ihr Zeitstempel sich geändert hat). Aus jedem Thread.</summary>
    function Lines(const AFileName: string): TArray<string>;
    /// <summary>Dateien, deren Zeilen seit dem letzten Aufruf neu gelesen wurden.</summary>
    function TakeLoaded: TArray<string>;
    /// <summary>Wartet, bis die Schlange leer ist; False nach ATimeoutMs (Tests).</summary>
    [TestSeam]
    function WaitIdle(ATimeoutMs: Cardinal): Boolean;
    /// <summary>Fehler beim Lesen, im Thread des Laders gemeldet (Protokoll); die Datei bleibt ohne Zeilen, bis sich
    /// ihr Zeitstempel ändert. Vor der ersten Frage setzen.</summary>
    property OnError: TProc<Exception> read FOnError write FOnError;
  end;

implementation

{ TAtlasFindingsCache }

constructor TAtlasFindingsCache.Create;
begin
  inherited Create;
  FItems := TDictionary<string, TItem>.Create;
end;

destructor TAtlasFindingsCache.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

procedure TAtlasFindingsCache.Keep(const AKeys: TArray<string>);
var
  mNext: TDictionary<string, TItem>;
  mItem: TItem;
  mKey: string;
begin
  if FItems.Count <= Length(AKeys) then
  begin
    Exit;
  end;
  mNext := TDictionary<string, TItem>.Create;
  try
    for mKey in AKeys do
    begin
      if FItems.TryGetValue(mKey, mItem) then
      begin
        mNext.AddOrSetValue(mKey, mItem);
      end;
    end;
    FItems.Free;
    FItems := mNext;
    mNext := nil;
  finally
    mNext.Free;
  end;
end;

function TAtlasFindingsCache.Build(AStore: TAtlasProblemStore; const AFiles: TArray<string>;
  const AReadLines: TFunc<string, TArray<string>>; out AChanged: Boolean): TArray<TAtlasFinding>;
var
  mFiles, mKeys: TArray<string>;
  mStamps: TArray<Integer>;
  mParts: TArray<TArray<TAtlasFinding>>;
  mItem: TItem;
  mIndex: Integer;
begin
  mFiles := AFiles;
  if mFiles = nil then
  begin
    mFiles := AStore.Files;
  end;
  SetLength(mKeys, Length(mFiles));
  SetLength(mStamps, Length(mFiles));
  SetLength(mParts, Length(mFiles));
  AChanged := not FBuilt or (Length(mFiles) <> Length(FLastKeys));
  for mIndex := 0 to High(mFiles) do
  begin
    mKeys[mIndex] := TAtlasProblemStore.Key(mFiles[mIndex]);
    mStamps[mIndex] := AStore.Stamp(mFiles[mIndex]);
    AChanged := AChanged or (mKeys[mIndex] <> FLastKeys[mIndex]) or (mStamps[mIndex] <> FLastStamps[mIndex]);
    if not FItems.TryGetValue(mKeys[mIndex], mItem) or (mItem.Stamp <> mStamps[mIndex]) then
    begin
      mItem.Stamp := mStamps[mIndex];
      mItem.Findings := TAtlasFindings.FromStoreFile(AStore, mFiles[mIndex], AReadLines);
      FItems.AddOrSetValue(mKeys[mIndex], mItem);
    end;
    mParts[mIndex] := mItem.Findings;
  end;
  if AChanged then
  begin
    Keep(mKeys);
    FLastKeys := mKeys;
    FLastStamps := mStamps;
    FBuilt := True;
  end;
  Result := TAtlasFindings.Concat(mParts);
end;

procedure TAtlasFindingsCache.Clear;
begin
  FItems.Clear;
  FLastKeys := nil;
  FLastStamps := nil;
  FBuilt := False;
end;

procedure TAtlasFindingsCache.Forget(const AFiles: TArray<string>);
var
  mFile: string;
begin
  for mFile in AFiles do
  begin
    FItems.Remove(TAtlasProblemStore.Key(mFile));
  end;
  if AFiles <> nil then
  begin
    FBuilt := False;
  end;
end;

{ TAtlasFindingLines.TLoader }

constructor TAtlasFindingLines.TLoader.Create(AOwner: TAtlasFindingLines);
begin
  FOwner := AOwner;
  inherited Create(False);
end;

procedure TAtlasFindingLines.TLoader.Execute;
var
  mFileName: string;
begin
  try
    while not Terminated do
    begin
      if FOwner.Take(mFileName) then
      begin
        FOwner.LoadOne(mFileName);
        Continue;
      end;
      FOwner.FWake.WaitFor(INFINITE);
    end;
  except
    // LoadOne fängt Lesefehler selbst; was hier ankommt, ist ein Programmfehler und gehört ins Protokoll.
    on E: Exception do
      FOwner.Fail(E);
  end;
end;

{ TAtlasFindingLines }

constructor TAtlasFindingLines.Create(const AStamp: TAtlasFindingLinesStamp; const ALoad: TAtlasFindingLinesLoad;
  const AOnLoaded: TProc; AMaxChars: Int64);
begin
  inherited Create;
  FStamp := AStamp;
  FLoad := ALoad;
  FOnLoaded := AOnLoaded;
  FMaxChars := AMaxChars;
  FLock := TCriticalSection.Create;
  FWake := TEvent.Create(nil, False, False, '');
  FIdle := TEvent.Create(nil, True, True, '');
  FEntries := TDictionary<string, TEntry>.Create;
  FQueue := TList<string>.Create;
  FQueued := TDictionary<string, Boolean>.Create;
  FLoaded := TList<string>.Create;
  FLoader := TLoader.Create(Self);
end;

destructor TAtlasFindingLines.Destroy;
begin
  if FLoader <> nil then
  begin
    FLoader.Terminate;
    FWake.SetEvent;
    FLoader.WaitFor;
    FLoader.Free;
  end;
  FLoaded.Free;
  FQueued.Free;
  FQueue.Free;
  FEntries.Free;
  FIdle.Free;
  FWake.Free;
  FLock.Free;
  inherited Destroy;
end;

function TAtlasFindingLines.Lines(const AFileName: string): TArray<string>;
var
  mKey: string;
  mEntry: TEntry;
begin
  Result := nil;
  mKey := TAtlasProblemStore.Key(AFileName);
  FLock.Enter;
  try
    if FEntries.TryGetValue(mKey, mEntry) then
    begin
      Inc(FUseCount);
      mEntry.Used := FUseCount;
      FEntries.AddOrSetValue(mKey, mEntry);
      Result := mEntry.Lines;
    end;
    if not FQueued.ContainsKey(mKey) then
    begin
      FQueued.Add(mKey, True);
      FQueue.Add(AFileName);
      FIdle.ResetEvent;
      FWake.SetEvent;
    end;
  finally
    FLock.Leave;
  end;
end;

function TAtlasFindingLines.TakeLoaded: TArray<string>;
var
  mKey: string;
  mEntry: TEntry;
begin
  FLock.Enter;
  try
    Result := FLoaded.ToArray;
    FLoaded.Clear;
    for mKey in Result do
    begin
      if FEntries.TryGetValue(TAtlasProblemStore.Key(mKey), mEntry) then
      begin
        mEntry.Fresh := False;
        Inc(FUseCount);
        mEntry.Used := FUseCount;
        FEntries.AddOrSetValue(TAtlasProblemStore.Key(mKey), mEntry);
      end;
    end;
  finally
    FLock.Leave;
  end;
end;

function TAtlasFindingLines.WaitIdle(ATimeoutMs: Cardinal): Boolean;
begin
  Result := FIdle.WaitFor(ATimeoutMs) = wrSignaled;
end;

function TAtlasFindingLines.Take(out AFileName: string): Boolean;
begin
  AFileName := '';
  FLock.Enter;
  try
    Result := FQueue.Count > 0;
    if Result then
    begin
      AFileName := FQueue[0];
      FQueue.Delete(0);
    end
    else
    begin
      FIdle.SetEvent;
    end;
  finally
    FLock.Leave;
  end;
end;

function TAtlasFindingLines.NeedsLoad(const AFileName: string; out AStamp: Int64): Boolean;
var
  mEntry: TEntry;
  mKnown: Boolean;
begin
  AStamp := 0;
  if not FStamp(AFileName, AStamp) then
  begin
    AStamp := 0;
  end;
  FLock.Enter;
  try
    mKnown := FEntries.TryGetValue(TAtlasProblemStore.Key(AFileName), mEntry);
  finally
    FLock.Leave;
  end;
  Result := not mKnown or (mEntry.Stamp <> AStamp);
end;

procedure TAtlasFindingLines.LoadOne(const AFileName: string);
var
  mStamp: Int64;
  mLines: TArray<string>;
  mOnLoaded: TProc;
begin
  try
    if NeedsLoad(AFileName, mStamp) then
    begin
      mLines := nil;
      if mStamp <> 0 then
        try
          mLines := FLoad(AFileName);
        except
          // Gesperrt, gelöscht oder binär: Die Spalte „Zeile“ bleibt leer, bis sich der Zeitstempel ändert.
          on E: Exception do
          begin
            mLines := nil;
            Fail(E);
          end;
        end;
      mOnLoaded := FOnLoaded;
      if Store(AFileName, mStamp, mLines) and Assigned(mOnLoaded) then
      begin
        mOnLoaded();
      end;
    end;
  finally
    FLock.Enter;
    try
      FQueued.Remove(TAtlasProblemStore.Key(AFileName));
    finally
      FLock.Leave;
    end;
  end;
end;

procedure TAtlasFindingLines.Fail(AE: Exception);
var
  mOnError: TProc<Exception>;
begin
  mOnError := FOnError;
  if Assigned(mOnError) then
  begin
    mOnError(AE);
  end;
end;

function TAtlasFindingLines.Store(const AFileName: string; AStamp: Int64; const ALines: TArray<string>): Boolean;
var
  mKey, mLine: string;
  mEntry, mOld: TEntry;
begin
  mKey := TAtlasProblemStore.Key(AFileName);
  mEntry := Default(TEntry);
  mEntry.Lines := ALines;
  mEntry.Stamp := AStamp;
  for mLine in ALines do
  begin
    mEntry.Chars := mEntry.Chars + Length(mLine) + 1;
  end;
  mEntry.Fresh := True;
  FLock.Enter;
  try
    if FEntries.TryGetValue(mKey, mOld) then
    begin
      FChars := FChars - mOld.Chars;
    end;
    Inc(FUseCount);
    mEntry.Used := FUseCount;
    FEntries.AddOrSetValue(mKey, mEntry);
    FChars := FChars + mEntry.Chars;
    Result := FLoaded.Count = 0;
    if not FLoaded.Contains(AFileName) then
    begin
      FLoaded.Add(AFileName);
    end;
    Trim;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasFindingLines.Trim;
var
  mPair: TPair<string, TEntry>;
  mOldestKey: string;
  mOldest: Int64;
begin
  while FChars > FMaxChars do
  begin
    mOldestKey := '';
    mOldest := High(Int64);
    for mPair in FEntries do
    begin
      if not mPair.Value.Fresh and (mPair.Value.Used < mOldest) then
      begin
        mOldest := mPair.Value.Used;
        mOldestKey := mPair.Key;
      end;
    end;
    if mOldestKey = '' then
    begin
      Exit;
    end;
    FChars := FChars - FEntries[mOldestKey].Chars;
    FEntries.Remove(mOldestKey);
  end;
end;

end.
