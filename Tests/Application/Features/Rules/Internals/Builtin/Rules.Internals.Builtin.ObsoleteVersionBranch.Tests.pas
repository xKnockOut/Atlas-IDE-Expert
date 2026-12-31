unit Rules.Internals.Builtin.ObsoleteVersionBranch.Tests;

// Regel obsolete-version-branch (#574): Versionszweige, die für alle unterstützten Delphi-Versionen gleich ausfallen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TObsoleteVersionBranchTests = class
  public
    [Test]
    procedure NeverTrueBranchIsReportedAndRemoved;
    [Test]
    procedure AlwaysTrueConditionKeepsTheBranchBody;
    [Test]
    procedure ElsePartWinsWhenTheConditionIsNeverTrue;
    [Test]
    procedure UnknownSymbolsKeepTheBranch;
    [Test]
    procedure VersionDependentBranchStays;
    [Test]
    procedure MinimumFromSettingChangesTheResult;
    [Test]
    procedure MinDelphiVersionIsTheFallback;
    [Test]
    procedure VersionsMinimumBeatsMinDelphiVersion;
    [Test]
    procedure NestedBranchesAreReportedOnce;
    [Test]
    procedure InlineBranchIsResolvedInPlace;
    [Test]
    procedure WithoutConditionsNothingIsReported;
    [Test]
    procedure SeverityIsInformation;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Contract,
  Rules.Contract,
  Rules.Internals.Builtin.ObsoleteVersionBranch,
  Atlas.Tests.RuleAssert,
  Atlas.Tests.TextEdits,
  Atlas.Common.Severity.Contract;

const
  cCrLf = #13#10;

function Check(const ASource: string; const AConfig: string = ''): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TObsoleteVersionBranchRule.Create, ASource, AConfig);
end;

function Unit_(const ABody: string): string;
begin
  Result := 'unit Kasse;' + cCrLf + 'interface' + cCrLf + ABody + cCrLf + 'implementation' + cCrLf + 'end.';
end;

{ TObsoleteVersionBranchTests }

procedure TObsoleteVersionBranchTests.NeverTrueBranchIsReportedAndRemoved;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Unit_('{$IF CompilerVersion < 20}' + cCrLf + 'type TAlt = Integer;' + cCrLf + '{$IFEND}' + cCrLf +
    'type TNeu = Integer;');
  mFindings := Check(mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(cObsoleteVersionBranchRuleId, mFindings[0].RuleId);
  Assert.AreEqual(3, mFindings[0].Range.StartPos.Line + 1, 'die öffnende Direktive');
  Assert.IsTrue(mFindings[0].Message.Contains('{$IF CompilerVersion < 20}'), mFindings[0].Message);
  Assert.IsTrue(mFindings[0].Message.Contains('Delphi 12'), mFindings[0].Message);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual(Unit_('type TNeu = Integer;'), TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
end;

procedure TObsoleteVersionBranchTests.AlwaysTrueConditionKeepsTheBranchBody;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Unit_('{$IFDEF UNICODE}' + cCrLf + 'type TText = string;' + cCrLf + '{$ENDIF}');
  mFindings := Check(mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.IsTrue(mFindings[0].Message.Contains('erfüllt') and not mFindings[0].Message.Contains('nie'),
    mFindings[0].Message);
  Assert.AreEqual(Unit_('type TText = string;'), TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
end;

procedure TObsoleteVersionBranchTests.ElsePartWinsWhenTheConditionIsNeverTrue;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Unit_('{$IFDEF VER150}' + cCrLf + 'type TAlt = Integer;' + cCrLf + '{$ELSE}' + cCrLf +
    'type TNeu = Integer;' + cCrLf + '{$ENDIF}');
  mFindings := Check(mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(Unit_('type TNeu = Integer;'), TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
end;

procedure TObsoleteVersionBranchTests.UnknownSymbolsKeepTheBranch;
begin
  // Eigene und Plattformsymbole kann jedes Projekt anders setzen; nur der Anteil der Version zählt.
  Assert.AreEqual(0, Integer(Length(Check(Unit_('{$IFDEF MSWINDOWS}' + cCrLf + 'type A = Integer;' + cCrLf +
    '{$ENDIF}')))));
  Assert.AreEqual(0, Integer(Length(Check(Unit_('{$IF (CompilerVersion < 20) or Defined(MYLIB)}' + cCrLf +
    'type A = Integer;' + cCrLf + '{$IFEND}')))));
  // Mit „und“ ist die Bedingung für jede Belegung falsch.
  Assert.AreEqual(1, Integer(Length(Check(Unit_('{$IF (CompilerVersion < 20) and Defined(MYLIB)}' + cCrLf +
    'type A = Integer;' + cCrLf + '{$IFEND}')))));
end;

procedure TObsoleteVersionBranchTests.VersionDependentBranchStays;
begin
  Assert.AreEqual(0, Integer(Length(Check(Unit_('{$IF CompilerVersion >= 37}' + cCrLf + 'type A = Integer;' +
    cCrLf + '{$IFEND}')))), 'Delphi 12 ist darunter');
  Assert.AreEqual(0, Integer(Length(Check(Unit_('{$IF CompilerVersion < 40}' + cCrLf + 'type A = Integer;' +
    cCrLf + '{$IFEND}')))), 'künftige Versionen sind darüber');
end;

procedure TObsoleteVersionBranchTests.MinimumFromSettingChangesTheResult;
const
  cBranch = '{$IF CompilerVersion >= 36}' + cCrLf + 'type A = Integer;' + cCrLf + '{$IFEND}';
begin
  Assert.AreEqual(1, Integer(Length(Check(Unit_(cBranch)))), 'ab Delphi 12 immer wahr');
  Assert.AreEqual(1, Integer(Length(Check(Unit_(cBranch), '{"versions":{"minimum":"12"}}'))));
  Assert.AreEqual(0, Integer(Length(Check(Unit_(cBranch), '{"versions":{"minimum":"11"}}'))),
    'Delphi 11 kennt 36 nicht');
  Assert.AreEqual(0, Integer(Length(Check(Unit_(cBranch), '{"versions":{"minimum":"10.4"}}'))));
  Assert.AreEqual(1, Integer(Length(Check(Unit_('{$IFDEF UNICODE}' + cCrLf + 'type A = Integer;' + cCrLf +
    '{$ENDIF}'), '{"versions":{"minimum":"2009"}}'))), 'Unicode seit Delphi 2009');
  Assert.AreEqual(0, Integer(Length(Check(Unit_('{$IFDEF UNICODE}' + cCrLf + 'type A = Integer;' + cCrLf +
    '{$ENDIF}'), '{"versions":{"minimum":"2007"}}'))));
end;

procedure TObsoleteVersionBranchTests.MinDelphiVersionIsTheFallback;
const
  cBranch = '{$IF CompilerVersion >= 36}' + cCrLf + 'type A = Integer;' + cCrLf + '{$IFEND}';
begin
  Assert.AreEqual(0, Integer(Length(Check(Unit_(cBranch), '{"minDelphiVersion":"11"}'))));
  Assert.AreEqual(1, Integer(Length(Check(Unit_(cBranch), '{"minDelphiVersion":"12"}'))));
end;

procedure TObsoleteVersionBranchTests.VersionsMinimumBeatsMinDelphiVersion;
const
  cBranch = '{$IF CompilerVersion >= 36}' + cCrLf + 'type A = Integer;' + cCrLf + '{$IFEND}';
begin
  Assert.AreEqual(1, Integer(Length(Check(Unit_(cBranch), '{"minDelphiVersion":"11","versions":{"minimum":"12"}}'))));
  Assert.AreEqual(0, Integer(Length(Check(Unit_(cBranch), '{"minDelphiVersion":"12","versions":{"minimum":"11"}}'))));
end;

procedure TObsoleteVersionBranchTests.NestedBranchesAreReportedOnce;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Unit_('{$IFDEF UNICODE}' + cCrLf + '{$IF CompilerVersion < 20}' + cCrLf + 'type A = Integer;' + cCrLf +
    '{$ELSE}' + cCrLf + 'type B = Integer;' + cCrLf + '{$IFEND}' + cCrLf + '{$ELSE}' + cCrLf + 'type C = Integer;' +
    cCrLf + '{$ENDIF}');
  mFindings := Check(mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(Unit_('type B = Integer;'), TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
end;

procedure TObsoleteVersionBranchTests.InlineBranchIsResolvedInPlace;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Unit_('var S: {$IFDEF UNICODE}string{$ELSE}AnsiString{$ENDIF};');
  mFindings := Check(mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(Unit_('var S: string;'), TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
end;

procedure TObsoleteVersionBranchTests.WithoutConditionsNothingIsReported;
begin
  Assert.AreEqual(0, Integer(Length(Check(Unit_('type A = Integer;')))));
end;

procedure TObsoleteVersionBranchTests.SeverityIsInformation;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check(Unit_('{$IFDEF UNICODE}' + cCrLf + 'type A = Integer;' + cCrLf + '{$ENDIF}'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleSeverity.Information), Ord(mFindings[0].Severity));
end;

procedure TObsoleteVersionBranchTests.RuleIsRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin(cObsoleteVersionBranchRuleId));
end;

end.
