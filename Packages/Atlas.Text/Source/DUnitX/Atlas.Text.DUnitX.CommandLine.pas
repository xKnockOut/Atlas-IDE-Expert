/// <summary>Bildet die Befehlszeile eines DUnitX-Testprogramms (#69, #585): volle Testnamen für --run und die Argumente
/// eines Laufs.</summary>
/// <remarks>
/// Befehlszeile eines DUnitX-Testprogramms, gemeinsam für Server und Plugin (#69, #585): volle Namen für --run
/// (Unit.Fixture.Methode, bei [TestCase] Unit.Fixture.Methode.Fall) und die Argumente eines Laufs. --run
/// (TNameFilter von DUnitX) trifft einen Test, wenn ein Name ein Anfang des vollen Namens seiner Fixture oder genau
/// sein voller Name ist; RunNames bildet darum Namen, die genau das Gewählte treffen. Fixtures und Tests liest
/// Atlas.Text.DUnitX aus dem Quelltext. Passen die Namen nicht in --run (zu lang für die Befehlszeile oder ein Komma im
/// Namen, #2400), stehen sie in einer Datei für --runlist, ein Name je Zeile.</remarks>
unit Atlas.Text.DUnitX.CommandLine;

interface

uses
  Atlas.Text.DUnitX;

type
  TDUnitXCommandLine = class
  public const
    /// <summary>Höchstlänge der Namen in einem --run-Argument; darüber alle Tests (Windows erlaubt 32767 Zeichen
    /// je Befehlszeile).</summary>
    cMaxRunLength = 24000;
  public
    /// <summary>Voller Name für --run: Unit.Fixture bzw. Unit.Fixture.Methode (AMethod = '').</summary>
    class function TestName(const AUnitName, AFixture, AMethod: string): string; static;
    /// <summary>Voller Name eines Testfalls wie in DUnitX: Unit.Fixture.Methode.Fall; ein Fall in Klammern
    /// ohne Punkt davor, ein leerer Fall ergibt Unit.Fixture.Methode.</summary>
    class function CaseName(const AUnitName, AFixture, AMethod, ACase: string): string; static;
    /// <summary>Für Meldungen: Fixture.Methode.Fall ohne Unit; leere Methode bzw. leerer Fall fallen weg.</summary>
    class function Caption(const AFixture, AMethod, ACase: string): string; static;
    /// <summary>Namen für --run, die genau die Fixture AFixtureIndex (ATestIndex = -1), den Test ATestIndex mit
    /// allen Fällen (ACaseIndex = -1) bzw. nur den Fall ACaseIndex treffen (#585). [TestCase]-Methoden: je Fall
    /// ein Name (Unit.Fixture.Methode allein trifft sie nicht); mit [Ignore] führt DUnitX sie als einen Test
    /// ohne Fall. Eine Fixture, deren Name der Anfang einer anderen Fixture der Unit ist, wird über ihre Tests
    /// genannt, sonst liefe die andere mit (DUnitX vergleicht den Anfang). Leer bei ungültigem Index.</summary>
    class function RunNames(const AUnit: TDUnitXUnit; AFixtureIndex, ATestIndex,
      ACaseIndex: Integer): TArray<string>; static;
    /// <summary>Argumente eines Laufs: XML-Bericht nach AResultFile, ohne Warten am Ende, mit --run, wenn ATests
    /// Namen enthält (sonst alle Tests). Einträge, die mit „--“ beginnen (--include:Kat, --exclude:Kat der
    /// Testlisten, #2167), gehen als eigene Option an das Programm, nicht in --run.</summary>
    class function Arguments(const AResultFile: string; const ATests: TArray<string>): TArray<string>; static;
    /// <summary>Passen die Namen aus ATests (ohne die Optionen mit „--“) nicht in --run: länger als cMaxRunLength oder
    /// ein Name mit Komma (--run trennt daran)? Dann gehören sie in eine Datei für --runlist (#2400).</summary>
    class function NeedsRunList(const ATests: TArray<string>): Boolean; static;
    /// <summary>Inhalt der Datei für --runlist: die Namen aus ATests (ohne leere und ohne Optionen mit „--“), ein
    /// Name je Zeile.</summary>
    class function RunListText(const ATests: TArray<string>): string; static;
    /// <summary>Wie Arguments, die Namen aber in der Datei AListFile (--runlist, Inhalt RunListText) statt in --run:
    /// ohne Grenze der Befehlszeile und ohne Trennung an Kommas. Ohne Namen keine Liste.</summary>
    class function ArgumentsWithList(const AResultFile, AListFile: string;
      const ATests: TArray<string>): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils;

{ TDUnitXCommandLine }

class function TDUnitXCommandLine.TestName(const AUnitName, AFixture, AMethod: string): string;
begin
  Result := AFixture;
  if AUnitName <> '' then
  begin
    Result := AUnitName + '.' + Result;
  end;
  if AMethod <> '' then
  begin
    Result := Result + '.' + AMethod;
  end;
end;

class function TDUnitXCommandLine.Caption(const AFixture, AMethod, ACase: string): string;
begin
  Result := TestName('', AFixture, AMethod);
  if ACase <> '' then
  begin
    Result := Result + '.' + ACase;
  end;
end;

class function TDUnitXCommandLine.CaseName(const AUnitName, AFixture, AMethod, ACase: string): string;
begin
  Result := TestName(AUnitName, AFixture, AMethod);
  // TDUnitXTestCase.GetName: „Methode(1,2)“ bei AutoNameTestCase, sonst „Methode.Fall“.
  if ACase = '' then
  begin
    Exit;
  end;
  if ACase[1] = '(' then
  begin
    Result := Result + ACase;
  end
  else
  begin
    Result := Result + '.' + ACase;
  end;
end;

class function TDUnitXCommandLine.RunNames(const AUnit: TDUnitXUnit; AFixtureIndex, ATestIndex,
  ACaseIndex: Integer): TArray<string>;
var
  mFixture: TDUnitXFixture;
  mTest: TDUnitXTest;
  mIndex: Integer;
  mName: string;
  mShadowed: Boolean;
  mNames: TArray<string>;

  procedure Add(const AName: string);
  var
    mKnown: string;
  begin
    for mKnown in mNames do
    begin
      if SameText(mKnown, AName) then
      begin
        Exit;
      end;
    end;
    mNames := mNames + [AName];
  end;

  procedure AddTest(const ATest: TDUnitXTest; ACase: Integer);
  var
    mCaseIndex: Integer;
  begin
    // Ohne Fälle oder mit [Ignore] (DUnitX führt sie dann als einen Test): der Name der Methode.
    if (Length(ATest.Cases) = 0) or ATest.Ignored then
    begin
      Add(TestName(AUnit.UnitName, mFixture.Name, ATest.Method));
    end
    else if (ACase >= 0) and (ACase <= High(ATest.Cases)) then
    begin
      Add(CaseName(AUnit.UnitName, mFixture.Name, ATest.Method, ATest.Cases[ACase]));
    end
    else
    begin
      for mCaseIndex := 0 to High(ATest.Cases) do
      begin
        Add(CaseName(AUnit.UnitName, mFixture.Name, ATest.Method, ATest.Cases[mCaseIndex]));
      end;
    end;
  end;

begin
  Result := nil;
  mNames := nil;
  if (AFixtureIndex < 0) or (AFixtureIndex > High(AUnit.Fixtures)) then
  begin
    Exit;
  end;
  mFixture := AUnit.Fixtures[AFixtureIndex];
  if ATestIndex >= 0 then
  begin
    if ATestIndex > High(mFixture.Tests) then
    begin
      Exit;
    end;
    mTest := mFixture.Tests[ATestIndex];
    AddTest(mTest, ACaseIndex);
    Exit(mNames);
  end;
  // Die ganze Fixture: Unit.Fixture, außer eine andere Fixture der Unit beginnt mit demselben Namen.
  mShadowed := False;
  for mIndex := 0 to High(AUnit.Fixtures) do
  begin
    mName := AUnit.Fixtures[mIndex].Name;
    if (mIndex <> AFixtureIndex) and (Length(mName) > Length(mFixture.Name)) and
      SameText(Copy(mName, 1, Length(mFixture.Name)), mFixture.Name) then
    begin
      mShadowed := True;
    end;
  end;
  if not mShadowed then
  begin
    Result := [TestName(AUnit.UnitName, mFixture.Name, '')];
    Exit;
  end;
  for mTest in mFixture.Tests do
  begin
    AddTest(mTest, -1);
  end;
  Result := mNames;
end;

/// <summary>Teilt ATests in die Optionen (mit „--“) und die Namen.</summary>
procedure SplitTests(const ATests: TArray<string>; out AOptions, ANames: TArray<string>);
var
  mTest: string;
begin
  AOptions := nil;
  ANames := nil;
  for mTest in ATests do
  begin
    if Copy(mTest, 1, 2) = '--' then
    begin
      AOptions := AOptions + [mTest];
    end
    else if mTest <> '' then
    begin
      ANames := ANames + [mTest];
    end;
  end;
end;

class function TDUnitXCommandLine.Arguments(const AResultFile: string; const ATests: TArray<string>): TArray<string>;
var
  mRun: string;
  mOptions, mNames: TArray<string>;
begin
  // Nur Optionen, die alle DUnitX-Fassungen seit RAD Studio 10 kennen; eine unbekannte Option lässt das
  // Testprogramm ohne Lauf enden (TDUnitX.CheckCommandLine).
  SplitTests(ATests, mOptions, mNames);
  Result := ['--exitbehavior:Continue', '--xmlfile:' + AResultFile] + mOptions;
  mRun := string.Join(',', mNames);
  if (mRun <> '') and (Length(mRun) <= cMaxRunLength) then
  begin
    Result := Result + ['--run:' + mRun];
  end;
end;

class function TDUnitXCommandLine.NeedsRunList(const ATests: TArray<string>): Boolean;
var
  mOptions, mNames: TArray<string>;
  mName: string;
begin
  SplitTests(ATests, mOptions, mNames);
  Result := Length(string.Join(',', mNames)) > cMaxRunLength;
  for mName in mNames do
  begin
    Result := Result or (Pos(',', mName) > 0);
  end;
end;

class function TDUnitXCommandLine.RunListText(const ATests: TArray<string>): string;
var
  mOptions, mNames: TArray<string>;
  mName: string;
begin
  SplitTests(ATests, mOptions, mNames);
  Result := '';
  for mName in mNames do
  begin
    Result := Result + mName + #13#10;
  end;
end;

class function TDUnitXCommandLine.ArgumentsWithList(const AResultFile, AListFile: string;
  const ATests: TArray<string>): TArray<string>;
var
  mOptions, mNames: TArray<string>;
begin
  SplitTests(ATests, mOptions, mNames);
  Result := ['--exitbehavior:Continue', '--xmlfile:' + AResultFile] + mOptions;
  if Length(mNames) > 0 then
  begin
    Result := Result + ['--runlist:' + AListFile];
  end;
end;

end.
