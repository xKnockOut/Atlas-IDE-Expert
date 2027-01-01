unit Rules.Providers.Settings.Tests;

// Tests für die Einstellungen der Prüfregeln, die andere Funktionen des Servers lesen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleSettingsProviderTests = class
  public
    /// <summary>Optionen aus atlas.json: Kopfvorlage, keep, formatMethods.</summary>
    [Test]
    procedure OptionsOfSingleRules;
    /// <summary>Ohne Einstellungen die Vorgaben.</summary>
    [Test]
    procedure DefaultsWithoutSettings;
    /// <summary>Schalter der Regeln in der IDE.</summary>
    [Test]
    procedure LiveChecksFollowTheSwitch;
    /// <summary>Neue Namen folgen der Regel nur, wenn sie läuft; NamingPrefixes immer.</summary>
    [Test]
    procedure NewNamesOnlyWithRunningRule;
    /// <summary>Eigenschaftsregeln für Formulare.</summary>
    [Test]
    procedure DfmPropertyRulesFromSettings;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Tests.RuleAssert,
  Rules.Contract,
  Rules.Contract.Settings,
  Rules.Providers.Settings;

{ TRuleSettingsProviderTests }

procedure TRuleSettingsProviderTests.OptionsOfSingleRules;
var
  mRules: IRuleSettings;
  mSettings: TServerSettings;
begin
  mRules := TRuleSettings.Create;
  mSettings := TRuleAssert.Settings('{"usesKeep": ["Alpha"], "rules": {' +
    '"file-header": {"severity": "warning", "template": "// Kopf"},' +
    '"unused-uses": {"severity": "hint", "keep": ["Beta"]},' +
    '"format-args": {"severity": "error", "formatMethods": ["LogFmt"]}}}');
  Assert.AreEqual('// Kopf', mRules.HeaderTemplate(mSettings));
  Assert.AreEqual('Alpha|Beta', string.Join('|', mRules.UsesKeep(mSettings)));
  Assert.AreEqual('LogFmt', string.Join('|', mRules.FormatMethods(mSettings)));
end;

procedure TRuleSettingsProviderTests.DefaultsWithoutSettings;
var
  mRules: IRuleSettings;
begin
  mRules := TRuleSettings.Create;
  Assert.AreEqual('', mRules.HeaderTemplate(TServerSettings.Default));
  Assert.AreEqual(0, Integer(Length(mRules.UsesKeep(TServerSettings.Default))));
  Assert.AreEqual(0, Integer(Length(mRules.FormatMethods(TServerSettings.Default))));
  Assert.AreEqual(0, Integer(Length(mRules.DfmPropertyRules(TServerSettings.Default))));
  Assert.AreEqual(0, Integer(Length(mRules.DfmPropertyIssues(nil, nil, nil))));
end;

procedure TRuleSettingsProviderTests.LiveChecksFollowTheSwitch;
var
  mRules: IRuleSettings;
begin
  mRules := TRuleSettings.Create;
  Assert.IsTrue(mRules.LiveChecksEnabled(TServerSettings.Default));
  Assert.IsFalse(mRules.LiveChecksEnabled(TRuleAssert.Settings('{"ruleChecks": {"enabled": false}}')));
end;

procedure TRuleSettingsProviderTests.NewNamesOnlyWithRunningRule;
var
  mRules: IRuleSettings;
  mContext: TRuleContext;
  mOn, mOff: TServerSettings;
begin
  mRules := TRuleSettings.Create;
  mContext := Default(TRuleContext);
  mContext.UnitName := 'U';
  mContext.RelativePath := 'U.pas';
  mOn := TRuleAssert.Settings('{"rules": {"naming-prefix": {"severity": "warning", "local": "m"}}}');
  mOff := TRuleAssert.Settings('{"rules": {"naming-prefix": {"severity": "off", "local": "m"}}}');
  Assert.AreEqual('m', mRules.NewNames(mOn, mContext).LocalPrefix);
  Assert.AreEqual('', mRules.NewNames(mOff, mContext).LocalPrefix, 'Regel aus');
  Assert.AreEqual('m', mRules.NamingPrefixes(mOff, mContext).LocalPrefix, 'auch ohne Lauf');
end;

procedure TRuleSettingsProviderTests.DfmPropertyRulesFromSettings;
var
  mRules: IRuleSettings;
begin
  mRules := TRuleSettings.Create;
  Assert.AreEqual(1, Integer(Length(mRules.DfmPropertyRules(TRuleAssert.Settings(
    '{"dfmPropertyRules": [{"class": "TButton", "property": "ParentFont", "value": "True"}]}')))));
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleSettingsProviderTests);

end.
