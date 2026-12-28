/// <summary>Tests zum Abschnitt queries von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.</summary>
unit Atlas.Common.Query.SavedQueries.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "queries".</summary>
  [TestFixture]
  TQuerySavedQueriesSettingsTests = class
  public
    /// <summary>Leser, Vorgaben und Meldungen.</summary>
    [Test]
    procedure ReadsQuerySettings;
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
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Query.Settings,
  Atlas.Common.Query.SavedQueries.Settings,
  Atlas.Common.Severity.Contract;

{ TQuerySavedQueriesSettingsTests }

procedure TQuerySavedQueriesSettingsTests.ReadsQuerySettings;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Code-Abfragen (#1351)
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(TQuerySettings.From(mSettings).Enabled);
  Assert.AreEqual(0, Integer(Length(TSavedQuerySettings.From(mSettings).Items)));
  mSettings := Parse('{"query": {"enabled": false}, "queries": [{"name": "grosse-klassen", ' +
    '"query": " classes where methods > 40 ", "description": "Zu groß", "failIfAny": true, "severity": "error", ' +
    '"message": "{name} hat {methods} Methoden"}, {"name": "b", "query": "units where usedBy = 0"}]}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TQuerySettings.From(mSettings).Enabled);
  Assert.AreEqual(2, Integer(Length(TSavedQuerySettings.From(mSettings).Items)));
  Assert.AreEqual('grosse-klassen', TSavedQuerySettings.From(mSettings).Items[0].Name);
  Assert.AreEqual('classes where methods > 40', TSavedQuerySettings.From(mSettings).Items[0].Query);
  Assert.AreEqual('Zu groß', TSavedQuerySettings.From(mSettings).Items[0].Description);
  Assert.IsTrue(TSavedQuerySettings.From(mSettings).Items[0].FailIfAny);
  Assert.AreEqual<TRuleSeverity>(TRuleSeverity.Error, TSavedQuerySettings.From(mSettings).Items[0].Severity);
  Assert.AreEqual('{name} hat {methods} Methoden', TSavedQuerySettings.From(mSettings).Items[0].Message);
  Assert.IsFalse(TSavedQuerySettings.From(mSettings).Items[1].FailIfAny);
  Assert.AreEqual<TRuleSeverity>(TRuleSeverity.Warning, TSavedQuerySettings.From(mSettings).Items[1].Severity);
  // Fehlender Name oder Abfrage, ungültiger Name, doppelter Name, falscher Schweregrad, unbekannte Angabe.
  mSettings := Parse('{"queries": [{"query": "units where name = A"}, {"name": "x"}, {"name": "a b", "query": "q"}, ' +
    '{"name": "d", "query": "q1"}, {"name": "D", "query": "q2"}, {"name": "s", "query": "q", "severity": "laut"}, ' +
    '{"name": "u", "query": "q", "farbe": 1}]}', mIssues);
  Assert.AreEqual('d,s,u', TSavedQuerySettings.From(mSettings).Items[0].Name + ',' +
    TSavedQuerySettings.From(mSettings).Items[1].Name + ',' + TSavedQuerySettings.From(mSettings).Items[2].Name);
  Assert.AreEqual('q1', TSavedQuerySettings.From(mSettings).Items[0].Query);
  Assert.AreEqual<TRuleSeverity>(TRuleSeverity.Warning, TSavedQuerySettings.From(mSettings).Items[1].Severity);
  Assert.IsTrue(Length(mIssues) >= 6);
  Parse('{"queries": {}, "query": {"enabled": 1, "x": 2}}', mIssues);
  Assert.AreEqual(3, Integer(Length(mIssues)));
  // Projektdatei vor Editor: queries gilt als Ganzes.
  mSettings := TConfigurationParser.ParseLayered('{"queries": [{"name": "a", "query": "q"}]}',
    '{"queries": [{"name": "b", "query": "r"}], "query": {"enabled": false}}', mIssues);
  Assert.AreEqual(1, Integer(Length(TSavedQuerySettings.From(mSettings).Items)));
  Assert.AreEqual('b', TSavedQuerySettings.From(mSettings).Items[0].Name);
  Assert.IsFalse(TQuerySettings.From(mSettings).Enabled);
end;

procedure TQuerySavedQueriesSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"queries": [{"name": "a", "query": "q"}]}', '{}',
    mIssues);
  Assert.AreEqual(1, Integer(Length(TSavedQuerySettings.From(mSettings).Items)), 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"queries": [{"name": "a", "query": "q"}]}',
    '{"queries": []}', mIssues);
  Assert.AreEqual(0, Integer(Length(TSavedQuerySettings.From(mSettings).Items)), 'Datei ersetzt den Abschnitt');
end;

procedure TQuerySavedQueriesSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"queries": [{"name": "a", "query": "q"}]}', mIssues);
  mCopy := mSettings;
  TSavedQuerySettings.Default.StoreIn(mSettings);
  Assert.AreEqual(1, Integer(Length(TSavedQuerySettings.From(mCopy).Items)), 'Kopie');
  Assert.AreEqual(0, Integer(Length(TSavedQuerySettings.From(mSettings).Items)), 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TQuerySavedQueriesSettingsTests);

end.
