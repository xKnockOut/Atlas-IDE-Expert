unit Rules.Internals.Builtin.Testing.FixedSleep.Tests;

// Tests der Regel dunitx-fixed-sleep (#2408): Sleep in Testmethoden, Setup und TearDown, Sleep in Schleifen,
// anonymen Methoden und Hilfsroutinen (still), Zeitdauer in der Meldung und die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDUnitXFixedSleepTests = class
  public
    [Test]
    procedure ReportsSleepInTest;
    [Test]
    procedure ReportsTThreadSleepAndSleepEx;
    [Test]
    procedure ReportsSetupAndTearDown;
    [Test]
    procedure ReportsSleepWithoutLiteral;
    [Test]
    procedure SilentInLoops;
    [Test]
    procedure SilentInAnonymousMethodAndHelper;
    [Test]
    procedure SilentWithoutTestFramework;
    [Test]
    procedure IgnoreCommentSilencesIt;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.Testing.FixedSleep,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

/// <summary>Testunit mit der Methode Pruefe (Attribut AAttribute), deren Rumpf AStatements ist, und der
/// Hilfsroutine AHelper vor den Methoden.</summary>
function TestUnit(const AUses, AAttribute, AStatements, AHelper: string): string;
begin
  Result := 'unit Fall;'#10'interface'#10'uses'#10'  ' + AUses + ';'#10'type'#10'  [TestFixture]'#10 +
    '  TFallTests = class'#10'  public'#10'    ' + AAttribute + #10'    procedure Pruefe;'#10'  end;'#10 +
    'implementation'#10 + AHelper + 'procedure TFallTests.Pruefe;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

function Findings(const ASource: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TDUnitXFixedSleepRule.Create, ASource, '', 'Fall.pas');
end;

function Count(const ASource: string): Integer;
begin
  Result := Length(Findings(ASource));
end;

{ TDUnitXFixedSleepTests }

procedure TDUnitXFixedSleepTests.ReportsSleepInTest;
var
  mFound: TArray<TRuleFinding>;
  mMessage: string;
begin
  mFound := Findings(TestUnit('DUnitX.TestFramework', '[Test]', '  Sleep(300);'#10'  Assert.IsTrue(True);'#10, ''));
  Assert.AreEqual(1, Integer(Length(mFound)));
  mMessage := TRuleAssert.NumberedMessages(mFound, ' | ', 0);
  Assert.IsTrue(Pos('Feste Wartezeit im Test (300 ms)', mMessage) > 0, mMessage);
  Assert.IsTrue(Pos('TWait.ForCondition', mMessage) > 0, mMessage);
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  mFound := nil;
end;

procedure TDUnitXFixedSleepTests.ReportsTThreadSleepAndSleepEx;
begin
  Assert.AreEqual(1, Count(TestUnit('System.Classes, DUnitX.TestFramework', '[Test]', '  TThread.Sleep(50);'#10, '')));
  Assert.AreEqual(1, Count(TestUnit('DUnitX.TestFramework', '[TestCase(''a'')]', '  SleepEx(50, False);'#10, '')));
end;

procedure TDUnitXFixedSleepTests.ReportsSetupAndTearDown;
begin
  Assert.AreEqual(1, Count(TestUnit('DUnitX.TestFramework', '[Setup]', '  Sleep(10);'#10, '')));
  Assert.AreEqual(1, Count(TestUnit('DUnitX.TestFramework', '[TearDown]', '  Sleep(10);'#10, '')));
end;

procedure TDUnitXFixedSleepTests.ReportsSleepWithoutLiteral;
var
  mMessage: string;
begin
  mMessage := TRuleAssert.NumberedMessages(Findings(TestUnit('DUnitX.TestFramework', '[Test]',
    '  Sleep(cWait);'#10, '')), ' | ', 0);
  Assert.IsTrue(Pos('Feste Wartezeit im Test:', mMessage) > 0, mMessage);
end;

procedure TDUnitXFixedSleepTests.SilentInLoops;
begin
  Assert.AreEqual(0, Count(TestUnit('DUnitX.TestFramework', '[Test]',
    '  while not mDone and (mWatch.ElapsedMilliseconds < 5000) do'#10'    Sleep(10);'#10, '')));
  Assert.AreEqual(0, Count(TestUnit('DUnitX.TestFramework', '[Test]',
    '  repeat'#10'    Sleep(10);'#10'  until mDone;'#10, '')));
  Assert.AreEqual(0, Count(TestUnit('DUnitX.TestFramework', '[Test]',
    '  for mIndex := 1 to 5 do'#10'  begin'#10'    Sleep(10);'#10'  end;'#10, '')));
end;

procedure TDUnitXFixedSleepTests.SilentInAnonymousMethodAndHelper;
begin
  // Arbeit eines Hilfsthreads.
  Assert.AreEqual(0, Count(TestUnit('DUnitX.TestFramework', '[Test]',
    '  TThread.CreateAnonymousThread(procedure begin Sleep(100); end).Start;'#10, '')));
  // Hilfsroutine, die keine Testmethode ist.
  Assert.AreEqual(0, Count(TestUnit('DUnitX.TestFramework', '[Test]', '  Hilfe;'#10,
    'procedure Hilfe;'#10'begin'#10'  Sleep(100);'#10'end;'#10)));
  // Methode ohne Testattribut.
  Assert.AreEqual(0, Count(TestUnit('DUnitX.TestFramework', '', '  Sleep(100);'#10, '')));
end;

procedure TDUnitXFixedSleepTests.SilentWithoutTestFramework;
begin
  Assert.AreEqual(0, Count(TestUnit('System.SysUtils', '[Test]', '  Sleep(300);'#10, '')));
end;

procedure TDUnitXFixedSleepTests.IgnoreCommentSilencesIt;
begin
  Assert.AreEqual(0, Count(TestUnit('DUnitX.TestFramework', '[Test]',
    '  Sleep(300); // lsp-ignore: dunitx-fixed-sleep -- Zeitgeber'#10, '')));
end;

procedure TDUnitXFixedSleepTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cDUnitXFixedSleepRuleId);
  end;
  Assert.IsTrue(mFound);
end;

initialization
  TDUnitX.RegisterTestFixture(TDUnitXFixedSleepTests);

end.
