/// <summary>Tests zum Abschnitt references von atlas.json: Leser, Meldungen, Schichtung und Ablage.</summary>
unit Atlas.Common.Semantics.References.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "references".</summary>
  [TestFixture]
  TSemanticsReferencesSettingsTests = class
  public
    /// <summary>"references" (#1119): erschlossene Treffer an, Textfunde aus.</summary>
    [Test]
    procedure ReadsReferences;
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
  Atlas.Common.Semantics.References.Settings;

{ TSemanticsReferencesSettingsTests }

procedure TSemanticsReferencesSettingsTests.ReadsReferences;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(TReferenceSettings.From(mSettings).Inferred);
  Assert.IsFalse(TReferenceSettings.From(mSettings).TextMatches);
  mSettings := Parse('{"references": {"inferred": false, "textMatches": true}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TReferenceSettings.From(mSettings).Inferred);
  Assert.IsTrue(TReferenceSettings.From(mSettings).TextMatches);
  mSettings := Parse('{"references": {"inferred": 1, "x": true}}', mIssues);
  Assert.IsTrue(TReferenceSettings.From(mSettings).Inferred);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.IsFalse(mIssues[1].IsError);
  Parse('{"references": true}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Die Datei ersetzt den Block aus dem Editor.
  mSettings := TConfigurationParser.ParseLayered('{"references": {"inferred": false}}', '{"references": {}}', mIssues);
  Assert.IsTrue(TReferenceSettings.From(mSettings).Inferred);
end;

procedure TSemanticsReferencesSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"references": {"inferred": false}}', '{}',
    mIssues);
  Assert.IsFalse(TReferenceSettings.From(mSettings).Inferred, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"references": {"inferred": false}}',
    '{"references": {}}', mIssues);
  Assert.IsTrue(TReferenceSettings.From(mSettings).Inferred, 'Datei ersetzt den Abschnitt');
end;

procedure TSemanticsReferencesSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"references": {"inferred": false}}', mIssues);
  mCopy := mSettings;
  TReferenceSettings.Default.StoreIn(mSettings);
  Assert.IsFalse(TReferenceSettings.From(mCopy).Inferred, 'Kopie');
  Assert.IsTrue(TReferenceSettings.From(mSettings).Inferred, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TSemanticsReferencesSettingsTests);

end.
