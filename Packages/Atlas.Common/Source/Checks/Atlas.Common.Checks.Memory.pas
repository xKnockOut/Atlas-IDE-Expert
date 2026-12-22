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
/// Prüfung) rechnen die Regeln jedes Mal. Threadsicher.</remarks>
unit Atlas.Common.Checks.Memory;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Checks.Contract;

type
  TCheckMemory = class(TInterfacedObject, ICheckMemory)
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
    FLock: TObject;
    FEntries: TDictionary<string, TEntry>;
    FShared: TObjectDictionary<string, TObject>;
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
    /// <summary>Der gemeinsame Wert zu AKey; beim ersten Mal legt ACreate ihn unter der Sperre an. Er gehört dem
    /// Gedächtnis bis zum Ende und wird nie verdrängt. Threadsicher.</summary>
    function Shared(const AKey: string; const ACreate: TFunc<TObject>): TObject;
    /// <summary>Zahl der abgelegten Werte ohne die gemeinsamen (Tests, Status).</summary>
    function Count: Integer;
  end;

implementation

uses
  Atlas.Text.Locked;

{ TCheckMemory }

constructor TCheckMemory.Create(AMaxEntries: Integer);
begin
  inherited Create;
  FLock := TAtlasSharedLock.New;
  FMaxEntries := AMaxEntries;
  if FMaxEntries < 1 then
  begin
    FMaxEntries := 1;
  end;
  // Anfangsgröße für alle Einträge: Die Tabelle wächst im Betrieb nicht mehr.
  FEntries := TDictionary<string, TEntry>.Create(FMaxEntries + 1);
  FShared := TObjectDictionary<string, TObject>.Create([doOwnsValues], 4);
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
  FShared.Free;
  FLock.Free;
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

function TCheckMemory.Shared(const AKey: string; const ACreate: TFunc<TObject>): TObject;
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

function TCheckMemory.Count: Integer;
begin
  Result := TTextLocked.CountMonitored<string, TEntry>(FLock, FEntries);
end;

end.
