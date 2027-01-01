/// <summary>Einstellungen der Prüfregeln für andere Funktionen des Servers (IRuleSettings).</summary>
unit Rules.Providers.Settings;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Rules.Contract,
  Rules.Contract.DfmProperties,
  Rules.Contract.Settings;

type
  /// <summary>IRuleSettings ohne eigenen Zustand.</summary>
  TRuleSettings = class(TInterfacedObject, IRuleSettings)
  public
    /// <inheritdoc/>
    function LiveChecksEnabled(const ASettings: TServerSettings): Boolean;
    /// <inheritdoc/>
    function NewNames(const ASettings: TServerSettings; const AContext: TRuleContext): TPascalNamePrefixes;
    /// <inheritdoc/>
    function NamingPrefixes(const ASettings: TServerSettings; const AContext: TRuleContext): TPascalNamePrefixes;
    /// <inheritdoc/>
    function HeaderTemplate(const ASettings: TServerSettings): string;
    /// <inheritdoc/>
    function UsesKeep(const ASettings: TServerSettings): TArray<string>;
    /// <inheritdoc/>
    function FormatMethods(const ASettings: TServerSettings): TArray<string>;
    /// <inheritdoc/>
    function DfmPropertyRules(const ASettings: TServerSettings): TArray<TDfmPropertyRule>;
    /// <inheritdoc/>
    function DfmPropertyIssues(const ARules: TArray<TDfmPropertyRule>; const AIndex: ISymbolIndex;
      const AReadFile: TRuleFileReader): TArray<TConfigurationIssue>;
  end;

implementation

uses
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Projects.Contract.Group,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.DeadCode,
  Rules.Internals.Builtin.DfmProperties,
  Rules.Internals.Builtin.FormatArgs,
  Rules.Internals.Builtin.General,
  Rules.Internals.Builtin.Naming,
  Rules.Internals.Checks.Settings,
  Rules.Internals.DfmProperties.Settings,
  Rules.Internals.Engine;

const
  cFileHeaderRuleId = 'file-header';
  cFormatMethodsOption = 'formatMethods';

{ TRuleSettings }

function TRuleSettings.LiveChecksEnabled(const ASettings: TServerSettings): Boolean;
begin
  Result := TRuleCheckSettings.From(ASettings).Enabled;
end;

function TRuleSettings.NewNames(const ASettings: TServerSettings; const AContext: TRuleContext): TPascalNamePrefixes;
begin
  Result := TRuleEngine.NewNames(BuiltinRules, ASettings, AContext);
end;

function TRuleSettings.NamingPrefixes(const ASettings: TServerSettings;
  const AContext: TRuleContext): TPascalNamePrefixes;
var
  mContext: TRuleContext;
  mConvention: TNamingConvention;
begin
  mContext := AContext;
  mContext.Options := TRuleEngine.RuleOptions(cNamingPrefixRuleId, ASettings);
  mConvention := TNamingConvention.Resolve(mContext);
  Result.LocalPrefix := mConvention.Prefixes[TProjectNamingKind.Local];
  Result.FieldPrefix := mConvention.Prefixes[TProjectNamingKind.Field];
  Result.ParameterPrefix := mConvention.Prefixes[TProjectNamingKind.Parameter];
  Result.ConstantPrefix := mConvention.Prefixes[TProjectNamingKind.Constant];
end;

function TRuleSettings.HeaderTemplate(const ASettings: TServerSettings): string;
begin
  Result := TFileHeaderRule.Template(TRuleEngine.RuleOptions(cFileHeaderRuleId, ASettings));
end;

function TRuleSettings.UsesKeep(const ASettings: TServerSettings): TArray<string>;
begin
  Result := TUnusedUsesRule.Keep(TRuleEngine.RuleOptions(cUnusedUsesRuleId, ASettings), ASettings.UsesKeep);
end;

function TRuleSettings.FormatMethods(const ASettings: TServerSettings): TArray<string>;
begin
  Result := TRuleOptions.Strings(TRuleEngine.RuleOptions(cFormatArgsRuleId, ASettings), cFormatMethodsOption, nil);
end;

function TRuleSettings.DfmPropertyRules(const ASettings: TServerSettings): TArray<TDfmPropertyRule>;
begin
  Result := TDfmPropertySettings.From(ASettings).Rules;
end;

function TRuleSettings.DfmPropertyIssues(const ARules: TArray<TDfmPropertyRule>; const AIndex: ISymbolIndex;
  const AReadFile: TRuleFileReader): TArray<TConfigurationIssue>;
begin
  Result := TDfmPropertyCheckRule.ConfigurationIssues(ARules, AIndex, AReadFile);
end;

end.
