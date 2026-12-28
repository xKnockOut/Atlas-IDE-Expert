/// <summary>Tests des Abgleichs der Stücklisten nach den Einstellungen (#3616).</summary>
unit Core.Sbom.Vulnerabilities.Tests;

// Tests des Abgleichs mit OSV.dev nach den Einstellungen (#3616, Core.Sbom.Vulnerabilities): Ausgeschaltet entsteht weder
// Netzzugriff noch Zwischenspeicher; eingeschaltet gelten Frist, Zwischenspeicher und Uhr des Hosts.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Sbom.Contract,
  Atlas.Tests.FakeOsv,
  Atlas.Tests.SbomDiskProject,
  Core.Sbom;

type
  /// <summary>Tests von TCoreSbomVulnerabilities mit gespieltem Netzzugriff.</summary>
  [TestFixture]
  TCoreSbomVulnerabilitiesTests = class
  private
    FProject: TSbomDiskProject;
    FHttp: TRecordingHttp;
    FHold: ISbomHttp;
    /// <summary>Stücklisten des Projekts nach Apply mit ASettings und AHost.</summary>
    function EntriesOf(const ASettings: TServerSettings; const AHost: TCoreSbomHost): TArray<TCoreSbomEntry>;
  public
    /// <summary>Legt das Projekt auf der Platte an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Löscht es.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Mit der Vorgabe (off) geht nichts hinaus; Done bleibt False.</summary>
    [Test]
    procedure OffTouchesNothing;
    /// <summary>Mit osv steht der Abgleich im Eintrag, in Text und JSON; das Zeitlimit ist das der Berichte.</summary>
    [Test]
    procedure OsvFillsTheEntries;
    /// <summary>vulnerabilityCacheHours und die Uhr des Hosts bestimmen, wann neu gefragt wird.</summary>
    [Test]
    procedure CacheHoursComeFromTheSettings;
    /// <summary>Ein Host ohne Netzzugriff und Zwischenspeicher meldet „nicht geprüft“.</summary>
    [Test]
    procedure HostWithoutNetworkSaysSo;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Core.Sbom.Vulnerabilities,
  Atlas.Common.Sbom.Settings;

procedure TCoreSbomVulnerabilitiesTests.Setup;
begin
  FProject := TSbomDiskProject.Create;
  FHttp := TRecordingHttp.Create;
  FHold := FHttp;
end;

procedure TCoreSbomVulnerabilitiesTests.TearDown;
begin
  FHttp := nil;
  FHold := nil;
  FreeAndNil(FProject);
end;

function TCoreSbomVulnerabilitiesTests.EntriesOf(const ASettings: TServerSettings;
  const AHost: TCoreSbomHost): TArray<TCoreSbomEntry>;
var
  mRequest: TCoreSbomRequest;
  mError: string;
begin
  mRequest := Default(TCoreSbomRequest);
  mRequest.Target := FProject.ProjectFile;
  mRequest.DryRun := True;
  Assert.IsTrue(TCoreSbom.Run(mRequest, ASettings, AHost, Result, mError), mError);
  TCoreSbomVulnerabilities.Apply(ASettings, AHost, Result);
end;

procedure TCoreSbomVulnerabilitiesTests.OffTouchesNothing;
var
  mSettings: TServerSettings;
  mSbom: TSbomSettings;
  mEntries: TArray<TCoreSbomEntry>;
begin
  mSettings := TFakeOsv.SpringSettings(FProject);
  mSbom := TSbomSettings.From(mSettings);
  mSbom.Vulnerabilities := TSbomSettings.Default.Vulnerabilities;
  mSbom.StoreIn(mSettings);
  mEntries := EntriesOf(mSettings, TFakeOsv.Host(FHold));
  Assert.IsFalse(mEntries[0].Vulnerabilities.Done);
  Assert.AreEqual(0, Integer(FHttp.Bodies.Count));
  mEntries := nil;
end;

procedure TCoreSbomVulnerabilitiesTests.OsvFillsTheEntries;
var
  mEntries: TArray<TCoreSbomEntry>;
begin
  FHttp.Say('spring', TFakeOsv.cSpringHit);
  mEntries := EntriesOf(TFakeOsv.SpringSettings(FProject), TFakeOsv.Host(FHold));
  Assert.IsTrue(mEntries[0].Vulnerabilities.Done);
  Assert.Contains(mEntries[0].Summary(TSbomFormat.CycloneDx), 'GHSA-spring  kritisch  Remote code execution');
  Assert.Contains(mEntries[0].Json(TSbomFormat.CycloneDx), '"id": "GHSA-spring"');
  Assert.AreEqual(1, Integer(FHttp.Timeouts.Count));
  Assert.IsTrue(FHttp.Timeouts[0] <= TCoreSbomVulnerabilities.cReportTimeoutSeconds * MSecsPerSec);
  Assert.IsTrue(FHttp.Timeouts[0] > TCoreSbomVulnerabilities.cGuardTimeoutSeconds * MSecsPerSec,
    'Zeitlimit der Berichte');
  mEntries := nil;
end;

/// <summary>AHost mit der festen Uhr ANow.</summary>
function HostAt(const AHost: TCoreSbomHost; ANow: TDateTime): TCoreSbomHost;
begin
  Result := AHost;
  Result.Clock :=
    function: TDateTime
    begin
      Result := ANow;
    end;
end;

procedure TCoreSbomVulnerabilitiesTests.CacheHoursComeFromTheSettings;
var
  mSettings: TServerSettings;
  mSbom: TSbomSettings;
  mHost: TCoreSbomHost;
  mDay: TDateTime;
begin
  mSettings := TFakeOsv.SpringSettings(FProject);
  mSbom := TSbomSettings.From(mSettings);
  mSbom.VulnerabilityCacheHours := 2;
  mSbom.StoreIn(mSettings);
  mHost := TFakeOsv.Host(FHold, TMemoryVulnerabilityCache.Create);
  mDay := EncodeDate(2026, 12, 15);
  EntriesOf(mSettings, HostAt(mHost, mDay));
  EntriesOf(mSettings, HostAt(mHost, IncHour(mDay)));
  Assert.AreEqual(1, Integer(FHttp.Bodies.Count));
  EntriesOf(mSettings, HostAt(mHost, IncHour(mDay, 2)));
  Assert.AreEqual(2, Integer(FHttp.Bodies.Count));
end;

procedure TCoreSbomVulnerabilitiesTests.HostWithoutNetworkSaysSo;
var
  mEntries: TArray<TCoreSbomEntry>;
begin
  mEntries := EntriesOf(TFakeOsv.SpringSettings(FProject), TSbomDiskProject.DiskHost);
  Assert.AreEqual(Ord(TSbomCheckState.Failed), Ord(mEntries[0].Vulnerabilities.Checks[0].State));
  Assert.AreNotEqual('', mEntries[0].Vulnerabilities.FirstError);
  mEntries := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreSbomVulnerabilitiesTests);

end.
