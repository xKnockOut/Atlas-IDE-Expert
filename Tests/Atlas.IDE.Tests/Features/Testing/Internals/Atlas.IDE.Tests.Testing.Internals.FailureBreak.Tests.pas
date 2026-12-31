unit Atlas.IDE.Tests.Testing.Internals.FailureBreak.Tests;

// Tests der Zielzeile von „Debuggen bis zum Fehlschlag“ (#2403) ohne IDE: Assert-Zeile eines Fehlschlags, oberste
// eigene Stapelzeile einer Ausnahme (auch in einer anderen Unit), nur der betroffene Fall, Rückfall an die erste
// Anweisung bei veraltetem Ergebnis oder ohne Zeile, kein Plan für bestandene oder verschwundene Tests; der Plan zu
// den Ergebnissen einer Marke der Code Lens und zu einem Knoten des Fensters „Atlas-Tests“.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Internals.Explorer,
  Atlas.IDE.Tests.Testing.Internals.FailureBreak;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestFailureBreakTests = class
  private
    FLines: TArray<string>;
    /// <summary>Wie oft nach den Units des Testprojekts gefragt wurde.</summary>
    FOwnCalls: Integer;
    FLanguage: Integer;
    /// <summary>Units des Testprojekts; zählt, wie oft danach gefragt wird.</summary>
    function Own: TAtlasTestOwnUnits;
    /// <summary>Die Testunit Rechner.Tests mit Text und den veralteten Tests AStaleKeys.</summary>
    function Input(const AStaleKeys: TArray<string>): TAtlasTestUnitInput;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AssertFailureBreaksAtAssertLine;
    [Test]
    procedure OnlyTheFailedCaseRuns;
    [Test]
    procedure CaseWithoutStackTraceUsesItsSingleAssert;
    [Test]
    procedure ExceptionBreaksAtTopmostOwnStackLine;
    [Test]
    procedure ExceptionInTestUnitNeedsNoOtherFile;
    [Test]
    procedure ExceptionWithoutOwnFrameHasNoLine;
    [Test]
    procedure StaleResultHoldsAtFirstStatement;
    [Test]
    procedure AmbiguousAssertsHaveNoLine;
    [Test]
    procedure PassedOrVanishedTestHasNoPlan;
    [Test]
    procedure OwnUnitsAreOnlyAskedForAnException;
    [Test]
    procedure ResultsTakeTheFirstFailure;
    [Test]
    procedure ResultsAreStaleByTheirKeys;
    [Test]
    procedure MarksGetThePlanOfTheirResults;
    [Test]
    procedure NodeGetsThePlanOfItsFailure;
    [Test]
    procedure CaptionNamesTheLineOneBased;
    [Test]
    procedure NoticeSaysWhyItStopsAtTheFirstStatement;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Text.DUnitX,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Internals.Lens,
  Atlas.IDE.Tests.Testing.Internals.Stale;

const
  cFile = 'C:\Projekt\Tests\Rechner.Tests.pas';
  cOwnFile = 'C:\Projekt\Rechner.pas';
  cAddiertTrace = '[004B3F2A]{Tests.exe} DUnitX.Assert.Assert.AreEqual (Line 312, "DUnitX.Assert.pas" + 4)'#13#10 +
    '[004C1234]{Tests.exe} Rechner.Tests.TRechnerTests.Addiert (Line 20, "Rechner.Tests.pas" + 3)'#13#10 +
    '[004C1300]{Tests.exe} DUnitX.TestFixture.Execute (Line 80, "DUnitX.TestFixture.pas")';
  cSummeTrace = '[004B3F2A]{Tests.exe} DUnitX.Assert.Assert.AreEqual (Line 312, "DUnitX.Assert.pas" + 4)'#13#10 +
    '[004C1234]{Tests.exe} Rechner.Tests.TRechnerTests.Summe (Line 24, "Rechner.Tests.pas" + 3)';
  cTeiltTrace = '[0040A001]{Tests.exe} System.SysUtils.Exception.Create (Line 100, "System.SysUtils.pas")'#13#10 +
    '[004C0100]{Tests.exe} Rechner.Teile (Line 31, "Rechner.pas" + 2)'#13#10 +
    '[004C1234]{Tests.exe} Rechner.Tests.TRechnerTests.Teilt (Line 28, "Rechner.Tests.pas" + 1)';
  cTeiltInTestsTrace = '[0040A001]{Tests.exe} System.SysUtils.Exception.Create (Line 100, "System.SysUtils.pas")'#13#10 +
    '[004C1234]{Tests.exe} Rechner.Tests.TRechnerTests.Teilt (Line 28, "Rechner.Tests.pas" + 1)';

function Source: TArray<string>;
begin
  Result := TArray<string>.Create(
    'unit Rechner.Tests;',                                    // 0
    'interface',                                              // 1
    'uses DUnitX.TestFramework;',                             // 2
    'type',                                                   // 3
    '  [TestFixture]',                                        // 4
    '  TRechnerTests = class',                                // 5
    '  public',                                               // 6
    '    [Test]',                                             // 7
    '    procedure Addiert;',                                 // 8
    '    [TestCase(''Klein'', ''1,2,3'')]',                   // 9
    '    [TestCase(''Gross'', ''10,20,31'')]',                // 10
    '    procedure Summe(A, B, C: Integer);',                 // 11
    '    [Test]',                                             // 12
    '    procedure Teilt;',                                   // 13
    '  end;',                                                 // 14
    'implementation',                                         // 15
    'procedure TRechnerTests.Addiert;',                       // 16
    'begin',                                                  // 17
    '  Assert.AreEqual(2, Summe(1, 1));',                     // 18
    '  Assert.AreEqual(5, Summe(2, 2));',                     // 19
    'end;',                                                   // 20
    'procedure TRechnerTests.Summe(A, B, C: Integer);',       // 21
    'begin',                                                  // 22
    '  Assert.AreEqual(C, A + B);',                           // 23
    'end;',                                                   // 24
    'procedure TRechnerTests.Teilt;',                         // 25
    'begin',                                                  // 26
    '  Assert.AreEqual(2, Teile(4, 0));',                     // 27
    'end;',                                                   // 28
    'end.');                                                  // 29
end;

function Result_(const AMethod, ACaseName, AStackTrace: string; AOutcome: TTestOutcome): TTestCaseResult;
begin
  Result := Default(TTestCaseResult);
  Result.UnitName := 'Rechner.Tests';
  Result.Fixture := 'TRechnerTests';
  Result.Method := AMethod;
  Result.CaseName := ACaseName;
  Result.FullName := 'Rechner.Tests.TRechnerTests.' + AMethod;
  if ACaseName <> '' then
  begin
    Result.FullName := Result.FullName + '.' + ACaseName;
  end;
  Result.Outcome := AOutcome;
  Result.StackTrace := AStackTrace;
end;

{ TAtlasTestFailureBreakTests }

function TAtlasTestFailureBreakTests.Own: TAtlasTestOwnUnits;
begin
  Result :=
    function: TArray<TAtlasTestUnitRef>
    begin
      Inc(FOwnCalls);
      SetLength(Result, 2);
      Result[0].UnitName := 'Rechner';
      Result[0].FileName := cOwnFile;
      Result[1].UnitName := 'Rechner.Tests';
      Result[1].FileName := cFile;
    end;
end;

function TAtlasTestFailureBreakTests.Input(const AStaleKeys: TArray<string>): TAtlasTestUnitInput;
begin
  Result := Default(TAtlasTestUnitInput);
  Result.FileName := cFile;
  Result.Found := TDUnitXSource.Scan(FLines);
  Result.Lines := FLines;
  Result.StaleKeys := AStaleKeys;
end;

procedure TAtlasTestFailureBreakTests.Setup;
begin
  FLines := Source;
  FOwnCalls := 0;
  FLanguage := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasTestFailureBreakTests.TearDown;
begin
  FLines := nil;
  TAtlasStrings.Language := TAtlasLanguage(FLanguage);
end;

procedure TAtlasTestFailureBreakTests.AssertFailureBreaksAtAssertLine;
var
  mPlan: TAtlasFailureBreak;
begin
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Addiert', '', cAddiertTrace, TTestOutcome.Failed),
    Input(nil), Own(), False, mPlan));
  Assert.AreEqual<TAtlasFailureBreakWhy>(TAtlasFailureBreakWhy.AtFailure, mPlan.Why);
  Assert.AreEqual(19, mPlan.Line, 'Zeile des Fehlschlags, 0-basiert');
  Assert.AreEqual(19, mPlan.Selection.BreakLine);
  Assert.AreEqual('', mPlan.Selection.BreakFile, 'in der Testunit selbst');
  Assert.IsTrue(mPlan.Selection.BreakForced, 'unabhängig von debug.testBreakAtStart');
  Assert.AreEqual('Addiert', mPlan.Selection.Method);
  Assert.AreEqual(1, Integer(Length(mPlan.Selection.Names)));
  Assert.AreEqual('Rechner.Tests.TRechnerTests.Addiert', mPlan.Selection.Names[0]);
end;

procedure TAtlasTestFailureBreakTests.OnlyTheFailedCaseRuns;
var
  mPlan: TAtlasFailureBreak;
begin
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Summe', 'Gross', cSummeTrace, TTestOutcome.Failed),
    Input(nil), Own(), False, mPlan));
  Assert.AreEqual<TAtlasFailureBreakWhy>(TAtlasFailureBreakWhy.AtFailure, mPlan.Why);
  Assert.AreEqual(23, mPlan.Line);
  Assert.AreEqual('Gross', mPlan.Selection.CaseName);
  Assert.AreEqual(1, Integer(Length(mPlan.Selection.Names)), 'nur dieser Fall, nicht beide');
  Assert.AreEqual('Rechner.Tests.TRechnerTests.Summe.Gross', mPlan.Selection.Names[0]);
end;

procedure TAtlasTestFailureBreakTests.CaseWithoutStackTraceUsesItsSingleAssert;
var
  mPlan: TAtlasFailureBreak;
begin
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Summe', 'Klein', '', TTestOutcome.Failed),
    Input(nil), Own(), False, mPlan));
  Assert.AreEqual<TAtlasFailureBreakWhy>(TAtlasFailureBreakWhy.AtFailure, mPlan.Why);
  Assert.AreEqual(23, mPlan.Line, 'einzige Assert-Zeile des Rumpfs');
  Assert.AreEqual('Rechner.Tests.TRechnerTests.Summe.Klein', mPlan.Selection.Names[0]);
end;

procedure TAtlasTestFailureBreakTests.ExceptionBreaksAtTopmostOwnStackLine;
var
  mPlan: TAtlasFailureBreak;
begin
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Teilt', '', cTeiltTrace, TTestOutcome.Error),
    Input(nil), Own(), False, mPlan));
  Assert.AreEqual<TAtlasFailureBreakWhy>(TAtlasFailureBreakWhy.AtFailure, mPlan.Why);
  Assert.AreEqual(30, mPlan.Line, 'Rechner.Teile liegt über dem Test, nicht die Zeile des Tests');
  Assert.AreEqual(30, mPlan.Selection.BreakLine);
  Assert.AreEqual(cOwnFile, mPlan.Selection.BreakFile, 'Haltepunkt in der Unit der Ausnahme');
  Assert.AreEqual('Rechner.Tests.TRechnerTests.Teilt', mPlan.Selection.Names[0]);
end;

procedure TAtlasTestFailureBreakTests.ExceptionInTestUnitNeedsNoOtherFile;
var
  mPlan: TAtlasFailureBreak;
begin
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Teilt', '', cTeiltInTestsTrace, TTestOutcome.Error),
    Input(nil), Own(), False, mPlan));
  Assert.AreEqual(27, mPlan.Line);
  Assert.AreEqual('', mPlan.Selection.BreakFile);
end;

procedure TAtlasTestFailureBreakTests.ExceptionWithoutOwnFrameHasNoLine;
var
  mPlan: TAtlasFailureBreak;
begin
  // Nur Frames fremden Codes und keine Assert-Zeile, die ein Abbruch nennen könnte: an die erste Anweisung.
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Teilt', '',
    '[0040A001]{Tests.exe} System.SysUtils.Exception.Create (Line 100, "System.SysUtils.pas")', TTestOutcome.Error),
    Input(nil), Own(), False, mPlan));
  Assert.AreEqual<TAtlasFailureBreakWhy>(TAtlasFailureBreakWhy.NoLine, mPlan.Why);
  Assert.AreEqual(-1, mPlan.Line);
  Assert.AreEqual(27, mPlan.Selection.BreakLine, 'erste Anweisung der Methode');
  Assert.AreEqual('', mPlan.Selection.BreakFile);
  Assert.IsTrue(mPlan.Selection.BreakForced);
end;

procedure TAtlasTestFailureBreakTests.StaleResultHoldsAtFirstStatement;
var
  mPlan: TAtlasFailureBreak;
begin
  // Der Test wurde seit dem Lauf geändert (#1770): die Zeile stimmt nicht mehr.
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Addiert', '', cAddiertTrace, TTestOutcome.Failed),
    Input(nil), Own(), True, mPlan));
  Assert.AreEqual<TAtlasFailureBreakWhy>(TAtlasFailureBreakWhy.Stale, mPlan.Why);
  Assert.AreEqual(-1, mPlan.Line);
  Assert.AreEqual(18, mPlan.Selection.BreakLine, 'erste Anweisung der Methode');
  Assert.AreEqual('', mPlan.Selection.BreakFile);
  Assert.IsTrue(mPlan.Selection.BreakForced);
  // Das gilt auch für eine Ausnahme in einer anderen Unit: auch ihre Zeile kann sich verschoben haben.
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Teilt', '', cTeiltTrace, TTestOutcome.Error),
    Input(nil), Own(), True, mPlan));
  Assert.AreEqual<TAtlasFailureBreakWhy>(TAtlasFailureBreakWhy.Stale, mPlan.Why);
  Assert.AreEqual('', mPlan.Selection.BreakFile);
  Assert.AreEqual(27, mPlan.Selection.BreakLine);
end;

procedure TAtlasTestFailureBreakTests.AmbiguousAssertsHaveNoLine;
var
  mPlan: TAtlasFailureBreak;
begin
  // Ohne Stacktrace und ohne Werte: zwei Assert-Zeilen im Rumpf von Addiert, keine ist eindeutig.
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Addiert', '', '', TTestOutcome.Failed),
    Input(nil), Own(), False, mPlan));
  Assert.AreEqual<TAtlasFailureBreakWhy>(TAtlasFailureBreakWhy.NoLine, mPlan.Why);
  Assert.AreEqual(18, mPlan.Selection.BreakLine);
end;

procedure TAtlasTestFailureBreakTests.PassedOrVanishedTestHasNoPlan;
var
  mPlan: TAtlasFailureBreak;
begin
  Assert.IsFalse(TAtlasTestFailureBreak.Plan(Result_('Addiert', '', '', TTestOutcome.Passed),
    Input(nil), Own(), False, mPlan), 'bestanden');
  Assert.IsFalse(TAtlasTestFailureBreak.Plan(Result_('Addiert', '', '', TTestOutcome.Skipped),
    Input(nil), Own(), False, mPlan), 'übersprungen');
  Assert.IsFalse(TAtlasTestFailureBreak.Plan(Result_('Entfernt', '', cAddiertTrace, TTestOutcome.Failed),
    Input(nil), Own(), False, mPlan), 'Test steht nicht mehr in der Unit');
  Assert.IsFalse(TAtlasTestFailureBreak.Plan(Result_('Summe', 'Mittel', cSummeTrace, TTestOutcome.Failed),
    Input(nil), Own(), False, mPlan), 'Fall steht nicht mehr in der Unit');
  Assert.AreEqual(0, Integer(Length(mPlan.Selection.Names)));
end;

procedure TAtlasTestFailureBreakTests.OwnUnitsAreOnlyAskedForAnException;
var
  mPlan: TAtlasFailureBreak;
begin
  // Ein Fehlschlag kennt seine Zeile aus dem Test selbst: die Units des Testprojekts braucht nur eine Ausnahme.
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Addiert', '', cAddiertTrace, TTestOutcome.Failed),
    Input(nil), Own(), False, mPlan));
  Assert.AreEqual(0, FOwnCalls);
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Addiert', '', cAddiertTrace, TTestOutcome.Failed),
    Input(nil), Own(), True, mPlan));
  Assert.AreEqual(0, FOwnCalls, 'veraltet: nichts nachzuschlagen');
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Teilt', '', cTeiltTrace, TTestOutcome.Error),
    Input(nil), Own(), False, mPlan));
  Assert.AreEqual(1, FOwnCalls);
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Teilt', '', cTeiltTrace, TTestOutcome.Error),
    Input(nil), nil, False, mPlan), 'ohne Units des Testprojekts');
  Assert.AreEqual(27, mPlan.Line, 'dann gilt die Zeile in der Testunit');
end;

procedure TAtlasTestFailureBreakTests.ResultsTakeTheFirstFailure;
var
  mPlan: TAtlasFailureBreak;
  mResults: TArray<TTestCaseResult>;
begin
  mResults := TArray<TTestCaseResult>.Create(Result_('Summe', 'Klein', '', TTestOutcome.Passed),
    Result_('Summe', 'Gross', cSummeTrace, TTestOutcome.Failed), Result_('Addiert', '', cAddiertTrace,
    TTestOutcome.Failed));
  Assert.IsTrue(TAtlasTestFailureBreak.ForResults(mResults, Input(nil), Own(), mPlan));
  Assert.AreEqual('Gross', mPlan.Selection.CaseName);
  Assert.AreEqual(23, mPlan.Line);
  Assert.IsFalse(TAtlasTestFailureBreak.ForResults(Copy(mResults, 0, 1), Input(nil), Own(), mPlan),
    'kein roter darunter');
  Assert.IsFalse(TAtlasTestFailureBreak.ForResults(nil, Input(nil), Own(), mPlan), 'kein Ergebnis');
end;

procedure TAtlasTestFailureBreakTests.ResultsAreStaleByTheirKeys;
var
  mPlan: TAtlasFailureBreak;
  mResults: TArray<TTestCaseResult>;
begin
  mResults := TArray<TTestCaseResult>.Create(Result_('Addiert', '', cAddiertTrace, TTestOutcome.Failed));
  Assert.IsTrue(TAtlasTestFailureBreak.ForResults(mResults, Input(TArray<string>.Create(
    TAtlasTestStamps.KeyOf('Rechner.Tests', 'TRechnerTests', 'Addiert'))), Own(), mPlan));
  Assert.AreEqual<TAtlasFailureBreakWhy>(TAtlasFailureBreakWhy.Stale, mPlan.Why);
  Assert.IsTrue(TAtlasTestFailureBreak.ForResults(mResults, Input(TArray<string>.Create(
    TAtlasTestStamps.KeyOf('Rechner.Tests', 'TRechnerTests', 'Teilt'))), Own(), mPlan));
  Assert.AreEqual<TAtlasFailureBreakWhy>(TAtlasFailureBreakWhy.AtFailure, mPlan.Why, 'ein anderer Test ist veraltet');
end;

procedure TAtlasTestFailureBreakTests.MarksGetThePlanOfTheirResults;
var
  mFound: TDUnitXUnit;
  mMarks: TArray<TAtlasTestLensMark>;
  mPlans: TArray<TAtlasFailureBreak>;
  mResults: TArray<TTestCaseResult>;
  mIndex, mWithPlan: Integer;
begin
  mFound := TDUnitXSource.Scan(FLines);
  mMarks := TAtlasTestLens.Marks(mFound);
  mResults := TArray<TTestCaseResult>.Create(Result_('Addiert', '', cAddiertTrace, TTestOutcome.Failed),
    Result_('Summe', 'Klein', '', TTestOutcome.Passed), Result_('Summe', 'Gross', cSummeTrace, TTestOutcome.Failed));
  mPlans := TAtlasTestFailureBreak.ForMarks(mResults, mMarks, Input(nil), Own());
  Assert.AreEqual(Integer(Length(mMarks)), Integer(Length(mPlans)), 'je Marke ein Plan');
  mWithPlan := 0;
  for mIndex := 0 to High(mMarks) do
  begin
    if mPlans[mIndex].Selection.Method = '' then
    begin
      Continue;
    end;
    Inc(mWithPlan);
    Assert.AreEqual(mMarks[mIndex].Selection.Method, mPlans[mIndex].Selection.Method);
    if mMarks[mIndex].Selection.Method = 'Addiert' then
    begin
      Assert.AreEqual(19, mPlans[mIndex].Line);
    end;
    if (mMarks[mIndex].Selection.Method = 'Summe') and (mMarks[mIndex].Selection.CaseName <> '') then
    begin
      Assert.AreEqual('Gross', mMarks[mIndex].Selection.CaseName, 'nur der rote Fall hat eine Marke mit Plan');
    end;
  end;
  // Addiert, die Methode Summe (erster roter Fall) und der Fall Gross; weder die Fixture noch Klein noch Teilt.
  Assert.AreEqual(3, mWithPlan);
end;

procedure TAtlasTestFailureBreakTests.NodeGetsThePlanOfItsFailure;
var
  mUnits: TArray<TAtlasTestUnitInput>;
  mNodes: TArray<TAtlasTestNode>;
  mResults: TArray<TTestCaseResult>;
  mPlan: TAtlasFailureBreak;
  mNode: TAtlasTestNode;
  mFixtures, mTests: Integer;
begin
  SetLength(mUnits, 1);
  mUnits[0] := Input(nil);
  mResults := TArray<TTestCaseResult>.Create(Result_('Addiert', '', cAddiertTrace, TTestOutcome.Failed),
    Result_('Summe', 'Gross', cSummeTrace, TTestOutcome.Failed));
  mNodes := TAtlasTestExplorer.Build(mUnits, mResults);
  mFixtures := 0;
  mTests := 0;
  for mNode in mNodes do
  begin
    case mNode.Kind of
      TAtlasTestNodeKind.Test:
        begin
          Inc(mTests);
          if mNode.Caption = 'Addiert' then
          begin
            Assert.IsTrue(TAtlasTestFailureBreak.ForNode(mUnits, mNode, mResults, Own(), mPlan));
            Assert.AreEqual(19, mPlan.Line);
          end
          else if mNode.Caption = 'Teilt' then
          begin
            Assert.IsFalse(TAtlasTestFailureBreak.ForNode(mUnits, mNode, mResults, Own(), mPlan),
              'ohne Ergebnis');
          end;
        end;
      TAtlasTestNodeKind.TestCase:
        if mNode.Caption = 'Gross' then
        begin
          Assert.IsTrue(TAtlasTestFailureBreak.ForNode(mUnits, mNode, mResults, Own(), mPlan));
          Assert.AreEqual(1, Integer(Length(mPlan.Selection.Names)));
        end
        else
        begin
          Assert.IsFalse(TAtlasTestFailureBreak.ForNode(mUnits, mNode, mResults, Own(), mPlan),
            'der Fall Klein lief nicht');
        end;
      TAtlasTestNodeKind.Fixture:
        begin
          Inc(mFixtures);
          Assert.IsFalse(TAtlasTestFailureBreak.ForNode(mUnits, mNode, mResults, Own(), mPlan),
            'die Fixture hat keine einzelne Zeile');
        end;
      TAtlasTestNodeKind.TestUnit:
        Assert.IsFalse(TAtlasTestFailureBreak.ForNode(mUnits, mNode, mResults, Own(), mPlan));
    end;
  end;
  Assert.AreEqual(1, mFixtures);
  Assert.AreEqual(3, mTests);
end;

procedure TAtlasTestFailureBreakTests.CaptionNamesTheLineOneBased;
var
  mPlan: TAtlasFailureBreak;
begin
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Addiert', '', cAddiertTrace, TTestOutcome.Failed),
    Input(nil), Own(), False, mPlan));
  Assert.AreEqual('Debuggen bis zum Fehlschlag (Zeile 20)', TAtlasTestFailureBreak.Caption(mPlan),
    'der Editor zählt ab 1');
  Assert.AreEqual('', TAtlasTestFailureBreak.Notice(mPlan, 'TRechnerTests.Addiert'), 'nichts zu sagen');
  // Ohne gültige Zeile keine Zahl, die nicht stimmt.
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Addiert', '', cAddiertTrace, TTestOutcome.Failed),
    Input(nil), Own(), True, mPlan));
  Assert.AreEqual('Debuggen bis zum Fehlschlag', TAtlasTestFailureBreak.Caption(mPlan));
end;

procedure TAtlasTestFailureBreakTests.NoticeSaysWhyItStopsAtTheFirstStatement;
var
  mPlan: TAtlasFailureBreak;
begin
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Addiert', '', cAddiertTrace, TTestOutcome.Failed),
    Input(nil), Own(), True, mPlan));
  Assert.IsTrue(Pos('TRechnerTests.Addiert wurde seit dem Lauf geändert',
    TAtlasTestFailureBreak.Notice(mPlan, 'TRechnerTests.Addiert')) > 0, 'veraltet');
  Assert.IsTrue(TAtlasTestFailureBreak.Plan(Result_('Addiert', '', '', TTestOutcome.Failed), Input(nil), Own(),
    False, mPlan));
  Assert.IsTrue(Pos('nennt keine Zeile', TAtlasTestFailureBreak.Notice(mPlan, 'TRechnerTests.Addiert')) > 0,
    'ohne Zeile');
  Assert.AreEqual('Debuggen bis zum Fehlschlag', TAtlasTestFailureBreak.Caption(mPlan));
end;

end.
