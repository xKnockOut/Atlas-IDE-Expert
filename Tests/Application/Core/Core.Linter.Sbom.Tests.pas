unit Core.Linter.Sbom.Tests;

// Tests von --sbom (#3613): Optionen der Befehlszeile, Exit-Codes (0, 3 bei Aufruffehlern), Zieldatei und Format
// der Zusammenfassung (Text und JSON).

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.SbomDiskProject,
  Core.CommandLine,
  Core.Sbom;

type
  [TestFixture]
  TLinterSbomTests = class
  private
    FProject: TSbomDiskProject;
    function Host: TCoreSbomHost;
    function Run(const AArgs: TArray<string>): Integer;
    /// <summary>Zahl der Anfragen an OSV.dev bei einem Lauf mit AArgs.</summary>
    function Queries(const AArgs: TArray<string>): Integer;
    function Entries(const AArgs: TArray<string>): TArray<TCoreSbomEntry>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>--sbom und seine Begleiter landen in den Optionen; der Befehl heißt sbom.</summary>
    [Test]
    procedure ParsesOptions;
    /// <summary>Ohne --sbom gibt es keinen Befehl sbom; --config bleibt ohne Wirkung auf andere Befehle.</summary>
    [Test]
    procedure OtherCommandsAreNotSbom;
    /// <summary>Exit-Code 0 und die Stückliste an --output.</summary>
    [Test]
    procedure WritesToOutputAndExitsClean;
    /// <summary>Ohne --output neben der exe; SPDX mit eigener Endung.</summary>
    [Test]
    procedure DefaultsNextToTheExe;
    /// <summary>Jedes Projekt einer Gruppe bekommt seine Datei in den Ordner von --output.</summary>
    [Test]
    procedure WritesGroupIntoFolder;
    /// <summary>Unbekanntes Format, unbekannter Berichtsstil, fehlendes Ziel, unbekannte Konfiguration: Exit-Code 3.
    /// </summary>
    [Test]
    procedure FailsWithExitCode3;
    /// <summary>Zusammenfassung in Worten: Quelle, Zahlen, geschriebene Datei und Format.</summary>
    [Test]
    procedure SummaryIsReadable;
    /// <summary>JSON mit denselben Angaben, gültig und mit Komponenten.</summary>
    [Test]
    procedure JsonReportCarriesTheSameFacts;
    /// <summary>Mehrere Projekte: Blöcke durch eine Leerzeile getrennt.</summary>
    [Test]
    procedure SeparatesProjectsInTheReport;
    /// <summary>--vulnerabilities kennt osv und off, auch mit --format json; ohne Netzzugriff des Hosts kein Abbruch
    /// (#3616).</summary>
    [Test]
    procedure VulnerabilitiesTakeOsvAndOff;
    /// <summary>sbom.vulnerabilities schaltet den Abgleich ein; --vulnerabilities geht vor.</summary>
    [Test]
    procedure OptionOverridesTheSetting;
    /// <summary>Der Abgleich folgt je Projekt seiner Zusammenfassung, in JSON als Objekt vulnerabilities.</summary>
    [Test]
    procedure VulnerabilitiesFollowEachSummary;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.Sbom.Contract,
  Atlas.Tests.FakeOsv,
  Adapters.Sbom.Files,
  Core.Linter.Sbom,
  Atlas.Common.Documents.FileEncoding;

function DiskFiles: ISbomFiles;
begin
  Result := TSbomDiskFiles.New(nil);
end;

procedure TLinterSbomTests.Setup;
begin
  FProject := TSbomDiskProject.Create;
end;

procedure TLinterSbomTests.TearDown;
begin
  FreeAndNil(FProject);
end;

function TLinterSbomTests.Host: TCoreSbomHost;
begin
  Result := Default(TCoreSbomHost);
  Result.Factories.Encodings := TFileEncodingDefaults.Create;
  Result.Files := DiskFiles;
end;

function TLinterSbomTests.Run(const AArgs: TArray<string>): Integer;
begin
  Result := TLinterSbom.Run(TCommandLineOptions.Parse(AArgs), Host);
end;

/// <summary>Die Einträge eines Laufs mit AArgs (ohne --output zu schreiben: --dry-run gibt es nur bei get_sbom).
/// </summary>
function TLinterSbomTests.Entries(const AArgs: TArray<string>): TArray<TCoreSbomEntry>;
var
  mRequest: TCoreSbomRequest;
  mError: string;
begin
  mRequest := Default(TCoreSbomRequest);
  mRequest.Target := AArgs[0];
  mRequest.DryRun := True;
  Assert.IsTrue(TCoreSbom.Run(mRequest, TServerSettings.Default, Host, Result, mError), mError);
end;

procedure TLinterSbomTests.ParsesOptions;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--sbom', 'Kasse.dproj', '--sbom-format', 'spdx', '--config', 'Debug',
    '--platform', 'Win64', '--map', 'Kasse.map', '--output', 'out.json', '--format', 'json']);
  Assert.AreEqual('Kasse.dproj', mOptions.SbomTarget);
  Assert.AreEqual('spdx', mOptions.SbomFormatText);
  Assert.AreEqual('Debug', mOptions.ProjectConfig);
  Assert.AreEqual('Win64', mOptions.ProjectPlatform);
  Assert.AreEqual('Kasse.map', mOptions.SbomMap);
  Assert.AreEqual('', mOptions.SbomVulnerabilities);
  Assert.AreEqual('out.json', mOptions.OutputFile);
  Assert.AreEqual('sbom', mOptions.RunCommand);
end;

procedure TLinterSbomTests.OtherCommandsAreNotSbom;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'Src', '--config', 'Debug']);
  Assert.AreEqual('', mOptions.SbomTarget);
  Assert.AreEqual('check', mOptions.RunCommand);
end;

procedure TLinterSbomTests.WritesToOutputAndExitsClean;
var
  mFile: string;
begin
  mFile := FProject.Path('Aus' + PathDelim + 'kasse.cdx.json');
  Assert.AreEqual(TFindingsOutput.cExitClean, Run(['--sbom', FProject.ProjectFile, '--output', mFile]));
  Assert.IsTrue(TFile.Exists(mFile));
  Assert.Contains(TFile.ReadAllText(mFile, TEncoding.UTF8), '"bomFormat": "CycloneDX"');
end;

procedure TLinterSbomTests.DefaultsNextToTheExe;
begin
  Assert.AreEqual(TFindingsOutput.cExitClean, Run(['--sbom', FProject.ProjectFile]));
  Assert.IsTrue(TFile.Exists(TPath.Combine(FProject.ExeFolder, 'Kasse.cdx.json')));
  Assert.AreEqual(TFindingsOutput.cExitClean, Run(['--sbom', FProject.ProjectFile, '--sbom-format', 'SPDX']));
  Assert.IsTrue(TFile.Exists(TPath.Combine(FProject.ExeFolder, 'Kasse.spdx.json')));
end;

procedure TLinterSbomTests.WritesGroupIntoFolder;
begin
  Assert.AreEqual(TFindingsOutput.cExitClean, Run(['--sbom', FProject.GroupFile, '--output', FProject.Path('Alle')]));
  Assert.IsTrue(TFile.Exists(FProject.Path('Alle' + PathDelim + 'Kasse.cdx.json')));
  Assert.IsTrue(TFile.Exists(FProject.Path('Alle' + PathDelim + 'Core.cdx.json')));
end;

procedure TLinterSbomTests.FailsWithExitCode3;
begin
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--sbom', FProject.ProjectFile, '--sbom-format', 'xml']));
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--sbom', FProject.ProjectFile, '--format', 'sarif']));
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--sbom', FProject.Path('GibtEsNicht.dproj')]));
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--sbom', FProject.ProjectFile, '--config', 'Gibts']));
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--sbom', FProject.GroupFile, '--map', 'x.map']));
  Assert.IsFalse(TDirectory.Exists(FProject.ExeFolder), 'bei Aufruffehlern nichts geschrieben');
end;

procedure TLinterSbomTests.SummaryIsReadable;
var
  mEntries: TArray<TCoreSbomEntry>;
  mText: string;
begin
  mEntries := Entries([FProject.ProjectFile]);
  mText := TLinterSbom.ReportText(mEntries, TSbomFormat.CycloneDx, False);
  Assert.Contains(mText, 'Komponenten: ');
  Assert.Contains(mText, 'CycloneDX 1.6');
  Assert.Contains(mText, 'dryRun');
  mEntries := nil;
end;

procedure TLinterSbomTests.JsonReportCarriesTheSameFacts;
var
  mEntries: TArray<TCoreSbomEntry>;
  mJson: TJSONObject;
  mItems: TJSONArray;
begin
  mEntries := Entries([FProject.ProjectFile]);
  mJson := TJSONObject.ParseJSONValue(TLinterSbom.ReportText(mEntries, TSbomFormat.CycloneDx, True)) as TJSONObject;
  try
    Assert.IsNotNull(mJson);
    Assert.AreEqual('Kasse', TJsonRead.Text(mJson, 'program'));
    Assert.AreEqual('Release', TJsonRead.Text(mJson, 'config'));
    Assert.AreEqual('CycloneDX 1.6', TJsonRead.Text(mJson, 'sbomFormat'));
    mItems := TJsonRead.Items(mJson, 'items');
    Assert.IsNotNull(mItems);
    Assert.IsTrue(mItems.Count >= 2, 'Bibliothek und Package');
    Assert.AreEqual(Integer(Length(mEntries[0].Document.Components)), TJsonRead.Int(mJson, 'components'));
  finally
    mJson.Free;
  end;
  mEntries := nil;
end;

procedure TLinterSbomTests.SeparatesProjectsInTheReport;
var
  mEntries: TArray<TCoreSbomEntry>;
  mText: string;
begin
  mEntries := Entries([FProject.GroupFile]);
  Assert.AreEqual(2, Integer(Length(mEntries)));
  mText := TLinterSbom.ReportText(mEntries, TSbomFormat.CycloneDx, False);
  Assert.Contains(mText, sLineBreak + sLineBreak);
  mEntries := nil;
end;

procedure TLinterSbomTests.VulnerabilitiesTakeOsvAndOff;
begin
  Assert.AreEqual('osv', TCommandLineOptions.Parse(['--sbom', 'Kasse.dproj', '--vulnerabilities', 'osv'])
    .SbomVulnerabilities);
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--sbom', FProject.ProjectFile, '--vulnerabilities', 'nvd']));
  Assert.AreEqual(TFindingsOutput.cExitClean, Run(['--sbom', FProject.ProjectFile, '--vulnerabilities', 'off']));
  Assert.AreEqual(TFindingsOutput.cExitClean, Run(['--sbom', FProject.ProjectFile, '--vulnerabilities', 'OSV',
    '--format', 'json']));
end;

/// <summary>Zahl der Anfragen an OSV.dev bei --sbom mit AArgs für ein Projekt mit einer Paketkennung in atlas.json.
/// </summary>
function TLinterSbomTests.Queries(const AArgs: TArray<string>): Integer;
var
  mHttp: TRecordingHttp;
  mHold: ISbomHttp;
begin
  mHttp := TRecordingHttp.Create;
  mHold := mHttp;
  Assert.AreEqual(TFindingsOutput.cExitClean, TLinterSbom.Run(TCommandLineOptions.Parse(TArray<string>.Create('--sbom',
    FProject.ProjectFile) + AArgs), TFakeOsv.Host(mHold)));
  Result := mHttp.Bodies.Count;
end;

procedure TLinterSbomTests.OptionOverridesTheSetting;
const
  cComponents = '"components": [{ "match": "**/Spring/**", "version": "1.2.3", "purl": "pkg:npm/spring" }]';
begin
  FProject.Add('atlas.json', '{ "sbom": { ' + cComponents + ' } }');
  Assert.AreEqual(0, Queries(nil), 'Vorgabe: kein Netzzugriff');
  Assert.AreEqual(1, Queries(['--vulnerabilities', 'osv']));
  FProject.Add('atlas.json', '{ "sbom": { "vulnerabilities": "osv", ' + cComponents + ' } }');
  Assert.AreEqual(1, Queries(nil), 'sbom.vulnerabilities gilt auch für --sbom');
  Assert.AreEqual(0, Queries(['--vulnerabilities', 'off']));
end;

procedure TLinterSbomTests.VulnerabilitiesFollowEachSummary;
var
  mEntries: TArray<TCoreSbomEntry>;
  mText: string;
begin
  mEntries := Entries([FProject.GroupFile]);
  Assert.DoesNotContain(TLinterSbom.ReportText(mEntries, TSbomFormat.CycloneDx, False), 'Geprüft: ');
  mEntries[0].Vulnerabilities.Done := True;
  mEntries[1].Vulnerabilities.Done := True;
  mText := TLinterSbom.ReportText(mEntries, TSbomFormat.CycloneDx, False);
  Assert.Contains(mText, 'Geprüft: 0 von ');
  Assert.IsTrue(Pos('Geprüft: 0 von ', mText) > Pos('Komponenten: ', mText), mText);
  Assert.Contains(mText, sLineBreak + sLineBreak);
  Assert.Contains(TLinterSbom.ReportText(mEntries, TSbomFormat.CycloneDx, True), '"vulnerabilities"');
  mEntries := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterSbomTests);

end.
