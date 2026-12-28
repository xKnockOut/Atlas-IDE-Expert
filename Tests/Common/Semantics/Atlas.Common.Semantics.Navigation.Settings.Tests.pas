/// <summary>Tests zum Abschnitt navigation von atlas.json: Leser, Meldungen, Schichtung und Ablage.</summary>
unit Atlas.Common.Semantics.Navigation.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "navigation".</summary>
  [TestFixture]
  TSemanticsNavigationSettingsTests = class
  public
    /// <summary>Leser, Vorgaben und Meldungen.</summary>
    [Test]
    procedure ReadsNavigationSymbolPath;
    /// <summary>Leser, Vorgaben und Meldungen.</summary>
    [Test]
    procedure ReadsNavigationImpact;
    /// <summary>Leser, Vorgaben und Meldungen.</summary>
    [Test]
    procedure ReadsMeaningSynonyms;
    /// <summary>Die Datei ersetzt nur die Glieder, die sie nennt; die übrigen bleiben von der unteren
    /// Ebene.</summary>
    [Test]
    procedure LayersMembers;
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
  Atlas.Common.Semantics.Navigation.Settings;

{ TSemanticsNavigationSettingsTests }

procedure TSemanticsNavigationSettingsTests.ReadsNavigationSymbolPath;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(TNavigationSettings.From(mSettings).SymbolPath);
  mSettings := Parse('{"navigation": {"symbolPath": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TNavigationSettings.From(mSettings).SymbolPath);
  // Unbekannte Schlüssel sind Warnungen, falscher Typ ein Fehler.
  mSettings := Parse('{"navigation": {"symbolPath": 1, "x": 1}}', mIssues);
  Assert.IsTrue(TNavigationSettings.From(mSettings).SymbolPath);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.IsFalse(mIssues[1].IsError);
  Parse('{"navigation": true}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Gemischtes Objekt (#2294): Die Datei setzt nur die Glieder, die sie nennt.
  mSettings :=
    TConfigurationParser.ParseLayered('{"navigation": {"symbolPath": false}}', '{"navigation": {}}', mIssues);
  Assert.IsFalse(TNavigationSettings.From(mSettings).SymbolPath);
  mSettings := TConfigurationParser.ParseLayered('{"navigation": {"symbolPath": false}}',
    '{"navigation": {"symbolPath": true}}', mIssues);
  Assert.IsTrue(TNavigationSettings.From(mSettings).SymbolPath);
end;

procedure TSemanticsNavigationSettingsTests.ReadsNavigationImpact;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(TNavigationSettings.From(mSettings).Impact);
  Assert.AreEqual(2, TNavigationSettings.From(mSettings).ImpactDepth);
  mSettings := Parse('{"navigation": {"impact": false, "impactDepth": 4}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TNavigationSettings.From(mSettings).Impact);
  Assert.AreEqual(4, TNavigationSettings.From(mSettings).ImpactDepth);
  // Außerhalb von 1 bis 5 bleibt die Vorgabe; unbekannte Schlüssel sind Warnungen.
  mSettings := Parse('{"navigation": {"impactDepth": 9, "x": 1}}', mIssues);
  Assert.AreEqual(2, TNavigationSettings.From(mSettings).ImpactDepth);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.IsFalse(mIssues[1].IsError);
  Parse('{"navigation": true}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Gemischtes Objekt (#2294): Die Datei überschreibt nur die Glieder, die sie nennt.
  mSettings := TConfigurationParser.ParseLayered('{"navigation": {"impactDepth": 5}}', '{"navigation": {}}', mIssues);
  Assert.AreEqual(5, TNavigationSettings.From(mSettings).ImpactDepth);
  mSettings := TConfigurationParser.ParseLayered('{"navigation": {"impactDepth": 5}}',
    '{"navigation": {"impactDepth": 3}}', mIssues);
  Assert.AreEqual(3, TNavigationSettings.From(mSettings).ImpactDepth);
end;

procedure TSemanticsNavigationSettingsTests.ReadsMeaningSynonyms;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual(0, Integer(Length(TNavigationSettings.From(mSettings).MeaningSynonyms)));
  mSettings := Parse('{"navigation": {"meaningSynonyms": ["Rabatt=Nachlass, Skonto", "Kunde=Debitor"]}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('Rabatt=Nachlass, Skonto|Kunde=Debitor',
    string.Join('|', TNavigationSettings.From(mSettings).MeaningSynonyms));
  Parse('{"navigation": {"meaningSynonyms": "Rabatt=Nachlass"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  // Synonyme aus atlas.json lassen die Schalter des Editors stehen.
  mSettings := TConfigurationParser.ParseLayered('{"navigation": {"impact": false, "impactDepth": 4}}',
    '{"navigation": {"meaningSynonyms": ["Kunde=Debitor"]}}', mIssues);
  Assert.IsFalse(TNavigationSettings.From(mSettings).Impact);
  Assert.AreEqual(4, TNavigationSettings.From(mSettings).ImpactDepth);
  Assert.AreEqual('Kunde=Debitor', string.Join('|', TNavigationSettings.From(mSettings).MeaningSynonyms));
end;

procedure TSemanticsNavigationSettingsTests.LayersMembers;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings :=
    TConfigurationParser.ParseLayered('{"navigation": {"impact": false}}', '{"navigation": {"impactDepth": 4}}',
      mIssues);
  Assert.IsFalse(TNavigationSettings.From(mSettings).Impact, 'nennt die Datei nicht');
  Assert.AreEqual(4, TNavigationSettings.From(mSettings).ImpactDepth);
end;

procedure TSemanticsNavigationSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"navigation": {"impact": false}}', mIssues);
  mCopy := mSettings;
  TNavigationSettings.Default.StoreIn(mSettings);
  Assert.IsFalse(TNavigationSettings.From(mCopy).Impact, 'Kopie');
  Assert.IsTrue(TNavigationSettings.From(mSettings).Impact, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TSemanticsNavigationSettingsTests);

end.
