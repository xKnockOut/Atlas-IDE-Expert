/// <summary>Die eingebauten Prüfregeln und ihre Eigenschaften für den Host (IRuleSelection).</summary>
unit Rules.Providers.RuleSelection;

interface

uses
  Atlas.Common.Checks.Contract,
  Atlas.Common.Index.Contract,
  Rules.Contract,
  Rules.Contract.Checks;

type
  /// <summary>IRuleSelection ohne eigenen Zustand.</summary>
  TRuleSelection = class(TInterfacedObject, IRuleSelection)
  public
    /// <inheritdoc/>
    function Builtin: TArray<IRule>;
    /// <inheritdoc/>
    function CompilerRules(const ARules: TArray<IRule>): TArray<IRule>;
    /// <inheritdoc/>
    function ReachOf(const ARuleId: string): TRuleReach;
    /// <inheritdoc/>
    function IndexDependent: TArray<TIndexDependentRule>;
  end;

implementation

uses
  Rules.Internals.Builtin,
  Rules.Internals.Catalog,
  Rules.Internals.IndexDependency,
  Rules.Internals.Scopes;

{ TRuleSelection }

function TRuleSelection.Builtin: TArray<IRule>;
begin
  Result := BuiltinRules;
end;

function TRuleSelection.CompilerRules(const ARules: TArray<IRule>): TArray<IRule>;
var
  mRule: IRule;
  mEntry: TRuleCatalogEntry;
begin
  Result := nil;
  for mRule in ARules do
  begin
    if TRuleCatalog.Shared.TryFind(mRule.Descriptor.Id, mEntry) and (mEntry.Group = TRuleGroup.Compiler) then
    begin
      Result := Result + [mRule];
    end;
  end;
end;

function TRuleSelection.ReachOf(const ARuleId: string): TRuleReach;
begin
  Result := TRuleScopes.ReachOf(ARuleId);
end;

function TRuleSelection.IndexDependent: TArray<TIndexDependentRule>;
begin
  Result := TRuleIndexDependencies.Collect(BuiltinRules);
end;

end.
