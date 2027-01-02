/// <summary>Tests zum Abschnitt mcp von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.</summary>
unit Mcp.Internals.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zu TMcpSettings und dem angemeldeten Abschnitt "mcp".</summary>
  [TestFixture]
  TMcpSettingsTests = class
  public
    [Test]
    procedure ReadsMcpDisabledTools;
    [Test]
    procedure ReadsMcpGlobalSettings;
    /// <summary>#1357: mcp.prompts, mcp.promptLanguage und eigene Prompts aus mcp.customPrompts.</summary>
    [Test]
    procedure ReadsMcpPrompts;
    /// <summary>#2611: mcp.statistics, Vorgabe an.</summary>
    [Test]
    procedure ReadsMcpStatistics;
    /// <summary>#2895: mcp.openProjects ask (Vorgabe), always, never; anderes gemeldet.</summary>
    [Test]
    procedure ReadsMcpOpenProjects;
    /// <summary>#3335: mcp.notes, Vorgabe aus (persönliche Notizen gehen nur auf Wunsch an den Assistenten).
    /// </summary>
    [Test]
    procedure ReadsMcpNotes;
    /// <summary>#1357: Fehler in eigenen Prompts (Name, Text, include, Platzhalter) werden gemeldet.</summary>
    [Test]
    procedure ChecksMcpCustomPrompts;
    /// <summary>#1357: atlas.json mit nur mcp.customPrompts lässt das globale mcp.prompts stehen.</summary>
    [Test]
    procedure LayersMcpMembersSeparately;
    /// <summary>#2603: mcp.reportFindingsAfterEdit, Vorgabe an, je Glied geschichtet.</summary>
    [Test]
    procedure ReadsMcpReportFindingsAfterEdit;
    /// <summary>#2620: mcp.confirm, Vorgabe an, je Glied geschichtet.</summary>
    [Test]
    procedure ReadsMcpConfirm;
    /// <summary>Eine Kopie der Einstellungen behält ihre Werte, wenn das Original neue bekommt.</summary>
    [Test]
    procedure CopiesKeepTheirValues;
    /// <summary>Nennt die Datei den Abschnitt nicht, bleiben die Werte der unteren Ebene.</summary>
    [Test]
    procedure FileWithoutSectionKeepsLowerLayer;
    /// <summary>Sprache der Texte: "en" in jeder Schreibweise englisch, sonst deutsch.</summary>
    [Test]
    procedure TextLanguageFollowsPromptLanguage;
    [Test]
    procedure PromptWithoutTextFollowsLanguage;
  end;

implementation

uses
  Atlas.Common.Localization.Texts,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.TestSupport,
  Mcp.Internals.Settings;

/// <summary>Werte des Abschnitts mcp.</summary>
function ValuesOf(const ASettings: TServerSettings): TMcpSettings;
begin
  Result := TMcpSettings.From(ASettings);
end;

{ TMcpSettingsTests }

procedure TMcpSettingsTests.ReadsMcpDisabledTools;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual(0, Integer(Length(ValuesOf(mSettings).DisabledTools)));
  mSettings := Parse('{"mcp": {"disabledTools": ["rename_symbol", 3], "x": 1}}', mIssues);
  Assert.AreEqual(1, Integer(Length(ValuesOf(mSettings).DisabledTools)));
  Assert.AreEqual('rename_symbol', ValuesOf(mSettings).DisabledTools[0]);
  Assert.AreEqual(2, Integer(Length(mIssues)), 'Zahl in der Liste und unbekannter Schlüssel');
  mSettings := TConfigurationParser.ParseLayered('{"mcp": {"disabledTools": ["a"]}}',
    '{"mcp": {"disabledTools": ["b"]}}', mIssues);
  Assert.AreEqual('b', ValuesOf(mSettings).DisabledTools[0], 'Datei vor Editor');
end;

procedure TMcpSettingsTests.ReadsMcpGlobalSettings;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(ValuesOf(mSettings).GlobalSettings, 'Vorgabe: globale Datei lesen');
  mSettings := Parse('{"mcp": {"globalSettings": false}}', mIssues);
  Assert.IsFalse(ValuesOf(mSettings).GlobalSettings);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  mSettings := Parse('{"mcp": {"globalSettings": "nein"}}', mIssues);
  Assert.IsTrue(ValuesOf(mSettings).GlobalSettings, 'Ungültiger Wert lässt die Vorgabe');
  Assert.AreEqual(1, Integer(Length(mIssues)));
  mSettings := TConfigurationParser.ParseLayered('{"mcp": {"globalSettings": true}}',
    '{"mcp": {"globalSettings": false}}', mIssues);
  Assert.IsFalse(ValuesOf(mSettings).GlobalSettings, 'Datei vor Editor');
end;

procedure TMcpSettingsTests.ReadsMcpPrompts;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(ValuesOf(mSettings).Prompts, 'Vorgabe: Prompts an');
  Assert.AreEqual('de', ValuesOf(mSettings).PromptLanguage);
  Assert.AreEqual(0, Integer(Length(ValuesOf(mSettings).CustomPrompts)));
  mSettings := Parse('{"mcp": {"prompts": false, "promptLanguage": "en", "customPrompts": [' +
    '{"name": "check_unit", "description": "Unit prüfen", "arguments": [{"name": "unit", "description": "Unit", ' +
    '"required": true}, {"name": "focus"}], "text": "Prüfe {unit} mit Blick auf {focus}.", ' +
    '"include": ["diagnostics", "metrics"]}]}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(ValuesOf(mSettings).Prompts);
  Assert.AreEqual('en', ValuesOf(mSettings).PromptLanguage);
  Assert.AreEqual(1, Integer(Length(ValuesOf(mSettings).CustomPrompts)));
  Assert.AreEqual('check_unit', ValuesOf(mSettings).CustomPrompts[0].Name);
  Assert.AreEqual('Unit prüfen', ValuesOf(mSettings).CustomPrompts[0].Description);
  Assert.AreEqual(2, Integer(Length(ValuesOf(mSettings).CustomPrompts[0].Arguments)));
  Assert.IsTrue(ValuesOf(mSettings).CustomPrompts[0].Arguments[0].Required);
  Assert.IsFalse(ValuesOf(mSettings).CustomPrompts[0].Arguments[1].Required, 'Vorgabe: kein Pflichtargument');
  Assert.AreEqual('Prüfe {unit} mit Blick auf {focus}.', ValuesOf(mSettings).CustomPrompts[0].Text);
  Assert.AreEqual(2, Integer(Length(ValuesOf(mSettings).CustomPrompts[0].Include)));
  Assert.AreEqual('metrics', ValuesOf(mSettings).CustomPrompts[0].Include[1]);
end;

procedure TMcpSettingsTests.ReadsMcpStatistics;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(ValuesOf(mSettings).Statistics, 'Vorgabe: zählen');
  mSettings := Parse('{"mcp": {"statistics": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(ValuesOf(mSettings).Statistics);
  mSettings := Parse('{"mcp": {"statistics": "nein"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'kein Wahrheitswert');
  Assert.IsTrue(ValuesOf(mSettings).Statistics, 'Ungültiger Wert lässt die Vorgabe');
  mIssues := nil;
end;

procedure TMcpSettingsTests.ReadsMcpOpenProjects;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual('ask', ValuesOf(mSettings).OpenProjects);
  mSettings := Parse('{"mcp": {"openProjects": "always"}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('always', ValuesOf(mSettings).OpenProjects);
  mSettings := Parse('{"mcp": {"openProjects": "never"}}', mIssues);
  Assert.AreEqual('never', ValuesOf(mSettings).OpenProjects);
  mSettings := Parse('{"mcp": {"openProjects": "sometimes"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'nur ask, always oder never');
  Assert.AreEqual('ask', ValuesOf(mSettings).OpenProjects, 'ungültiger Wert lässt die Vorgabe');
end;

procedure TMcpSettingsTests.ReadsMcpNotes;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.IsFalse(ValuesOf(mSettings).Notes);
  mSettings := Parse('{"mcp": {"notes": true}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsTrue(ValuesOf(mSettings).Notes);
end;

procedure TMcpSettingsTests.ChecksMcpCustomPrompts;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"mcp": {"promptLanguage": "fr"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'nur de oder en');
  Assert.AreEqual('de', ValuesOf(mSettings).PromptLanguage, 'ungültige Sprache lässt die Vorgabe');
  Parse('{"mcp": {"customPrompts": {"name": "a"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'keine Liste');
  // Ohne Text, Name mit Leerzeichen, unbekannter Inhalt, doppelter Name.
  mSettings := Parse('{"mcp": {"customPrompts": [{"name": "ohne_text"}, {"name": "mit leer", "text": "x"}, ' +
    '{"name": "a", "text": "x", "include": ["metrics", "wetter"]}, {"name": "A", "text": "y"}]}}', mIssues);
  Assert.AreEqual(4, Integer(Length(mIssues)), 'ohne Text, ungültiger Name, unbekannter Inhalt, doppelter Name');
  Assert.AreEqual(1, Integer(Length(ValuesOf(mSettings).CustomPrompts)), 'nur der gültige Prompt a');
  Assert.AreEqual(1, Integer(Length(ValuesOf(mSettings).CustomPrompts[0].Include)), 'unbekannter Inhalt fällt weg');
  // Platzhalter ohne Argument: nur eine Warnung, der Prompt gilt.
  mSettings := Parse('{"mcp": {"customPrompts": [{"name": "b", "text": "Prüfe {unit}."}]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsFalse(mIssues[0].IsError, 'Platzhalter ohne Argument ist eine Warnung');
  Assert.AreEqual(1, Integer(Length(ValuesOf(mSettings).CustomPrompts)));
end;

procedure TMcpSettingsTests.LayersMcpMembersSeparately;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := TConfigurationParser.ParseLayered('{"mcp": {"prompts": false, "disabledTools": ["a"]}}',
    '{"mcp": {"customPrompts": [{"name": "c", "text": "x"}]}}', mIssues);
  Assert.IsFalse(ValuesOf(mSettings).Prompts, 'mcp.prompts aus der globalen Ebene bleibt');
  Assert.AreEqual(1, Integer(Length(ValuesOf(mSettings).DisabledTools)),
    'mcp.disabledTools aus der globalen Ebene bleibt');
  Assert.AreEqual(1, Integer(Length(ValuesOf(mSettings).CustomPrompts)), 'mcp.customPrompts aus der Datei');
  mSettings := TConfigurationParser.ParseLayered('{"mcp": {"promptLanguage": "en"}}',
    '{"mcp": {"promptLanguage": "de"}}', mIssues);
  Assert.AreEqual('de', ValuesOf(mSettings).PromptLanguage, 'Datei vor Editor');
end;

procedure TMcpSettingsTests.ReadsMcpReportFindingsAfterEdit;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(ValuesOf(mSettings).ReportFindingsAfterEdit, 'Vorgabe an');
  mSettings := Parse('{"mcp": {"reportFindingsAfterEdit": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(ValuesOf(mSettings).ReportFindingsAfterEdit);
  mSettings := TConfigurationParser.ParseLayered('{"mcp": {"reportFindingsAfterEdit": false}}',
    '{"mcp": {"customPrompts": []}}', mIssues);
  Assert.IsFalse(ValuesOf(mSettings).ReportFindingsAfterEdit, 'globale Ebene bleibt');
end;

procedure TMcpSettingsTests.ReadsMcpConfirm;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(ValuesOf(mSettings).Confirm, 'Vorgabe an');
  mSettings := Parse('{"mcp": {"confirm": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(ValuesOf(mSettings).Confirm);
  mSettings := TConfigurationParser.ParseLayered('{"mcp": {"confirm": false}}', '{"mcp": {"prompts": true}}',
    mIssues);
  Assert.IsFalse(ValuesOf(mSettings).Confirm, 'globale Ebene bleibt');
end;

procedure TMcpSettingsTests.CopiesKeepTheirValues;
var
  mSettings, mCopy: TServerSettings;
  mMcp: TMcpSettings;
begin
  mSettings := TServerSettings.Default;
  mMcp := TMcpSettings.Defaults;
  mMcp.OpenProjects := 'always';
  mMcp.StoreIn(mSettings);
  mCopy := mSettings;
  mMcp.OpenProjects := 'never';
  mMcp.StoreIn(mSettings);
  Assert.AreEqual('never', ValuesOf(mSettings).OpenProjects);
  Assert.AreEqual('always', ValuesOf(mCopy).OpenProjects);
  Assert.AreEqual(1, Integer(Length(mSettings.Parts)), 'ersetzt, nicht angehängt');
end;

procedure TMcpSettingsTests.FileWithoutSectionKeepsLowerLayer;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := TConfigurationParser.ParseLayered('{"mcp": {"confirm": false}}', '{"exclude": ["Alt/**"]}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(ValuesOf(mSettings).Confirm);
  mSettings := TConfigurationParser.ParseLayered('{"exclude": ["Alt/**"]}', '{"mcp": {"confirm": false}}', mIssues);
  Assert.IsFalse(ValuesOf(mSettings).Confirm, 'nur die Datei nennt den Abschnitt');
  Assert.IsTrue(ValuesOf(mSettings).Prompts, 'übrige Glieder: Vorgabe');
end;

procedure TMcpSettingsTests.TextLanguageFollowsPromptLanguage;
var
  mMcp: TMcpSettings;
begin
  mMcp := TMcpSettings.Defaults;
  Assert.IsTrue(mMcp.TextLanguage = TTextLanguage.German);
  mMcp.PromptLanguage := 'EN';
  Assert.IsTrue(mMcp.TextLanguage = TTextLanguage.English);
end;

procedure TMcpSettingsTests.PromptWithoutTextFollowsLanguage;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  TAtlasLocale.Use(TTextLanguage.English);
  try
    Parse('{"mcp": {"customPrompts": [{"name": "ohne_text"}]}}', mIssues);
  finally
    TAtlasLocale.Use(TTextLanguage.German);
  end;
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, 'Prompt without "text"');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpSettingsTests);

end.
