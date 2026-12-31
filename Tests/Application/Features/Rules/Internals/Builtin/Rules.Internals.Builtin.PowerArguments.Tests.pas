unit Rules.Internals.Builtin.PowerArguments.Tests;

// Tests der Regel power-integer-arguments (#3318): Beispiel aus dem Issue mit Meldung und sicherer Korrektur,
// Math.Power mit Rechnung im Exponenten, Literale und Konstanten, stille Fälle (Gleitkomma-Argument, schon
// umgewandelt, IntPower, unbekannter Typ, Int64, eigenes Power, Typargument) und die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TPowerIntegerArgumentsTests = class
  public
    [Test]
    procedure IssueExampleWithFix;
    [Test]
    procedure QualifiedCallAndArithmetic;
    [Test]
    procedure LiteralsAndConstants;
    [Test]
    procedure SilentCases;
    [Test]
    procedure OwnPowerIsSilent;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.PowerArguments,
  Atlas.Common.Documents.TextChanges,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

/// <summary>Unit mit System.Math, den Variablen AVars und den Anweisungen AStatements in einer Routine.</summary>
function MathUnit(const AVars, AStatements: string): string;
begin
  Result := 'unit Fall;'#10'interface'#10'implementation'#10'uses'#10'  System.Math;'#10 +
    'const'#10'  cBasis = 10;'#10 +
    'procedure Rechne(AExponent: Integer; AValue: Double);'#10'var'#10'  mErgebnis: Double;'#10 + AVars + 'begin'#10 +
    AStatements + 'end;'#10'end.';
end;

function Findings(const ASource: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TPowerIntegerArgumentsRule.Create, ASource, '', 'Fall.pas');
end;

function Messages(const AFound: TArray<TRuleFinding>): string;
begin
  Result := TRuleAssert.NumberedMessages(AFound, ' | ', 0);
end;

{ TPowerIntegerArgumentsTests }

procedure TPowerIntegerArgumentsTests.IssueExampleWithFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := MathUnit('', '  mErgebnis := Power(10, AExponent);'#10);
  mFound := Findings(mSource);
  Assert.AreEqual('11: Power(10, AExponent) hat nur ganzzahlige Argumente: Delphi nimmt die Single-Fassung (etwa ' +
    'sieben gültige Stellen, aus 0,5 wird 0,500000007), Free Pascal rechnet genauer. Beide Argumente in ' +
    'Double(...) setzen.', Messages(mFound));
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.IsTrue(mFound[0].Fixes[0].Safe);
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.AreEqual(StringReplace(mSource, 'Power(10, AExponent)', 'Power(Double(10), Double(AExponent))', []),
    mFixed);
  Assert.AreEqual('', Messages(Findings(mFixed)));
  mFound := nil;
end;

procedure TPowerIntegerArgumentsTests.QualifiedCallAndArithmetic;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  // Fundstelle aus Atlas.Common.Pascal.Preprocessor.Expressions: Rechnung im Exponenten, Unit vorangestellt.
  mSource := MathUnit('  mSize: Integer;'#10, '  mErgebnis := System.Math.Power(2, mSize * 8 - 1);'#10 +
    '  mErgebnis := Math.Power(2, -AExponent);'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(2, Integer(Length(mFound)), Messages(mFound));
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.IsTrue(Pos('System.Math.Power(Double(2), Double(mSize * 8 - 1));', mFixed) > 0, mFixed);
  mFound := nil;
end;

procedure TPowerIntegerArgumentsTests.LiteralsAndConstants;
begin
  // Zwei Literale, Konstante, Hex-Literal, Byte und Cardinal.
  Assert.AreEqual(4, Integer(Length(Findings(MathUnit('  mByte: Byte;'#10'  mAnzahl: Cardinal;'#10,
    '  mErgebnis := Power(2, 3);'#10'  mErgebnis := Power(cBasis, AExponent);'#10 +
    '  mErgebnis := Power($10, mByte);'#10'  mErgebnis := Power(mAnzahl, (AExponent + 1));'#10)))));
end;

procedure TPowerIntegerArgumentsTests.SilentCases;
begin
  Assert.AreEqual('', Messages(Findings(MathUnit('  mFremd: TFremd;'#10'  mGross: Int64;'#10,
    // Gleitkomma auf einer Seite, schon umgewandelt, IntPower, unbekannter Typ, Int64 (Überladung ungeprüft),
    // Division ergibt Gleitkomma, ein Argument zu wenig.
    '  mErgebnis := Power(AValue, 2);'#10'  mErgebnis := Power(10.0, AExponent);'#10 +
    '  mErgebnis := Power(Double(10), Double(AExponent));'#10'  mErgebnis := IntPower(10, AExponent);'#10 +
    '  mErgebnis := Power(10, mFremd);'#10'  mErgebnis := Power(10, mGross);'#10 +
    '  mErgebnis := Power(10, AExponent / 2);'#10'  mErgebnis := Power(1e3, 2);'#10))));
end;

procedure TPowerIntegerArgumentsTests.OwnPowerIsSilent;
begin
  Assert.AreEqual('', Messages(Findings('unit Fall;'#10'interface'#10'implementation'#10 +
    'function Power(ABasis, AExponent: Integer): Integer;'#10'begin'#10'  Result := ABasis * AExponent;'#10'end;'#10 +
    'procedure Rechne(AExponent: Integer);'#10'var'#10'  mErgebnis: Integer;'#10'begin'#10 +
    '  mErgebnis := Power(10, AExponent);'#10'end;'#10'end.')));
  // Ohne System.Math in uses gibt es das Power der RTL nicht.
  Assert.AreEqual('', Messages(Findings('unit Fall;'#10'interface'#10'implementation'#10 +
    'procedure Rechne(AExponent: Integer);'#10'var'#10'  mErgebnis: Double;'#10'begin'#10 +
    '  mErgebnis := Power(10, AExponent);'#10'end;'#10'end.')));
end;

procedure TPowerIntegerArgumentsTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cPowerIntegerArgumentsRuleId);
  end;
  Assert.IsTrue(mFound);
end;

initialization
  TDUnitX.RegisterTestFixture(TPowerIntegerArgumentsTests);

end.
