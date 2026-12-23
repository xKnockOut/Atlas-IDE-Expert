/// <summary>Testliste des Moduls Tests mit gestellten Ergebnissen, für Tests der Prüfung beim Beenden.</summary>
/// <remarks>
/// Ersetzt IAtlasTestCatalog (Atlas.IDE.Base.Foundation.Tests, #2053): Eine Fixture mit den Methoden M1, M2 …, deren
/// Stände der Test setzt; ausgeführt wird nichts, nur mitgeschrieben. Wer das Objekt behält, braucht dazu eine
/// Referenz auf die Schnittstelle.</remarks>
unit Atlas.Tests.TestCatalogFake;

interface

uses
  Atlas.IDE.Base.Foundation.Tests;

type
  /// <summary>Testliste mit einer Fixture und festen Ständen.</summary>
  TTestCatalogFake = class(TInterfacedObject, IAtlasTestCatalog)
  public const
    /// <summary>Die Fixture.</summary>
    cFixture = 'Laden.Tests.TLaden';
  private
    FStates: TArray<TAtlasNamedTestState>;
    FBuiltUtc: TDateTime;
    FRefusal: string;
    FRuns: string;
    FReading: Boolean;
    FWaits: Integer;
    /// <summary>Namen der Methoden in ihrer Reihenfolge.</summary>
    function Names: TArray<string>;
  public
    /// <summary>Zwei bestandene Tests vom Stand des Codes ABuiltUtc.</summary>
    constructor Create(ABuiltUtc: TDateTime);
    /// <inheritdoc/>
    function StatesOf(const ANames: TArray<string>): TArray<TAtlasNamedTestState>;
    /// <inheritdoc/>
    function RanLast(const ANames: TArray<string>): TArray<Boolean>;
    /// <inheritdoc/>
    function BuiltSince(const ANames: TArray<string>; ASinceUtc: TDateTime): TArray<Boolean>;
    /// <inheritdoc/>
    function MethodsOf(const ANames: TArray<string>): TArray<string>;
    /// <inheritdoc/>
    function AllMethods: TArray<string>;
    /// <inheritdoc/>
    function TryAllMethods(out ANames: TArray<string>): Boolean;
    /// <inheritdoc/>
    function AtCursor(out AFullName: string): Boolean;
    /// <inheritdoc/>
    function Pick(const ACaption: string; var ANames: TArray<string>): Boolean;
    /// <inheritdoc/>
    function GoToTest(const AFullName: string): Boolean;
    /// <inheritdoc/>
    function RunTest(const AFullName: string; out AReason: string): Boolean;
    /// <inheritdoc/>
    function RunTests(const AFileName: string; const ANames: TArray<string>; out AReason: string): Boolean;
    /// <summary>Stände der Methoden in ihrer Reihenfolge.</summary>
    property States: TArray<TAtlasNamedTestState> read FStates write FStates;
    /// <summary>Stand des Codes (UTC), aus dem alle Stände stammen.</summary>
    property BuiltUtc: TDateTime read FBuiltUtc write FBuiltUtc;
    /// <summary>Warum sich keine Tests ausführen lassen; '' = sie laufen.</summary>
    property Refusal: string read FRefusal write FRefusal;
    /// <summary>Verlangte Läufe: „Datei: Name,Name;“ je Lauf.</summary>
    property Runs: string read FRuns;
    /// <summary>Werden die Testunits noch im Hintergrund gelesen? TryAllMethods liefert dann nichts.</summary>
    property Reading: Boolean read FReading write FReading;
    /// <summary>Zahl der Aufrufe von AllMethods, das den Hauptthread zum Lesen anhält.</summary>
    property Waits: Integer read FWaits;
  end;

implementation

uses
  System.SysUtils;

{ TTestCatalogFake }

constructor TTestCatalogFake.Create(ABuiltUtc: TDateTime);
begin
  inherited Create;
  FBuiltUtc := ABuiltUtc;
  FStates := TArray<TAtlasNamedTestState>.Create(TAtlasNamedTestState.Passed, TAtlasNamedTestState.Passed);
end;

function TTestCatalogFake.StatesOf(const ANames: TArray<string>): TArray<TAtlasNamedTestState>;
begin
  Result := Copy(FStates, 0, Length(ANames));
end;

function TTestCatalogFake.RanLast(const ANames: TArray<string>): TArray<Boolean>;
begin
  // Die Prüfung fragt nur nach Ständen.
  Result := nil;
end;

function TTestCatalogFake.BuiltSince(const ANames: TArray<string>; ASinceUtc: TDateTime): TArray<Boolean>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ANames));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := (FStates[mIndex] <> TAtlasNamedTestState.NotRun) and (FBuiltUtc >= ASinceUtc);
  end;
end;

function TTestCatalogFake.MethodsOf(const ANames: TArray<string>): TArray<string>;
begin
  Result := ANames;
  if (Length(ANames) = 1) and (ANames[0] = cFixture) then
  begin
    Result := Names;
  end;
end;

function TTestCatalogFake.AllMethods: TArray<string>;
begin
  Inc(FWaits);
  Result := Names;
end;

function TTestCatalogFake.TryAllMethods(out ANames: TArray<string>): Boolean;
begin
  ANames := nil;
  Result := not FReading;
  if Result then
  begin
    ANames := Names;
  end;
end;

function TTestCatalogFake.Names: TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FStates));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := cFixture + '.M' + (mIndex + 1).ToString;
  end;
end;

function TTestCatalogFake.AtCursor(out AFullName: string): Boolean;
begin
  AFullName := '';
  Result := False;
end;

function TTestCatalogFake.Pick(const ACaption: string; var ANames: TArray<string>): Boolean;
begin
  Result := False;
end;

function TTestCatalogFake.GoToTest(const AFullName: string): Boolean;
begin
  Result := False;
end;

function TTestCatalogFake.RunTest(const AFullName: string; out AReason: string): Boolean;
begin
  Result := RunTests('', TArray<string>.Create(AFullName), AReason);
end;

function TTestCatalogFake.RunTests(const AFileName: string; const ANames: TArray<string>;
  out AReason: string): Boolean;
begin
  AReason := FRefusal;
  Result := FRefusal = '';
  if Result then
  begin
    FRuns := FRuns + AFileName + ': ' + string.Join(',', ANames) + ';';
  end;
end;

end.
