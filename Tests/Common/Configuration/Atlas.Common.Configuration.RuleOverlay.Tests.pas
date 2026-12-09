unit Atlas.Common.Configuration.RuleOverlay.Tests;

// Überlagerung einer Regeleinstellung (#2602): Der Eintrag einer Regel in "rules" ersetzt den bisherigen, ohne
// dass andere Regeln oder Schlüssel sich ändern; ein ungültiger Eintrag lässt die Einstellungen unberührt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleOverlayTests = class
  public
    [Test]
    procedure SeverityEntryTurnsRuleOn;
    [Test]
    procedure ObjectEntryCarriesSeverityAndOptions;
    [Test]
    procedure EntryReplacesExistingEntryOfSameRule;
    [Test]
    procedure OtherRulesAndKeysStay;
    [Test]
    procedure EmptyEntryRemovesTheRule;
    [Test]
    procedure FormerRuleIdIsMappedToCurrent;
    [Test]
    procedure InvalidEntryIsRefused;
    [Test]
    procedure UnknownSeverityIsRefused;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Configuration.RuleOverlay;

function SettingsOf(const AText: string): TServerSettings;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Result := TConfigurationParser.Parse(AText, mIssues);
  mIssues := nil;
end;

procedure TRuleOverlayTests.SeverityEntryTurnsRuleOn;
var
  mResult: TServerSettings;
  mError: string;
begin
  Assert.IsTrue(TRuleOverlay.Apply(TServerSettings.Default, 'redundant-parens', '"warning"', mResult, mError),
    mError);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mResult.RuleSeverity('redundant-parens', TRuleSeverity.Default)));
  Assert.AreEqual(1, Integer(Length(mResult.Rules)));
end;

procedure TRuleOverlayTests.ObjectEntryCarriesSeverityAndOptions;
var
  mResult: TServerSettings;
  mError: string;
begin
  Assert.IsTrue(TRuleOverlay.Apply(TServerSettings.Default, 'metric-method-length',
    '{"severity": "info", "max": 40}', mResult, mError), mError);
  Assert.AreEqual(Ord(TRuleSeverity.Information),
    Ord(mResult.RuleSeverity('metric-method-length', TRuleSeverity.Default)));
  Assert.AreEqual(40, TRuleOptions.Int(TRuleSetting.OptionsOf(mResult.Rules, 'metric-method-length'), 'max', 0));
end;

procedure TRuleOverlayTests.EntryReplacesExistingEntryOfSameRule;
var
  mSettings, mResult: TServerSettings;
  mError: string;
begin
  mSettings := SettingsOf('{"rules": {"metric-method-length": {"severity": "hint", "max": 100}}}');
  Assert.IsTrue(TRuleOverlay.Apply(mSettings, 'METRIC-method-length', '{"severity": "warning", "max": 40}',
    mResult, mError), mError);
  Assert.AreEqual(1, Integer(Length(mResult.Rules)), 'ein Eintrag je Regel');
  Assert.AreEqual(Ord(TRuleSeverity.Warning),
    Ord(mResult.RuleSeverity('metric-method-length', TRuleSeverity.Default)));
  Assert.AreEqual(40, TRuleOptions.Int(TRuleSetting.OptionsOf(mResult.Rules, 'metric-method-length'), 'max', 0));
  Assert.AreEqual(100, TRuleOptions.Int(TRuleSetting.OptionsOf(mSettings.Rules, 'metric-method-length'),
    'max', 0), 'das Original bleibt');
end;

procedure TRuleOverlayTests.OtherRulesAndKeysStay;
var
  mSettings, mResult: TServerSettings;
  mError: string;
begin
  mSettings := SettingsOf('{"profile": "strict", "exclude": ["Tests/**"], "rules": {"empty-except": "error", ' +
    '"redundant-cast": "off"}}');
  Assert.IsTrue(TRuleOverlay.Apply(mSettings, 'redundant-cast', '"hint"', mResult, mError), mError);
  Assert.AreEqual('strict', mResult.Profile);
  Assert.AreEqual(1, Integer(Length(mResult.Exclude)));
  Assert.AreEqual(2, Integer(Length(mResult.Rules)));
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mResult.RuleSeverity('empty-except', TRuleSeverity.Default)));
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mResult.RuleSeverity('redundant-cast', TRuleSeverity.Default)));
end;

procedure TRuleOverlayTests.EmptyEntryRemovesTheRule;
var
  mSettings, mResult: TServerSettings;
  mError: string;
begin
  mSettings := SettingsOf('{"rules": {"empty-except": "error", "redundant-cast": "off"}}');
  Assert.IsTrue(TRuleOverlay.Apply(mSettings, 'redundant-cast', '', mResult, mError), mError);
  Assert.AreEqual(1, Integer(Length(mResult.Rules)));
  Assert.AreEqual(Ord(TRuleSeverity.Default),
    Ord(mResult.RuleSeverity('redundant-cast', TRuleSeverity.Default)), 'wieder Vorgabe');
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mResult.RuleSeverity('empty-except', TRuleSeverity.Default)));
end;

procedure TRuleOverlayTests.FormerRuleIdIsMappedToCurrent;
var
  mResult: TServerSettings;
  mError: string;
  mCurrent: string;
begin
  mCurrent := TRuleIdAliases.Current(TRuleIdAliases.cFormerIds[0]);
  Assert.AreEqual('setter-recursion', mCurrent);
  Assert.IsTrue(TRuleOverlay.Apply(TServerSettings.Default, TRuleIdAliases.cFormerIds[0], '"warning"', mResult,
    mError), mError);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mResult.RuleSeverity(mCurrent, TRuleSeverity.Default)));
end;

procedure TRuleOverlayTests.InvalidEntryIsRefused;
var
  mSettings, mResult: TServerSettings;
  mError: string;
begin
  mSettings := SettingsOf('{"rules": {"empty-except": "error"}}');
  Assert.IsFalse(TRuleOverlay.Apply(mSettings, 'empty-except', '{"severity": ', mResult, mError), 'kein JSON');
  Assert.AreNotEqual('', mError, 'Grund genannt');
  Assert.IsFalse(TRuleOverlay.Apply(mSettings, 'empty-except', '42', mResult, mError), 'Zahl statt Text oder Objekt');
  Assert.IsFalse(TRuleOverlay.Apply(mSettings, '', '"warning"', mResult, mError), 'ohne Regel');
end;

procedure TRuleOverlayTests.UnknownSeverityIsRefused;
var
  mResult: TServerSettings;
  mError: string;
begin
  Assert.IsFalse(TRuleOverlay.Apply(TServerSettings.Default, 'empty-except', '"furchtbar"', mResult, mError));
  Assert.AreNotEqual('', mError);
end;

end.
