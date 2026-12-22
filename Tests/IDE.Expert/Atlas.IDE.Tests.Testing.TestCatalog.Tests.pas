/// <summary>Tests der Testliste nach vollem Namen: Namen einer Testunit und letzter Stand je Test.</summary>
/// <remarks>Mehrere Fälle einer Methode zählen zusammen, ein späterer Lauf ersetzt nur seine Tests, übersprungen heißt
/// nicht gelaufen.</remarks>
unit Atlas.IDE.Tests.Testing.TestCatalog.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Text.TestResults,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tests.Testing.TestCatalog;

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
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.DUnitX;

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
  FStates.Take(TArray<TTestCaseResult>.Create(CaseOf('A', '', TTestOutcome.Passed),
    CaseOf('B', '', TTestOutcome.Failed), CaseOf('C', '', TTestOutcome.Error)));
  Assert.IsTrue(StateOf('A') = TAtlasNamedTestState.Passed);
  Assert.IsTrue(StateOf('B') = TAtlasNamedTestState.Failed);
  Assert.IsTrue(StateOf('C') = TAtlasNamedTestState.Failed);
end;

procedure TAtlasTestCatalogTests.SkippedIsNotRun;
begin
  FStates.Take(TArray<TTestCaseResult>.Create(CaseOf('A', '', TTestOutcome.Passed)));
  FStates.Take(TArray<TTestCaseResult>.Create(CaseOf('A', '', TTestOutcome.Skipped)));
  Assert.IsTrue(StateOf('A') = TAtlasNamedTestState.NotRun);
end;

procedure TAtlasTestCatalogTests.OneRedCaseMakesTheMethodRed;
begin
  FStates.Take(TArray<TTestCaseResult>.Create(CaseOf('B', 'Eins', TTestOutcome.Passed),
    CaseOf('B', 'Zwei', TTestOutcome.Failed), CaseOf('B', 'Drei', TTestOutcome.Passed),
    CaseOf('C', 'Eins', TTestOutcome.Passed), CaseOf('C', 'Zwei', TTestOutcome.Skipped)));
  Assert.IsTrue(StateOf('B') = TAtlasNamedTestState.Failed);
  Assert.IsTrue(StateOf('C') = TAtlasNamedTestState.Passed);
end;

procedure TAtlasTestCatalogTests.LaterRunReplacesOnlyItsTests;
begin
  FStates.Take(TArray<TTestCaseResult>.Create(CaseOf('A', '', TTestOutcome.Failed),
    CaseOf('B', '', TTestOutcome.Failed)));
  FStates.Take(TArray<TTestCaseResult>.Create(CaseOf('B', '', TTestOutcome.Passed)));
  Assert.IsTrue(StateOf('A') = TAtlasNamedTestState.Failed);
  Assert.IsTrue(StateOf('B') = TAtlasNamedTestState.Passed);
end;

procedure TAtlasTestCatalogTests.NamesIgnoreCase;
begin
  FStates.Take(TArray<TTestCaseResult>.Create(CaseOf('Umlaut', '', TTestOutcome.Passed)));
  Assert.IsTrue(StateOf('UMLAUT') = TAtlasNamedTestState.Passed);
end;

procedure TAtlasTestCatalogTests.StatesKeepTheOrderOfTheNames;
var
  mStates: TArray<TAtlasNamedTestState>;
begin
  FStates.Take(TArray<TTestCaseResult>.Create(CaseOf('A', '', TTestOutcome.Passed),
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

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestCatalogTests);

end.
