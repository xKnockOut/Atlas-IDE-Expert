unit Atlas.IDE.Tests.Testing.RestRun.Tests;

// Tests des Laufs ohne den hängenden Test (#2397): Die Namen für --run müssen genau alle Tests treffen außer dem
// hängenden (bzw. der hängenden Fixture); DUnitX trifft einen Test, wenn ein Name ein Anfang des vollen Namens seiner
// Fixture oder genau sein voller Name ist. Auch bei sehr vielen Fixtures muss die Liste in die Befehlszeile passen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestRestTests = class
  public
    [Test]
    procedure RunsEverythingElseWithoutHungTest;
    [Test]
    procedure KeepsOtherTestsOfSameFixture;
    [Test]
    procedure ExcludesOnlyHungCase;
    [Test]
    procedure ExcludesWholeFixtureWhenSetupHangs;
    [Test]
    procedure KeepsFixtureWhoseNameStartsLikeHungOne;
    [Test]
    procedure KeepsFixtureWhoseNameIsStartOfHungOne;
    [Test]
    procedure UnknownHangRunsEverything;
    [Test]
    procedure ShortListNamesFixtures;
    [Test]
    procedure BigProjectFitsCommandLine;
    [Test]
    procedure BigProjectKeepsEveryOtherTest;
    [Test]
    procedure HangInSecondUnitWithSameStart;
    [Test]
    procedure KeepsFixtureOfOtherUnitWhoseNameIsStartOfHungOne;
    [Test]
    procedure ExcludesSeveralHangs;
    [Test]
    procedure BigProjectExcludesSeveralHangs;
    [Test]
    procedure ExcludesKnownTestAndFixtureHangs;
    [Test]
    procedure ExcludesNothingWithoutHang;
    [Test]
    procedure ExcludesNothingWhenHangIsInNoUnit;
    [Test]
    procedure ExcludesNothingWhenOneOfSeveralHangsIsInNoUnit;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.DUnitX,
  Atlas.Text.DUnitX.CommandLine,
  Atlas.IDE.Tests.Testing.Hang,
  Atlas.IDE.Tests.Testing.RestRun;

function Fixture(const AName: string; const AMethods: array of string): TDUnitXFixture;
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

function WithCases(const AFixture: TDUnitXFixture; const AMethod: string;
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

function NewUnit(const AName: string; const AFixtures: array of TDUnitXFixture): TDUnitXUnit;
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

function Hung(AKind: TAtlasTestRunningKind; const AName: string): TAtlasTestRunning;
begin
  Result := Default(TAtlasTestRunning);
  Result.Kind := AKind;
  Result.Name := AName;
end;

function One(AKind: TAtlasTestRunningKind; const AName: string): TArray<TAtlasTestRunning>;
begin
  Result := TArray<TAtlasTestRunning>.Create(Hung(AKind, AName));
end;

/// <summary>Wie DUnitX: Ein Name trifft einen Test, wenn er ein Anfang des vollen Namens der Fixture ist oder genau
/// der volle Name des Tests.</summary>
function Hits(const ANames: TArray<string>; const AFixtureName, ATestName: string): Boolean;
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

function Listed(const AList: array of string; const AName: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in AList do
  begin
    Result := Result or SameText(mItem, AName);
  end;
end;

/// <summary>Alle Tests (bei [TestCase] je Fall) lassen sich über ANames treffen, außer denen mit einem Namen aus
/// AExcludedTests und denen in einer Fixture aus AExcludedFixtures; die ausgeschlossenen nicht.</summary>
procedure CheckRest(const AUnits: TArray<TDUnitXUnit>; const ANames: TArray<string>;
  const AExcludedTests, AExcludedFixtures: array of string);
var
  mUnit: TDUnitXUnit;
  mFixture: TDUnitXFixture;
  mTest: TDUnitXTest;
  mFixtureName, mTestName, mCase: string;
  mExpected: Boolean;

  procedure Check(const AName: string);
  begin
    mExpected := not Listed(AExcludedTests, AName) and not Listed(AExcludedFixtures, mFixtureName);
    Assert.AreEqual(mExpected, Hits(ANames, mFixtureName, AName), AName);
  end;

begin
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
          mTestName := TDUnitXCommandLine.CaseName(mUnit.UnitName, mFixture.Name, mTest.Method, mCase);
          Check(mTestName);
        end;
      end;
    end;
  end;
end;

function SmallProject: TArray<TDUnitXUnit>;
begin
  Result := [
    NewUnit('Kunden.Tests', [Fixture('TKundenTests', ['Laedt', 'Speichert', 'Loescht'])]),
    NewUnit('Rechnung.Tests', [Fixture('TRechnungTests', ['Summe', 'Steuer']), Fixture('TPostenTests', ['Anlegen'])]),
    NewUnit('Zahlung.Tests', [Fixture('TZahlungTests', ['Bucht'])])];
end;

procedure TAtlasTestRestTests.RunsEverythingElseWithoutHungTest;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  mUnits := SmallProject;
  CheckRest(mUnits,
    TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test, 'Rechnung.Tests.TRechnungTests.Steuer')),
    ['Rechnung.Tests.TRechnungTests.Steuer'], []);
end;

procedure TAtlasTestRestTests.KeepsOtherTestsOfSameFixture;
var
  mUnits: TArray<TDUnitXUnit>;
  mNames: TArray<string>;
  mName: string;
  mFound: Boolean;
begin
  mUnits := SmallProject;
  mNames := TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test, 'Kunden.Tests.TKundenTests.Speichert'));
  mFound := False;
  for mName in mNames do
  begin
    mFound := mFound or SameText(mName, 'Kunden.Tests.TKundenTests.Laedt');
    Assert.AreNotEqual('Kunden.Tests.TKundenTests', mName, 'die ganze Fixture träfe den hängenden Test mit');
  end;
  Assert.IsTrue(mFound, 'die übrigen Tests der Fixture stehen einzeln da');
end;

procedure TAtlasTestRestTests.ExcludesOnlyHungCase;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  mUnits := [NewUnit('Zins.Tests', [WithCases(Fixture('TZinsTests', ['Rechnet', 'Rundet']), 'Rechnet',
    ['Fall1', 'Fall2', 'Fall3'])]), SmallProject[0]];
  CheckRest(mUnits,
    TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test, 'Zins.Tests.TZinsTests.Rechnet.Fall2')),
    ['Zins.Tests.TZinsTests.Rechnet.Fall2'], []);
end;

procedure TAtlasTestRestTests.ExcludesWholeFixtureWhenSetupHangs;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  mUnits := SmallProject;
  CheckRest(mUnits,
    TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.FixtureSetup, 'Rechnung.Tests.TRechnungTests')),
    [], ['Rechnung.Tests.TRechnungTests']);
end;

procedure TAtlasTestRestTests.KeepsFixtureWhoseNameStartsLikeHungOne;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  // TFoo und TFooBar: Der Name „U.TFoo“ träfe auch TFooBar; hängt TFooBar, bleibt TFoo trotzdem dabei.
  mUnits := [NewUnit('U', [Fixture('TFoo', ['A', 'B']), Fixture('TFooBar', ['A', 'B'])])];
  CheckRest(mUnits, TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test, 'U.TFooBar.B')), ['U.TFooBar.B'], []);
end;

procedure TAtlasTestRestTests.KeepsFixtureWhoseNameIsStartOfHungOne;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  // Hängt TFoo.B, darf TFooBar mitlaufen: kein Name „U.TFoo“, der TFoo ganz träfe.
  mUnits := [NewUnit('U', [Fixture('TFoo', ['A', 'B']), Fixture('TFooBar', ['A', 'B'])])];
  CheckRest(mUnits, TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test, 'U.TFoo.B')), ['U.TFoo.B'], []);
end;

procedure TAtlasTestRestTests.UnknownHangRunsEverything;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  mUnits := SmallProject;
  CheckRest(mUnits, TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test, 'Fremd.Tests.TFremd.Test')), [], []);
end;

procedure TAtlasTestRestTests.ShortListNamesFixtures;
var
  mUnits: TArray<TDUnitXUnit>;
  mNames: TArray<string>;
  mName: string;
  mFound: Boolean;
begin
  mUnits := SmallProject;
  mNames := TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test, 'Kunden.Tests.TKundenTests.Laedt'));
  mFound := False;
  for mName in mNames do
  begin
    mFound := mFound or SameText(mName, 'Zahlung.Tests.TZahlungTests');
  end;
  Assert.IsTrue(mFound, 'eine kurze Liste nennt ganze Fixtures, lesbar im Protokoll');
end;

function BigProject: TArray<TDUnitXUnit>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 1 to 1500 do
  begin
    Result := Result + [NewUnit(Format('Atlas.Modul%d.Bereich.Funktion.Tests', [mIndex]),
      [Fixture('TFunktionTests', ['Laedt', 'Speichert']), Fixture('TFunktionHilfeTests', ['Hilft'])])];
  end;
end;

procedure TAtlasTestRestTests.BigProjectFitsCommandLine;
var
  mUnits: TArray<TDUnitXUnit>;
  mNames: TArray<string>;
begin
  mUnits := BigProject;
  mNames := TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test,
    'Atlas.Modul700.Bereich.Funktion.Tests.TFunktionTests.Speichert'));
  Assert.IsTrue(Length(string.Join(',', mNames)) <= TDUnitXCommandLine.cMaxRunLength,
    'sonst ließe Arguments --run weg und der hängende Test liefe mit');
end;

procedure TAtlasTestRestTests.BigProjectKeepsEveryOtherTest;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  mUnits := BigProject;
  CheckRest(mUnits, TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test,
    'Atlas.Modul700.Bereich.Funktion.Tests.TFunktionTests.Speichert')),
    ['Atlas.Modul700.Bereich.Funktion.Tests.TFunktionTests.Speichert'], []);
end;

procedure TAtlasTestRestTests.HangInSecondUnitWithSameStart;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  // Der Unitname „A“ ist der Anfang von „A.B“: Weder Name noch Fixture darf den Hänger in A.B treffen.
  mUnits := [NewUnit('A', [Fixture('TX', ['T1'])]), NewUnit('A.B', [Fixture('TY', ['T1', 'T2'])])];
  CheckRest(mUnits, TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test, 'A.B.TY.T2')), ['A.B.TY.T2'], []);
end;

procedure TAtlasTestRestTests.KeepsFixtureOfOtherUnitWhoseNameIsStartOfHungOne;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  // Die Fixture „A.TX“ hat den Namen als Anfang von „A.TX.TZ“ (Unit A.TX): Der Name „A.TX“ träfe den Hänger mit.
  mUnits := [NewUnit('A', [Fixture('TX', ['T1', 'T2'])]), NewUnit('A.TX', [Fixture('TZ', ['T1', 'T2'])])];
  CheckRest(mUnits, TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test, 'A.TX.TZ.T2')), ['A.TX.TZ.T2'], []);
end;

procedure TAtlasTestRestTests.ExcludesSeveralHangs;
var
  mUnits: TArray<TDUnitXUnit>;
  mHung: TArray<TAtlasTestRunning>;
begin
  // Ein zweiter Hänger im Rest-Lauf darf den ersten nicht wieder laufen lassen.
  mUnits := SmallProject;
  mHung := TArray<TAtlasTestRunning>.Create(Hung(TAtlasTestRunningKind.Test, 'Kunden.Tests.TKundenTests.Speichert'),
    Hung(TAtlasTestRunningKind.FixtureSetup, 'Rechnung.Tests.TRechnungTests'),
    Hung(TAtlasTestRunningKind.Test, 'Kunden.Tests.TKundenTests.Loescht'));
  CheckRest(mUnits, TAtlasTestRest.Names(mUnits, mHung),
    ['Kunden.Tests.TKundenTests.Speichert', 'Kunden.Tests.TKundenTests.Loescht'], ['Rechnung.Tests.TRechnungTests']);
end;

procedure TAtlasTestRestTests.BigProjectExcludesSeveralHangs;
var
  mUnits: TArray<TDUnitXUnit>;
  mHung: TArray<TAtlasTestRunning>;
  mNames: TArray<string>;
begin
  mUnits := BigProject;
  mHung := TArray<TAtlasTestRunning>.Create(
    Hung(TAtlasTestRunningKind.Test, 'Atlas.Modul700.Bereich.Funktion.Tests.TFunktionTests.Speichert'),
    Hung(TAtlasTestRunningKind.FixtureSetup, 'Atlas.Modul1200.Bereich.Funktion.Tests.TFunktionHilfeTests'),
    Hung(TAtlasTestRunningKind.Test, 'Atlas.Modul7.Bereich.Funktion.Tests.TFunktionTests.Laedt'));
  mNames := TAtlasTestRest.Names(mUnits, mHung);
  Assert.IsTrue(Length(string.Join(',', mNames)) <= TDUnitXCommandLine.cMaxRunLength, 'passt in die Befehlszeile');
  CheckRest(mUnits, mNames, ['Atlas.Modul700.Bereich.Funktion.Tests.TFunktionTests.Speichert',
    'Atlas.Modul7.Bereich.Funktion.Tests.TFunktionTests.Laedt'],
    ['Atlas.Modul1200.Bereich.Funktion.Tests.TFunktionHilfeTests']);
end;

procedure TAtlasTestRestTests.ExcludesKnownTestAndFixtureHangs;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  mUnits := SmallProject;
  Assert.IsTrue(TAtlasTestRest.Excludes(mUnits, One(TAtlasTestRunningKind.Test, 'Kunden.Tests.TKundenTests.Speichert')),
    'Test');
  Assert.IsTrue(TAtlasTestRest.Excludes(mUnits, One(TAtlasTestRunningKind.FixtureSetup, 'Rechnung.Tests.TPostenTests')),
    'Setup der Fixture');
  Assert.IsTrue(TAtlasTestRest.Excludes(mUnits, One(TAtlasTestRunningKind.Fixture, 'Zahlung.Tests.TZahlungTests')),
    'Fixture');
end;

procedure TAtlasTestRestTests.ExcludesNothingWithoutHang;
begin
  Assert.IsFalse(TAtlasTestRest.Excludes(SmallProject, nil));
end;

procedure TAtlasTestRestTests.ExcludesNothingWhenHangIsInNoUnit;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  // Der Lauf träfe den Hänger sonst mit: Die Liste hätte keinen Namen, der ihn ausschließt.
  mUnits := SmallProject;
  Assert.IsFalse(TAtlasTestRest.Excludes(mUnits, One(TAtlasTestRunningKind.Test, 'Unbekannt.Tests.TXTests.T1')));
  Assert.IsFalse(TAtlasTestRest.Excludes(mUnits,
    One(TAtlasTestRunningKind.FixtureSetup, 'Rechnung.Tests.TGibtEsNicht')));
end;

procedure TAtlasTestRestTests.ExcludesNothingWhenOneOfSeveralHangsIsInNoUnit;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  mUnits := SmallProject;
  Assert.IsFalse(TAtlasTestRest.Excludes(mUnits, TArray<TAtlasTestRunning>.Create(
    Hung(TAtlasTestRunningKind.Test, 'Kunden.Tests.TKundenTests.Speichert'),
    Hung(TAtlasTestRunningKind.Test, 'Unbekannt.Tests.TXTests.T1'))));
end;

end.
