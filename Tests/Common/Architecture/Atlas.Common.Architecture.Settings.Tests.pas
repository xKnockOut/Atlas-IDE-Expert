/// <summary>Tests zum Abschnitt architecture von atlas.json: Leser, Meldungen, Schichtung und Ablage.</summary>
unit Atlas.Common.Architecture.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "architecture".</summary>
  [TestFixture]
  TArchitectureSettingsTests = class
  public
    /// <summary>Leser, Vorgaben und Meldungen.</summary>
    [Test]
    procedure ReadsArchitectureSettings;
    /// <summary>Vorgaben, Nachteilung (#1364), Fundamente (#1365) und Zuordnung erklären (#1368).</summary>
    [Test]
    procedure ReadsGroupingSplitAndFoundations;
    /// <summary>Farben und Namen halten (#1367), Auflösung mit Grenzen und globale Ebene.</summary>
    [Test]
    procedure ReadsGroupingResolution;
    /// <summary>Leser, Vorgaben und Meldungen.</summary>
    [Test]
    procedure ReadsArchitectureComparisonSettings;
    /// <summary>Nennt die Datei den Abschnitt nicht, bleiben die Werte der unteren Ebene; nennt sie ihn, ersetzt sie
    /// ihn ganz.</summary>
    [Test]
    procedure LayersWholeSection;
    /// <summary>Eine Kopie der Einstellungen behält ihre Werte, wenn das Original neue bekommt.</summary>
    [Test]
    procedure CopiesKeepTheirValues;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Architecture.Settings;

{ TArchitectureSettingsTests }

procedure TArchitectureSettingsTests.ReadsArchitectureSettings;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Architekturübersicht (#1118)
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(TArchitectureSettings.From(mSettings).Enabled);
  Assert.AreEqual('projectGroup', TArchitectureSettings.From(mSettings).Scope);
  Assert.IsFalse(TArchitectureSettings.From(mSettings).IncludeLibraryUnits);
  Assert.AreEqual(15, TArchitectureSettings.From(mSettings).CentralUnits);
  Assert.AreEqual(0, Integer(Length(TArchitectureSettings.From(mSettings).Exclude)));
  mSettings := Parse('{"architecture": {"enabled": false, "scope": "project", "includeLibraryUnits": true, ' +
    '"centralUnits": 40, "exclude": ["Tests/**", "*.Tests"]}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TArchitectureSettings.From(mSettings).Enabled);
  Assert.AreEqual('project', TArchitectureSettings.From(mSettings).Scope);
  Assert.IsTrue(TArchitectureSettings.From(mSettings).IncludeLibraryUnits);
  Assert.AreEqual(40, TArchitectureSettings.From(mSettings).CentralUnits);
  Assert.AreEqual('Tests/**|*.Tests', string.Join('|', TArchitectureSettings.From(mSettings).Exclude));
  mSettings := Parse('{"architecture": {"enabled": 1, "scope": "alles", "centralUnits": 4, "exclude": "Tests", ' +
    '"x": true}}', mIssues);
  Assert.AreEqual(5, Integer(Length(mIssues)));
  Assert.IsTrue(TArchitectureSettings.From(mSettings).Enabled);
  Assert.AreEqual('projectGroup', TArchitectureSettings.From(mSettings).Scope);
  Assert.AreEqual(15, TArchitectureSettings.From(mSettings).CentralUnits);
  Parse('{"architecture": {"centralUnits": 101}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Parse('{"architecture": []}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  mSettings := TConfigurationParser.ParseLayered('{"architecture": {"centralUnits": 30}}',
    '{"architecture": {"exclude": ["Demo/**"]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(TArchitectureSettings.From(mSettings).Exclude)));
end;

procedure TArchitectureSettingsTests.ReadsGroupingSplitAndFoundations;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual(Double(1), TArchitectureSettings.From(mSettings).GroupingResolution, 1E-9);
  Assert.IsTrue(TArchitectureSettings.From(mSettings).GroupingShowResolutionSlider);
  Assert.AreEqual(Double(0.25), TArchitectureSettings.From(mSettings).GroupingMaxShare, 1E-9);
  Assert.AreEqual(Double(0.3), TArchitectureSettings.From(mSettings).GroupingMinCohesion, 1E-9);
  // Nachteilung (#1364): 0 schaltet ab, Grenzen 0,9 bzw. 1.
  mSettings := Parse('{"architecture": {"grouping": {"maxShare": 0, "minCohesion": 1}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(Double(0), TArchitectureSettings.From(mSettings).GroupingMaxShare, 1E-9);
  Assert.AreEqual(Double(1), TArchitectureSettings.From(mSettings).GroupingMinCohesion, 1E-9);
  mSettings := Parse('{"architecture": {"grouping": {"maxShare": 0.9, "minCohesion": 0.05}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(Double(0.9), TArchitectureSettings.From(mSettings).GroupingMaxShare, 1E-9);
  Assert.AreEqual(Double(0.05), TArchitectureSettings.From(mSettings).GroupingMinCohesion, 1E-9);
  mSettings := Parse('{"architecture": {"grouping": {"maxShare": 0.95, "minCohesion": -0.1}}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.AreEqual(Double(0.25), TArchitectureSettings.From(mSettings).GroupingMaxShare, 1E-9);
  Assert.AreEqual(Double(0.3), TArchitectureSettings.From(mSettings).GroupingMinCohesion, 1E-9);
  Parse('{"architecture": {"grouping": {"maxShare": "viel"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Fundamente (#1365).
  Assert.AreEqual('separate', TArchitectureSettings.From(TServerSettings.Default).GroupingFoundations);
  mSettings := Parse('{"architecture": {"grouping": {"foundations": "attach"}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('attach', TArchitectureSettings.From(mSettings).GroupingFoundations);
  mSettings := Parse('{"architecture": {"grouping": {"foundations": "Group"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('separate', TArchitectureSettings.From(mSettings).GroupingFoundations);
  // Zuordnung erklären (#1368).
  Assert.IsTrue(TArchitectureSettings.From(TServerSettings.Default).ExplainAssignment);
  mSettings := Parse('{"architecture": {"explainAssignment": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TArchitectureSettings.From(mSettings).ExplainAssignment);
  mSettings := Parse('{"architecture": {"explainAssignment": "nein"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsTrue(TArchitectureSettings.From(mSettings).ExplainAssignment);
end;

procedure TArchitectureSettingsTests.ReadsGroupingResolution;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Farben und Namen halten (#1367).
  Assert.IsTrue(TArchitectureSettings.From(TServerSettings.Default).GroupingKeepPrevious);
  mSettings := Parse('{"architecture": {"grouping": {"keepPrevious": false}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TArchitectureSettings.From(mSettings).GroupingKeepPrevious);
  mSettings := Parse('{"architecture": {"grouping": {"keepPrevious": "aus"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsTrue(TArchitectureSettings.From(mSettings).GroupingKeepPrevious);
  mSettings := Parse('{"architecture": {"grouping": {"resolution": 2.5, "showResolutionSlider": false}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(Double(2.5), TArchitectureSettings.From(mSettings).GroupingResolution, 1E-9);
  Assert.IsFalse(TArchitectureSettings.From(mSettings).GroupingShowResolutionSlider);
  // Grenzen 0,2 und 5,0 gelten noch.
  mSettings := Parse('{"architecture": {"grouping": {"resolution": 0.2}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(Double(0.2), TArchitectureSettings.From(mSettings).GroupingResolution, 1E-9);
  mSettings := Parse('{"architecture": {"grouping": {"resolution": 5}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(Double(5), TArchitectureSettings.From(mSettings).GroupingResolution, 1E-9);
  // Außerhalb, falscher Typ und unbekannte Schlüssel: Meldung, Vorgabe bleibt.
  mSettings := Parse('{"architecture": {"grouping": {"resolution": 0.1, "showResolutionSlider": 1, "x": 1}}}',
    mIssues);
  Assert.AreEqual(3, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.IsFalse(mIssues[2].IsError);
  Assert.AreEqual(Double(1), TArchitectureSettings.From(mSettings).GroupingResolution, 1E-9);
  Assert.IsTrue(TArchitectureSettings.From(mSettings).GroupingShowResolutionSlider);
  Parse('{"architecture": {"grouping": {"resolution": 5.5}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Parse('{"architecture": {"grouping": {"resolution": "fein"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Parse('{"architecture": {"grouping": true}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Globale Ebene wie die übrigen architecture-Schlüssel.
  mSettings := TConfigurationParser.ParseLayered('{"architecture": {"grouping": {"resolution": 0.5}}}', '{}',
    mIssues);
  Assert.AreEqual(Double(0.5), TArchitectureSettings.From(mSettings).GroupingResolution, 1E-9);
end;

procedure TArchitectureSettingsTests.ReadsArchitectureComparisonSettings;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Architekturvergleich (#1121)
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual('', TArchitectureSettings.From(mSettings).Baseline);
  Assert.AreEqual('newCycle', string.Join(',', TArchitectureSettings.From(mSettings).FailOn));
  mSettings := Parse('{"architecture": {"baseline": " Stand/main.json ", "failOn": ["newCycle", "centralGrowth"]}}',
    mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('Stand/main.json', TArchitectureSettings.From(mSettings).Baseline);
  Assert.AreEqual('newCycle,centralGrowth', string.Join(',', TArchitectureSettings.From(mSettings).FailOn));
  mSettings := Parse('{"architecture": {"failOn": []}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(0, Integer(Length(TArchitectureSettings.From(mSettings).FailOn)));
  mSettings := Parse('{"architecture": {"baseline": 3, "failOn": ["newCycle", "error"]}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Assert.AreEqual('newCycle', string.Join(',', TArchitectureSettings.From(mSettings).FailOn));
  Parse('{"architecture": {"failOn": "newCycle"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  mSettings := TConfigurationParser.ParseLayered('{}', '{"architecture": {"baseline": "a.json", ' +
    '"failOn": ["subsystemChange"]}}', mIssues);
  Assert.AreEqual('a.json', TArchitectureSettings.From(mSettings).Baseline);
  Assert.AreEqual('subsystemChange', string.Join(',', TArchitectureSettings.From(mSettings).FailOn));
end;

procedure TArchitectureSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"architecture": {"enabled": false}}', '{}',
    mIssues);
  Assert.IsFalse(TArchitectureSettings.From(mSettings).Enabled, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"architecture": {"enabled": false}}',
    '{"architecture": {}}', mIssues);
  Assert.IsTrue(TArchitectureSettings.From(mSettings).Enabled, 'Datei ersetzt den Abschnitt');
end;

procedure TArchitectureSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"architecture": {"enabled": false}}', mIssues);
  mCopy := mSettings;
  TArchitectureSettings.Default.StoreIn(mSettings);
  Assert.IsFalse(TArchitectureSettings.From(mCopy).Enabled, 'Kopie');
  Assert.IsTrue(TArchitectureSettings.From(mSettings).Enabled, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TArchitectureSettingsTests);

end.
