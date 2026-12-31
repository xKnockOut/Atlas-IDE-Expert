unit Rules.Internals.Builtin.Testing.AssertPass.Tests;

// Tests der Regel dunitx-assert-pass (#3321): Assert.Pass mit und ohne Meldung in Testmethoden und Hilfsroutinen,
// stille Fälle (Unit ohne DUnitX.TestFramework, Kommentar, Zeichenkette, andere Aufrufe) und die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDUnitXAssertPassTests = class
  public
    [Test]
    procedure ReportsPassWithMessage;
    [Test]
    procedure ReportsPassWithoutArguments;
    [Test]
    procedure ReportsHelperRoutine;
    [Test]
    procedure SilentCases;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.Testing.AssertPass,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

/// <summary>Testunit mit den Anweisungen AStatements in der Testmethode und der Hilfsroutine AHelper.</summary>
function TestUnit(const AUses, AStatements, AHelper: string): string;
begin
  Result := 'unit Fall;'#10'interface'#10'uses'#10'  ' + AUses + ';'#10'type'#10'  [TestFixture]'#10 +
    '  TFallTests = class'#10'  public'#10'    [Test]'#10'    procedure Pruefe;'#10'  end;'#10'implementation'#10 +
    AHelper + 'procedure TFallTests.Pruefe;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

function Findings(const ASource: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TDUnitXAssertPassRule.Create, ASource, '', 'Fall.pas');
end;

function Messages(const AFound: TArray<TRuleFinding>): string;
begin
  Result := TRuleAssert.NumberedMessages(AFound, ' | ', 0);
end;

{ TDUnitXAssertPassTests }

procedure TDUnitXAssertPassTests.ReportsPassWithMessage;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(TestUnit('DUnitX.TestFramework', '  Assert.Pass(''git nicht installiert'');'#10, ''));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.IsTrue(Pos('Assert.Pass beendet den Test über eine Ausnahme', Messages(mFound)) > 0, Messages(mFound));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  mFound := nil;
end;

procedure TDUnitXAssertPassTests.ReportsPassWithoutArguments;
begin
  Assert.AreEqual(1, Integer(Length(Findings(TestUnit('DUnitX.TestFramework', '  Assert.Pass;'#10, '')))));
end;

procedure TDUnitXAssertPassTests.ReportsHelperRoutine;
begin
  Assert.AreEqual(1, Integer(Length(Findings(TestUnit('System.SysUtils, DUnitX.TestFramework',
    '  Hilfe;'#10, 'procedure Hilfe;'#10'begin'#10'  Assert.Pass(''x'');'#10'end;'#10)))));
end;

procedure TDUnitXAssertPassTests.SilentCases;
begin
  // Ohne DUnitX.TestFramework ist Assert etwas anderes.
  Assert.AreEqual(0, Integer(Length(Findings(TestUnit('System.SysUtils', '  Assert.Pass;'#10, '')))));
  // Kommentar, Zeichenkette, andere Aufrufe von Assert.
  Assert.AreEqual(0, Integer(Length(Findings(TestUnit('DUnitX.TestFramework',
    '  // Kein Assert.Pass: Der Leckmonitor zählt es.'#10'  Assert.AreEqual(''Assert.Pass'', ''x'');'#10 +
    '  Assert.IsTrue(True);'#10, '')))));
  Assert.AreEqual(0, Integer(Length(Findings(TestUnit('DUnitX.TestFramework', '  Exit;'#10, '')))));
end;

procedure TDUnitXAssertPassTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cDUnitXAssertPassRuleId);
  end;
  Assert.IsTrue(mFound);
end;

initialization
  TDUnitX.RegisterTestFixture(TDUnitXAssertPassTests);

end.
