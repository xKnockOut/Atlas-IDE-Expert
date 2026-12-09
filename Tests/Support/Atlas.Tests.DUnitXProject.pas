unit Atlas.Tests.DUnitXProject;

// Testhilfe: kleine DUnitX-Projekte aus Fixtures, Tests und Fällen bauen (wie Atlas.Text.DUnitX sie aus dem Quelltext
// liest) und prüfen, welche Tests ein Satz von Namen für --run trifft (wie DUnitX: ein Name trifft einen Test, wenn er
// ein Anfang des vollen Namens seiner Fixture oder genau sein voller Name ist).

interface

uses
  Atlas.Text.DUnitX;

type
  TTestDUnitXProject = record
  public
    /// <summary>Fixture AName mit den Tests AMethods (ohne Fälle).</summary>
    class function Fixture(const AName: string; const AMethods: array of string): TDUnitXFixture; static;
    /// <summary>AFixture, deren Test AMethod die Fälle ACases bekommt.</summary>
    class function WithCases(const AFixture: TDUnitXFixture; const AMethod: string;
      const ACases: array of string): TDUnitXFixture; static;
    class function NewUnit(const AName: string; const AFixtures: array of TDUnitXFixture): TDUnitXUnit; static;
    /// <summary>Kleines Projekt: Kunden.Tests (3 Tests), Rechnung.Tests (TRechnungTests mit 2, TPostenTests mit 1),
    /// Zahlung.Tests (1 Test).</summary>
    class function Small: TArray<TDUnitXUnit>; static;
    /// <summary>Trifft einer der Namen ANames den Test ATestName der Fixture AFixtureName?</summary>
    class function Hits(const ANames: TArray<string>; const AFixtureName, ATestName: string): Boolean; static;
    /// <summary>Alle Tests (bei [TestCase] je Fall) lassen sich über ANames treffen, außer denen mit einem Namen aus
    /// AExcludedTests und denen in einer Fixture aus AExcludedFixtures; die ausgeschlossenen nicht. Liefert die
    /// Namen, bei denen das nicht stimmt, durch Komma getrennt; '' = alles wie erwartet.</summary>
    class function RestMismatches(const AUnits: TArray<TDUnitXUnit>; const ANames: TArray<string>;
      const AExcludedTests, AExcludedFixtures: array of string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.DUnitX.CommandLine;

{ TTestDUnitXProject }

class function TTestDUnitXProject.Fixture(const AName: string; const AMethods: array of string): TDUnitXFixture;
var
  mMethod: string;
  mTest: TDUnitXTest;
begin
  Result := Default(TDUnitXFixture);
  Result.Name := AName;
  for mMethod in AMethods do
  begin
    mTest := Default(TDUnitXTest);
    mTest.Method := mMethod;
    Result.Tests := Result.Tests + [mTest];
  end;
end;

class function TTestDUnitXProject.WithCases(const AFixture: TDUnitXFixture; const AMethod: string;
  const ACases: array of string): TDUnitXFixture;
var
  mIndex, mCase: Integer;
begin
  Result := AFixture;
  Result.Tests := Copy(Result.Tests);
  for mIndex := 0 to High(Result.Tests) do
  begin
    if Result.Tests[mIndex].Method = AMethod then
    begin
      for mCase := 0 to High(ACases) do
      begin
        Result.Tests[mIndex].Cases := Result.Tests[mIndex].Cases + [ACases[mCase]];
      end;
    end;
  end;
end;

class function TTestDUnitXProject.NewUnit(const AName: string; const AFixtures: array of TDUnitXFixture): TDUnitXUnit;
var
  mIndex: Integer;
begin
  Result := Default(TDUnitXUnit);
  Result.UnitName := AName;
  for mIndex := 0 to High(AFixtures) do
  begin
    Result.Fixtures := Result.Fixtures + [AFixtures[mIndex]];
  end;
end;

class function TTestDUnitXProject.Small: TArray<TDUnitXUnit>;
begin
  Result := [
    NewUnit('Kunden.Tests', [Fixture('TKundenTests', ['Laedt', 'Speichert', 'Loescht'])]),
    NewUnit('Rechnung.Tests', [Fixture('TRechnungTests', ['Summe', 'Steuer']), Fixture('TPostenTests', ['Anlegen'])]),
    NewUnit('Zahlung.Tests', [Fixture('TZahlungTests', ['Bucht'])])];
end;

class function TTestDUnitXProject.Hits(const ANames: TArray<string>; const AFixtureName, ATestName: string): Boolean;
var
  mName: string;
begin
  Result := False;
  for mName in ANames do
  begin
    if SameText(Copy(AFixtureName, 1, Length(mName)), mName) or SameText(mName, ATestName) then
    begin
      Exit(True);
    end;
  end;
end;

class function TTestDUnitXProject.RestMismatches(const AUnits: TArray<TDUnitXUnit>; const ANames: TArray<string>;
  const AExcludedTests, AExcludedFixtures: array of string): string;
var
  mUnit: TDUnitXUnit;
  mFixture: TDUnitXFixture;
  mTest: TDUnitXTest;
  mFixtureName, mCase: string;

  procedure Check(const AName: string);
  var
    mExpected: Boolean;
  begin
    mExpected := not MatchText(AName, AExcludedTests) and not MatchText(mFixtureName, AExcludedFixtures);
    if mExpected <> Hits(ANames, mFixtureName, AName) then
    begin
      Result := Result + IfThen(Result = '', '', ', ') + AName;
    end;
  end;

begin
  Result := '';
  for mUnit in AUnits do
  begin
    for mFixture in mUnit.Fixtures do
    begin
      mFixtureName := TDUnitXCommandLine.TestName(mUnit.UnitName, mFixture.Name, '');
      for mTest in mFixture.Tests do
      begin
        if Length(mTest.Cases) = 0 then
        begin
          Check(TDUnitXCommandLine.TestName(mUnit.UnitName, mFixture.Name, mTest.Method));
        end;
        for mCase in mTest.Cases do
        begin
          Check(TDUnitXCommandLine.CaseName(mUnit.UnitName, mFixture.Name, mTest.Method, mCase));
        end;
      end;
    end;
  end;
end;

end.
