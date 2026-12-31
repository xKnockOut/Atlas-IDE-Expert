unit Atlas.Common.Configuration.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConfigurationParserTests = class
  public
    [Test]
    procedure MergesLayersPerKey;
    [Test]
    procedure ReadsAllSettings;
    [Test]
    procedure EmptyObjectGivesDefaults;
    /// <summary>language "" folgt dem Client (#1458).</summary>
    [Test]
    procedure EmptyLanguageFollowsClient;
    [Test]
    procedure AllowsCommentsAndTrailingCommas;
    [Test]
    procedure ReportsSyntaxErrorWithPosition;
    [Test]
    procedure ReportsWrongTypesAndKeepsValidSettings;
    [Test]
    procedure WarnsAboutUnknownKeys;
    [Test]
    procedure ReadsRuleObjectsWithOptions;
    [Test]
    procedure MetricsSwitchesOffMetricRules;
    [Test]
    procedure ChecksMetricLimitOption;
    /// <summary>#3922: minTokens von duplicate-routine-body ist eine Zahl ab 1.</summary>
    [Test]
    procedure ChecksMinTokensOption;
    [Test]
    procedure ChecksFactoriesOption;
    [Test]
    procedure ChecksCategoriesOption;
    [Test]
    procedure ChecksUnitWithoutTestOptions;
    [Test]
    procedure ChecksTodoKeywordsOption;
    [Test]
    procedure ChecksForbiddenSymbolsOption;
    /// <summary>#145: Jede Option des Regelkatalogs prüft der Parser auf ihren Typ, und ihre Vorgabe besteht.</summary>
    [Test]
    procedure ChecksEveryCatalogOption;
    [Test]
    procedure MergesRulesByMeaningOfTheirIds;
    [Test]
    procedure RuleOptionsSurviveCommentsAndTrailingCommas;
  end;

  [TestFixture]
  TServerSettingsTests = class
  public
    [Test]
    procedure RuleSeverityFallsBackToDefault;
    [Test]
    procedure MatchesGlobPatterns;
    [Test]
    procedure ExcludesFolders;
    [Test]
    procedure RecognizesConfigurationFileNames;
    [Test]
    procedure PrefersNewFileOverLegacy;
    [Test]
    procedure ReadsDelphiProductNumbers;
    [Test]
    procedure ReadsMinDelphiVersion;
    [Test]
    procedure ReadsSortUses;
    /// <summary>#1352: Untergrenze der Sammelkorrektur.</summary>
    [Test]
    procedure ReadsFixMinConfidence;
    [Test]
    procedure RuleOptionsById;
    [Test]
    procedure DefaultIsFullyInitialised;
  end;

implementation

uses
  Rules.Contract,
  Rules.Internals.Engine,
  Rules.Internals.Catalog,
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Configuration.Exclusions,
  Atlas.Text.Glob,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Files,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.DelphiVersions.BdsVersions,
  Atlas.Common.Severity.Contract;

{ TConfigurationParserTests }

procedure TConfigurationParserTests.MergesLayersPerKey;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // #227: globale Datei unter den Editor-Einstellungen; Objekte je Schlüssel, Listen ersetzt.
  Assert.AreEqual('', TConfigurationParser.MergeText('', ''));
  Assert.AreEqual('{"a": 1}', TConfigurationParser.MergeText('', '{"a": 1}'));
  Assert.AreEqual('{"a": 1}', TConfigurationParser.MergeText('{"a": 1}', '  '));
  Assert.AreEqual('{"a": 1}', TConfigurationParser.MergeText('{"a": 1', '{"a": 1}'));
  Assert.AreEqual('{"b": 2, "a": 3}', TConfigurationParser.MergeText('{"a": 1, "b": 2}', '{"a": 3}'));
  Assert.AreEqual('{"x": ["c"], "r": {"q": "error", "p": "off"}}', TConfigurationParser.MergeText(
    '// global'#10'{"x": ["a", "b"], "r": {"p": "warning", "q": "error"}}', '{"x": ["c"], "r": {"p": "off"}}'));
  Assert.AreEqual('{"k\"y": 1}', TConfigurationParser.MergeText('{"k\"y": 1}', '{}'));
  TConfigurationParser.Parse(TConfigurationParser.MergeText('{"format": {"indentSize": 4, ' +
    '"useTabs": true}}', '{"format": {"indentSize": 3}}'), mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
end;
procedure TConfigurationParserTests.ReadsAllSettings;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse(
    '{'#13#10 +
    '  "$schema": "./schema.json",'#13#10 +
    '  "delphiVersion": "37.0",'#13#10 +
    '  "language": "en",'#13#10 +
    '  "project": "App.dproj", "config": "Release", "platform": "Win64",'#13#10 +
    '  "rules": { "unused-variable": "warning", "with-statement": "off" },'#13#10 +
    '  "exclude": ["ThirdParty/**"],'#13#10 +
    '  "format": { "indentSize": 4 }'#13#10 +
    '}', mIssues);
  Assert.AreEqual<NativeInt>(0, Length(mIssues));
  Assert.AreEqual('37.0', mSettings.DelphiVersion);
  Assert.AreEqual('en', mSettings.Language);
  Assert.AreEqual('App.dproj', mSettings.Project);
  Assert.AreEqual('Release', mSettings.Config);
  Assert.AreEqual('Win64', mSettings.Platform);
  Assert.AreEqual<NativeInt>(2, Length(mSettings.Rules));
  Assert.AreEqual<TRuleSeverity>(TRuleSeverity.Warning, mSettings.RuleSeverity('UNUSED-VARIABLE', TRuleSeverity.Hint));
  Assert.AreEqual<TRuleSeverity>(TRuleSeverity.Off, mSettings.RuleSeverity('with-statement', TRuleSeverity.Hint));
  Assert.AreEqual('ThirdParty/**', mSettings.Exclude[0]);
  Assert.AreEqual('{ "indentSize": 4 }', mSettings.Format);
  Assert.AreEqual(4, mSettings.Formatting.IndentSize);
end;
procedure TConfigurationParserTests.EmptyObjectGivesDefaults;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual<NativeInt>(0, Length(mIssues));
  Assert.AreEqual('', mSettings.Language);
  Assert.AreEqual('', mSettings.DelphiVersion);
end;
procedure TConfigurationParserTests.EmptyLanguageFollowsClient;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"language": ""}', mIssues);
  Assert.AreEqual<NativeInt>(0, Length(mIssues));
  Assert.AreEqual('', mSettings.Language);
  mSettings := Parse('{"language": "en"}', mIssues);
  Assert.AreEqual('en', mSettings.Language);
end;
procedure TConfigurationParserTests.AllowsCommentsAndTrailingCommas;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{ // Zeilenkommentar'#10'  /* Block */ "platform": "Win32", }', mIssues);
  Assert.AreEqual<NativeInt>(0, Length(mIssues));
  Assert.AreEqual('Win32', mSettings.Platform);
end;
procedure TConfigurationParserTests.ReportsSyntaxErrorWithPosition;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Zeile 1: Komma fehlt vor "language".
  mSettings := Parse('{'#13#10'  "platform": "Win64"'#13#10'  "language": "en"'#13#10'}', mIssues);
  Assert.AreEqual<NativeInt>(1, Length(mIssues));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.AreEqual(2, mIssues[0].Range.StartPos.Line);
  Assert.AreEqual(2, mIssues[0].Range.StartPos.Character);
  // Bei Syntaxfehlern gelten die Vorgaben.
  Assert.AreEqual('', mSettings.Platform);
end;
procedure TConfigurationParserTests.ReportsWrongTypesAndKeepsValidSettings;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"language": "fr", "platform": 64, "config": "Debug", "rules": {"a": "laut"}}', mIssues);
  Assert.AreEqual<NativeInt>(3, Length(mIssues));
  Assert.AreEqual('', mSettings.Language);
  Assert.AreEqual('', mSettings.Platform);
  Assert.AreEqual('Debug', mSettings.Config);
  Assert.AreEqual<NativeInt>(0, Length(mSettings.Rules));
  // "fr" steht in Spalte 13 bis 17.
  Assert.AreEqual(13, mIssues[0].Range.StartPos.Character);
  Assert.AreEqual(17, mIssues[0].Range.EndPos.Character);
end;
procedure TConfigurationParserTests.WarnsAboutUnknownKeys;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Parse('{'#10'  "plattform": "Win64"'#10'}', mIssues);
  Assert.AreEqual<NativeInt>(1, Length(mIssues));
  Assert.IsFalse(mIssues[0].IsError);
  Assert.AreEqual(1, mIssues[0].Range.StartPos.Line);
  Assert.AreEqual(2, mIssues[0].Range.StartPos.Character);
  Assert.AreEqual(13, mIssues[0].Range.EndPos.Character);
end;
procedure TConfigurationParserTests.ReadsRuleObjectsWithOptions;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"rules": {"max-length": {"severity": "info", "limit": 120}}}', mIssues);
  Assert.AreEqual<NativeInt>(0, Length(mIssues));
  Assert.AreEqual<TRuleSeverity>(TRuleSeverity.Information, mSettings.Rules[0].Severity);
  Assert.AreEqual('{"severity": "info", "limit": 120}', mSettings.Rules[0].Options);
end;
procedure TConfigurationParserTests.MetricsSwitchesOffMetricRules;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
  mLength_, mOther: TRuleDescriptor;
begin
  mLength_ := TRuleDescriptor.Create('metric-method-length', TRuleSeverity.Warning, 'Länge');
  mOther := TRuleDescriptor.Create('empty-except', TRuleSeverity.Warning, 'Leer');
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(mSettings.Metrics, 'Kennzahlen standardmäßig an');
  Assert.AreNotEqual(Ord(TRuleSeverity.Off), Ord(TRuleEngine.EffectiveSeverity(mLength_, mSettings, '')));
  mSettings := Parse('{"metrics": false}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(mSettings.Metrics);
  Assert.AreEqual(Ord(TRuleSeverity.Off), Ord(TRuleEngine.EffectiveSeverity(mLength_, mSettings, '')));
  Assert.AreNotEqual(Ord(TRuleSeverity.Off), Ord(TRuleEngine.EffectiveSeverity(mOther, mSettings, '')),
    'andere Regeln bleiben');
  // Das Projekt setzt die Regel ausdrücklich: sie gilt trotz des globalen Schalters.
  mSettings := Parse('{"metrics": false, "rules": {"metric-method-length": "error"}}', mIssues);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(TRuleEngine.EffectiveSeverity(mLength_, mSettings, '')));
  Parse('{"metrics": 1}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;
/// <summary>Prüft Listen- und Schalteroptionen weiterer Regeln (Registrierung, TearDown, reine Funktionen,
/// Format, Casts, Schleifen).</summary>
procedure ChecksListAndSwitchOptions;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // registrationCalls von dunitx-fixture-not-registered (#1882).
  Parse('{"rules": {"dunitx-fixture-not-registered": {"registrationCalls": ["RegistriereAlle"]}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"rules": {"dunitx-fixture-not-registered": {"registrationCalls": "RegistriereAlle"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"registrationCalls"');
  // managedFields von dunitx-setup-not-torn-down (#1781).
  Parse('{"rules": {"dunitx-setup-not-torn-down": {"managedFields": false}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"rules": {"dunitx-setup-not-torn-down": {"managedFields": "nein"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"managedFields"');
  // pureFunctions von ignored-result (#624).
  Parse('{"rules": {"ignored-result": {"pureFunctions": ["Bereinigt", "TText.Clean"]}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"rules": {"ignored-result": {"pureFunctions": "Bereinigt"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"pureFunctions"');
  // formatMethods von format-args (#56).
  Parse('{"rules": {"format-args": {"formatMethods": ["TLogger.LogFmt", "Protokoll"]}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"rules": {"format-args": {"formatMethods": "Protokoll"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"formatMethods"');
  // checkFree von redundant-cast (#1139).
  Parse('{"rules": {"redundant-cast": {"checkFree": false}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"rules": {"redundant-cast": {"checkFree": "nein"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"checkFree"');
  // allowFirstElement von loop-runs-at-most-once (#1131).
  Parse('{"rules": {"loop-runs-at-most-once": {"allowFirstElement": true}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"rules": {"loop-runs-at-most-once": {"allowFirstElement": "ja"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"allowFirstElement"');
end;

procedure TConfigurationParserTests.ChecksMinTokensOption;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Parse('{"rules": {"duplicate-routine-body": {"minTokens": 80}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"rules": {"duplicate-routine-body": {"minTokens": 0}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"minTokens"');
end;

procedure TConfigurationParserTests.ChecksMetricLimitOption;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"rules": {"metric-cyclomatic-complexity": {"severity": "warning", "max": 10}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('{"severity": "warning", "max": 10}', mSettings.Rules[0].Options);
  Parse('{"rules": {"metric-method-length": {"max": 0}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"max"');
  Parse('{"rules": {"metric-method-length": {"max": "80"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Parse('{"rules": {"metric-method-length": {"max": 2.5}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // minLines von commented-out-code (#942).
  Parse('{"rules": {"commented-out-code": {"minLines": 5}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"rules": {"commented-out-code": {"minLines": 0}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"minLines"');
  // minRecordSize und ignoreOverrides von managed-param-without-const (#975).
  Parse('{"rules": {"managed-param-without-const": {"minRecordSize": 32, "ignoreOverrides": false}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"rules": {"managed-param-without-const": {"minRecordSize": 0}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"minRecordSize"');
  Parse('{"rules": {"managed-param-without-const": {"ignoreOverrides": "nein"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"ignoreOverrides"');
  // requirePublic und checkReturns von xmldoc-mismatch (#979).
  Parse('{"rules": {"xmldoc-mismatch": {"requirePublic": true, "checkReturns": false}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"rules": {"xmldoc-mismatch": {"checkReturns": "nein"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"checkReturns"');
  // allowTypes von unrelated-class-cast (#1129).
  Parse('{"rules": {"unrelated-class-cast": {"allowTypes": ["TEdit=TButton", "THackControl"]}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"rules": {"unrelated-class-cast": {"allowTypes": "TEdit"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"allowTypes"');
  ChecksListAndSwitchOptions;
end;
procedure TConfigurationParserTests.ChecksCategoriesOption;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // categories von dunitx-category-required (#2747).
  Parse('{"rules": {"dunitx-category-required": {"categories": [{"units": "A.*", "category": "A"}]}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"rules": {"dunitx-category-required": {"categories": [{"units": "A.*"}]}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"categories"');
  Parse('{"rules": {"dunitx-category-required": {"categories": "A"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;
procedure TConfigurationParserTests.ChecksUnitWithoutTestOptions;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // sources, tests, testProject und exceptions von unit-without-test (#2748).
  Parse('{"rules": {"unit-without-test": {"sources": ["Src/**"], "tests": ["Tests/**"], "testProject": ["Tests/T.dpr"], ' +
    '"exceptions": [{"unit": "Shell.Monitor", "reason": "Einstieg"}]}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"rules": {"unit-without-test": {"exceptions": [{"unit": "Shell.Monitor"}]}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"exceptions"');
  Parse('{"rules": {"unit-without-test": {"tests": "Tests/**"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Parse('{"rules": {"unit-without-test": {"testProject": "Tests/T.dpr"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TConfigurationParserTests.ChecksFactoriesOption;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // factories von created-result-not-freed (#1876).
  Parse('{"rules": {"created-result-not-freed": {"factories": ["NeueListe", "TBau.Neu"]}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"rules": {"created-result-not-freed": {"factories": "NeueListe"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"factories"');
end;

procedure TConfigurationParserTests.ChecksTodoKeywordsOption;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"rules": {"todo-comment": {"severity": "hint", "keywords": ["TODO", "hack"]}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('{"severity": "hint", "keywords": ["TODO", "hack"]}', mSettings.Rules[0].Options);
  Parse('{"rules": {"todo-comment": {"keywords": "TODO"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"keywords"');
  // DONE ist die Marke der erledigten Einträge; Zeichen außer Buchstaben passen nicht zum ersten Wort.
  Parse('{"rules": {"todo-comment": {"keywords": ["DONE", "TO-DO", "", 1, "XXX"]}}}', mIssues);
  Assert.AreEqual(4, Integer(Length(mIssues)));
end;
procedure TConfigurationParserTests.ChecksForbiddenSymbolsOption;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // symbols von forbidden-symbol (#1133).
  Parse('{"rules": {"forbidden-symbol": {"symbols": [{"name": "System.Write*", "kind": "routine", ' +
    '"message": "Nur über ILogger", "replacement": "Log", "severity": "error", "units": ["App.*", "!App.Cli"], ' +
    '"firstArgument": ["nil"], "allowFirstArgument": ["ErrOutput"]}, {"name": "Vcl.Forms.TApplication.' +
    'ProcessMessages"}]}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"rules": {"forbidden-symbol": {"symbols": {"name": "X"}}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"symbols"');
  Parse('{"rules": {"forbidden-symbol": {"symbols": [{"kind": "type"}, "X", {"name": ""}]}}}', mIssues);
  Assert.AreEqual(3, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, 'ohne "name"');
  Assert.Contains(mIssues[1].Message, 'ein Objekt');
  Assert.Contains(mIssues[2].Message, '"name"');
  Parse('{"rules": {"forbidden-symbol": {"symbols": [{"name": "X", "kind": "methode", "severity": "laut", ' +
    '"units": "App", "message": 1, "farbe": "rot"}]}}}', mIssues);
  Assert.AreEqual(5, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"kind"');
  Assert.Contains(mIssues[1].Message, 'Schweregrad');
  Assert.Contains(mIssues[2].Message, '"units"');
  Assert.Contains(mIssues[3].Message, '"message"');
  Assert.Contains(mIssues[4].Message, '"farbe"');
end;
/// <summary>Ein Wert, der nicht zur Art AKind einer Katalogoption passt; '' bei "json" (eigene Prüfungen).</summary>
function WrongOptionValue(const AKind: string): string;
begin
  Result := '';
  if AKind = 'string' then
  begin
    Result := '1';
  end
  else if AKind <> 'json' then
  begin
    Result := '"falsch"';
  end;
end;

procedure TConfigurationParserTests.ChecksEveryCatalogOption;
var
  mEntry: TRuleCatalogEntry;
  mOption: TRuleOption;
  mWrong, mWhere: string;
  mIssues: TArray<TConfigurationIssue>;
begin
  for mEntry in TRuleCatalog.Shared.Entries do
  begin
    for mOption in mEntry.Options do
    begin
      mWhere := mEntry.Id + '.' + mOption.Name;
      if mOption.DefaultJson <> '' then
      begin
        Parse(Format('{"rules": {"%s": {"%s": %s}}}', [mEntry.Id, mOption.Name, mOption.DefaultJson]), mIssues);
        Assert.AreEqual(0, Integer(Length(mIssues)), mWhere);
      end;
      mWrong := WrongOptionValue(mOption.Kind);
      if mWrong <> '' then
      begin
        Parse(Format('{"rules": {"%s": {"%s": %s}}}', [mEntry.Id, mOption.Name, mWrong]), mIssues);
        Assert.AreEqual(1, Integer(Length(mIssues)), mWhere);
      end;
    end;
  end;
  mIssues := nil;
end;

{ TServerSettingsTests }

procedure TServerSettingsTests.RuleSeverityFallsBackToDefault;
var
  mSettings: TServerSettings;
begin
  mSettings := TServerSettings.Default;
  Assert.AreEqual<TRuleSeverity>(TRuleSeverity.Error, mSettings.RuleSeverity('x', TRuleSeverity.Error));
end;
procedure TServerSettingsTests.MatchesGlobPatterns;
begin
  Assert.IsTrue(TTextGlob.Matches('ThirdParty/**', 'ThirdParty\Lib\A.pas'));
  Assert.IsTrue(TTextGlob.Matches('**/*.inc', 'Source\Deep\X.INC'));
  Assert.IsTrue(TTextGlob.Matches('**/*.inc', 'X.inc'));
  Assert.IsTrue(TTextGlob.Matches('Gen/*.pas', 'Gen/A.pas'));
  Assert.IsFalse(TTextGlob.Matches('Gen/*.pas', 'Gen/Sub/A.pas'));
  Assert.IsTrue(TTextGlob.Matches('Unit?.pas', 'Unit1.pas'));
  Assert.IsFalse(TTextGlob.Matches('Unit?.pas', 'Unit12.pas'));
end;
procedure TServerSettingsTests.ExcludesFolders;
var
  mSettings: TServerSettings;
begin
  mSettings := TServerSettings.Default;
  mSettings.Exclude := ['Vendor', 'Tools/'];
  Assert.IsTrue(TExclusions.Contains(mSettings.Exclude, 'Vendor\A.pas'));
  Assert.IsTrue(TExclusions.Contains(mSettings.Exclude, './Tools/B.pas'));
  Assert.IsFalse(TExclusions.Contains(mSettings.Exclude, 'Source\Vendor.pas'));
end;
procedure TServerSettingsTests.RecognizesConfigurationFileNames;
begin
  Assert.IsTrue(IsConfigurationFileName('atlas.json'));
  Assert.IsTrue(IsConfigurationFileName('Atlas.JSON'));
  Assert.IsTrue(IsConfigurationFileName('delphi-lsp.json'));
  Assert.IsFalse(IsConfigurationFileName('atlas-baseline.json'));
end;
procedure TServerSettingsTests.PrefersNewFileOverLegacy;
var
  mDir: string;
begin
  mDir := TPath.Combine(TPath.GetTempPath, 'Atlas.Tests.' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(mDir);
  try
    // Ohne Datei: der neue Name, damit dort angelegt wird.
    Assert.AreEqual(TPath.Combine(mDir, 'atlas.json'), ExistingOrLegacyFile(mDir, 'atlas.json', 'delphi-lsp.json'));
    TFile.WriteAllText(TPath.Combine(mDir, 'delphi-lsp.json'), '{}');
    Assert.AreEqual(TPath.Combine(mDir, 'delphi-lsp.json'), ExistingOrLegacyFile(mDir, 'atlas.json', 'delphi-lsp.json'));
    TFile.WriteAllText(TPath.Combine(mDir, 'atlas.json'), '{}');
    Assert.AreEqual(TPath.Combine(mDir, 'atlas.json'), ExistingOrLegacyFile(mDir, 'atlas.json', 'delphi-lsp.json'));
  finally
    TDirectory.Delete(mDir, True);
  end;
end;
procedure TServerSettingsTests.ReadsDelphiProductNumbers;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // "12" ist Delphi 12 (BDS 23.0), nicht BDS 12.0 (Delphi 2009).
  Assert.AreEqual('23.0', BdsVersionOf('12'));
  Assert.AreEqual('37.0', BdsVersionOf('13'));
  Assert.AreEqual('20.0', BdsVersionOf('10.3'));
  Assert.AreEqual('17.0', BdsVersionOf('10'));
  Assert.AreEqual('23.0', BdsVersionOf('23.0'));
  Assert.AreEqual('', BdsVersionOf('9'));
  Assert.AreEqual('', BdsVersionOf('neu'));
  Assert.AreEqual('23.0', Parse('{"delphiVersion": "12"}', mIssues).DelphiVersion);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('', Parse('{"delphiVersion": "7"}', mIssues).DelphiVersion);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Unbekannte BDS-Nummer (#109).
  Assert.AreEqual('', BdsVersionOf('99'));
  Assert.AreEqual('', BdsVersionOf('30.0'));
  Assert.AreEqual('', Parse('{"delphiVersion": "99"}', mIssues).DelphiVersion);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('19.0', Parse('{"delphiVersion": "10.2"}', mIssues).DelphiVersion);
  Assert.AreEqual(0, Integer(Length(mIssues)));
end;
procedure TServerSettingsTests.ReadsMinDelphiVersion;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  // #1126: älteste Version, mit der das Projekt übersetzen muss; Produktnummern wie bei delphiVersion.
  Assert.AreEqual('', Parse('{}', mIssues).MinDelphiVersion);
  Assert.AreEqual('23.0', Parse('{"minDelphiVersion": "12"}', mIssues).MinDelphiVersion);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('22.0', Parse('{"minDelphiVersion": "22.0"}', mIssues).MinDelphiVersion);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('', Parse('{"minDelphiVersion": "7"}', mIssues).MinDelphiVersion);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Die globale delphiVersion bleibt davon unberührt.
  Assert.AreEqual('', Parse('{"minDelphiVersion": "12"}', mIssues).DelphiVersion);
end;
procedure TServerSettingsTests.ReadsSortUses;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Assert.IsFalse(Parse('{}', mIssues).SortUses);
  Assert.IsTrue(Parse('{"sortUses": true}', mIssues).SortUses);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  // Nach Herkunft gegliedert (#2794) mit Darstellung der Gruppen.
  Assert.IsTrue(Parse('{"sortUses": "origin"}', mIssues).SortUsesByOrigin);
  Assert.IsFalse(Parse('{"sortUses": "namespace"}', mIssues).SortUsesByOrigin);
  Assert.AreEqual('comments', Parse('{}', mIssues).UsesGroupStyle);
  Assert.AreEqual('lines', Parse('{"usesGroupStyle": "lines"}', mIssues).UsesGroupStyle);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('comments', Parse('{"usesGroupStyle": "blocks"}', mIssues).UsesGroupStyle);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;
procedure TServerSettingsTests.ReadsFixMinConfidence;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(Parse('{}', mIssues).FixMinConfidence));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(Parse('{"fix": {"minConfidence": "medium"}}',
    mIssues).FixMinConfidence));
  Assert.AreEqual(0, Integer(Length(mIssues)));
  // Niedrige Konfidenz ist für Sammelkorrekturen nie erlaubt; die Vorgabe bleibt.
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(Parse('{"fix": {"minConfidence": "low"}}',
    mIssues).FixMinConfidence));
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Parse('{"fix": {"bulk": true}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Parse('{"fix": "high"}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TServerSettingsTests.RuleOptionsById;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := Parse('{"rules": {"metric-uses-count": {"severity": "off", "max": 12}, "todo-comment": "hint"}}',
    mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.Contains(TRuleSetting.OptionsOf(mSettings.Rules, 'METRIC-USES-COUNT'), '"max"');
  Assert.AreEqual('', TRuleSetting.OptionsOf(mSettings.Rules, 'todo-comment'));
  Assert.AreEqual('', TRuleSetting.OptionsOf(mSettings.Rules, 'unbekannt'));
end;

procedure TConfigurationParserTests.MergesRulesByMeaningOfTheirIds;
begin
  // Groß- und Kleinschreibung und frühere Kennungen meinen dieselbe Regel.
  Assert.AreEqual('{"rules": {"with-statement": "off"}}', TConfigurationParser.MergeText(
    '{"rules": {"With-Statement": "error"}}', '{"rules": {"with-statement": "off"}}'));
  Assert.AreEqual('{"rules": {"field-not-freed": {"a": 1, "b": 2}}}', TConfigurationParser.MergeText(
    '{"rules": {"owned-field-not-freed": {"a": 1}}}', '{"rules": {"field-not-freed": {"b": 2}}}'));
  Assert.AreEqual('{"profiles": {"P": {"rules": {"with-statement": "off"}}}}', TConfigurationParser.MergeText(
    '{"profiles": {"P": {"rules": {"With-Statement": "error"}}}}',
    '{"profiles": {"P": {"rules": {"with-statement": "off"}}}}'));
  // Andere Schlüssel unterscheiden die Schreibweise weiterhin.
  Assert.AreEqual('{"A": 1, "a": 2}', TConfigurationParser.MergeText('{"A": 1}', '{"a": 2}'));
end;

procedure TConfigurationParserTests.RuleOptionsSurviveCommentsAndTrailingCommas;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"rules": {"metric-routine-length": {"severity": "hint", // Grund'#10'"limit": 77,}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(77,
    TRuleOptions.Int(TRuleSetting.OptionsOf(mSettings.Rules, 'metric-routine-length'), 'limit', 5));
end;

procedure TServerSettingsTests.DefaultIsFullyInitialised;
var
  mSettings: TServerSettings;
begin
  // Das Ergebnis eines Records ist die Variable des Aufrufers: alte Werte dürfen nicht stehen bleiben.
  mSettings := TServerSettings.Default;
  mSettings.ServerStatusPort := 4711;
  mSettings.DelphiVersionRange.StartPos.Line := 12;
  mSettings := TServerSettings.Default;
  Assert.AreEqual(0, mSettings.ServerStatusPort);
  Assert.AreEqual(0, mSettings.DelphiVersionRange.StartPos.Line);
end;

initialization
  TDUnitX.RegisterTestFixture(TConfigurationParserTests);
  TDUnitX.RegisterTestFixture(TServerSettingsTests);

end.
