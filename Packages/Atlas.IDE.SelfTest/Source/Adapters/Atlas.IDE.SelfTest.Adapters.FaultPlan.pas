/// <summary>Vorrat an Störungen, den der Selbsttest auslöst: welche Störung ein Einhängepunkt als Nächstes
/// bekommt.</summary>
/// <remarks>
/// Ein Szenario (#4013) nennt eine Störung und wie oft sie trifft; hier liegt sie, bis ein Einhängepunkt von Base sie
/// abholt. Zwischen zwei Störungen derselben Funktion bleibt Zeit: Die Sicherung zählt gleiche Fehler innerhalb einer
/// Sekunde nur einmal, und ein zweiter Hänger ohne Pause wäre für die Hänger-Sicherung derselbe. Eine zurückgehaltene
/// Serverantwort gilt nicht je Aufruf, sondern ab dem Auslösen für ihre Dauer. Aus jedem Thread.</remarks>
unit Atlas.IDE.SelfTest.Adapters.FaultPlan;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.Contract.Faults,
  Atlas.IDE.Base.Foundation.FaultInjection;

type
  /// <summary>Offene Störungen eines Laufs.</summary>
  TAtlasFaultPlan = class(TInterfacedObject, IAtlasFaultInjection)
  private type
    /// <summary>Eine Störung mit ihrer Zeit: bei ServerStall das Ende des Zeitfensters, sonst frühestens der nächste
    /// Treffer.</summary>
    TEntry = record
      Fault: TAtlasFault;
      TimeMs: Int64;
    end;
  private
    FLock: TObject;
    FClock: TFunc<Int64>;
    FEntries: TList<TEntry>;
    /// <summary>Unter FLock: Stelle der nächsten fälligen Störung AKind für AName; -1 ohne.</summary>
    function IndexOf(AKind: TAtlasFaultKind; const AName: string; ANowMs: Int64): Integer;
    /// <summary>Unter FLock: verbucht einen Treffer der Störung AIndex.</summary>
    procedure Use(AIndex: Integer; ANowMs: Int64);
    /// <summary>Verwirft die Störungen, für die ADrop gilt.</summary>
    procedure Drop(const ADrop: TPredicate<TAtlasFaultKind>);
  public
    /// <summary>AClock: Uhr in Millisekunden, aus jedem Thread lesbar.</summary>
    constructor Create(const AClock: TFunc<Int64>);
    destructor Destroy; override;
    /// <summary>Legt AFault in den Vorrat; eine Anzahl unter 1 zählt als 1.</summary>
    procedure Add(const AFault: TAtlasFault);
    /// <summary>Hält keine Serverantwort mehr zurück.</summary>
    procedure EndStall;
    /// <summary>Verwirft alle Störungen.</summary>
    procedure Clear;
    /// <inheritdoc/>
    function Take(AKind: TAtlasFaultKind; const AName: string; out AFault: TAtlasFault): Boolean;
  end;

implementation

uses
  System.Math,
  Atlas.Text.Locked;

const
  /// <summary>Pause zwischen zwei Störungen derselben Funktion (ms), etwas über der Sekunde, in der die Sicherung
  /// gleiche Fehler zusammenfasst.</summary>
  cPauseMs = 1100;

{ TAtlasFaultPlan }

constructor TAtlasFaultPlan.Create(const AClock: TFunc<Int64>);
begin
  inherited Create;
  FLock := TAtlasSharedLock.New;
  FClock := AClock;
  FEntries := TList<TEntry>.Create;
end;

destructor TAtlasFaultPlan.Destroy;
begin
  FreeAndNil(FEntries);
  FreeAndNil(FLock);
  inherited Destroy;
end;

procedure TAtlasFaultPlan.Add(const AFault: TAtlasFault);
var
  mEntry: TEntry;
begin
  mEntry.Fault := AFault;
  mEntry.Fault.Count := Max(AFault.Count, 1);
  mEntry.TimeMs := FClock();
  if AFault.Kind = TAtlasFaultKind.ServerStall then
  begin
    mEntry.TimeMs := mEntry.TimeMs + AFault.Ms;
  end;
  TMonitor.Enter(FLock);
  try
    FEntries.Add(mEntry);
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TAtlasFaultPlan.Drop(const ADrop: TPredicate<TAtlasFaultKind>);
var
  mIndex: Integer;
begin
  TMonitor.Enter(FLock);
  try
    for mIndex := FEntries.Count - 1 downto 0 do
    begin
      if ADrop(FEntries[mIndex].Fault.Kind) then
      begin
        FEntries.Delete(mIndex);
      end;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TAtlasFaultPlan.EndStall;
begin
  Drop(
    function(AKind: TAtlasFaultKind): Boolean
    begin
      Result := AKind = TAtlasFaultKind.ServerStall;
    end);
end;

procedure TAtlasFaultPlan.Clear;
begin
  Drop(
    function(AKind: TAtlasFaultKind): Boolean
    begin
      Result := True;
    end);
end;

function TAtlasFaultPlan.IndexOf(AKind: TAtlasFaultKind; const AName: string; ANowMs: Int64): Integer;
var
  mIndex: Integer;
  mEntry: TEntry;
  mDue: Boolean;
begin
  Result := -1;
  for mIndex := 0 to FEntries.Count - 1 do
  begin
    mEntry := FEntries[mIndex];
    if (mEntry.Fault.Kind = AKind) and SameText(mEntry.Fault.Name, AName) then
    begin
      mDue := ANowMs >= mEntry.TimeMs;
      if AKind = TAtlasFaultKind.ServerStall then
      begin
        mDue := not mDue;
      end;
      if mDue then
      begin
        Exit(mIndex);
      end;
    end;
  end;
end;

procedure TAtlasFaultPlan.Use(AIndex: Integer; ANowMs: Int64);
var
  mEntry: TEntry;
begin
  mEntry := FEntries[AIndex];
  case mEntry.Fault.Kind of
    TAtlasFaultKind.ServerStall:
      Exit;
    TAtlasFaultKind.TimerThrow, TAtlasFaultKind.TimerStall:
      mEntry.TimeMs := ANowMs + mEntry.Fault.Ms + cPauseMs;
    TAtlasFaultKind.ServerKill, TAtlasFaultKind.ProviderThrow: ;
  end;
  Dec(mEntry.Fault.Count);
  if mEntry.Fault.Count = 0 then
  begin
    FEntries.Delete(AIndex);
  end
  else
  begin
    FEntries[AIndex] := mEntry;
  end;
end;

function TAtlasFaultPlan.Take(AKind: TAtlasFaultKind; const AName: string; out AFault: TAtlasFault): Boolean;
var
  mIndex: Integer;
  mNow: Int64;
begin
  AFault := Default(TAtlasFault);
  TMonitor.Enter(FLock);
  try
    mNow := FClock();
    mIndex := IndexOf(AKind, AName, mNow);
    Result := mIndex >= 0;
    if Result then
    begin
      AFault := FEntries[mIndex].Fault;
      if AKind = TAtlasFaultKind.ServerStall then
      begin
        AFault.Ms := Integer(FEntries[mIndex].TimeMs - mNow);
      end;
      Use(mIndex, mNow);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

end.
