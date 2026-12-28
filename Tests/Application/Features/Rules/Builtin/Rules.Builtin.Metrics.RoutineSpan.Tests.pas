unit Rules.Builtin.Metrics.RoutineSpan.Tests;

// Tests der Regel metric-routine-span (#4390): Länge samt lokalen Routinen, Meldung nur an der äußeren Routine,
// Grenzwert aus atlas.json ("max"), Vorgabe aus.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRoutineSpanRuleTests = class
  public
    /// <summary>Kurzer eigener Rumpf, lange lokale Routinen: ein Treffer auf dem Namen der äußeren Routine.</summary>
    [Test]
    procedure ReportsOuterRoutineOnly;
    /// <summary>Genau am Grenzwert ist kein Treffer.</summary>
    [Test]
    procedure SilentAtLimit;
    /// <summary>Ohne lokale Routinen gilt metric-method-length; eine lange Methode meldet diese Regel nicht.</summary>
    [Test]
    procedure SilentWithoutLocalRoutines;
    /// <summary>Ohne Option gilt die Vorgabe von 120 Codezeilen.</summary>
    [Test]
    procedure DefaultLimitIs120;
    /// <summary>Neue Regel: nur im Profil strict oder ausdrücklich eingeschaltet, dazu Ausnahmen je Datei.</summary>
    [Test]
    procedure OffByDefaultAndExclude;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Metrics.Limits,
  Atlas.Tests.RuleAssert,
  Rules.Builtin.Metrics.RoutineSpan,
  Rules.Contract,
  Rules.Profiles;

const
  cMaxTen = '{"rules": {"metric-routine-span": {"severity": "hint", "max": 10}}}';

/// <summary>Methode TFoo.Run mit AStatements Anweisungen in der lokalen Routine Inner und einer im eigenen Rumpf:
/// AStatements + 7 Codezeilen, davon 4 eigene.</summary>
function WithLocal(AStatements: Integer): string;
var
  mIndex: Integer;
begin
  Result := 'unit U;'#10'interface'#10'implementation'#10'procedure TFoo.Run;'#10'  procedure Inner;'#10'  begin'#10;
  for mIndex := 1 to AStatements do
  begin
    Result := Result + '    Tu;'#10;
  end;
  Result := Result + '  end;'#10'begin'#10'  Inner;'#10'end;'#10'end.';
end;

/// <summary>Zahl der Treffer in ASource mit der Konfiguration AConfig.</summary>
function Count(const ASource, AConfig: string): Integer;
begin
  Result := Length(TRuleAssert.Findings(TRoutineSpanRule.Create, ASource, AConfig));
end;

procedure TRoutineSpanRuleTests.ReportsOuterRoutineOnly;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TRoutineSpanRule.Create, WithLocal(4), cMaxTen);
  Assert.AreEqual(1, Integer(Length(mFindings)), 'nur Run, nicht Inner');
  Assert.AreEqual(cRoutineSpanRuleId, mFindings[0].RuleId);
  Assert.AreEqual('Routine TFoo.Run hat samt lokalen Routinen (1) 11 Codezeilen (Grenzwert 10); die lokalen ' +
    'Routinen in Methoden einer eigenen Klasse auslagern', mFindings[0].Message);
  Assert.AreEqual(3, mFindings[0].Range.StartPos.Line, 'auf dem Namen im Kopf');
end;

procedure TRoutineSpanRuleTests.SilentAtLimit;
begin
  Assert.AreEqual(0, Count(WithLocal(3), cMaxTen));
end;

procedure TRoutineSpanRuleTests.SilentWithoutLocalRoutines;
begin
  Assert.AreEqual(0, Count('unit U;'#10'interface'#10'implementation'#10'procedure TFoo.Run;'#10'begin'#10 +
    '  A;'#10'  B;'#10'  C;'#10'  D;'#10'  E;'#10'  F;'#10'  G;'#10'  H;'#10'end;'#10'end.', cMaxTen));
end;

procedure TRoutineSpanRuleTests.DefaultLimitIs120;
const
  cOn = '{"rules": {"metric-routine-span": "hint"}}';
begin
  Assert.AreEqual(0, Count(WithLocal(113), cOn));
  Assert.AreEqual(1, Count(WithLocal(114), cOn));
end;

procedure TRoutineSpanRuleTests.OffByDefaultAndExclude;
begin
  Assert.IsTrue(TRuleProfiles.IsExperimental(cRoutineSpanRuleId));
  Assert.AreEqual(0, Count(WithLocal(200), '{}'), 'ohne Eintrag aus');
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TRoutineSpanRule.Create, WithLocal(200),
    '{"rules": {"metric-routine-span": {"severity": "hint", "exclude": ["Alt/**"]}}}', 'Alt/U.pas'))));
end;

end.
