/// <summary>Gedächtnis der Prüfregeln über Prüfläufe hinweg (ICheckMemory): gemerkte Antworten mit Fingerabdruck
/// dessen, wovon sie abhängen.</summary>
/// <remarks>
/// Gedächtnis der Prüfregeln über Prüfläufe hinweg (ICheckMemory): Eine Regel, die für eine Datei viele andere
/// Dateien liest (unused-public-member), merkt sich, was dort steht, samt einem Fingerabdruck dessen, wovon die
/// Antwort abhängt. Die nächste Prüfung derselben Datei, etwa nach jedem Tastendruck, nimmt die Antwort wieder,
/// solange der Fingerabdruck gleich ist, statt alle anderen Dateien neu zu lesen.
///
/// Werte gehören dem Gedächtnis, solange sie darin liegen. Take nimmt einen heraus (der Aufrufer besitzt ihn dann),
/// Keep legt ihn zurück. So rechnen zwei Prüfungen derselben Datei in verschiedenen Threads nie am selben Objekt;
/// die zuletzt abgelegte Antwort gilt. Höchstens MaxEntries Werte; darüber fällt der am längsten ungenutzte weg.
/// Shared hält dagegen einen Wert, den alle Prüfungen gleichzeitig nutzen (selbst threadsicher, nie verdrängt).
/// Der Host legt das Gedächtnis einmal an und reicht es über TCheckServices.Memory weiter; ohne (Tests, einzelne
/// Prüfung) rechnen die Regeln jedes Mal. Threadsicher.
///
/// TCheckRunMemory ist die Fassung für einen Lauf, der jede Datei einmal prüft (--check, #3957): Sie hält nur, was
/// mehrere Dateien brauchen (ChecksFilesAgain False), und je Schlüssel so viele Werte, wie Threads zugleich damit
/// rechnen. Mit einem Wert je Schlüssel fänden alle Threads bis auf einen nichts vor und bauten ihn neu.</remarks>
unit Atlas.Common.Checks.Memory;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Checks.Contract;

type
  /// <summary>Gemeinsame Werte beider Fassungen des Gedächtnisses und ihre Sperre.</summary>
  TCheckSharedValues = class(TInterfacedObject)
  private
    FLock: TObject;
    FShared: TObjectDictionary<string, TObject>;
  public
    /// <summary>Ohne Werte.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Der gemeinsame Wert zu AKey; beim ersten Mal legt ACreate ihn unter der Sperre an. Er gehört dem
    /// Gedächtnis bis zum Ende und wird nie verdrängt. Threadsicher.</summary>
    function Shared(const AKey: string; const ACreate: TFunc<TObject>): TObject;
  end;

  /// <summary>Gedächtnis eines Hosts, der Dateien immer wieder prüft (Editor, Server).</summary>
  TCheckMemory = class(TCheckSharedValues, ICheckMemory)
  public const
    cDefaultMaxEntries = 64;
  private type
    TEntry = record
      Fingerprint: string;
      Value: TObject;
      /// <summary>Zeitpunkt der letzten Ablage (Zähler), für das Verdrängen.</summary>
      Used: Int64;
    end;
  private
    FEntries: TDictionary<string, TEntry>;
    FClock: Int64;
    FMaxEntries: Integer;
    /// <summary>Gibt den am längsten ungenutzten Wert frei; Aufrufer hält die Sperre.</summary>
    procedure DropOldest;
  public
    /// <summary>Gedächtnis mit höchstens AMaxEntries Werten (mindestens 1); darüber wird der am längsten ungenutzte
    /// verdrängt.</summary>
    constructor Create(AMaxEntries: Integer = cDefaultMaxEntries);
    destructor Destroy; override;
    /// <summary>Nimmt den Wert zu AKey heraus, wenn sein Fingerabdruck AFingerprint ist; der Aufrufer besitzt ihn dann
    /// und legt ihn mit Keep zurück. nil ohne Eintrag oder bei anderem Fingerabdruck (der veraltete Wert wird
    /// freigegeben). Threadsicher.</summary>
    function Take(const AKey, AFingerprint: string): TObject;
    /// <summary>Legt AValue unter AKey mit AFingerprint ab; das Gedächtnis besitzt ihn dann. Ohne Fingerabdruck wird
    /// AValue sofort freigegeben; ein alter Wert zu AKey ebenso. Threadsicher.</summary>
    procedure Keep(const AKey, AFingerprint: string; AValue: TObject);
    /// <inheritdoc/>
    function ChecksFilesAgain: Boolean;
    /// <summary>Zahl der abgelegten Werte ohne die gemeinsamen (Tests, Status).</summary>
    function Count: Integer;
  end;

  /// <summary>Gedächtnis eines Laufs, der jede Datei einmal prüft; hält die Werte bis zu seinem Ende.</summary>
  TCheckRunMemory = class(TCheckSharedValues, ICheckMemory)
  private
    /// <summary>Schlüssel und Fingerabdruck → Werte, mit denen gerade niemand rechnet.</summary>
    FValues: TObjectDictionary<string, TObjectStack<TObject>>;
    /// <summary>Schlüssel der Tabelle für AKey mit AFingerprint.</summary>
    class function EntryKey(const AKey, AFingerprint: string): string; static;
  public
    /// <summary>Leeres Gedächtnis.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    function Take(const AKey, AFingerprint: string): TObject;
    /// <inheritdoc/>
    procedure Keep(const AKey, AFingerprint: string; AValue: TObject);
    /// <inheritdoc/>
    function ChecksFilesAgain: Boolean;
  end;

implementation

uses
  Atlas.Text.Locked;

{ TCheckSharedValues }

constructor TCheckSharedValues.Create;
begin
  inherited Create;
  FLock := TAtlasSharedLock.New;
  FShared := TObjectDictionary<string, TObject>.Create([doOwnsValues], 4);
end;

destructor TCheckSharedValues.Destroy;
begin
  FShared.Free;
  FLock.Free;
  inherited;
end;

function TCheckSharedValues.Shared(const AKey: string; const ACreate: TFunc<TObject>): TObject;
begin
  System.TMonitor.Enter(FLock);
  try
    if not FShared.TryGetValue(AKey, Result) then
    begin
      Result := ACreate();
      FShared.Add(AKey, Result);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

{ TCheckMemory }

constructor TCheckMemory.Create(AMaxEntries: Integer);
begin
  inherited Create;
  FMaxEntries := AMaxEntries;
  if FMaxEntries < 1 then
  begin
    FMaxEntries := 1;
  end;
  // Anfangsgröße für alle Einträge: Die Tabelle wächst im Betrieb nicht mehr.
  FEntries := TDictionary<string, TEntry>.Create(FMaxEntries + 1);
end;

destructor TCheckMemory.Destroy;
var
  mEntry: TEntry;
begin
  for mEntry in FEntries.Values do
  begin
    mEntry.Value.Free;
  end;
  FEntries.Free;
  inherited;
end;

function TCheckMemory.Take(const AKey, AFingerprint: string): TObject;
var
  mEntry: TEntry;
  mStale: TObject;
begin
  Result := nil;
  mStale := nil;
  System.TMonitor.Enter(FLock);
  try
    if not FEntries.TryGetValue(AKey, mEntry) then
    begin
      Exit;
    end;
    FEntries.Remove(AKey);
    if (AFingerprint <> '') and (mEntry.Fingerprint = AFingerprint) then
    begin
      Result := mEntry.Value;
    end
    else
    begin
      mStale := mEntry.Value;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
  // Außerhalb der Sperre: Das Freigeben eines großen Werts hält keine andere Prüfung auf.
  mStale.Free;
end;

procedure TCheckMemory.Keep(const AKey, AFingerprint: string; AValue: TObject);
var
  mEntry, mOld: TEntry;
  mStale: TObject;
begin
  if AFingerprint = '' then
  begin
    // Ohne Fingerabdruck ist nicht zu erkennen, wann die Antwort veraltet: nicht merken.
    AValue.Free;
    Exit;
  end;
  mStale := nil;
  System.TMonitor.Enter(FLock);
  try
    Inc(FClock);
    if FEntries.TryGetValue(AKey, mOld) then
    begin
      mStale := mOld.Value;
      FEntries.Remove(AKey);
    end
    else if FEntries.Count >= FMaxEntries then
    begin
      DropOldest;
    end;
    mEntry.Fingerprint := AFingerprint;
    mEntry.Value := AValue;
    mEntry.Used := FClock;
    FEntries.Add(AKey, mEntry);
  finally
    System.TMonitor.Exit(FLock);
  end;
  mStale.Free;
end;

procedure TCheckMemory.DropOldest;
var
  mPair: TPair<string, TEntry>;
  mOldestKey: string;
  mOldest: Int64;
  mFound: Boolean;
begin
  mFound := False;
  mOldest := High(Int64);
  for mPair in FEntries do
  begin
    // Bei Gleichstand der kleinere Schlüssel: Die Reihenfolge der Tabelle ist nicht festgelegt.
    if (mPair.Value.Used < mOldest) or ((mPair.Value.Used = mOldest) and (mPair.Key < mOldestKey)) then
    begin
      mOldest := mPair.Value.Used;
      mOldestKey := mPair.Key;
      mFound := True;
    end;
  end;
  if mFound then
  begin
    FEntries[mOldestKey].Value.Free;
    FEntries.Remove(mOldestKey);
  end;
end;

function TCheckMemory.ChecksFilesAgain: Boolean;
begin
  Result := True;
end;

function TCheckMemory.Count: Integer;
begin
  Result := TTextLocked.CountMonitored<string, TEntry>(FLock, FEntries);
end;

{ TCheckRunMemory }

constructor TCheckRunMemory.Create;
begin
  inherited Create;
  FValues := TObjectDictionary<string, TObjectStack<TObject>>.Create([doOwnsValues]);
end;

destructor TCheckRunMemory.Destroy;
begin
  FValues.Free;
  inherited;
end;

class function TCheckRunMemory.EntryKey(const AKey, AFingerprint: string): string;
begin
  Result := AKey + #0 + AFingerprint;
end;

function TCheckRunMemory.Take(const AKey, AFingerprint: string): TObject;
var
  mFree: TObjectStack<TObject>;
begin
  Result := nil;
  System.TMonitor.Enter(FLock);
  try
    if FValues.TryGetValue(EntryKey(AKey, AFingerprint), mFree) and (mFree.Count > 0) then
    begin
      Result := mFree.Extract;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TCheckRunMemory.Keep(const AKey, AFingerprint: string; AValue: TObject);
var
  mFree: TObjectStack<TObject>;
begin
  if AFingerprint = '' then
  begin
    AValue.Free;
    Exit;
  end;
  System.TMonitor.Enter(FLock);
  try
    if not FValues.TryGetValue(EntryKey(AKey, AFingerprint), mFree) then
    begin
      mFree := TObjectStack<TObject>.Create(True);
      FValues.Add(EntryKey(AKey, AFingerprint), mFree);
    end;
    mFree.Push(AValue);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCheckRunMemory.ChecksFilesAgain: Boolean;
begin
  Result := False;
end;

end.
