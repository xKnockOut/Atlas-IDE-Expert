/// <summary>Antwortzeiten je Methode für den Status-Befehl (#28) und ein Ringpuffer der letzten Anfragen für den
/// Fehlerbericht.</summary>
/// <remarks>
/// Antwortzeiten je Methode für den Status-Befehl (#28). Der Dispatcher misst
/// jede Anfrage, auch nebenläufige aus Worker-Threads; daher threadsicher.
/// Dazu ein Ringpuffer der letzten Anfragen für den Fehlerbericht (#108): nur
/// Methode, Zeit, Dauer und Ergebnisstatus, nie Parameter oder Ergebnisse.</remarks>
unit Atlas.Common.JsonRpc.Statistics;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Diagnostics.Contract;

type
  TMethodStatistics = record
    Method: string;
    Count: Integer;
    TotalMs: Int64;
    MaxMs: Int64;
    Failed: Integer;
    /// <summary>Mittlere Dauer in Millisekunden; 0 ohne Anfragen.</summary>
    function AverageMs: Double;
  end;

  IJsonRpcStatistics = interface
    ['{4B7C2A10-8E55-4F3B-9B1E-6A0D2C1F7E21}']
    /// <summary>Zählt eine Anfrage von AMethod mit ihrer Dauer (AFailed: als Fehler) und trägt sie in den Ringpuffer
    /// ein.</summary>
    procedure Add(const AMethod: string; AElapsedMs: Int64; AFailed: Boolean);
    /// <summary>Stand aller Methoden, langsamste im Mittel zuerst.</summary>
    function Snapshot: TArray<TMethodStatistics>;
    /// <summary>Die letzten Anfragen, älteste zuerst; höchstens TJsonRpcStatistics.cRecentCapacity.</summary>
    function Recent: TArray<TRecentRequest>;
  end;

  TJsonRpcStatistics = class(TInterfacedObject, IJsonRpcStatistics)
  public const
    /// <summary>Größe des Ringpuffers; ältere Einträge werden verdrängt.</summary>
    cRecentCapacity = 50;
  private
    FLock: TObject;
    FMethods: TDictionary<string, TMethodStatistics>;
    FRecent: array[0..cRecentCapacity - 1] of TRecentRequest;
    /// <summary>Nächster Platz im Ring.</summary>
    FRecentNext: Integer;
    FRecentCount: Integer;
  public
    /// <summary>Ohne Anfragen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Add(const AMethod: string; AElapsedMs: Int64; AFailed: Boolean);
    /// <inheritdoc/>
    function Snapshot: TArray<TMethodStatistics>;
    /// <inheritdoc/>
    function Recent: TArray<TRecentRequest>;
  end;

implementation

uses
  System.Generics.Defaults;

{ TMethodStatistics }

function TMethodStatistics.AverageMs: Double;
begin
  if Count = 0 then
  begin
    Result := 0;
  end
  else
  begin
    Result := TotalMs / Count;
  end;
end;

function CompareBySlowest(const ALeft, ARight: TMethodStatistics): Integer;
begin
  if ALeft.AverageMs > ARight.AverageMs then
  begin
    Result := -1;
  end
  else if ALeft.AverageMs < ARight.AverageMs then
  begin
    Result := 1;
  end
  else
  begin
    Result := CompareStr(ALeft.Method, ARight.Method);
  end;
end;

{ TJsonRpcStatistics }

constructor TJsonRpcStatistics.Create;
begin
  inherited Create;
  FLock := TObject.Create;
  FMethods := TDictionary<string, TMethodStatistics>.Create;
end;

destructor TJsonRpcStatistics.Destroy;
begin
  FMethods.Free;
  FLock.Free;
  inherited;
end;

procedure TJsonRpcStatistics.Add(const AMethod: string; AElapsedMs: Int64; AFailed: Boolean);
var
  mEntry: TMethodStatistics;
begin
  TMonitor.Enter(FLock);
  try
    if not FMethods.TryGetValue(AMethod, mEntry) then
    begin
      mEntry := Default(TMethodStatistics);
      mEntry.Method := AMethod;
    end;
    Inc(mEntry.Count);
    Inc(mEntry.TotalMs, AElapsedMs);
    if AElapsedMs > mEntry.MaxMs then
    begin
      mEntry.MaxMs := AElapsedMs;
    end;
    if AFailed then
    begin
      Inc(mEntry.Failed);
    end;
    FMethods.AddOrSetValue(AMethod, mEntry);
    FRecent[FRecentNext].Finished := Now;
    FRecent[FRecentNext].Method := AMethod;
    FRecent[FRecentNext].ElapsedMs := AElapsedMs;
    FRecent[FRecentNext].Failed := AFailed;
    FRecentNext := (FRecentNext + 1) mod cRecentCapacity;
    if FRecentCount < cRecentCapacity then
    begin
      Inc(FRecentCount);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TJsonRpcStatistics.Snapshot: TArray<TMethodStatistics>;
var
  mList: TList<TMethodStatistics>;
begin
  mList := TList<TMethodStatistics>.Create(TComparer<TMethodStatistics>.Construct(CompareBySlowest));
  try
    TMonitor.Enter(FLock);
    try
      mList.AddRange(FMethods.Values);
    finally
      TMonitor.Exit(FLock);
    end;
    mList.Sort;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

function TJsonRpcStatistics.Recent: TArray<TRecentRequest>;
var
  mIndex, mFirst: Integer;
begin
  TMonitor.Enter(FLock);
  try
    SetLength(Result, FRecentCount);
    // Ältester Eintrag: bei vollem Ring der nächste Platz, sonst der erste.
    mFirst := (FRecentNext - FRecentCount + cRecentCapacity) mod cRecentCapacity;
    for mIndex := 0 to FRecentCount - 1 do
    begin
      Result[mIndex] := FRecent[(mFirst + mIndex) mod cRecentCapacity];
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

end.
