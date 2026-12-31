unit Atlas.IDE.Tests.Testing.Internals.RestRun.Tests;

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
  Atlas.Tests.DUnitXProject,
  Atlas.IDE.Tests.Testing.Internals.Hang,
  Atlas.IDE.Tests.Testing.Internals.RestRun;

type
  TProj = TTestDUnitXProject;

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

procedure TAtlasTestRestTests.RunsEverythingElseWithoutHungTest;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  mUnits := TProj.Small;
  Assert.AreEqual('', TProj.RestMismatches(mUnits,
    TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test, 'Rechnung.Tests.TRechnungTests.Steuer')),
    ['Rechnung.Tests.TRechnungTests.Steuer'], []),
    'Abweichungen von der Erwartung');
end;

procedure TAtlasTestRestTests.KeepsOtherTestsOfSameFixture;
var
  mUnits: TArray<TDUnitXUnit>;
  mNames: TArray<string>;
  mName: string;
  mFound: Boolean;
begin
  mUnits := TProj.Small;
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
  mUnits := [TProj.NewUnit('Zins.Tests', [TProj.WithCases(TProj.Fixture('TZinsTests', ['Rechnet', 'Rundet']), 'Rechnet',
    ['Fall1', 'Fall2', 'Fall3'])]), TProj.Small[0]];
  Assert.AreEqual('', TProj.RestMismatches(mUnits,
    TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test, 'Zins.Tests.TZinsTests.Rechnet.Fall2')),
    ['Zins.Tests.TZinsTests.Rechnet.Fall2'], []),
    'Abweichungen von der Erwartung');
end;

procedure TAtlasTestRestTests.ExcludesWholeFixtureWhenSetupHangs;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  mUnits := TProj.Small;
  Assert.AreEqual('', TProj.RestMismatches(mUnits,
    TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.FixtureSetup, 'Rechnung.Tests.TRechnungTests')),
    [], ['Rechnung.Tests.TRechnungTests']),
    'Abweichungen von der Erwartung');
end;

procedure TAtlasTestRestTests.KeepsFixtureWhoseNameStartsLikeHungOne;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  // TFoo und TFooBar: Der Name „U.TFoo“ träfe auch TFooBar; hängt TFooBar, bleibt TFoo trotzdem dabei.
  mUnits := [TProj.NewUnit('U', [TProj.Fixture('TFoo', ['A', 'B']), TProj.Fixture('TFooBar', ['A', 'B'])])];
  Assert.AreEqual('', TProj.RestMismatches(mUnits, TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test, 'U.TFooBar.B')),
    ['U.TFooBar.B'], []),
    'Abweichungen von der Erwartung');
end;

procedure TAtlasTestRestTests.KeepsFixtureWhoseNameIsStartOfHungOne;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  // Hängt TFoo.B, darf TFooBar mitlaufen: kein Name „U.TFoo“, der TFoo ganz träfe.
  mUnits := [TProj.NewUnit('U', [TProj.Fixture('TFoo', ['A', 'B']), TProj.Fixture('TFooBar', ['A', 'B'])])];
  Assert.AreEqual('', TProj.RestMismatches(mUnits, TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test, 'U.TFoo.B')), ['U.TFoo.B'], []),
    'Abweichungen von der Erwartung');
end;

procedure TAtlasTestRestTests.UnknownHangRunsEverything;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  mUnits := TProj.Small;
  Assert.AreEqual('', TProj.RestMismatches(mUnits, TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test, 'Fremd.Tests.TFremd.Test')),
    [], []),
    'Abweichungen von der Erwartung');
end;

procedure TAtlasTestRestTests.ShortListNamesFixtures;
var
  mUnits: TArray<TDUnitXUnit>;
  mNames: TArray<string>;
  mName: string;
  mFound: Boolean;
begin
  mUnits := TProj.Small;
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
    Result := Result + [TProj.NewUnit(Format('Atlas.Modul%d.Bereich.Funktion.Tests', [mIndex]),
      [TProj.Fixture('TFunktionTests', ['Laedt', 'Speichert']), TProj.Fixture('TFunktionHilfeTests', ['Hilft'])])];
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
  Assert.AreEqual('', TProj.RestMismatches(mUnits, TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test,
    'Atlas.Modul700.Bereich.Funktion.Tests.TFunktionTests.Speichert')),
    ['Atlas.Modul700.Bereich.Funktion.Tests.TFunktionTests.Speichert'], []),
    'Abweichungen von der Erwartung');
end;

procedure TAtlasTestRestTests.HangInSecondUnitWithSameStart;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  // Der Unitname „A“ ist der Anfang von „A.B“: Weder Name noch Fixture darf den Hänger in A.B treffen.
  mUnits := [TProj.NewUnit('A', [TProj.Fixture('TX', ['T1'])]),
    TProj.NewUnit('A.B', [TProj.Fixture('TY', ['T1', 'T2'])])];
  Assert.AreEqual('', TProj.RestMismatches(mUnits, TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test, 'A.B.TY.T2')),
    ['A.B.TY.T2'], []),
    'Abweichungen von der Erwartung');
end;

procedure TAtlasTestRestTests.KeepsFixtureOfOtherUnitWhoseNameIsStartOfHungOne;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  // Die Fixture „A.TX“ hat den Namen als Anfang von „A.TX.TZ“ (Unit A.TX): Der Name „A.TX“ träfe den Hänger mit.
  mUnits := [TProj.NewUnit('A', [TProj.Fixture('TX', ['T1', 'T2'])]),
    TProj.NewUnit('A.TX', [TProj.Fixture('TZ', ['T1', 'T2'])])];
  Assert.AreEqual('', TProj.RestMismatches(mUnits, TAtlasTestRest.Names(mUnits, One(TAtlasTestRunningKind.Test, 'A.TX.TZ.T2')),
    ['A.TX.TZ.T2'], []),
    'Abweichungen von der Erwartung');
end;

procedure TAtlasTestRestTests.ExcludesSeveralHangs;
var
  mUnits: TArray<TDUnitXUnit>;
  mHung: TArray<TAtlasTestRunning>;
begin
  // Ein zweiter Hänger im Rest-Lauf darf den ersten nicht wieder laufen lassen.
  mUnits := TProj.Small;
  mHung := TArray<TAtlasTestRunning>.Create(Hung(TAtlasTestRunningKind.Test, 'Kunden.Tests.TKundenTests.Speichert'),
    Hung(TAtlasTestRunningKind.FixtureSetup, 'Rechnung.Tests.TRechnungTests'),
    Hung(TAtlasTestRunningKind.Test, 'Kunden.Tests.TKundenTests.Loescht'));
  Assert.AreEqual('', TProj.RestMismatches(mUnits, TAtlasTestRest.Names(mUnits, mHung),
    ['Kunden.Tests.TKundenTests.Speichert', 'Kunden.Tests.TKundenTests.Loescht'], ['Rechnung.Tests.TRechnungTests']),
    'Abweichungen von der Erwartung');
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
  Assert.AreEqual('', TProj.RestMismatches(mUnits, mNames, ['Atlas.Modul700.Bereich.Funktion.Tests.TFunktionTests.Speichert',
    'Atlas.Modul7.Bereich.Funktion.Tests.TFunktionTests.Laedt'],
    ['Atlas.Modul1200.Bereich.Funktion.Tests.TFunktionHilfeTests']),
    'Abweichungen von der Erwartung');
end;

procedure TAtlasTestRestTests.ExcludesKnownTestAndFixtureHangs;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  mUnits := TProj.Small;
  Assert.IsTrue(TAtlasTestRest.Excludes(mUnits, One(TAtlasTestRunningKind.Test, 'Kunden.Tests.TKundenTests.Speichert')),
    'Test');
  Assert.IsTrue(TAtlasTestRest.Excludes(mUnits, One(TAtlasTestRunningKind.FixtureSetup, 'Rechnung.Tests.TPostenTests')),
    'Setup der Fixture');
  Assert.IsTrue(TAtlasTestRest.Excludes(mUnits, One(TAtlasTestRunningKind.Fixture, 'Zahlung.Tests.TZahlungTests')),
    'Fixture');
end;

procedure TAtlasTestRestTests.ExcludesNothingWithoutHang;
begin
  Assert.IsFalse(TAtlasTestRest.Excludes(TProj.Small, nil));
end;

procedure TAtlasTestRestTests.ExcludesNothingWhenHangIsInNoUnit;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  // Der Lauf träfe den Hänger sonst mit: Die Liste hätte keinen Namen, der ihn ausschließt.
  mUnits := TProj.Small;
  Assert.IsFalse(TAtlasTestRest.Excludes(mUnits, One(TAtlasTestRunningKind.Test, 'Unbekannt.Tests.TXTests.T1')));
  Assert.IsFalse(TAtlasTestRest.Excludes(mUnits,
    One(TAtlasTestRunningKind.FixtureSetup, 'Rechnung.Tests.TGibtEsNicht')));
end;

procedure TAtlasTestRestTests.ExcludesNothingWhenOneOfSeveralHangsIsInNoUnit;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  mUnits := TProj.Small;
  Assert.IsFalse(TAtlasTestRest.Excludes(mUnits, TArray<TAtlasTestRunning>.Create(
    Hung(TAtlasTestRunningKind.Test, 'Kunden.Tests.TKundenTests.Speichert'),
    Hung(TAtlasTestRunningKind.Test, 'Unbekannt.Tests.TXTests.T1'))));
end;

end.
