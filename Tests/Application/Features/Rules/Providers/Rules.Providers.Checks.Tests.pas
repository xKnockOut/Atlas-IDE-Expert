unit Rules.Providers.Checks.Tests;

// Tests für die Läufe der Prüfregeln über das Umfeld einer Datei.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleChecksTests = class
  public
    /// <summary>Ohne Regeln keine Treffer, mit ihnen die der Datei.</summary>
    [Test]
    procedure FindingsOfTheContextRules;
    /// <summary>Über das Memo läuft der zweite Aufruf am selben Text nicht noch einmal.</summary>
    [Test]
    procedure SharedFindingsUseTheMemo;
    /// <summary>Syntaxfehler als Treffer der Regel syntax; ohne Baum keine.</summary>
    [Test]
    procedure SyntaxErrorsAreFindings;
    /// <summary>Abgeschaltete Regeln und die Syntaxprüfung.</summary>
    [Test]
    procedure OffRulesFollowSettings;
    /// <summary>Nur sichere Korrekturen.</summary>
    [Test]
    procedure SafeFixOnlyForSafeRules;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Providers.Memo,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Severity.Contract,
  Rules.Contract,
  Rules.Contract.CheckContext,
  Rules.Contract.Checks,
  Rules.Providers.Checks,
  Rules.Providers.RuleSelection;

const
  cEmptyExcept = 'unit U;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10 +
    '  try'#13#10'    P;'#13#10'  except'#13#10'  end;'#13#10'end;'#13#10'end.'#13#10;
  cBroken = 'unit U;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10'  if then'#13#10 +
    'end;'#13#10'end.'#13#10;

type
  /// <summary>Zählt seine Läufe und meldet je Lauf einen Treffer.</summary>
  TCountingRule = class(TInterfacedObject, IRule)
  public
    /// <summary>Läufe seit dem Zurücksetzen.</summary>
    class var Runs: Integer;
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

function TCountingRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('zaehler', TRuleSeverity.Warning, 'Zähler');
end;

procedure TCountingRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  Inc(Runs);
  AReport.Add(Default(TTextRange), 'Lauf');
end;

/// <summary>Umfeld der Datei U.pas mit den eingebauten Regeln.</summary>
function BuiltinContext: TRuleCheckContext;
var
  mSelection: IRuleSelection;
begin
  mSelection := TRuleSelection.Create;
  Result := Default(TRuleCheckContext);
  Result.FileName := 'U.pas';
  Result.RelativePath := 'U.pas';
  Result.Settings := TServerSettings.Default;
  Result.Rules := mSelection.Builtin;
end;

/// <summary>Treffer aus AContext für AText.</summary>
function FindingsOf(const AContext: TRuleCheckContext; const AText: string): TArray<TRuleFinding>;
var
  mChecks: IRuleChecks;
  mTree: TSyntaxTree;
begin
  mChecks := TRuleChecks.Create;
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := mChecks.Findings(AContext, AText, TSyntaxTree.HandleOf(mTree));
  finally
    mTree.Free;
  end;
end;

/// <summary>Treffer der Regel ARuleId in AFindings; False ohne.</summary>
function TryFinding(const AFindings: TArray<TRuleFinding>; const ARuleId: string; out AFinding: TRuleFinding): Boolean;
var
  mFinding: TRuleFinding;
begin
  AFinding := Default(TRuleFinding);
  Result := False;
  for mFinding in AFindings do
  begin
    if SameText(mFinding.RuleId, ARuleId) then
    begin
      AFinding := mFinding;
      Exit(True);
    end;
  end;
end;

{ TRuleChecksTests }

procedure TRuleChecksTests.FindingsOfTheContextRules;
var
  mContext: TRuleCheckContext;
  mFinding: TRuleFinding;
begin
  mContext := BuiltinContext;
  Assert.IsTrue(TryFinding(FindingsOf(mContext, cEmptyExcept), 'empty-except', mFinding));
  mContext.Rules := nil;
  Assert.AreEqual(0, Integer(Length(FindingsOf(mContext, cEmptyExcept))));
end;

procedure TRuleChecksTests.SharedFindingsUseTheMemo;
var
  mChecks: IRuleChecks;
  mContext: TRuleCheckContext;
  mRule: IRule;
  mTree: TSyntaxTree;
begin
  mChecks := TRuleChecks.Create;
  mRule := TCountingRule.Create;
  mContext := BuiltinContext;
  mContext.Rules := TArray<IRule>.Create(mRule);
  mContext.Memo := TRuleFindingsMemo.Create;
  TCountingRule.Runs := 0;
  mTree := TSyntaxTreeCache.Parse(cEmptyExcept);
  try
    Assert.AreEqual(1, Integer(Length(mChecks.SharedFindings(mContext, cEmptyExcept, TSyntaxTree.HandleOf(mTree)))));
    Assert.AreEqual(1, Integer(Length(mChecks.SharedFindings(mContext, cEmptyExcept, TSyntaxTree.HandleOf(mTree)))));
  finally
    mTree.Free;
  end;
  Assert.AreEqual(1, TCountingRule.Runs);
end;

procedure TRuleChecksTests.SyntaxErrorsAreFindings;
var
  mChecks: IRuleChecks;
  mFinding: TRuleFinding;
  mTree: TSyntaxTree;
begin
  mChecks := TRuleChecks.Create;
  mTree := TSyntaxTreeCache.Parse(cBroken);
  try
    Assert.IsTrue(TryFinding(mChecks.SyntaxFindings(TSyntaxTree.HandleOf(mTree), TServerSettings.Default), 'syntax',
      mFinding));
  finally
    mTree.Free;
  end;
  Assert.AreEqual(0, Integer(Length(mChecks.SyntaxFindings(nil, TServerSettings.Default))), 'ohne Baum');
end;

procedure TRuleChecksTests.OffRulesFollowSettings;
var
  mChecks: IRuleChecks;
  mContext: TRuleCheckContext;
  mIssues: TArray<TConfigurationIssue>;
begin
  mChecks := TRuleChecks.Create;
  mContext := BuiltinContext;
  Assert.IsFalse(MatchText('empty-except', mChecks.OffRules(mContext)), 'an');
  mContext.Settings := TConfigurationParser.Parse('{"rules": {"empty-except": "off"}}', mIssues);
  Assert.IsTrue(MatchText('empty-except', mChecks.OffRules(mContext)), 'aus');
  Assert.IsFalse(MatchText('syntax', mChecks.OffRules(mContext)));
end;

procedure TRuleChecksTests.SafeFixOnlyForSafeRules;
const
  cCast = 'unit U;'#13#10'interface'#13#10'implementation'#13#10'procedure P(A: Integer);'#13#10'begin'#13#10 +
    '  P(Integer(A));'#13#10'end;'#13#10'end.'#13#10;
var
  mChecks: IRuleChecks;
  mFinding: TRuleFinding;
  mAction: TCodeAction;
begin
  mChecks := TRuleChecks.Create;
  Assert.IsTrue(TryFinding(FindingsOf(BuiltinContext, cCast), 'redundant-cast', mFinding), 'redundant-cast');
  Assert.IsTrue(mChecks.SafeFix(mFinding, mAction));
  Assert.IsTrue(Length(mAction.Edits) > 0);
  Assert.IsTrue(TryFinding(FindingsOf(BuiltinContext, cEmptyExcept), 'empty-except', mFinding), 'empty-except');
  Assert.IsFalse(mChecks.SafeFix(mFinding, mAction));
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleChecksTests);

end.
