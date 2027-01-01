unit Rules.Providers.LinterChecks.Tests;

// Tests für die Prüfungen mit den eingebauten Regeln für --check und --fix.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleLinterChecksTests = class
  public
    /// <summary>Teilprüfung liefert nur Befunde ab ihrer Reichweite.</summary>
    [Test]
    procedure PartialCheckKeepsReach;
    /// <summary>--fix lässt nur die genannten Regeln laufen; „all“ alle.</summary>
    [Test]
    procedure FixCheckLimitsRules;
    /// <summary>Beschreibung beginnt mit syntax.</summary>
    [Test]
    procedure InfosStartWithSyntax;
    /// <summary>Sichere Korrekturen laut Katalog.</summary>
    [Test]
    procedure SafeFixRulesFromCatalog;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Pascal.Contract,
  Rules.Contract.Linter,
  Rules.Providers.LinterChecks;

const
  /// <summary>Unit mit Befunden einer unit-lokalen (empty-except) und einer projektweiten Regel (self-assignment).
  /// </summary>
  cMixed = 'unit U;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'var'#13#10'  A: Integer;' +
    #13#10'begin'#13#10'  A := 1;'#13#10'  A := A;'#13#10'  try'#13#10'    P;'#13#10'  except'#13#10'  end;'#13#10 +
    'end;'#13#10'end.'#13#10;

/// <summary>Meldet ACheck für cMixed die Regel ARuleId?</summary>
function Reports(const ACheck: TRuleLinterCheck; const ARuleId: string): Boolean;
var
  mScopes: TFindingScopes;
  mFinding: TRuleFinding;
begin
  Result := False;
  for mFinding in ACheck(TServerSettings.Default, 'U.pas', cMixed, Default(TCheckProject), TPascalSource.Default,
    mScopes) do
  begin
    Result := Result or SameText(mFinding.RuleId, ARuleId);
  end;
end;

{ TRuleLinterChecksTests }

procedure TRuleLinterChecksTests.PartialCheckKeepsReach;
var
  mChecks: IRuleLinterChecks;
begin
  mChecks := TRuleLinterChecks.Create;
  Assert.IsTrue(Reports(mChecks.CheckAll(), 'empty-except'));
  Assert.IsTrue(Reports(mChecks.CheckAll(), 'self-assignment'));
  Assert.IsFalse(Reports(mChecks.CheckFrom(TRuleReach.Declarations), 'empty-except'));
  Assert.IsTrue(Reports(mChecks.CheckFrom(TRuleReach.Declarations), 'self-assignment'));
end;

procedure TRuleLinterChecksTests.FixCheckLimitsRules;
var
  mChecks: IRuleLinterChecks;
begin
  mChecks := TRuleLinterChecks.Create;
  Assert.IsFalse(Reports(mChecks.FixCheck(TArray<string>.Create('redundant-cast')), 'empty-except'));
  Assert.IsTrue(Reports(mChecks.FixCheck(TArray<string>.Create('all')), 'empty-except'));
end;

procedure TRuleLinterChecksTests.InfosStartWithSyntax;
var
  mChecks: IRuleLinterChecks;
  mInfos: TArray<TFindingRuleInfo>;
begin
  mChecks := TRuleLinterChecks.Create;
  mInfos := mChecks.RuleInfos(TServerSettings.Default, False);
  Assert.IsTrue(Length(mInfos) > 2);
  Assert.AreEqual('syntax', mInfos[0].Id);
end;

procedure TRuleLinterChecksTests.SafeFixRulesFromCatalog;
var
  mChecks: IRuleLinterChecks;
begin
  mChecks := TRuleLinterChecks.Create;
  Assert.IsTrue(MatchText('redundant-cast', mChecks.SafeFixRules));
  Assert.IsFalse(MatchText('empty-except', mChecks.SafeFixRules));
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleLinterChecksTests);

end.
