/// <summary>Speicherbudget des Symbolindex (#185): geteilte Zeichenketten und die kompakte Form einer Unit.</summary>
/// <remarks>
/// Speicherbudget des Symbolindex (#185).
///
/// - TStringPool legt gleiche Zeichenketten (Container, Typnamen, Vorfahren,
///   Unit-Namen) nur einmal ab; Delphi-Strings teilen sich dann den Puffer.
/// - TIndexMemory schätzt den Bedarf einer Unit und liefert ihre kompakte Form:
///   nur Symbole aus dem interface. Das reicht für Namensauflösung, Hover und
///   Navigation in andere Units; die uses-Listen bleiben für den Indexaufbau.
/// - Verwendungen (#492) lassen sich vorher auslagern: WithoutUsages entfernt
///   sie aus dem Speicher; sie bleiben im Cache auf der Platte.</remarks>
unit Atlas.Common.Index.Memory;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.Common.Index.Contract;

type
  /// <summary>InternUnit und Count sind threadsicher (eigene Sperre, damit der Index große Units außerhalb seiner
  /// Sperre einordnen kann); Intern allein nicht.</summary>
  TStringPool = class
  private
    FStrings: TDictionary<string, string>;
    FLock: TCriticalSection;
    /// <summary>Legt Namen, uses, Typen und Vorfahren der Unit über Intern ab, sodass gleiche Zeichenketten einen
    /// Puffer teilen. Unter FLock.</summary>
    procedure InternUnitNow(var AUnit: TUnitIndex);
  public
    /// <summary>Leerer Pool.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Die schon abgelegte Zeichenkette gleichen Inhalts, sonst AValue (dann abgelegt); '' bleibt ''. Nicht
    /// threadsicher.</summary>
    function Intern(const AValue: string): string;
    /// <summary>Wie InternUnitNow unter der eigenen Sperre; threadsicher.</summary>
    procedure InternUnit(var AUnit: TUnitIndex);
    /// <summary>Zahl der abgelegten Zeichenketten; threadsicher.</summary>
    function Count: Integer;
  end;

  TIndexMemory = class
  public
    /// <summary>Geschätzter Bedarf in Byte; geteilte Strings zählen bei jeder Verwendung.</summary>
    class function UnitBytes(const AUnit: TUnitIndex): Int64; static;
    /// <summary>Kompakte Form der Unit: nur die Symbole aus dem interface, ohne lokale Routinen; Compact
    /// gesetzt.</summary>
    class function Compacted(const AUnit: TUnitIndex): TUnitIndex; static;
    /// <summary>Bedarf der Verwendungen allein.</summary>
    class function UsageBytes(const AUnit: TUnitIndex): Int64; static;
    /// <summary>Unit ohne Verwendungen im Speicher; UsagesOffloaded, wenn es welche gab.</summary>
    class function WithoutUsages(const AUnit: TUnitIndex): TUnitIndex; static;
  end;

implementation

uses
  Atlas.Common.Documents.Contract,
  Atlas.Text.Chars;

function ArrayBytes(const AValues: TArray<string>): Int64;
var
  mValue: string;
begin
  Result := 0;
  if Length(AValues) > 0 then
  begin
    Result := 16 + Length(AValues) * SizeOf(Pointer);
  end;
  for mValue in AValues do
  begin
    Inc(Result, TTextChars.StringBytes(mValue));
  end;
end;

{ TStringPool }

constructor TStringPool.Create;
begin
  inherited Create;
  FStrings := TDictionary<string, string>.Create;
  FLock := TCriticalSection.Create;
end;

destructor TStringPool.Destroy;
begin
  FLock.Free;
  FStrings.Free;
  inherited;
end;

procedure TStringPool.InternUnitNow(var AUnit: TUnitIndex);
var
  mIndex, mInner: Integer;
begin
  AUnit.UnitName := Intern(AUnit.UnitName);
  for mIndex := 0 to High(AUnit.InterfaceUses) do
  begin
    AUnit.InterfaceUses[mIndex] := Intern(AUnit.InterfaceUses[mIndex]);
  end;
  for mIndex := 0 to High(AUnit.ImplementationUses) do
  begin
    AUnit.ImplementationUses[mIndex] := Intern(AUnit.ImplementationUses[mIndex]);
  end;
  for mIndex := 0 to High(AUnit.Symbols) do
  begin
    // Die Vorfahren-Arrays teilt sich der Eintrag noch mit dem Aufrufer.
    AUnit.Symbols[mIndex].Ancestors := Copy(AUnit.Symbols[mIndex].Ancestors);
    AUnit.Symbols[mIndex].Name := Intern(AUnit.Symbols[mIndex].Name);
    AUnit.Symbols[mIndex].Container := Intern(AUnit.Symbols[mIndex].Container);
    AUnit.Symbols[mIndex].TypeName := Intern(AUnit.Symbols[mIndex].TypeName);
    AUnit.Symbols[mIndex].TypeArgs := Intern(AUnit.Symbols[mIndex].TypeArgs);
    AUnit.Symbols[mIndex].AncestorArgs := Copy(AUnit.Symbols[mIndex].AncestorArgs);
    for mInner := 0 to High(AUnit.Symbols[mIndex].AncestorArgs) do
    begin
      AUnit.Symbols[mIndex].AncestorArgs[mInner] := Intern(AUnit.Symbols[mIndex].AncestorArgs[mInner]);
    end;
    AUnit.Symbols[mIndex].TypeParams := Intern(AUnit.Symbols[mIndex].TypeParams);
    AUnit.Symbols[mIndex].FileName := Intern(AUnit.Symbols[mIndex].FileName);
    AUnit.Symbols[mIndex].Directives := Copy(AUnit.Symbols[mIndex].Directives);
    for mInner := 0 to High(AUnit.Symbols[mIndex].Directives) do
    begin
      AUnit.Symbols[mIndex].Directives[mInner] := Intern(AUnit.Symbols[mIndex].Directives[mInner]);
    end;
    AUnit.Symbols[mIndex].ParamTypes := Copy(AUnit.Symbols[mIndex].ParamTypes);
    for mInner := 0 to High(AUnit.Symbols[mIndex].ParamTypes) do
    begin
      AUnit.Symbols[mIndex].ParamTypes[mInner] := Intern(AUnit.Symbols[mIndex].ParamTypes[mInner]);
    end;
    for mInner := 0 to High(AUnit.Symbols[mIndex].Ancestors) do
    begin
      AUnit.Symbols[mIndex].Ancestors[mInner] := Intern(AUnit.Symbols[mIndex].Ancestors[mInner]);
    end;
  end;
end;

function TStringPool.Intern(const AValue: string): string;
begin
  if AValue = '' then
  begin
    Exit('');
  end;
  if not FStrings.TryGetValue(AValue, Result) then
  begin
    Result := AValue;
    FStrings.Add(Result, Result);
  end;
end;

procedure TStringPool.InternUnit(var AUnit: TUnitIndex);
begin
  FLock.Enter;
  try
    InternUnitNow(AUnit);
  finally
    FLock.Leave;
  end;
end;

function TStringPool.Count: Integer;
begin
  FLock.Enter;
  try
    Result := FStrings.Count;
  finally
    FLock.Leave;
  end;
end;

{ TIndexMemory }

class function TIndexMemory.UnitBytes(const AUnit: TUnitIndex): Int64;
var
  mSymbol: TIndexSymbol;
begin
  Result := SizeOf(TUnitIndex) + TTextChars.StringBytes(AUnit.UnitName) +
    TTextChars.StringBytes(AUnit.FileName) + TTextChars.StringBytes(AUnit.Hash) +
    ArrayBytes(AUnit.InterfaceUses) + ArrayBytes(AUnit.ImplementationUses) + ArrayBytes(AUnit.Directives) +
    TTextChars.StringBytes(AUnit.DeprecatedText) + ArrayBytes(AUnit.Rationale);
  if Length(AUnit.Symbols) > 0 then
  begin
    Inc(Result, 16);
  end;
  for mSymbol in AUnit.Symbols do
  begin
    Inc(Result, SizeOf(TIndexSymbol) + TTextChars.StringBytes(mSymbol.Name) +
      TTextChars.StringBytes(mSymbol.Container) + TTextChars.StringBytes(mSymbol.TypeName) +
      ArrayBytes(mSymbol.Ancestors) + TTextChars.StringBytes(mSymbol.Signature) +
      TTextChars.StringBytes(mSymbol.Summary) + ArrayBytes(mSymbol.Directives) +
      TTextChars.StringBytes(mSymbol.DeprecatedText) + ArrayBytes(mSymbol.InlineRefs) + ArrayBytes(mSymbol.Resolutions) + ArrayBytes(mSymbol.Rationale) +
      TTextChars.StringBytes(mSymbol.ParamOwnership));
  end;
  for mSymbol in AUnit.LocalRoutines do
  begin
    Inc(Result, SizeOf(TIndexSymbol) + TTextChars.StringBytes(mSymbol.Name) +
      TTextChars.StringBytes(mSymbol.Container));
  end;
  Inc(Result, UsageBytes(AUnit));
end;

class function TIndexMemory.Compacted(const AUnit: TUnitIndex): TUnitIndex;
var
  mKept: TArray<TIndexSymbol>;
  mCount: Integer;
  mSymbol: TIndexSymbol;
begin
  Result := AUnit;
  Result.Compact := True;
  Result.LocalRoutines := nil;
  SetLength(mKept, Length(AUnit.Symbols));
  mCount := 0;
  for mSymbol in AUnit.Symbols do
  begin
    if mSymbol.InInterface then
    begin
      mKept[mCount] := mSymbol;
      Inc(mCount);
    end;
  end;
  SetLength(mKept, mCount);
  Result.Symbols := mKept;
end;

class function TIndexMemory.UsageBytes(const AUnit: TUnitIndex): Int64;
var
  mUsage: TIndexUsage;
begin
  Result := 0;
  if Length(AUnit.Usages) > 0 then
  begin
    Result := 16;
  end;
  for mUsage in AUnit.Usages do
  begin
    // Je Array 16 Byte Kopf (Positionen und Arten, #2994).
    Inc(Result, SizeOf(TIndexUsage) + TTextChars.StringBytes(mUsage.Name) + 16 +
      Length(mUsage.Positions) * SizeOf(TTextPosition));
    if Length(mUsage.Accesses) > 0 then
    begin
      Inc(Result, 16 + Length(mUsage.Accesses) * SizeOf(TIndexAccess));
    end;
  end;
end;

class function TIndexMemory.WithoutUsages(const AUnit: TUnitIndex): TUnitIndex;
begin
  Result := AUnit;
  if Length(AUnit.Usages) = 0 then
  begin
    Exit;
  end;
  Result.Usages := nil;
  Result.UsagesOffloaded := True;
end;

end.
