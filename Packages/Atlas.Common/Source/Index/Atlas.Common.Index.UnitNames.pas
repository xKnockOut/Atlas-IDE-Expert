/// <summary>Nachschlagetabelle der Symbolnamen einer Unit im Index.</summary>
unit Atlas.Common.Index.UnitNames;

interface

uses
  Atlas.Common.Index.Contract;

type
  /// <summary>Legt die Namenstabelle einer Unit an.</summary>
  TUnitNames = class abstract
  public
    /// <summary>Legt für die aktuellen Symbols von AUnit die Nachschlagetabelle an (aufgebaut wird sie beim ersten
    /// SymbolsNamed); nach jeder Änderung an Symbols erneut aufrufen.</summary>
    class procedure Prepare(var AUnit: TUnitIndex); static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Tabelle Name zu Stellen, beim ersten Nachschlagen aufgebaut; threadsicher.</summary>
  TUnitNameTable = class(TInterfacedObject, IUnitNameTable)
  private
    FSymbols: TArray<TIndexSymbol>;
    // Name (groß) → erste Stelle; FNext verkettet die weiteren Stellen gleichen Namens
    // aufsteigend (-1 = Ende). Spart je Name ein eigenes Array.
    FFirst: TDictionary<string, Integer>;
    FNext: TArray<Integer>;
    /// <summary>Baut die Tabelle aus FSymbols auf; nur unter der Sperre auf Self.</summary>
    procedure Build;
  public
    /// <summary>Tabelle zu ASymbols; aufgebaut wird sie erst beim ersten Nachschlagen.</summary>
    constructor Create(const ASymbols: TArray<TIndexSymbol>);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Positions(const ASymbols: TArray<TIndexSymbol>; const AName: string;
      out APositions: TArray<Integer>): Boolean;
  end;

{ TUnitNameTable }

constructor TUnitNameTable.Create(const ASymbols: TArray<TIndexSymbol>);
begin
  inherited Create;
  FSymbols := ASymbols;
end;

destructor TUnitNameTable.Destroy;
begin
  FFirst.Free;
  inherited;
end;

procedure TUnitNameTable.Build;
var
  mFirst: TDictionary<string, Integer>;
  mPosition, mHead: Integer;
  mKey: string;
begin
  mFirst := TDictionary<string, Integer>.Create;
  SetLength(FNext, Length(FSymbols));
  // Von hinten verketten, damit die Kette aufsteigend läuft; Zugriff über den Index, damit
  // die Symbol-Records nicht kopiert werden.
  for mPosition := High(FSymbols) downto 0 do
  begin
    mKey := UpperCase(FSymbols[mPosition].Name);
    if not mFirst.TryGetValue(mKey, mHead) then
    begin
      mHead := -1;
    end;
    FNext[mPosition] := mHead;
    mFirst.AddOrSetValue(mKey, mPosition);
  end;
  mFirst.TrimExcess;
  FFirst := mFirst;
end;

function TUnitNameTable.Positions(const ASymbols: TArray<TIndexSymbol>; const AName: string;
  out APositions: TArray<Integer>): Boolean;
var
  mPosition, mCurrent, mCount: Integer;
begin
  APositions := nil;
  if Pointer(ASymbols) <> Pointer(FSymbols) then
  begin
    Exit(False);
  end;
  if FFirst = nil then
  begin
    TMonitor.Enter(Self);
    try
      if FFirst = nil then
      begin
        Build;
      end;
    finally
      TMonitor.Exit(Self);
    end;
  end;
  Result := True;
  if not FFirst.TryGetValue(UpperCase(AName), mPosition) then
  begin
    Exit;
  end;
  mCount := 0;
  mCurrent := mPosition;
  while mCurrent >= 0 do
  begin
    Inc(mCount);
    mCurrent := FNext[mCurrent];
  end;
  SetLength(APositions, mCount);
  mCount := 0;
  mCurrent := mPosition;
  while mCurrent >= 0 do
  begin
    APositions[mCount] := mCurrent;
    Inc(mCount);
    mCurrent := FNext[mCurrent];
  end;
end;

{ TUnitNames }

class procedure TUnitNames.Prepare(var AUnit: TUnitIndex);
begin
  AUnit.NameTable := TUnitNameTable.Create(AUnit.Symbols);
end;

end.
