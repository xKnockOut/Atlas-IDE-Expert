/// <summary>Anbieter von IRuleDocs: Regeln des Katalogs als Werte und ihr wirksamer Schweregrad im Projekt.</summary>
/// <remarks>
/// Anbieter von IRuleDocs (Rules.Contract.Api): die Regeln des eingebauten Katalogs als reine Werte in
/// der erfragten Sprache und ihr wirksamer Schweregrad unter den Einstellungen eines Projekts mit Herkunft (Angabe
/// unter "rules", abgeschaltete Gruppe, abgeschaltete Kennzahlen, Profil).
/// </remarks>
unit Rules.Providers.RuleDocs;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Rules.Contract.Api;

type
  TRuleDocsProvider = class(TInterfacedObject, IRuleDocs)
  public
    /// <inheritdoc/>
    function Rules(const ALanguage: string): TArray<TFindingRuleInfo>;
    /// <inheritdoc/>
    function State(const ARuleId: string; const ASettings: TServerSettings): TFindingRuleState;
    /// <inheritdoc/>
    function RuleOn(const ARuleId: string; const ASettings: TServerSettings; const ARelativePath: string): Boolean;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.Uris,
  Atlas.Common.Localization.Texts,
  Rules.Contract,
  Rules.Internals.Catalog,
  Rules.Internals.Engine,
  Rules.Internals.Profiles,
  Atlas.Common.Severity.Contract;

{ TRuleDocsProvider }

function TRuleDocsProvider.Rules(const ALanguage: string): TArray<TFindingRuleInfo>;
var
  mLanguage: TTextLanguage;
  mEntries: TArray<TRuleCatalogEntry>;
  mIndex: Integer;
begin
  if not TAtlasLocale.TryParse(ALanguage, mLanguage) then
  begin
    mLanguage := TTextLanguage.English;
  end;
  mEntries := TRuleCatalog.InLanguage(mLanguage).Entries;
  Result := nil;
  SetLength(Result, Length(mEntries));
  for mIndex := 0 to High(mEntries) do
  begin
    Result[mIndex] := TRuleCatalog.InfoOf(mEntries[mIndex]);
  end;
end;

function TRuleDocsProvider.State(const ARuleId: string; const ASettings: TServerSettings): TFindingRuleState;
var
  mEntry: TRuleCatalogEntry;
  mEnabled: Boolean;
begin
  Result := Default(TFindingRuleState);
  if not TRuleCatalog.Shared.TryFind(ARuleId, mEntry) then
  begin
    mEntry := Default(TRuleCatalogEntry);
    mEntry.Id := ARuleId;
  end;
  Result.Severity := TRuleEngine.EffectiveSeverity(TRuleDescriptor.Create(mEntry.Id, mEntry.DefaultSeverity,
    mEntry.Description), ASettings, '', mEnabled);
  if not mEnabled and TRuleProfiles.IsExperimental(ARuleId) then
  begin
    Result.Severity := TRuleSeverity.Off;
  end;
  if ASettings.RuleSeverity(ARuleId, TRuleSeverity.Default) <> TRuleSeverity.Default then
  begin
    Result.Origin := TFindingRuleOrigin.Rules;
  end
  else if TRuleEngine.GroupOff(ARuleId, ASettings) then
  begin
    Result.Origin := TFindingRuleOrigin.Group;
    Result.Detail := TRuleCatalog.GroupKey(mEntry.Group);
  end
  else if not ASettings.Metrics and StartsText('metric-', ARuleId) then
  begin
    Result.Origin := TFindingRuleOrigin.Metrics;
  end
  else
  begin
    Result.Origin := TFindingRuleOrigin.Profile;
    Result.Detail := ASettings.Profile;
    if Result.Detail = '' then
    begin
      Result.Detail := 'standard';
    end;
  end;
  Result.ProjectOptions := TRuleEngine.RuleOptions(ARuleId, ASettings);
end;

function TRuleDocsProvider.RuleOn(const ARuleId: string; const ASettings: TServerSettings;
  const ARelativePath: string): Boolean;
begin
  Result := TRuleEngine.RuleOn(ARuleId, ASettings, ARelativePath, TTextUris.BaseName(ARelativePath));
end;

end.
