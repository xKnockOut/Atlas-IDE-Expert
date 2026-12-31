unit Adapters.Editing.SlashHost.Internals.Findings.Tests;

// Regeltreffer einer Zeile für die Schnellbefehle: Auswahl der Zeile, die Regel slash-command selbst, doppelte
// Kennungen, Erklärung und sichere Korrektur.

interface

uses
  DUnitX.TestFramework,
  Rules.Contract.CheckContext,
  Adapters.Editing.SlashHost.Internals.Findings;

type
  [TestFixture]
  TSlashRuleFindingsTests = class
  private
    function HasContext(const AUri: string; out AContext: TRuleCheckContext): Boolean;
    function NoContext(const AUri: string; out AContext: TRuleCheckContext): Boolean;
    function RulesWith(const AContextFor: TRuleContextProvider): TSlashHostRules;
  public
    /// <summary>Nur Treffer der Zeile, ohne slash-command, jede Kennung einmal.</summary>
    [Test]
    procedure IdsOfTheLineOnce;
    /// <summary>Treffer mit Meldung, Erklärung des Katalogs und sicherer Korrektur.</summary>
    [Test]
    procedure FindingsCarryExplanationAndSafeFix;
    /// <summary>Ohne Regelkontext kein Ergebnis.</summary>
    [Test]
    procedure NothingWithoutContext;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Pascal.Contract,
  Rules.Contract.Checks,
  Rules.Providers.CatalogInfo,
  Editing.Contract;

type
  /// <summary>Prüfung mit festen Treffern; nur with-statement hat eine sichere Korrektur.</summary>
  TFixedChecks = class(TInterfacedObject, IRuleChecks)
  public
    function Findings(const AContext: TRuleCheckContext; const AText: string;
      const ATree: IPascalSyntaxTree): TArray<TRuleFinding>;
    function SharedFindings(const AContext: TRuleCheckContext; const AText: string;
      const ATree: IPascalSyntaxTree): TArray<TRuleFinding>;
    function SyntaxFindings(const ATree: IPascalSyntaxTree; const ASettings: TServerSettings): TArray<TRuleFinding>;
    function OffRules(const AContext: TRuleCheckContext): TArray<string>;
    function SafeFix(const AFinding: TRuleFinding; out AAction: TCodeAction): Boolean;
  end;

const
  cUri = 'file:///tmp/A.pas';
  cUnit = 'unit A;'#10'interface'#10'implementation'#10'end.';

function FindingAt(const ARuleId: string; ALine: Integer): TRuleFinding;
begin
  Result := Default(TRuleFinding);
  Result.RuleId := ARuleId;
  Result.Message := 'Meldung ' + ARuleId;
  Result.Range.StartPos.Line := ALine;
end;

{ TFixedChecks }

function TFixedChecks.Findings(const AContext: TRuleCheckContext; const AText: string;
  const ATree: IPascalSyntaxTree): TArray<TRuleFinding>;
begin
  Result := TArray<TRuleFinding>.Create(FindingAt('with-statement', 2), FindingAt('slash-command', 2),
    FindingAt('with-statement', 2), FindingAt('empty-except', 2), FindingAt('goto-statement', 3));
end;

function TFixedChecks.SharedFindings(const AContext: TRuleCheckContext; const AText: string;
  const ATree: IPascalSyntaxTree): TArray<TRuleFinding>;
begin
  Result := nil;
end;

function TFixedChecks.SyntaxFindings(const ATree: IPascalSyntaxTree;
  const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  Result := nil;
end;

function TFixedChecks.OffRules(const AContext: TRuleCheckContext): TArray<string>;
begin
  Result := nil;
end;

function TFixedChecks.SafeFix(const AFinding: TRuleFinding; out AAction: TCodeAction): Boolean;
begin
  AAction := Default(TCodeAction);
  Result := AFinding.RuleId = 'with-statement';
  if Result then
  begin
    SetLength(AAction.Edits, 1);
    AAction.Edits[0].NewText := 'neu';
  end;
end;

{ TSlashRuleFindingsTests }

function TSlashRuleFindingsTests.HasContext(const AUri: string; out AContext: TRuleCheckContext): Boolean;
begin
  AContext := Default(TRuleCheckContext);
  Result := True;
end;

function TSlashRuleFindingsTests.NoContext(const AUri: string; out AContext: TRuleCheckContext): Boolean;
begin
  AContext := Default(TRuleCheckContext);
  Result := False;
end;

function TSlashRuleFindingsTests.RulesWith(const AContextFor: TRuleContextProvider): TSlashHostRules;
begin
  Result := Default(TSlashHostRules);
  Result.ContextFor := AContextFor;
  Result.Checks := TFixedChecks.Create;
  Result.Catalog := TRuleCatalogInfo.Create;
end;

procedure TSlashRuleFindingsTests.IdsOfTheLineOnce;
var
  mIds: TArray<string>;
begin
  Assert.IsTrue(TSlashRuleFindings.IdsAt(RulesWith(HasContext), cUri, cUnit, 2, mIds));
  Assert.AreEqual('with-statement,empty-except', string.Join(',', mIds));
end;

procedure TSlashRuleFindingsTests.FindingsCarryExplanationAndSafeFix;
var
  mFindings: TArray<TSlashFinding>;
begin
  Assert.IsTrue(TSlashRuleFindings.At(RulesWith(HasContext), cUri, cUnit, 2, mFindings));
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.AreEqual('Meldung with-statement', mFindings[0].Message);
  Assert.AreNotEqual('', mFindings[0].Explanation);
  Assert.AreEqual(1, Integer(Length(mFindings[0].SafeFix)));
  Assert.AreEqual('empty-except', mFindings[2].RuleId);
  Assert.AreEqual(0, Integer(Length(mFindings[2].SafeFix)));
end;

procedure TSlashRuleFindingsTests.NothingWithoutContext;
var
  mIds: TArray<string>;
  mFindings: TArray<TSlashFinding>;
begin
  Assert.IsFalse(TSlashRuleFindings.IdsAt(RulesWith(NoContext), cUri, cUnit, 2, mIds));
  Assert.IsFalse(TSlashRuleFindings.At(RulesWith(NoContext), cUri, cUnit, 2, mFindings));
  Assert.AreEqual(0, Integer(Length(mIds) + Length(mFindings)));
end;

initialization
  TDUnitX.RegisterTestFixture(TSlashRuleFindingsTests);

end.
