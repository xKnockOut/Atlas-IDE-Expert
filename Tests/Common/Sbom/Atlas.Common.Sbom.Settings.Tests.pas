unit Atlas.Common.Sbom.Settings.Tests;

// Tests des Abschnitts "sbom" von atlas.json (#3614, #3615): Atlas.Common.Sbom.Settings liest
// sbom.components, prüft die Lizenz als SPDX-Ausdruck und verlangt "match", liest die Muster von sbom.licenses.deny
// und .review; TConfigurationParser.MergeText verbindet die Listen der Ebenen (Projekt vorn).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSbomSettingsTests = class
  public
    [Test]
    procedure ReadsComponentWithAllMembers;
    [Test]
    procedure LicenseIsWrittenAsInTheSpdxList;
    [Test]
    procedure InvalidLicenseIsAnError;
    /// <summary>Eine Package-URL ohne pkg: ist ein Fehler und fällt weg (#3616).</summary>
    [Test]
    procedure PurlWithoutSchemeIsAnError;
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
    [Test]
    procedure ReadsLicensePatterns;
    [Test]
    procedure UnusablePatternIsAnError;
    [Test]
    procedure UnknownPatternIsWarnedAndKept;
    [Test]
    procedure LicensesNeedAnObjectWithLists;
    [Test]
    procedure LicenseListsOfBothLevelsAreJoined;
    /// <summary>Der Abgleich mit OSV.dev ist aus, bis ihn jemand einschaltet; eine Antwort gilt einen Tag (#3616).
    /// </summary>
    [Test]
    procedure VulnerabilitiesAreOffByDefault;
    /// <summary>Datenbank, Stunden und eigene DLLs (#3616) werden gelesen.</summary>
    [Test]
    procedure ReadsVulnerabilitySettings;
    /// <summary>Unbekannte Datenbank und Stunden außerhalb des Bereichs sind Fehler, die Vorgabe bleibt.</summary>
    [Test]
    procedure UnusableVulnerabilitySettingsAreErrors;
    /// <summary>Eigene DLL mit Repository und Tag; ohne "product" steht der Dateiname in den Meldungen.</summary>
    [Test]
    procedure ReadsKnownLibraries;
    /// <summary>Ein unbrauchbarer Eintrag von knownLibraries ist ein Fehler und fällt weg.</summary>
    [Test]
    procedure UnusableKnownLibraryIsAnError;
    /// <summary>Die DLLs des Projekts stehen vor denen aus settings.json.</summary>
    [Test]
    procedure KnownLibrariesOfBothLevelsAreJoined;
    /// <summary>Eine Kopie der Einstellungen behält ihre Werte, wenn das Original neue bekommt.</summary>
    [Test]
    procedure CopiesKeepTheirValues;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.Scopes,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Settings;

const
  cOne = '{"match": "C:\\Libs\\SynEdit\\**", "name": "SynEdit", "version": "2.1.6", ' +
    '"license": "MPL-1.1 OR LGPL-2.1-or-later", "supplier": "SynEdit-Projekt", ' +
    '"purl": "pkg:github/pyscripter/synedit@2.1.6"}';

procedure TSbomSettingsTests.ReadsComponentWithAllMembers;
var
  mSettings: TServerSettings;
begin
  mSettings := SettingsOf('{"sbom": {"components": [' + cOne + ']}}');
  Assert.AreEqual(1, Integer(Length(TSbomSettings.From(mSettings).Components)));
  Assert.AreEqual('C:\Libs\SynEdit\**', TSbomSettings.From(mSettings).Components[0].Match);
  Assert.AreEqual('SynEdit', TSbomSettings.From(mSettings).Components[0].Name);
  Assert.AreEqual('2.1.6', TSbomSettings.From(mSettings).Components[0].Version);
  Assert.AreEqual('MPL-1.1 OR LGPL-2.1-or-later', TSbomSettings.From(mSettings).Components[0].License);
  Assert.AreEqual('SynEdit-Projekt', TSbomSettings.From(mSettings).Components[0].Supplier);
  Assert.AreEqual('pkg:github/pyscripter/synedit@2.1.6', TSbomSettings.From(mSettings).Components[0].Purl);
  Assert.AreEqual(0, Integer(Length(TSbomSettings.From(SettingsOf('{}')).Components)), 'Vorgabe: keine Angaben');
end;

procedure TSbomSettingsTests.LicenseIsWrittenAsInTheSpdxList;
var
  mSettings: TServerSettings;
begin
  mSettings := SettingsOf('{"sbom": {"components": [{"match": "x", "license": "mit or apache-2.0"}]}}');
  Assert.AreEqual('MIT OR Apache-2.0', TSbomSettings.From(mSettings).Components[0].License);
  mSettings := SettingsOf('{"sbom": {"components": [{"match": "x", "license": ""}]}}');
  Assert.AreEqual('', TSbomSettings.From(mSettings).Components[0].License, 'leer = nicht angegeben');
end;

procedure TSbomSettingsTests.InvalidLicenseIsAnError;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"sbom": {"components": [{"match": "x", "license": "Freeware"}]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError, 'ein ungültiger Ausdruck ist ein Fehler');
  Assert.IsTrue(mIssues[0].Message.Contains('Freeware'), mIssues[0].Message);
  Assert.AreEqual('', TSbomSettings.From(mSettings).Components[0].License, 'kein halber Wert');
  Parse('{"sbom": {"components": [{"match": "x", "license": "MIT OR"}]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Ausdruck bricht ab');
  Parse('{"sbom": {"components": [{"match": "x", "license": 7}]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Zahl statt Text');
end;

procedure TSbomSettingsTests.PurlWithoutSchemeIsAnError;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"sbom": {"components": [{"match": "x", "purl": "github/pyscripter/synedit"}]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.Contains(mIssues[0].Message, 'github/pyscripter/synedit');
  Assert.AreEqual('', TSbomSettings.From(mSettings).Components[0].Purl);
  mSettings := Parse('{"sbom": {"components": [{"match": "x", "purl": " PKG:npm/a "}, {"match": "y", "purl": ""}]}}',
    mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)), 'Groß- und Kleinschreibung zählt nicht, leer = ohne Angabe');
  Assert.AreEqual('PKG:npm/a', TSbomSettings.From(mSettings).Components[0].Purl);
end;

procedure TSbomSettingsTests.MatchIsRequired;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"sbom": {"components": [{"name": "SynEdit", "version": "2.1.6"}, {"match": "  "}]}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)), 'fehlt und leer');
  Assert.AreEqual(0, Integer(Length(TSbomSettings.From(mSettings).Components)), 'ohne Maske nicht brauchbar');
end;

procedure TSbomSettingsTests.UnknownEntryIsWarned;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"sbom": {"components": [{"match": "x", "licence": "MIT"}], "format": "x"}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)), 'Eintrag und Abschnitt');
  Assert.AreEqual(1, Integer(Length(TSbomSettings.From(mSettings).Components)), 'die Bibliothek bleibt');
  Assert.AreEqual('', TSbomSettings.From(mSettings).Components[0].License);
end;

procedure TSbomSettingsTests.ComponentsMustBeAListOfObjects;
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

procedure TSbomSettingsTests.ProjectListStandsBeforeTheGlobalOne;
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

procedure TSbomSettingsTests.OtherListsAreStillReplaced;
begin
  Assert.AreEqual('{"exclude": ["b"]}', TConfigurationParser.MergeText('{"exclude": ["a"]}', '{"exclude": ["b"]}'));
  Assert.AreEqual('{"other": {"components": ["b"]}}',
    TConfigurationParser.MergeText('{"other": {"components": ["a"]}}', '{"other": {"components": ["b"]}}'),
    'nur der Pfad sbom.components wird verbunden');
end;

procedure TSbomSettingsTests.EffectiveSettingsHaveBothLists;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := TConfigurationScopes.Settings('{"sbom": {"components": [{"match": "g", "name": "Global"}]}}', '',
    '{"sbom": {"components": [{"match": "p", "name": "Projekt"}]}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(2, Integer(Length(TSbomSettings.From(mSettings).Components)));
  Assert.AreEqual('Projekt', TSbomSettings.From(mSettings).Components[0].Name, 'Projekt vor global');
  Assert.AreEqual('Global', TSbomSettings.From(mSettings).Components[1].Name);
end;

procedure TSbomSettingsTests.ReadsLicensePatterns;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"sbom": {"licenses": {"deny": ["GPL-*", " AGPL-* "], "review": ["LGPL-*", "MPL-1.1"]}}}',
    mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(2, Integer(Length(TSbomSettings.From(mSettings).LicenseDeny)));
  Assert.AreEqual('AGPL-*', TSbomSettings.From(mSettings).LicenseDeny[1], 'ohne Leerzeichen am Rand');
  Assert.AreEqual(2, Integer(Length(TSbomSettings.From(mSettings).LicenseReview)));
  Assert.AreEqual('MPL-1.1', TSbomSettings.From(mSettings).LicenseReview[1]);
  Assert.AreEqual(0, Integer(Length(TSbomSettings.From(SettingsOf('{}')).LicenseDeny)), 'Vorgabe: nichts verboten');
  Assert.AreEqual(0, Integer(Length(TSbomSettings.From(SettingsOf('{"sbom": {}}')).LicenseReview)));
end;

procedure TSbomSettingsTests.UnusablePatternIsAnError;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"sbom": {"licenses": {"deny": ["GPL-2.0 OR MIT", "G*PL", "*", "", "GPL-*"]}}}', mIssues);
  Assert.AreEqual(4, Integer(Length(mIssues)), 'Ausdruck, * in der Mitte, nur *, leer');
  Assert.IsTrue(mIssues[0].IsError);
  Assert.IsTrue(mIssues[0].Message.Contains('GPL-2.0 OR MIT'), mIssues[0].Message);
  Assert.AreEqual(1, Integer(Length(TSbomSettings.From(mSettings).LicenseDeny)), 'nur das brauchbare Muster bleibt');
  Assert.AreEqual('GPL-*', TSbomSettings.From(mSettings).LicenseDeny[0]);
  Parse('{"sbom": {"licenses": {"deny": [7]}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Zahl statt Text');
end;

procedure TSbomSettingsTests.UnknownPatternIsWarnedAndKept;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"sbom": {"licenses": {"review": ["GLP-*", "LicenseRef-Firma"]}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'nur der Tippfehler');
  Assert.IsFalse(mIssues[0].IsError, 'eine Warnung, kein Fehler');
  Assert.IsTrue(mIssues[0].Message.Contains('GLP-*'), mIssues[0].Message);
  Assert.AreEqual(2, Integer(Length(TSbomSettings.From(mSettings).LicenseReview)), 'das Muster gilt trotzdem');
end;

procedure TSbomSettingsTests.LicensesNeedAnObjectWithLists;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Parse('{"sbom": {"licenses": ["GPL-*"]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Liste statt Objekt');
  Parse('{"sbom": {"licenses": {"deny": "GPL-*"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Text statt Liste');
  Parse('{"sbom": {"licenses": {"allow": ["MIT"]}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'unbekanntes Glied');
end;

procedure TSbomSettingsTests.LicenseListsOfBothLevelsAreJoined;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  Assert.AreEqual('{"sbom": {"licenses": {"deny": ["AGPL-*", "GPL-*"]}}}',
    TConfigurationParser.MergeText('{"sbom": {"licenses": {"deny": ["GPL-*"]}}}',
      '{"sbom": {"licenses": {"deny": ["AGPL-*"]}}}'));
  mSettings := TConfigurationScopes.Settings('{"sbom": {"licenses": {"deny": ["GPL-*"], "review": ["MPL-*"]}}}', '',
    '{"sbom": {"licenses": {"deny": ["AGPL-*"]}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(2, Integer(Length(TSbomSettings.From(mSettings).LicenseDeny)), 'Projekt und global');
  Assert.AreEqual('AGPL-*', TSbomSettings.From(mSettings).LicenseDeny[0], 'Projekt vorn');
  Assert.AreEqual(1, Integer(Length(TSbomSettings.From(mSettings).LicenseReview)), 'nur global');
end;

const
  cZlib = '{"file": "zlib1.dll", "product": "zlib", "repository": "https://github.com/madler/zlib", ' +
    '"tag": "v{version}"}';

/// <summary>atlas.json mit AEntry in sbom.knownLibraries.</summary>
function Known(const AEntry: string): string;
begin
  Result := '{"sbom": {"knownLibraries": [' + AEntry + ']}}';
end;

procedure TSbomSettingsTests.VulnerabilitiesAreOffByDefault;
var
  mSettings: TServerSettings;
begin
  mSettings := SettingsOf('{}');
  Assert.AreEqual(Ord(TSbomVulnerabilitySource.Off), Ord(TSbomSettings.From(mSettings).Vulnerabilities));
  Assert.AreEqual(24, TSbomSettings.From(mSettings).VulnerabilityCacheHours);
  Assert.AreEqual(0, Integer(Length(TSbomSettings.From(mSettings).KnownLibraries)));
end;

procedure TSbomSettingsTests.ReadsVulnerabilitySettings;
var
  mSettings: TServerSettings;
begin
  mSettings := SettingsOf('{"sbom": {"vulnerabilities": "osv", "vulnerabilityCacheHours": 72}}');
  Assert.AreEqual(Ord(TSbomVulnerabilitySource.Osv), Ord(TSbomSettings.From(mSettings).Vulnerabilities));
  Assert.AreEqual(72, TSbomSettings.From(mSettings).VulnerabilityCacheHours);
end;

procedure TSbomSettingsTests.UnusableVulnerabilitySettingsAreErrors;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"sbom": {"vulnerabilities": "nvd", "vulnerabilityCacheHours": 0}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError and mIssues[1].IsError);
  Assert.AreEqual(Ord(TSbomVulnerabilitySource.Off), Ord(TSbomSettings.From(mSettings).Vulnerabilities),
    'im Zweifel kein Netzzugriff');
  Assert.AreEqual(24, TSbomSettings.From(mSettings).VulnerabilityCacheHours);
end;

procedure TSbomSettingsTests.ReadsKnownLibraries;
var
  mSettings: TServerSettings;
begin
  mSettings := SettingsOf(Known(cZlib + ', {"file": "my*.dll", "repository": "https://git.firma.de/my", ' +
    '"tag": "R{major}_{minor}"}'));
  Assert.AreEqual(2, Integer(Length(TSbomSettings.From(mSettings).KnownLibraries)));
  Assert.AreEqual('zlib1.dll', TSbomSettings.From(mSettings).KnownLibraries[0].FileMask);
  Assert.AreEqual('zlib', TSbomSettings.From(mSettings).KnownLibraries[0].Product);
  Assert.AreEqual('https://github.com/madler/zlib', TSbomSettings.From(mSettings).KnownLibraries[0].Repository);
  Assert.AreEqual('v{version}', TSbomSettings.From(mSettings).KnownLibraries[0].Tag);
  Assert.AreEqual('my*.dll', TSbomSettings.From(mSettings).KnownLibraries[1].Product, 'ohne "product" der Dateiname');
end;

procedure TSbomSettingsTests.UnusableKnownLibraryIsAnError;

  /// <summary>AEntry ist ein Fehler; AWhat sagt, warum.</summary>
  procedure Expect(const AEntry, AWhat: string);
  var
    mSettings: TServerSettings;
    mIssues: TArray<TConfigurationIssue>;
  begin
    mSettings := Parse(Known(AEntry), mIssues);
    Assert.AreEqual(1, Integer(Length(mIssues)), AWhat);
    Assert.IsTrue(mIssues[0].IsError, AWhat);
    Assert.AreEqual(0, Integer(Length(TSbomSettings.From(mSettings).KnownLibraries)), AWhat);
  end;

var
  mIssues: TArray<TConfigurationIssue>;
begin
  Expect('{"file": "zlib1.dll", "tag": "v{version}"}', 'ohne repository');
  Expect(cZlib.Replace('https://github.com', 'http://github.com'), 'ohne https');
  Expect(cZlib.Replace('v{version}', 'v1.3'), 'Tag ohne Platzhalter');
  Expect(cZlib.Replace('v{version}', 'v{version}-{datum}'), 'unbekannter Platzhalter');
  Expect('"zlib1.dll"', 'Text statt Objekt');
  Parse('{"sbom": {"knownLibraries": {}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Objekt statt Liste');
  Parse(Known(cZlib.Replace('"product"', '"name"')), mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'unbekanntes Glied');
  Assert.IsFalse(mIssues[0].IsError, 'nur eine Warnung');
end;

procedure TSbomSettingsTests.KnownLibrariesOfBothLevelsAreJoined;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := TConfigurationScopes.Settings(Known(cZlib), '', Known(cZlib.Replace('madler', 'firma')), mIssues);
  Assert.AreEqual(2, Integer(Length(TSbomSettings.From(mSettings).KnownLibraries)));
  Assert.Contains(TSbomSettings.From(mSettings).KnownLibraries[0].Repository, 'firma', 'Projekt vorn');
end;

procedure TSbomSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"sbom": {"licenses": {"deny": ["GPL-*"]}}}', mIssues);
  mCopy := mSettings;
  TSbomSettings.Default.StoreIn(mSettings);
  Assert.AreEqual(1, Integer(Length(TSbomSettings.From(mCopy).LicenseDeny)), 'Kopie');
  Assert.AreEqual(0, Integer(Length(TSbomSettings.From(mSettings).LicenseDeny)), 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TSbomSettingsTests);

end.
