/// <summary>Läufe der Prüfregeln über das Umfeld einer Datei für den Host (IRuleChecks).</summary>
unit Rules.Providers.Checks;

interface

uses
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Pascal.Contract,
  Rules.Contract.CheckContext,
  Rules.Contract.Checks;

type
  /// <summary>IRuleChecks ohne eigenen Zustand.</summary>
  TRuleChecks = class(TInterfacedObject, IRuleChecks)
  public
    /// <inheritdoc/>
    function Findings(const AContext: TRuleCheckContext; const AText: string;
      const ATree: IPascalSyntaxTree): TArray<TRuleFinding>;
    /// <inheritdoc/>
    function SharedFindings(const AContext: TRuleCheckContext; const AText: string;
      const ATree: IPascalSyntaxTree): TArray<TRuleFinding>;
    /// <inheritdoc/>
    function SyntaxFindings(const ATree: IPascalSyntaxTree; const ASettings: TServerSettings): TArray<TRuleFinding>;
    /// <inheritdoc/>
    function OffRules(const AContext: TRuleCheckContext): TArray<string>;
    /// <inheritdoc/>
    function SafeFix(const AFinding: TRuleFinding; out AAction: TCodeAction): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Contract,
  Rules.Internals.CheckContext,
  Rules.Internals.Checker,
  Rules.Internals.CodeActions,
  Rules.Internals.Engine;

{ TRuleChecks }

function TRuleChecks.Findings(const AContext: TRuleCheckContext; const AText: string;
  const ATree: IPascalSyntaxTree): TArray<TRuleFinding>;
begin
  Result := AContext.Findings(AText, TSyntaxTree.FromHandle(ATree));
end;

function TRuleChecks.SharedFindings(const AContext: TRuleCheckContext; const AText: string;
  const ATree: IPascalSyntaxTree): TArray<TRuleFinding>;
begin
  Result := AContext.SharedFindings(AText, TSyntaxTree.FromHandle(ATree), nil);
end;

function TRuleChecks.SyntaxFindings(const ATree: IPascalSyntaxTree;
  const ASettings: TServerSettings): TArray<TRuleFinding>;
var
  mTree: TSyntaxTree;
begin
  Result := nil;
  mTree := TSyntaxTree.FromHandle(ATree);
  if mTree <> nil then
  begin
    Result := TFileChecker.SyntaxFindings(mTree.Diagnostics, ASettings);
  end;
end;

function TRuleChecks.OffRules(const AContext: TRuleCheckContext): TArray<string>;
var
  mIds: TArray<string>;
  mRule: IRule;
  mId, mUnitName: string;
begin
  mIds := TArray<string>.Create(cSyntaxRuleId);
  for mRule in AContext.Rules do
  begin
    mIds := mIds + [mRule.Descriptor.Id];
  end;
  Result := nil;
  mUnitName := ChangeFileExt(ExtractFileName(AContext.FileName), '');
  for mId in mIds do
  begin
    if not TRuleEngine.RuleOn(mId, AContext.Settings, AContext.RelativePath, mUnitName) then
    begin
      Result := Result + [mId];
    end;
  end;
end;

function TRuleChecks.SafeFix(const AFinding: TRuleFinding; out AAction: TCodeAction): Boolean;
begin
  Result := TRuleCodeActions.FixAll([AFinding], AAction);
end;

end.
