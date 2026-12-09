unit Atlas.Common.Configuration.Sbom.Tests;

// Tests des Abschnitts "sbom" von atlas.json (#3614): Atlas.Common.Configuration.Internals.SbomOptions liest
// sbom.components, prüft die Lizenz als SPDX-Ausdruck und verlangt "match"; TConfigurationParser.MergeText
// verbindet die Listen der Ebenen (Projekt vorn).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConfigurationSbomTests = class
  public
    [Test]
    procedure ReadsComponentWithAllMembers;
    [Test]
    procedure LicenseIsWrittenAsInTheSpdxList;
    [Test]
    procedure InvalidLicenseIsAnError;
    [Test]
    procedure MatchIsRequired;
    [Test]
    procedure UnknownEntryIsWarned;
    [Test]
    procedure ComponentsMustBeAListOfObjects;
    [Test]
    procedure ProjectListStandsBeforeTheGlobalOne;
    [Test]
    procedure OtherListsAreStillReplaced;
    [Test]
    procedure EffectiveSettingsHaveBothLists;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.Scopes,
  Atlas.Common.Configuration.TestSupport;

const
  cOne = '{"match": "C:\\Libs\\SynEdit\\**", "name": "SynEdit", "version": "2.1.6", ' +
    '"license": "MPL-1.1 OR LGPL-2.1-or-later", "supplier": "SynEdit-Projekt", ' +
    '"purl": "pkg:github/pyscripter/synedit@2.1.6"}';

procedure TConfigurationSbomTests.ReadsComponentWithAllMembers;
var
  mSettings: TServerSettings;
begin
  mSettings := SettingsOf('{"sbom": {"components": [' + cOne + ']}}');
  Assert.AreEqual(1, Integer(Length(mSettings.SbomComponents)));
  Assert.AreEqual('C:\Libs\SynEdit\**', mSettings.SbomComponents[0].Match);
  Assert.AreEqual('SynEdit', mSettings.SbomComponents[0].Name);
  Assert.AreEqual('2.1.6', mSettings.SbomComponents[0].Version);
  Assert.AreEqual('MPL-1.1 OR LGPL-2.1-or-later', mSettings.SbomComponents[0].License);
  Assert.AreEqual('SynEdit-Projekt', mSettings.SbomComponents[0].Supplier);
  Assert.AreEqual('pkg:github/pyscripter/synedit@2.1.6', mSettings.SbomComponents[0].Purl);
  Assert.AreEqual(0, Integer(Length(SettingsOf('{}').SbomComponents)), 'Vorgabe: keine Angaben');
end;

procedure TConfigurationSbomTests.LicenseIsWrittenAsInTheSpdxList;
var
  mSettings: TServerSettings;
begin
  mSettings := SettingsOf('{"sbom": {"components": [{"match": "x", "license": "mit or apache-2.0"}]}}');
  Assert.AreEqual('MIT OR Apache-2.0', mSettings.SbomComponents[0].License);
  mSettings := SettingsOf('{"sbom": {"components": [{"match": "x", "license": ""}]}}');
  Assert.AreEqual('', mSettings.SbomComponents[0].License, 'leer = nicht angegeben');
end;

procedure TConfigurationSbomTests.InvalidLicenseIsAnError;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"sbom": {"components": [{"match": "x", "license": "Freeware"}]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError, 'ein ungültiger Ausdruck ist ein Fehler');
  Assert.IsTrue(mIssues[0].Message.Contains('Freeware'), mIssues[0].Message);
  Assert.AreEqual('', mSettings.SbomComponents[0].License, 'kein halber Wert');
  Parse('{"sbom": {"components": [{"match": "x", "license": "MIT OR"}]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Ausdruck bricht ab');
  Parse('{"sbom": {"components": [{"match": "x", "license": 7}]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Zahl statt Text');
end;

procedure TConfigurationSbomTests.MatchIsRequired;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"sbom": {"components": [{"name": "SynEdit", "version": "2.1.6"}, {"match": "  "}]}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)), 'fehlt und leer');
  Assert.AreEqual(0, Integer(Length(mSettings.SbomComponents)), 'ohne Maske nicht brauchbar');
end;

procedure TConfigurationSbomTests.UnknownEntryIsWarned;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"sbom": {"components": [{"match": "x", "licence": "MIT"}], "format": "x"}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)), 'Eintrag und Abschnitt');
  Assert.AreEqual(1, Integer(Length(mSettings.SbomComponents)), 'die Bibliothek bleibt');
  Assert.AreEqual('', mSettings.SbomComponents[0].License);
end;

procedure TConfigurationSbomTests.ComponentsMustBeAListOfObjects;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Parse('{"sbom": {"components": {"match": "x"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Objekt statt Liste');
  Parse('{"sbom": {"components": ["x"]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Text statt Objekt');
  Parse('{"sbom": "x"}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'sbom muss ein Objekt sein');
end;

procedure TConfigurationSbomTests.ProjectListStandsBeforeTheGlobalOne;
begin
  Assert.AreEqual('{"sbom": {"components": [{"match": "p"}, {"match": "g"}]}}',
    TConfigurationParser.MergeText('{"sbom": {"components": [{"match": "g"}]}}',
      '{"sbom": {"components": [{"match": "p"}]}}'));
  Assert.AreEqual('{"sbom": {"components": [{"match": "g"}]}}',
    TConfigurationParser.MergeText('{"sbom": {"components": [{"match": "g"}]}}', '{"sbom": {}}'),
    'ohne Liste im Projekt gilt die globale');
  Assert.AreEqual('{"sbom": {"components": [{"match": "p"}]}}',
    TConfigurationParser.MergeText('{"sbom": {}}', '{"sbom": {"components": [{"match": "p"}]}}'));
end;

procedure TConfigurationSbomTests.OtherListsAreStillReplaced;
begin
  Assert.AreEqual('{"exclude": ["b"]}', TConfigurationParser.MergeText('{"exclude": ["a"]}', '{"exclude": ["b"]}'));
  Assert.AreEqual('{"other": {"components": ["b"]}}',
    TConfigurationParser.MergeText('{"other": {"components": ["a"]}}', '{"other": {"components": ["b"]}}'),
    'nur der Pfad sbom.components wird verbunden');
end;

procedure TConfigurationSbomTests.EffectiveSettingsHaveBothLists;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := TConfigurationScopes.Settings('{"sbom": {"components": [{"match": "g", "name": "Global"}]}}', '',
    '{"sbom": {"components": [{"match": "p", "name": "Projekt"}]}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(2, Integer(Length(mSettings.SbomComponents)));
  Assert.AreEqual('Projekt', mSettings.SbomComponents[0].Name, 'Projekt vor global');
  Assert.AreEqual('Global', mSettings.SbomComponents[1].Name);
end;

initialization
  TDUnitX.RegisterTestFixture(TConfigurationSbomTests);

end.
