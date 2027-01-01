/// <summary>Die eingebauten Prüfregeln für --check und --fix (IRuleLinterChecks).</summary>
/// <remarks>
/// Eine Instanz hält die Regeln eines Laufs: Alle Prüfungen daraus teilen sie.</remarks>
unit Rules.Providers.LinterChecks;

interface

uses
  Atlas.Common.Checks.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Rules.Contract,
  Rules.Contract.Linter;

type
  /// <summary>IRuleLinterChecks mit den eingebauten Regeln.</summary>
  TRuleLinterChecks = class(TInterfacedObject, IRuleLinterChecks)
  private
    FRules: TArray<IRule>;
  public
    /// <summary>Legt die eingebauten Regeln an.</summary>
    constructor Create;
    /// <inheritdoc/>
    function CheckAll: TRuleLinterCheck;
    /// <inheritdoc/>
    function CheckFrom(AReach: TRuleReach): TRuleLinterCheck;
    /// <inheritdoc/>
    function FixCheck(const AFixRules: TArray<string>): TRuleLinterCheck;
    /// <inheritdoc/>
    function SafeFixRules: TArray<string>;
    /// <inheritdoc/>
    function RuleInfos(const ASettings: TServerSettings; AWithIndex: Boolean): TArray<TFindingRuleInfo>;
  end;

implementation

uses
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Pascal.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.SavedQueries,
  Rules.Internals.BulkFixRules,
  Rules.Internals.Catalog,
  Rules.Internals.Checker,
  Rules.Internals.Scopes;

/// <summary>Prüfung mit ARules; eigene Routine, damit die anonyme Methode nur ihren Parameter einfängt.</summary>
function CheckWith(const ARules: TArray<IRule>): TRuleLinterCheck;
begin
  Result :=
    function(const ASettings: TServerSettings; const ARelativePath, AText: string; const AProject: TCheckProject;
      const ASource: TPascalSource; out AScopes: TFindingScopes): TArray<TRuleFinding>
    begin
      Result := TFileChecker.CheckText(ARules, ASettings, ARelativePath, AText, TCheckOrigin.Make(AProject, ASource),
        AScopes);
    end;
end;

/// <summary>Prüfung mit den Regeln aus ARules ab der Reichweite AReach; liefert nur deren Befunde.</summary>
function PartialCheck(AReach: TRuleReach; const ARules: TArray<IRule>): TRuleLinterCheck;
var
  mCheck: TRuleLinterCheck;
begin
  mCheck := CheckWith(TRuleScopes.RulesFrom(AReach, ARules));
  Result :=
    function(const ASettings: TServerSettings; const ARelativePath, AText: string; const AProject: TCheckProject;
      const ASource: TPascalSource; out AScopes: TFindingScopes): TArray<TRuleFinding>
    begin
      Result := TRuleScopes.FindingsFrom(AReach, mCheck(ASettings, ARelativePath, AText, AProject, ASource, AScopes));
    end;
end;

{ TRuleLinterChecks }

constructor TRuleLinterChecks.Create;
begin
  inherited Create;
  FRules := BuiltinRules;
end;

function TRuleLinterChecks.CheckAll: TRuleLinterCheck;
begin
  Result := CheckWith(FRules);
end;

function TRuleLinterChecks.CheckFrom(AReach: TRuleReach): TRuleLinterCheck;
begin
  Result := PartialCheck(AReach, FRules);
end;

function TRuleLinterChecks.FixCheck(const AFixRules: TArray<string>): TRuleLinterCheck;
begin
  Result := CheckWith(TRuleBulkFix.RulesFor(FRules, AFixRules));
end;

function TRuleLinterChecks.SafeFixRules: TArray<string>;
begin
  Result := TRuleBulkFix.SafeRulesOf(TRuleCatalog.Shared.Entries);
end;

function TRuleLinterChecks.RuleInfos(const ASettings: TServerSettings; AWithIndex: Boolean): TArray<TFindingRuleInfo>;
var
  mDescriptors: TArray<TRuleDescriptor>;
  mRule: IRule;
begin
  mDescriptors := TArray<TRuleDescriptor>.Create(TFileChecker.SyntaxDescriptor,
    TFileChecker.LanguageFeatureDescriptor);
  for mRule in FRules do
  begin
    mDescriptors := mDescriptors + [mRule.Descriptor];
  end;
  if AWithIndex then
  begin
    for mRule in TSavedQueryRule.RulesOf(ASettings) do
    begin
      mDescriptors := mDescriptors + [mRule.Descriptor];
    end;
  end;
  Result := TRuleCatalog.RuleInfos(mDescriptors);
end;

end.
