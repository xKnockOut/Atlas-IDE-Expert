/// <summary>Tests der Testliste nach vollem Namen: Namen einer Testunit und letzter Stand je Test.</summary>
/// <remarks>Mehrere Fälle einer Methode zählen zusammen, ein späterer Lauf ersetzt nur seine Tests, übersprungen heißt
/// nicht gelaufen. Der zweite Teil geht den ganzen Weg: vom Bericht bzw. von der Ablage bis zum Stand.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.TestCatalog.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Text.TestResults,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tests.Testing.Internals.ResultBook,
  Atlas.IDE.Tests.Testing.Internals.TestCatalog;

type
  /// <summary>Tests von TAtlasTestCatalogNames und TAtlasNamedTestStates.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestCatalogTests = class
  private
    FStates: TAtlasNamedTestStates;
    /// <summary>Ergebnis der Methode AMethod der Fixture T.TFoo mit dem Fall ACase ('' = kein Fall).</summary>
    class function CaseOf(const AMethod, ACase: string; AOutcome: TTestOutcome): TTestCaseResult; static;
    /// <summary>Stand der Methode AMethod der Fixture T.TFoo.</summary>
    function StateOf(const AMethod: string): TAtlasNamedTestState;
    /// <summary>Ergebnisse ACases eines Laufs vom Stand des Codes ABuiltUtc übernehmen.</summary>
    procedure Take(ABuiltUtc: TDateTime; const ACases: TArray<TTestCaseResult>);
  public
    /// <summary>Leere Stände anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stände freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Jede Testmethode steht einmal in der Liste, Fälle nicht einzeln.</summary>
    [Test]
    procedure NamesListEveryMethodOnce;
    /// <summary>Ohne Unit-Namen gibt es keine Namen.</summary>
    [Test]
    procedure NamesNeedAUnitName;
    /// <summary>Ein Test ohne Ergebnis ist nicht gelaufen.</summary>
    [Test]
    procedure UnknownIsNotRun;
    /// <summary>Bestanden, fehlgeschlagen und mit Ausnahme abgebrochen.</summary>
    [Test]
    procedure OutcomesBecomeStates;
    /// <summary>Übersprungen zählt als nicht gelaufen.</summary>
    [Test]
    procedure SkippedIsNotRun;
    /// <summary>Ein roter Fall macht die Methode rot, auch wenn ein grüner danach kommt.</summary>
    [Test]
    procedure OneRedCaseMakesTheMethodRed;
    /// <summary>Der spätere Lauf gewinnt, lässt aber andere Tests stehen.</summary>
    [Test]
    procedure LaterRunReplacesOnlyItsTests;
    /// <summary>Die Schreibweise des Namens zählt nicht.</summary>
    [Test]
    procedure NamesIgnoreCase;
    /// <summary>Stände in der Reihenfolge der Namen, auch bei doppelten.</summary>
    [Test]
    procedure StatesKeepTheOrderOfTheNames;
    /// <summary>Im Lauf dabei ist, wer ein Ergebnis hat; übersprungen zählt nicht.</summary>
    [Test]
    procedure RanInNeedsAResult;
    /// <summary>Ein Name ohne Methode steht für alle Methoden der Fixture, auch nie gelaufene (#2053).</summary>
    [Test]
    procedure FixtureNameStandsForItsMethods;
    /// <summary>Tests mit [Ignore] laufen nie und zählen nicht, weder einzeln noch über ihre Fixture (#2053).</summary>
    [Test]
    procedure IgnoredMethodsAreLeftOut;
    /// <summary>Zu den gefragten Tests gehören nur die Units, mit deren Namen sie anfangen, jede einmal (#2053).
    /// </summary>
    [Test]
    procedure UnitFilesMatchTheNames;
    /// <summary>Ein Stand gilt ab dem Beginn seines Laufs; ohne Stand nie (#2053).</summary>
    [Test]
    procedure BuiltSinceComparesTheCode;
    /// <summary>Kommen die Fälle einer Methode aus zwei Läufen, zählt der ältere (#2053).</summary>
    [Test]
    procedure OldestCaseDecidesTheStart;
  end;

  /// <summary>Vom Bericht bzw. von der Ablage bis zum Stand eines Tests nach seinem vollen Namen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestCatalogRunsTests = class
  private
    FStates: TAtlasNamedTestStates;
    FStored: TAtlasStoredTestRuns;
    FBook: TAtlasTestResultBook;
    /// <summary>Inhalt der Ablage.</summary>
    FText: string;
    /// <summary>Änderungszeit der Ablage; 0 = es gibt sie nicht.</summary>
    FAge: TDateTime;
    /// <summary>Ein anderes Programm hält die Ablage offen.</summary>
    FLocked: Boolean;
    /// <summary>Gelungene Lesevorgänge.</summary>
    FReads: Integer;
    /// <summary>Stand des Tests AMethod der Fixture Rechner.Tests.TRechnerTests.</summary>
    function StateOf(const AMethod: string): TAtlasNamedTestState;
    /// <summary>Stammt der Stand von AMethod aus dem Code von ASinceUtc oder später?</summary>
    function BuiltSince(const AMethod: string; ASinceUtc: TDateTime): Boolean;
    /// <summary>Ergebnisse des Ergebnisbuchs übernehmen, wie der Katalog es tut.</summary>
    procedure TakeSession;
  public
    /// <summary>Leeres Ergebnisbuch, leere Ablage.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Alles freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Bericht des Standard-Loggers von DUnitX (ohne Unit).</summary>
    [Test]
    procedure ReportOfTheStandardLoggerReachesTheTest;
    /// <summary>Abgelegter letzter Lauf, mit und ohne [TestCase].</summary>
    [Test]
    procedure StoredRunReachesTheTest;
    /// <summary>Ablage ohne Fixture und Methode (ältere Fassung).</summary>
    [Test]
    procedure OlderStoredRunReachesTheTest;
    /// <summary>Eine Ablage wird nur bei Änderung neu gelesen.</summary>
    [Test]
    procedure StoredRunIsReadOnce;
    /// <summary>War die Ablage gesperrt, liest sie der nächste Aufruf.</summary>
    [Test]
    procedure LockedRunIsReadLater;
    /// <summary>Ein Hänger ist rot, bis der Test ein Ergebnis hat.</summary>
    [Test]
    procedure HungTestIsFailedUntilItHasAResult;
    /// <summary>Hängt das Setup, sind alle Tests der Fixture rot, auch nie gelaufene.</summary>
    [Test]
    procedure HungSetupFailsTheFixture;
    /// <summary>Ein umbenannter roter Fall verschwindet mit dem Lauf der ganzen Methode, ein Nachbar nicht mit einem
    /// Lauf nur eines Falls.</summary>
    [Test]
    procedure RenamedCaseDoesNotKeepTheMethodRed;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.DUnitX,
  Atlas.Text.TestResults.RunFile,
  Atlas.IDE.Tests.Testing.Internals.CaseMatch,
  Atlas.IDE.Tests.Testing.Internals.Hang;

const
  /// <summary>Beginn eines Laufs.</summary>
  cRun = 46000.5;
  /// <summary>Testprojekt.</summary>
  cProject = 'C:\P\Tests.dproj';
  /// <summary>Fixture mit Unit.</summary>
  cFixture = 'Rechner.Tests.TRechnerTests';
  /// <summary>Ablage eines letzten Laufs.</summary>
  cStored = 'C:\L\last-tests\p.json';

class function TAtlasTestCatalogTests.CaseOf(const AMethod, ACase: string; AOutcome: TTestOutcome): TTestCaseResult;
begin
  Result := Default(TTestCaseResult);
  Result.UnitName := 'T';
  Result.Fixture := 'TFoo';
  Result.Method := AMethod;
  Result.CaseName := ACase;
  Result.FullName := 'T.TFoo.' + AMethod;
  if ACase <> '' then
  begin
    Result.FullName := Result.FullName + '.' + ACase;
  end;
  Result.Outcome := AOutcome;
end;

function TAtlasTestCatalogTests.StateOf(const AMethod: string): TAtlasNamedTestState;
var
  mStates: TArray<TAtlasNamedTestState>;
begin
  mStates := FStates.StatesOf(TArray<string>.Create('T.TFoo.' + AMethod));
  Result := mStates[0];
end;

procedure TAtlasTestCatalogTests.Take(ABuiltUtc: TDateTime; const ACases: TArray<TTestCaseResult>);
begin
  FStates.Take(ACases,
    function(const ACase: TTestCaseResult): TDateTime
    begin
      Result := ABuiltUtc;
    end);
end;

procedure TAtlasTestCatalogTests.Setup;
begin
  FStates := TAtlasNamedTestStates.Create;
end;

procedure TAtlasTestCatalogTests.TearDown;
begin
  FStates.Free;
end;

procedure TAtlasTestCatalogTests.NamesListEveryMethodOnce;
var
  mNames: TArray<string>;
begin
  mNames := TAtlasTestCatalogNames.NamesOf(TDUnitXSource.Scan(TArray<string>.Create('unit Mein.T;', 'interface',
    'uses', '  DUnitX.TestFramework;', 'type', '  [TestFixture]', '  TFoo = class', '  public',
    '    [Test] procedure A;', '    [TestCase(''Eins'', ''1'')]', '    [TestCase(''Zwei'', ''2'')]',
    '    procedure B(AValue: Integer);', '  end;', '  [TestFixture]', '  TBar = class', '  public',
    '    [Test] procedure C;', '  end;')));
  Assert.AreEqual('Mein.T.TFoo.A,Mein.T.TFoo.B,Mein.T.TBar.C', string.Join(',', mNames));
end;

procedure TAtlasTestCatalogTests.NamesNeedAUnitName;
var
  mUnit: TDUnitXUnit;
begin
  mUnit := TDUnitXSource.Scan(TArray<string>.Create('unit T;', 'interface', 'uses', '  DUnitX.TestFramework;', 'type',
    '  [TestFixture]', '  TFoo = class', '  public', '    [Test] procedure A;', '  end;'));
  Assert.AreEqual(1, Integer(Length(TAtlasTestCatalogNames.NamesOf(mUnit))));
  mUnit.UnitName := '';
  Assert.AreEqual(0, Integer(Length(TAtlasTestCatalogNames.NamesOf(mUnit))));
end;

procedure TAtlasTestCatalogTests.UnknownIsNotRun;
begin
  Assert.IsTrue(StateOf('A') = TAtlasNamedTestState.NotRun);
end;

procedure TAtlasTestCatalogTests.OutcomesBecomeStates;
begin
  Take(cRun, TArray<TTestCaseResult>.Create(CaseOf('A', '', TTestOutcome.Passed),
    CaseOf('B', '', TTestOutcome.Failed), CaseOf('C', '', TTestOutcome.Error)));
  Assert.IsTrue(StateOf('A') = TAtlasNamedTestState.Passed);
  Assert.IsTrue(StateOf('B') = TAtlasNamedTestState.Failed);
  Assert.IsTrue(StateOf('C') = TAtlasNamedTestState.Failed);
end;

procedure TAtlasTestCatalogTests.SkippedIsNotRun;
begin
  Take(cRun, TArray<TTestCaseResult>.Create(CaseOf('A', '', TTestOutcome.Passed)));
  Take(cRun, TArray<TTestCaseResult>.Create(CaseOf('A', '', TTestOutcome.Skipped)));
  Assert.IsTrue(StateOf('A') = TAtlasNamedTestState.NotRun);
end;

procedure TAtlasTestCatalogTests.OneRedCaseMakesTheMethodRed;
begin
  Take(cRun, TArray<TTestCaseResult>.Create(CaseOf('B', 'Eins', TTestOutcome.Passed),
    CaseOf('B', 'Zwei', TTestOutcome.Failed), CaseOf('B', 'Drei', TTestOutcome.Passed),
    CaseOf('C', 'Eins', TTestOutcome.Passed), CaseOf('C', 'Zwei', TTestOutcome.Skipped)));
  Assert.IsTrue(StateOf('B') = TAtlasNamedTestState.Failed);
  Assert.IsTrue(StateOf('C') = TAtlasNamedTestState.Passed);
end;

procedure TAtlasTestCatalogTests.LaterRunReplacesOnlyItsTests;
begin
  Take(cRun, TArray<TTestCaseResult>.Create(CaseOf('A', '', TTestOutcome.Failed),
    CaseOf('B', '', TTestOutcome.Failed)));
  Take(cRun, TArray<TTestCaseResult>.Create(CaseOf('B', '', TTestOutcome.Passed)));
  Assert.IsTrue(StateOf('A') = TAtlasNamedTestState.Failed);
  Assert.IsTrue(StateOf('B') = TAtlasNamedTestState.Passed);
end;

procedure TAtlasTestCatalogTests.NamesIgnoreCase;
begin
  Take(cRun, TArray<TTestCaseResult>.Create(CaseOf('Umlaut', '', TTestOutcome.Passed)));
  Assert.IsTrue(StateOf('UMLAUT') = TAtlasNamedTestState.Passed);
end;

procedure TAtlasTestCatalogTests.StatesKeepTheOrderOfTheNames;
var
  mStates: TArray<TAtlasNamedTestState>;
begin
  Take(cRun, TArray<TTestCaseResult>.Create(CaseOf('A', '', TTestOutcome.Passed),
    CaseOf('B', '', TTestOutcome.Failed)));
  mStates := FStates.StatesOf(TArray<string>.Create('T.TFoo.B', 'T.TFoo.X', 'T.TFoo.A', 'T.TFoo.B'));
  Assert.AreEqual(4, Integer(Length(mStates)));
  Assert.IsTrue(mStates[0] = TAtlasNamedTestState.Failed);
  Assert.IsTrue(mStates[1] = TAtlasNamedTestState.NotRun);
  Assert.IsTrue(mStates[2] = TAtlasNamedTestState.Passed);
  Assert.IsTrue(mStates[3] = TAtlasNamedTestState.Failed);
end;

procedure TAtlasTestCatalogTests.RanInNeedsAResult;
var
  mRan: TArray<Boolean>;
begin
  mRan := TAtlasTestCatalogNames.RanIn(TArray<TTestCaseResult>.Create(CaseOf('Gut', '1', TTestOutcome.Passed),
    CaseOf('Aus', '', TTestOutcome.Skipped)), TArray<string>.Create('T.TFoo.Aus', 't.tfoo.gut', 'T.TFoo.Fremd'));
  Assert.IsFalse(mRan[0], 'übersprungen');
  Assert.IsTrue(mRan[1], 'mit Ergebnis');
  Assert.IsFalse(mRan[2], 'nicht dabei');
end;

procedure TAtlasTestCatalogTests.FixtureNameStandsForItsMethods;
var
  mAll: TArray<string>;
begin
  mAll := TArray<string>.Create('T.TFoo.A', 'T.TFoo.B', 'T.TBar.A', 'U.TFoo.A');
  Assert.AreEqual('T.TFoo.A,T.TFoo.B,T.TBar.A', string.Join(',', TAtlasTestCatalogNames.MethodsOf(mAll, nil,
    TArray<string>.Create('t.tfoo', 'T.TBar.A'))));
  Assert.AreEqual('T,X.TWeg,T.TFoo.C', string.Join(',', TAtlasTestCatalogNames.MethodsOf(mAll, nil,
    TArray<string>.Create('T', 'X.TWeg', 'T.TFoo.C'))), 'Unbekanntes bleibt und gilt als nicht gelaufen');
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasTestCatalogNames.MethodsOf(mAll, nil, nil))));
end;

procedure TAtlasTestCatalogTests.IgnoredMethodsAreLeftOut;
var
  mUnit: TDUnitXUnit;
  mAll, mIgnored: TArray<string>;
begin
  mUnit := TDUnitXSource.Scan(TArray<string>.Create('unit T;', 'interface', 'uses', '  DUnitX.TestFramework;', 'type',
    '  [TestFixture]', '  TFoo = class', '  public', '    [Test] procedure A;', '    [Test]',
    '    [Ignore(''Langsam'')]', '    procedure B;', '  end;', '  [TestFixture]', '  TBar = class', '  public',
    '    [Test] [Ignore] procedure C;', '  end;'));
  mAll := TAtlasTestCatalogNames.NamesOf(mUnit);
  mIgnored := TAtlasTestCatalogNames.IgnoredOf(mUnit);
  Assert.AreEqual('T.TFoo.A,T.TFoo.B,T.TBar.C', string.Join(',', mAll), 'die Auswahl zeigt alle');
  Assert.AreEqual('T.TFoo.B,T.TBar.C', string.Join(',', mIgnored));
  Assert.AreEqual('T.TFoo.A', string.Join(',', TAtlasTestCatalogNames.MethodsOf(mAll, mIgnored,
    TArray<string>.Create('T.TFoo', 'T.TBar'))), 'über die Fixture');
  Assert.AreEqual('T.TFoo.X', string.Join(',', TAtlasTestCatalogNames.MethodsOf(mAll, mIgnored,
    TArray<string>.Create('t.tfoo.b', 'T.TFoo.X'))), 'einzeln');
end;

procedure TAtlasTestCatalogTests.UnitFilesMatchTheNames;
var
  mFiles: TArray<string>;
begin
  mFiles := TArray<string>.Create('C:\P\Laden.Tests.pas', 'C:\P\Laden.pas', 'C:\P\Lade.pas', 'C:\P\Speichern.Tests.pas',
    'c:\p\laden.tests.pas');
  Assert.AreEqual('C:\P\Laden.Tests.pas,C:\P\Laden.pas', string.Join(',', TAtlasTestCatalogNames.UnitFiles(mFiles,
    TArray<string>.Create('laden.tests.TLaden.Ohne'))));
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasTestCatalogNames.UnitFiles(mFiles, nil))));
end;

procedure TAtlasTestCatalogTests.BuiltSinceComparesTheCode;
var
  mSince: TArray<Boolean>;
begin
  Take(cRun, TArray<TTestCaseResult>.Create(CaseOf('A', '', TTestOutcome.Passed)));
  Take(cRun + 1, TArray<TTestCaseResult>.Create(CaseOf('B', '', TTestOutcome.Failed)));
  mSince := FStates.BuiltSince(TArray<string>.Create('T.TFoo.A', 'T.TFoo.B', 'T.TFoo.X'), cRun + 0.5);
  Assert.IsFalse(mSince[0], 'älterer Code');
  Assert.IsTrue(mSince[1], 'neuerer Code');
  Assert.IsFalse(mSince[2], 'ohne Ergebnis');
  Assert.IsTrue(FStates.BuiltSince(TArray<string>.Create('T.TFoo.A'), cRun)[0], 'gleichzeitig');
end;

procedure TAtlasTestCatalogTests.OldestCaseDecidesTheStart;
begin
  FStates.Take(TArray<TTestCaseResult>.Create(CaseOf('A', 'Neu', TTestOutcome.Passed),
    CaseOf('A', 'Alt', TTestOutcome.Passed)),
    function(const ACase: TTestCaseResult): TDateTime
    begin
      Result := cRun;
      if ACase.CaseName = 'Neu' then
      begin
        Result := cRun + 1;
      end;
    end);
  Assert.IsFalse(FStates.BuiltSince(TArray<string>.Create('T.TFoo.A'), cRun + 0.5)[0]);
end;

/// <summary>Ergebnis des Falls ACase ('' = keiner) der Methode AMethod in Rechner.Tests.TRechnerTests.</summary>
function ResultOf(const AMethod, ACase: string; AOutcome: TTestOutcome): TTestCaseResult;
begin
  Result := Default(TTestCaseResult);
  Result.UnitName := 'Rechner.Tests';
  Result.Fixture := 'TRechnerTests';
  Result.Method := AMethod;
  Result.CaseName := ACase;
  Result.FullName := cFixture + '.' + AMethod;
  if ACase <> '' then
  begin
    Result.FullName := Result.FullName + '.' + ACase;
  end;
  Result.Outcome := AOutcome;
end;

/// <summary>Hänger AName der Art AKind im Code von ABuiltUtc.</summary>
function HungOf(AKind: TAtlasTestRunningKind; const AName: string; ABuiltUtc: TDateTime): TAtlasTestHung;
begin
  Result := Default(TAtlasTestHung);
  Result.Running.Kind := AKind;
  Result.Running.Name := AName;
  if AKind = TAtlasTestRunningKind.Test then
  begin
    Result.Running.Fixture := cFixture;
  end;
  Result.BuiltUtc := ABuiltUtc;
end;

procedure TAtlasTestCatalogRunsTests.Setup;
begin
  FText := '';
  FAge := 1;
  FLocked := False;
  FReads := 0;
  FStates := TAtlasNamedTestStates.Create;
  FBook := TAtlasTestResultBook.Create;
  FStored := TAtlasStoredTestRuns.Create(FStates,
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := FText;
      Result := not FLocked;
      Inc(FReads, Ord(Result));
    end,
    function(const AFileName: string): TDateTime
    begin
      Result := FAge;
    end);
end;

procedure TAtlasTestCatalogRunsTests.TearDown;
begin
  FreeAndNil(FStored);
  FreeAndNil(FBook);
  FreeAndNil(FStates);
  FText := '';
end;

function TAtlasTestCatalogRunsTests.StateOf(const AMethod: string): TAtlasNamedTestState;
var
  mStates: TArray<TAtlasNamedTestState>;
begin
  mStates := FStates.StatesOf(TArray<string>.Create(cFixture + '.' + AMethod));
  Result := mStates[0];
end;

function TAtlasTestCatalogRunsTests.BuiltSince(const AMethod: string; ASinceUtc: TDateTime): Boolean;
var
  mSince: TArray<Boolean>;
begin
  mSince := FStates.BuiltSince(TArray<string>.Create(cFixture + '.' + AMethod), ASinceUtc);
  Result := mSince[0];
end;

procedure TAtlasTestCatalogRunsTests.TakeSession;
begin
  FStates.Take(FBook.Cases,
    function(const ACase: TTestCaseResult): TDateTime
    begin
      Result := FBook.BuiltUtc(ACase);
    end);
  FStates.NoteHangs(FBook.HungOf(cProject));
end;

procedure TAtlasTestCatalogRunsTests.ReportOfTheStandardLoggerReachesTheTest;
const
  cReport = '<test-results name="P.exe" total="2"><test-suite type="Namespace" name="Rechner"><results>' +
    '<test-suite type="Fixture" name="TRechnerTests"><results>' +
    '<test-case name="Addiert" executed="True" result="Success" success="True" time="0.001"/>' +
    '<test-case name="Teilt.Durch 0" executed="True" result="Failure" success="False" time="0.001"/>' +
    '</results></test-suite></results></test-suite></test-results>';
var
  mUnit: TDUnitXUnit;
  mCases: TArray<TTestCaseResult>;
begin
  mUnit := TDUnitXSource.Scan(TArray<string>.Create('unit Rechner.Tests;', 'interface', 'uses',
    '  DUnitX.TestFramework;', 'type', '  [TestFixture]', '  TRechnerTests = class', '  public',
    '    [Test] procedure Addiert;', '    [TestCase(''Durch 0'', ''1,0'')] procedure Teilt(A, B: Integer);', '  end;'));
  mCases := TAtlasTestCaseMatch.WithUnits(TTestResults.Parse(cReport).Cases, TArray<TDUnitXUnit>.Create(mUnit));
  Assert.IsTrue(TAtlasTestCatalogNames.RanIn(mCases, TArray<string>.Create(cFixture + '.Addiert'))[0], 'lief zuletzt');
  FBook.Merge(cProject, mCases, cRun);
  TakeSession;
  Assert.AreEqual(Ord(TAtlasNamedTestState.Passed), Ord(StateOf('Addiert')));
  Assert.AreEqual(Ord(TAtlasNamedTestState.Failed), Ord(StateOf('Teilt')));
  Assert.IsTrue(BuiltSince('Addiert', cRun));
  Assert.IsFalse(BuiltSince('Addiert', cRun + 1));
end;

procedure TAtlasTestCatalogRunsTests.StoredRunReachesTheTest;
var
  mRun: TTestRunFile;
begin
  mRun := Default(TTestRunFile);
  mRun.Project := cProject;
  mRun.BuiltAtUtc := cRun;
  SetLength(mRun.Cases, 2);
  mRun.Cases[0].Test := ResultOf('Addiert', '', TTestOutcome.Passed);
  mRun.Cases[1].Test := ResultOf('Teilt', 'Durch 0', TTestOutcome.Failed);
  FText := TTestRunFiles.ToJson(mRun);
  FStored.Take(cStored);
  Assert.AreEqual(Ord(TAtlasNamedTestState.Passed), Ord(StateOf('Addiert')));
  Assert.AreEqual(Ord(TAtlasNamedTestState.Failed), Ord(StateOf('Teilt')), 'mit Fällen');
  Assert.IsTrue(BuiltSince('Addiert', cRun - 1));
  Assert.IsFalse(BuiltSince('Addiert', cRun + 1));
end;

procedure TAtlasTestCatalogRunsTests.OlderStoredRunReachesTheTest;
begin
  FText := '{"format": 1, "project": "P", "tests": [{"name": "Rechner.Tests.TRechnerTests.Teilt.Durch 0", ' +
    '"unit": "Rechner.Tests", "outcome": "passed"}]}';
  FStored.Take(cStored);
  Assert.AreEqual(Ord(TAtlasNamedTestState.Passed), Ord(StateOf('Teilt')));
  Assert.IsFalse(BuiltSince('Teilt', cRun), 'Stand des Codes unbekannt');
end;

procedure TAtlasTestCatalogRunsTests.StoredRunIsReadOnce;
begin
  FText := 'kaputt';
  FStored.Take(cStored);
  FStored.Take(cStored);
  Assert.AreEqual(1, FReads, 'unverändert, auch wenn sie unbrauchbar ist');
  FAge := 2;
  FStored.Take(cStored);
  Assert.AreEqual(2, FReads, 'geändert');
  FAge := 0;
  FStored.Take(cStored);
  Assert.AreEqual(2, FReads, 'gelöscht');
end;

procedure TAtlasTestCatalogRunsTests.LockedRunIsReadLater;
begin
  FText := '{"format": 1, "project": "P", "tests": [{"name": "Rechner.Tests.TRechnerTests.Addiert", ' +
    '"unit": "Rechner.Tests", "outcome": "passed"}]}';
  FLocked := True;
  FStored.Take(cStored);
  Assert.AreEqual(Ord(TAtlasNamedTestState.NotRun), Ord(StateOf('Addiert')));
  FLocked := False;
  FStored.Take(cStored);
  Assert.AreEqual(Ord(TAtlasNamedTestState.Passed), Ord(StateOf('Addiert')), 'gleiche Änderungszeit');
end;

procedure TAtlasTestCatalogRunsTests.HungTestIsFailedUntilItHasAResult;
begin
  FBook.Merge(cProject, TArray<TTestCaseResult>.Create(ResultOf('Addiert', '', TTestOutcome.Passed),
    ResultOf('Teilt', '', TTestOutcome.Passed)), cRun);
  FBook.NoteHung(cProject, nil, HungOf(TAtlasTestRunningKind.Test, cFixture + '.Teilt.Durch 0', cRun + 1));
  TakeSession;
  Assert.AreEqual(Ord(TAtlasNamedTestState.Failed), Ord(StateOf('Teilt')), 'der letzte Lauf blieb dort stehen');
  Assert.IsTrue(BuiltSince('Teilt', cRun + 1), 'mit dem neuen Code');
  Assert.AreEqual(Ord(TAtlasNamedTestState.Passed), Ord(StateOf('Addiert')));
  FBook.Merge(cProject, TArray<TTestCaseResult>.Create(ResultOf('Teilt', 'Durch 0', TTestOutcome.Passed)), cRun + 2);
  TakeSession;
  Assert.AreEqual(Ord(TAtlasNamedTestState.Passed), Ord(StateOf('Teilt')), 'danach grün');
end;

procedure TAtlasTestCatalogRunsTests.HungSetupFailsTheFixture;
begin
  FBook.Merge(cProject, TArray<TTestCaseResult>.Create(ResultOf('Addiert', '', TTestOutcome.Passed)), cRun);
  FBook.NoteHung(cProject, nil, HungOf(TAtlasTestRunningKind.FixtureSetup, cFixture, cRun + 1));
  TakeSession;
  Assert.AreEqual(Ord(TAtlasNamedTestState.Failed), Ord(StateOf('Addiert')));
  Assert.AreEqual(Ord(TAtlasNamedTestState.Failed), Ord(StateOf('NieGelaufen')));
  Assert.AreEqual(Ord(TAtlasNamedTestState.NotRun),
    Ord(FStates.StatesOf(TArray<string>.Create('Rechner.Tests.TAndere.Test'))[0]), 'andere Fixture');
end;

procedure TAtlasTestCatalogRunsTests.RenamedCaseDoesNotKeepTheMethodRed;
var
  mRun: TArray<TTestCaseResult>;
begin
  FBook.Merge(cProject, TArray<TTestCaseResult>.Create(ResultOf('Summe', 'Eins', TTestOutcome.Passed),
    ResultOf('Summe', 'Zwei', TTestOutcome.Failed)), cRun);
  mRun := TArray<TTestCaseResult>.Create(ResultOf('Summe', 'Eins', TTestOutcome.Passed));
  FBook.Merge(cProject, mRun, cRun + 1, TAtlasTestCaseMatch.WholeMethods(mRun,
    TArray<string>.Create(cFixture + '.Summe.Eins'), nil));
  TakeSession;
  Assert.AreEqual(Ord(TAtlasNamedTestState.Failed), Ord(StateOf('Summe')), 'nur ein Fall lief: Zwei ist weiter rot');
  mRun := mRun + TArray<TTestCaseResult>.Create(ResultOf('Summe', 'Drei', TTestOutcome.Passed));
  FBook.Merge(cProject, mRun, cRun + 2, TAtlasTestCaseMatch.WholeMethods(mRun, nil, nil));
  TakeSession;
  Assert.AreEqual(Ord(TAtlasNamedTestState.Passed), Ord(StateOf('Summe')), 'alle Tests liefen: Zwei gibt es nicht');
  Assert.IsTrue(BuiltSince('Summe', cRun + 2));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestCatalogTests);
  TDUnitX.RegisterTestFixture(TAtlasTestCatalogRunsTests);

end.
