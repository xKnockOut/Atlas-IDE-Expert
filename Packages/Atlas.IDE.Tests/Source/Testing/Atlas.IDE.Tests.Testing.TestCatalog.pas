/// <summary>Tests nach ihrem vollen Namen: Namen einer Testunit und letzter Stand je Testmethode.</summary>
/// <remarks>
/// Teil der Testliste ohne VCL und Open Tools API (#2644, IAtlasTestCatalog aus Atlas.IDE.Base.Foundation.Tests):
/// - Ein Test heißt Unit.Fixture.Methode. Fälle aus [TestCase] haben keinen eigenen Eintrag: Eine Verknüpfung gilt der
///   Methode, und die ist rot, sobald ein Fall rot ist.
/// - Die Stände kommen aus mehreren Läufen (abgelegte Läufe früherer Sitzungen, danach die Sitzung selbst). Ein
///   späterer Lauf ersetzt nur die Tests, die er enthält.</remarks>
unit Atlas.IDE.Tests.Testing.TestCatalog;

interface

uses
  System.Generics.Collections,
  Atlas.Text.DUnitX,
  Atlas.Text.TestResults,
  Atlas.IDE.Base.Foundation.Tests;

type
  /// <summary>Volle Namen der Testmethoden einer Testunit.</summary>
  TAtlasTestCatalogNames = class
  public
    /// <summary>Unit.Fixture.Methode aller Testmethoden in AUnit in ihrer Reihenfolge; leer ohne Unit-Namen.</summary>
    class function NamesOf(const AUnit: TDUnitXUnit): TArray<string>; static;
    /// <summary>Kommt der Test in den Ergebnissen ACases vor? Je Name aus ANames ein Eintrag; übersprungene Tests
    /// zählen nicht.</summary>
    class function RanIn(const ACases: TArray<TTestCaseResult>; const ANames: TArray<string>): TArray<Boolean>; static;
  end;

  /// <summary>Letzter Stand je Testmethode aus den übernommenen Läufen.</summary>
  TAtlasNamedTestStates = class
  private
    /// <summary>Stand je vollem Namen (Schlüssel klein).</summary>
    FStates: TDictionary<string, TAtlasNamedTestState>;
  public
    /// <summary>Ohne Läufe: Jeder Test ist nicht gelaufen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Ergebnisse ACases eines Laufs übernehmen; sie ersetzen den Stand der Methoden, die darin vorkommen.
    /// </summary>
    procedure Take(const ACases: TArray<TTestCaseResult>);
    /// <summary>Stand der Tests ANames in ihrer Reihenfolge.</summary>
    function StatesOf(const ANames: TArray<string>): TArray<TAtlasNamedTestState>;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Schlüssel eines vollen Namens: Die Schreibweise zählt nicht.</summary>
function KeyOf(const AFullName: string): string;
begin
  Result := AnsiLowerCase(AFullName);
end;

/// <summary>Schlüssel der Testmethode von ACase, ohne den Fall; ohne bekannte Unit nur Fixture.Methode.</summary>
function MethodKeyOf(const ACase: TTestCaseResult): string;
begin
  Result := ACase.Fixture + '.' + ACase.Method;
  if ACase.UnitName <> '' then
  begin
    Result := ACase.UnitName + '.' + Result;
  end;
  Result := KeyOf(Result);
end;

{ TAtlasTestCatalogNames }

class function TAtlasTestCatalogNames.NamesOf(const AUnit: TDUnitXUnit): TArray<string>;
var
  mFixture: TDUnitXFixture;
  mTest: TDUnitXTest;
  mCount: Integer;
begin
  Result := nil;
  if AUnit.UnitName = '' then
  begin
    Exit;
  end;
  SetLength(Result, AUnit.TestCount);
  mCount := 0;
  for mFixture in AUnit.Fixtures do
  begin
    for mTest in mFixture.Tests do
    begin
      Result[mCount] := string.Join('.', TArray<string>.Create(AUnit.UnitName, mFixture.Name, mTest.Method));
      Inc(mCount);
    end;
  end;
end;

class function TAtlasTestCatalogNames.RanIn(const ACases: TArray<TTestCaseResult>;
  const ANames: TArray<string>): TArray<Boolean>;
var
  mRan: TDictionary<string, Boolean>;
  mCase: TTestCaseResult;
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ANames));
  mRan := TDictionary<string, Boolean>.Create(Length(ACases));
  try
    for mCase in ACases do
    begin
      if mCase.Outcome <> TTestOutcome.Skipped then
      begin
        mRan.AddOrSetValue(MethodKeyOf(mCase), True);
      end;
    end;
    for mIndex := 0 to High(ANames) do
    begin
      Result[mIndex] := mRan.ContainsKey(KeyOf(ANames[mIndex]));
    end;
  finally
    mRan.Free;
  end;
end;

{ TAtlasNamedTestStates }

constructor TAtlasNamedTestStates.Create;
begin
  inherited Create;
  FStates := TDictionary<string, TAtlasNamedTestState>.Create;
end;

destructor TAtlasNamedTestStates.Destroy;
begin
  FStates.Free;
  inherited Destroy;
end;

procedure TAtlasNamedTestStates.Take(const ACases: TArray<TTestCaseResult>);
const
  cStates: array[TTestOutcome] of TAtlasNamedTestState = (TAtlasNamedTestState.Passed, TAtlasNamedTestState.Failed,
    TAtlasNamedTestState.Failed, TAtlasNamedTestState.NotRun);
var
  mRun: TDictionary<string, TAtlasNamedTestState>;
  mCase: TTestCaseResult;
  mKey: string;
  mState: TAtlasNamedTestState;
  mEntry: TPair<string, TAtlasNamedTestState>;
begin
  mRun := TDictionary<string, TAtlasNamedTestState>.Create(Length(ACases));
  try
    for mCase in ACases do
    begin
      mKey := MethodKeyOf(mCase);
      // Mehrere Fälle einer Methode: rot vor grün vor nicht gelaufen (Reihenfolge der Aufzählung).
      if not mRun.TryGetValue(mKey, mState) or (cStates[mCase.Outcome] > mState) then
      begin
        mRun.AddOrSetValue(mKey, cStates[mCase.Outcome]);
      end;
    end;
    for mEntry in mRun do
    begin
      FStates.AddOrSetValue(mEntry.Key, mEntry.Value);
    end;
  finally
    mRun.Free;
  end;
end;

function TAtlasNamedTestStates.StatesOf(const ANames: TArray<string>): TArray<TAtlasNamedTestState>;
var
  mIndex: Integer;
  mState: TAtlasNamedTestState;
begin
  Result := nil;
  SetLength(Result, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    if FStates.TryGetValue(KeyOf(ANames[mIndex]), mState) then
    begin
      Result[mIndex] := mState;
    end;
  end;
end;

end.
