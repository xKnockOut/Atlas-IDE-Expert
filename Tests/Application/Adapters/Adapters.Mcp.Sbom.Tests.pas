unit Adapters.Mcp.Sbom.Tests;

// Tests des Host-Adapters von get_sbom (#3613): Pfade relativ zum Arbeitsordner, Format, Zieldatei, Trockenlauf
// und der Grund statt einer Stückliste bei unbekanntem Format oder Ziel.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.SbomDiskProject,
  Mcp.Contract.Sbom;

type
  [TestFixture]
  TMcpSbomAdapterTests = class
  private
    FProject: TSbomDiskProject;
    function Query: TMcpSbomQuery;
    function Build(const AQuery: TMcpSbomQuery; out AText, AError: string): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Relative Namen gelten ab dem Arbeitsordner; ohne Projekt dessen einzige Projektdatei.</summary>
    [Test]
    procedure ResolvesPathsAgainstTheWorkingFolder;
    /// <summary>Die Antwort enthält die Zusammenfassung und JSON; die Datei liegt neben der exe.</summary>
    [Test]
    procedure WritesAndSummarizes;
    /// <summary>dryRun schreibt nichts, meldet aber den Namen der Zieldatei.</summary>
    [Test]
    procedure DryRunWritesNothing;
    /// <summary>spdx gibt die SPDX-Datei; ein anderes Format nennt die Auswahl.</summary>
    [Test]
    procedure ChoosesTheFormat;
    /// <summary>Eine Projektgruppe: ein Block je Projekt.</summary>
    [Test]
    procedure GroupGivesBlockPerProject;
    /// <summary>Ziel fehlt oder Konfiguration unbekannt: Grund in AError, kein Text.</summary>
    [Test]
    procedure GivesReasonForUnknownTargetOrConfiguration;
    /// <summary>Mit sbom.vulnerabilities osv enthält die Antwort den Abgleich, als Text und in JSON.</summary>
    [Test]
    procedure VulnerabilitiesFollowTheSetting;
    /// <summary>Stückliste und Abgleich einer Anfrage teilen sich einen Host.</summary>
    [Test]
    procedure OneHostPerRequest;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Sbom.Contract,
  Atlas.Tests.FakeOsv,
  Atlas.Tests.McpWorkspace,
  Mcp.Contract.Workspace,
  Adapters.Mcp.Sbom,
  Adapters.Sbom.Files,
  Core.Sbom;

function DiskFiles: ISbomFiles;
begin
  Result := TSbomDiskFiles.New(nil);
end;

function TestHost: TCoreSbomHost;
begin
  Result := Default(TCoreSbomHost);
  Result.Files := DiskFiles;
end;

procedure TMcpSbomAdapterTests.Setup;
begin
  FProject := TSbomDiskProject.Create;
end;

procedure TMcpSbomAdapterTests.TearDown;
begin
  FreeAndNil(FProject);
end;

function TMcpSbomAdapterTests.Query: TMcpSbomQuery;
begin
  Result := Default(TMcpSbomQuery);
  Result.Root := FProject.Path('Kasse');
end;

function TMcpSbomAdapterTests.Build(const AQuery: TMcpSbomQuery; out AText, AError: string): Boolean;
var
  mWorkspace: IMcpWorkspace;
  mSbom: IMcpSbom;
begin
  mWorkspace := TFakeMcpWorkspace.Create(TServerSettings.Default);
  mSbom := TMcpSbomAdapter.New(mWorkspace, TestHost);
  Result := mSbom.Build(AQuery, AText, AError);
end;

procedure TMcpSbomAdapterTests.ResolvesPathsAgainstTheWorkingFolder;
var
  mQuery: TMcpSbomQuery;
  mText, mError: string;
begin
  mQuery := Query;
  Assert.IsTrue(Build(mQuery, mText, mError), 'ohne Projekt: die Projektdatei im Arbeitsordner; ' + mError);
  Assert.IsTrue(TFile.Exists(TPath.Combine(FProject.ExeFolder, 'Kasse.cdx.json')));
  mQuery.Project := 'Kasse.dproj';
  mQuery.Output := 'Aus' + PathDelim + 'sbom.json';
  Assert.IsTrue(Build(mQuery, mText, mError), mError);
  Assert.IsTrue(TFile.Exists(FProject.Path('Kasse' + PathDelim + 'Aus' + PathDelim + 'sbom.json')),
    'Zieldatei relativ zum Arbeitsordner');
end;

procedure TMcpSbomAdapterTests.WritesAndSummarizes;
var
  mText, mError: string;
  mJson: TJSONObject;
begin
  Assert.IsTrue(Build(Query, mText, mError), mError);
  Assert.Contains(mText, 'Komponenten: ');
  Assert.Contains(mText, 'Kasse.cdx.json');
  mJson := TJSONObject.ParseJSONValue(Copy(mText, Pos('{', mText), MaxInt)) as TJSONObject;
  try
    Assert.IsNotNull(mJson, 'die JSON-Angaben folgen der Zusammenfassung');
    Assert.AreEqual('true', mJson.GetValue('written').Value);
  finally
    mJson.Free;
  end;
end;

procedure TMcpSbomAdapterTests.DryRunWritesNothing;
var
  mQuery: TMcpSbomQuery;
  mText, mError: string;
begin
  mQuery := Query;
  mQuery.DryRun := True;
  Assert.IsTrue(Build(mQuery, mText, mError), mError);
  Assert.Contains(mText, 'dryRun');
  Assert.Contains(mText, 'Kasse.cdx.json');
  Assert.IsFalse(TDirectory.Exists(FProject.ExeFolder));
end;

procedure TMcpSbomAdapterTests.ChoosesTheFormat;
var
  mQuery: TMcpSbomQuery;
  mText, mError: string;
begin
  mQuery := Query;
  mQuery.Format := 'spdx';
  Assert.IsTrue(Build(mQuery, mText, mError), mError);
  Assert.IsTrue(TFile.Exists(TPath.Combine(FProject.ExeFolder, 'Kasse.spdx.json')));
  mQuery.Format := 'xml';
  Assert.IsFalse(Build(mQuery, mText, mError));
  Assert.Contains(mError, 'cyclonedx');
  Assert.Contains(mError, 'spdx');
  Assert.AreEqual('', mText);
end;

procedure TMcpSbomAdapterTests.GroupGivesBlockPerProject;
var
  mQuery: TMcpSbomQuery;
  mText, mError: string;
begin
  mQuery := Query;
  mQuery.Root := FProject.Folder;
  mQuery.Project := 'Gruppe.groupproj';
  mQuery.Output := 'Alle';
  Assert.IsTrue(Build(mQuery, mText, mError), mError);
  Assert.Contains(mText, 'Kasse.cdx.json');
  Assert.Contains(mText, 'Core.cdx.json');
  Assert.IsTrue(TFile.Exists(FProject.Path('Alle' + PathDelim + 'Core.cdx.json')));
end;

procedure TMcpSbomAdapterTests.GivesReasonForUnknownTargetOrConfiguration;
var
  mQuery: TMcpSbomQuery;
  mText, mError: string;
begin
  mQuery := Query;
  mQuery.Project := 'GibtEsNicht.dproj';
  Assert.IsFalse(Build(mQuery, mText, mError));
  Assert.Contains(mError, 'GibtEsNicht');
  mQuery := Query;
  mQuery.Config := 'Gibts';
  Assert.IsFalse(Build(mQuery, mText, mError));
  Assert.Contains(mError, 'Gibts');
  Assert.AreEqual('', mText);
end;

/// <summary>Host mit gespieltem Netzzugriff auf OSV.dev (#3616).</summary>
function OsvHost: TCoreSbomHost;
begin
  Result := TFakeOsv.Host(TRecordingHttp.Create);
end;

procedure TMcpSbomAdapterTests.VulnerabilitiesFollowTheSetting;
var
  mWorkspace: IMcpWorkspace;
  mSbom: IMcpSbom;
  mText, mError: string;
begin
  mWorkspace := TFakeMcpWorkspace.Create(TFakeOsv.SpringSettings(FProject));
  mSbom := TMcpSbomAdapter.New(mWorkspace, OsvHost);
  Assert.IsTrue(mSbom.Build(Query, mText, mError), mError);
  Assert.Contains(mText, 'Geprüft: 1 von ');
  Assert.Contains(mText, '"vulnerabilities": {');
  Assert.IsTrue(Build(Query, mText, mError), mError);
  Assert.DoesNotContain(mText, 'Geprüft: ');
end;

procedure TMcpSbomAdapterTests.OneHostPerRequest;
var
  mWorkspace: IMcpWorkspace;
  mSbom: IMcpSbom;
  mText, mError: string;
  mHosts: Integer;
begin
  mHosts := 0;
  mWorkspace := TFakeMcpWorkspace.Create(TFakeOsv.SpringSettings(FProject));
  mSbom := TMcpSbomAdapter.New(mWorkspace,
    function: TCoreSbomHost
    begin
      Inc(mHosts);
      Result := OsvHost;
    end);
  Assert.IsTrue(mSbom.Build(Query, mText, mError), mError);
  Assert.AreEqual(1, mHosts);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpSbomAdapterTests);

end.
