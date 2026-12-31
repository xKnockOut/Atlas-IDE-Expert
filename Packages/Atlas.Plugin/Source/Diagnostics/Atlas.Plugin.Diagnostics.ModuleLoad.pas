/// <summary>Hauptthread-Zeit je Modul über die letzten 60 Sekunden und seit dem Start.</summary>
/// <remarks>
/// Hauptthread-Zeit je Modul (#3925), Teil ohne VCL und Open Tools API: Die
/// Messpunkte (TAtlasModuleTime: Aufrufe über TAtlasGuard.Run, Einträge von
/// TAtlasMainThread, Serverantworten an Module) melden je Eintrag Modul, Namen der Methode, Ende und Dauer in
/// µs. Gesammelt wird je Modul über die letzten 60 Sekunden (ein Fach je
/// Sekunde, nach dem Ende des Eintrags) und seit Start: Summe, Anzahl, Spitzen
/// ab der Schwelle, längster Eintrag, dazu je Name des Eintrags Anzahl, Summe
/// und Maximum für den häufigsten und den teuersten Eintrag.
/// Modulregel 3: CloseModule verwirft alles zum Modul und nimmt danach keine
/// Einträge mehr an, bis OpenModule es wieder anmeldet.
/// Die Uhr gehört dem Aufrufer (Add und Snapshot nennen die Zeit), damit Tests
/// sie fälschen können. Nur aus dem Hauptthread aufrufen: Die Messpunkte liegen
/// dort, und Reiter und Diagnosepaket lesen dort; deshalb keine Sperre.
/// </remarks>
unit Atlas.Plugin.Diagnostics.ModuleLoad;

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Summe (µs), Anzahl und Spitzen (Einträge ab der Schwelle).</summary>
  TAtlasLoadStat = record
    TotalUs: Int64;
    Calls: Integer;
    Slow: Integer;
  end;

  /// <summary>Ein Eintrag (Name der Methode) eines Moduls seit Start.</summary>
  TAtlasEntryLoad = record
    Name: string;
    Calls: Integer;
    TotalUs: Int64;
    MaxUs: Int64;
  end;

  TAtlasModuleLoadRow = record
    /// <summary>Name des Moduls; '' in einer Sammelzeile (Others).</summary>
    Module: string;
    /// <summary>Sammelzeile (TAtlasModuleLoadView.Top): so viele Module fasst sie zusammen; sonst 0.</summary>
    Others: Integer;
    /// <summary>Letzte cWindowSeconds Sekunden.</summary>
    Window: TAtlasLoadStat;
    /// <summary>Seit Start (oder seit dem letzten Anmelden des Moduls).</summary>
    Total: TAtlasLoadStat;
    /// <summary>Längster einzelner Eintrag seit Start.</summary>
    MaxUs: Int64;
    /// <summary>Eintrag mit den meisten Aufrufen; bei Gleichstand nach Namen.</summary>
    Frequent: TAtlasEntryLoad;
    /// <summary>Eintrag mit der größten Summe; bei Gleichstand nach Namen.</summary>
    Costly: TAtlasEntryLoad;
    /// <summary>Alle Einträge nach Summe, größte zuerst (Doppelklick im Reiter).</summary>
    Entries: TArray<TAtlasEntryLoad>;
  end;

  TAtlasModuleLoadSnapshot = record
    SlowUs: Int64;
    WindowSeconds: Integer;
    /// <summary>Zählt die Zeit offener Kontextmenüs mit (ohne Diagnosemodus)?</summary>
    MenusCounted: Boolean;
    /// <summary>Nach Summe der letzten Sekunden, dann seit Start, dann nach Namen.</summary>
    Rows: TArray<TAtlasModuleLoadRow>;
  end;

  TAtlasModuleLoad = class
  public const
    cWindowSeconds = 60;
    /// <summary>Vorgabe der Schwelle für Spitzen: 50 ms.</summary>
    cDefaultSlowUs = 50000;
    /// <summary>Name eines Eintrags, dessen Methode keinen Namen hat.</summary>
    cUnnamedEntry = '?';
  private type
    /// <summary>Zählung eines Eintrags; als Objekt, damit ein Eintrag die Tabelle nur einmal durchsucht.</summary>
    TEntry = class
    private
      FLoad: TAtlasEntryLoad;
    public
      /// <summary>Leere Zählung des Eintrags AName.</summary>
      constructor Create(const AName: string);
      /// <summary>Zählt einen Aufruf mit der Dauer ADurationUs.</summary>
      procedure Count(ADurationUs: Int64);
      /// <summary>Stand des Eintrags.</summary>
      property Load: TAtlasEntryLoad read FLoad;
    end;

    TModule = class
    private
      FSecond: array[0..cWindowSeconds - 1] of Int64;
      FWindow: array[0..cWindowSeconds - 1] of TAtlasLoadStat;
      FTotal: TAtlasLoadStat;
      FMaxUs: Int64;
      FEntries: TObjectDictionary<string, TEntry>;
    public
      /// <summary>Leere Zählung des Moduls.</summary>
      constructor Create;
      /// <summary>Gibt die Einträge frei.</summary>
      destructor Destroy; override;
      /// <summary>Alle Einträge, größte Summe zuerst.</summary>
      function Entries: TArray<TAtlasEntryLoad>;
      /// <summary>Eintrag AEntry mit Ende AStopUs und Dauer ADurationUs zählen; ASlow: über der Schwelle.</summary>
      procedure Add(const AEntry: string; AStopUs, ADurationUs: Int64; ASlow: Boolean);
      /// <summary>Zeile des Moduls AName zum Zeitpunkt ANowUs.</summary>
      function Row(const AName: string; ANowUs: Int64): TAtlasModuleLoadRow;
    end;
  private
    FSlowUs: Int64;
    FEnabled: Boolean;
    FModules: TObjectDictionary<string, TModule>;
    FClosed: TList<string>;
  public
    /// <summary>Einträge ab ASlowUs zählen als Spitze (Vorgabe cDefaultSlowUs).</summary>
    constructor Create(ASlowUs: Int64);
    /// <summary>Gibt alle Zählungen frei.</summary>
    destructor Destroy; override;
    /// <summary>Ein Eintrag von AModule endete bei AStopUs und dauerte ADurationUs. Ohne Modul, ausgeschaltet
    /// oder für ein abgemeldetes Modul übergangen.</summary>
    procedure Add(const AModule, AEntry: string; AStopUs, ADurationUs: Int64);
    /// <summary>AModule meldet sich ab: alles dazu verwerfen, keine Einträge mehr annehmen.</summary>
    procedure CloseModule(const AModule: string);
    /// <summary>AModule meldet sich (wieder) an: Einträge wieder annehmen, leer beginnend.</summary>
    procedure OpenModule(const AModule: string);
    /// <summary>Alle Zählungen verwerfen; abgemeldete Module bleiben es.</summary>
    procedure Clear;
    /// <summary>Stand zur Zeit ANowUs.</summary>
    function Snapshot(ANowUs: Int64): TAtlasModuleLoadSnapshot;
    /// <summary>Aus (diagnostics.mainThreadByModule): Add übergeht alles.</summary>
    property Enabled: Boolean read FEnabled write FEnabled;
  end;

implementation

uses
  System.Generics.Defaults;

const
  cUsPerSecond = 1000000;
  /// <summary>Anfangsgröße der Liste abgemeldeter Module, damit sie später nicht wächst.</summary>
  cClosedCapacity = 32;

function CompareRows(const ALeft, ARight: TAtlasModuleLoadRow): Integer;
begin
  if ALeft.Window.TotalUs <> ARight.Window.TotalUs then
  begin
    Exit(Ord(ALeft.Window.TotalUs < ARight.Window.TotalUs) - Ord(ALeft.Window.TotalUs > ARight.Window.TotalUs));
  end;
  if ALeft.Total.TotalUs <> ARight.Total.TotalUs then
  begin
    Exit(Ord(ALeft.Total.TotalUs < ARight.Total.TotalUs) - Ord(ALeft.Total.TotalUs > ARight.Total.TotalUs));
  end;
  Result := CompareStr(ALeft.Module, ARight.Module);
end;

function CompareEntries(const ALeft, ARight: TAtlasEntryLoad): Integer;
begin
  if ALeft.TotalUs <> ARight.TotalUs then
  begin
    Exit(Ord(ALeft.TotalUs < ARight.TotalUs) - Ord(ALeft.TotalUs > ARight.TotalUs));
  end;
  Result := CompareStr(ALeft.Name, ARight.Name);
end;

/// <summary>Hat ACandidate mehr Aufrufe als ABest (bei Gleichstand den kleineren Namen)?</summary>
function MoreFrequent(const ACandidate, ABest: TAtlasEntryLoad): Boolean;
begin
  Result := (ABest.Name = '') or (ACandidate.Calls > ABest.Calls)
    or ((ACandidate.Calls = ABest.Calls) and (CompareStr(ACandidate.Name, ABest.Name) < 0));
end;

procedure AddTo(var AStat: TAtlasLoadStat; ADurationUs: Int64; ASlow: Boolean);
begin
  Inc(AStat.TotalUs, ADurationUs);
  Inc(AStat.Calls);
  if ASlow then
  begin
    Inc(AStat.Slow);
  end;
end;

{ TAtlasModuleLoad.TEntry }

constructor TAtlasModuleLoad.TEntry.Create(const AName: string);
begin
  inherited Create;
  FLoad.Name := AName;
end;

procedure TAtlasModuleLoad.TEntry.Count(ADurationUs: Int64);
begin
  Inc(FLoad.Calls);
  Inc(FLoad.TotalUs, ADurationUs);
  if ADurationUs > FLoad.MaxUs then
  begin
    FLoad.MaxUs := ADurationUs;
  end;
end;

{ TAtlasModuleLoad.TModule }

constructor TAtlasModuleLoad.TModule.Create;
var
  mIndex: Integer;
begin
  inherited Create;
  FEntries := TObjectDictionary<string, TEntry>.Create([doOwnsValues]);
  for mIndex := Low(FSecond) to High(FSecond) do
  begin
    FSecond[mIndex] := -1;
  end;
end;

destructor TAtlasModuleLoad.TModule.Destroy;
begin
  FEntries.Free;
  inherited Destroy;
end;

procedure TAtlasModuleLoad.TModule.Add(const AEntry: string; AStopUs, ADurationUs: Int64; ASlow: Boolean);
var
  mSecond: Int64;
  mSlot: Integer;
  mEntry: TEntry;
begin
  mSecond := AStopUs div cUsPerSecond;
  mSlot := Integer(mSecond mod cWindowSeconds);
  if FSecond[mSlot] <> mSecond then
  begin
    FSecond[mSlot] := mSecond;
    FWindow[mSlot] := Default(TAtlasLoadStat);
  end;
  AddTo(FWindow[mSlot], ADurationUs, ASlow);
  AddTo(FTotal, ADurationUs, ASlow);
  if ADurationUs > FMaxUs then
  begin
    FMaxUs := ADurationUs;
  end;
  if not FEntries.TryGetValue(AEntry, mEntry) then
  begin
    mEntry := TEntry.Create(AEntry);
    FEntries.Add(AEntry, mEntry);
  end;
  mEntry.Count(ADurationUs);
end;

function TAtlasModuleLoad.TModule.Entries: TArray<TAtlasEntryLoad>;
var
  mEntry: TEntry;
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, FEntries.Count);
  mIndex := 0;
  for mEntry in FEntries.Values do
  begin
    Result[mIndex] := mEntry.Load;
    Inc(mIndex);
  end;
  TArray.Sort<TAtlasEntryLoad>(Result, TComparer<TAtlasEntryLoad>.Construct(CompareEntries));
end;

function TAtlasModuleLoad.TModule.Row(const AName: string; ANowUs: Int64): TAtlasModuleLoadRow;
var
  mNow: Int64;
  mIndex: Integer;
  mEntry: TAtlasEntryLoad;
begin
  Result := Default(TAtlasModuleLoadRow);
  Result.Module := AName;
  Result.Total := FTotal;
  Result.MaxUs := FMaxUs;
  mNow := ANowUs div cUsPerSecond;
  for mIndex := Low(FSecond) to High(FSecond) do
  begin
    if (FSecond[mIndex] > mNow - cWindowSeconds) and (FSecond[mIndex] <= mNow) then
    begin
      Inc(Result.Window.TotalUs, FWindow[mIndex].TotalUs);
      Inc(Result.Window.Calls, FWindow[mIndex].Calls);
      Inc(Result.Window.Slow, FWindow[mIndex].Slow);
    end;
  end;
  Result.Entries := Entries;
  for mEntry in Result.Entries do
  begin
    if MoreFrequent(mEntry, Result.Frequent) then
    begin
      Result.Frequent := mEntry;
    end;
  end;
  if Length(Result.Entries) > 0 then
  begin
    Result.Costly := Result.Entries[0];
  end;
end;

{ TAtlasModuleLoad }

constructor TAtlasModuleLoad.Create(ASlowUs: Int64);
begin
  inherited Create;
  FSlowUs := ASlowUs;
  FEnabled := True;
  FModules := TObjectDictionary<string, TModule>.Create([doOwnsValues]);
  FClosed := TList<string>.Create;
  FClosed.Capacity := cClosedCapacity;
end;

destructor TAtlasModuleLoad.Destroy;
begin
  FClosed.Free;
  FModules.Free;
  inherited Destroy;
end;

procedure TAtlasModuleLoad.Add(const AModule, AEntry: string; AStopUs, ADurationUs: Int64);
var
  mModule: TModule;
  mEntry: string;
begin
  if (not FEnabled) or (AModule = '') or FClosed.Contains(AModule) then
  begin
    Exit;
  end;
  if not FModules.TryGetValue(AModule, mModule) then
  begin
    mModule := TModule.Create;
    FModules.Add(AModule, mModule);
  end;
  mEntry := AEntry;
  if mEntry = '' then
  begin
    mEntry := cUnnamedEntry;
  end;
  mModule.Add(mEntry, AStopUs, ADurationUs, ADurationUs >= FSlowUs);
end;

procedure TAtlasModuleLoad.CloseModule(const AModule: string);
begin
  FModules.Remove(AModule);
  if not FClosed.Contains(AModule) then
  begin
    FClosed.Add(AModule);
  end;
end;

procedure TAtlasModuleLoad.OpenModule(const AModule: string);
begin
  FClosed.Remove(AModule);
end;

procedure TAtlasModuleLoad.Clear;
begin
  FModules.Clear;
end;

function TAtlasModuleLoad.Snapshot(ANowUs: Int64): TAtlasModuleLoadSnapshot;
var
  mPair: TPair<string, TModule>;
  mIndex: Integer;
begin
  Result := Default(TAtlasModuleLoadSnapshot);
  Result.SlowUs := FSlowUs;
  Result.WindowSeconds := cWindowSeconds;
  SetLength(Result.Rows, FModules.Count);
  mIndex := 0;
  for mPair in FModules do
  begin
    Result.Rows[mIndex] := mPair.Value.Row(mPair.Key, ANowUs);
    Inc(mIndex);
  end;
  TArray.Sort<TAtlasModuleLoadRow>(Result.Rows, TComparer<TAtlasModuleLoadRow>.Construct(CompareRows));
end;

end.
