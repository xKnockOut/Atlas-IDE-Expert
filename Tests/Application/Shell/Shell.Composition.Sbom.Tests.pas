unit Shell.Composition.Sbom.Tests;

// Tests der Komposition der Stückliste (#3613): Der Host bringt den Dateizugriff der Platte mit; über ihn bildet
// Core.Sbom die Stückliste eines Projekts auf der Platte, auch ohne Delphi-Installation.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.SbomDiskProject;

type
  [TestFixture]
  TShellSbomTests = class
  private
    FProject: TSbomDiskProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Der Dateizugriff ist da und liest die Platte; der Host kennt weder Uhr noch feste Installation.
    /// </summary>
    [Test]
    procedure HostBringsDiskAccess;
    /// <summary>Mit diesem Host entsteht die Stückliste eines Projekts auf der Platte.</summary>
    [Test]
    procedure HostBuildsSbomOfProjectOnDisk;
    /// <summary>Der Host bringt den Netzzugriff für --vulnerabilities mit (curl, #3616); erzeugen startet nichts.
    /// </summary>
    [Test]
    procedure HostBringsNetworkAccess;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Sbom.Contract,
  Core.Sbom,
  Shell.Composition.Sbom;

procedure TShellSbomTests.Setup;
begin
  FProject := TSbomDiskProject.Create;
end;

procedure TShellSbomTests.TearDown;
begin
  FreeAndNil(FProject);
end;

procedure TShellSbomTests.HostBringsDiskAccess;
var
  mHost: TCoreSbomHost;
  mFiles: ISbomFiles;
begin
  mHost := TShellSbom.Host;
  Assert.IsTrue(Assigned(mHost.Files));
  Assert.IsFalse(Assigned(mHost.Clock), 'ohne Uhr: die des Rechners');
  mFiles := mHost.Files();
  Assert.IsTrue(mFiles.FileExists(FProject.ProjectFile));
  Assert.IsFalse(mFiles.FileExists(FProject.Path('gibt-es-nicht.dproj')));
  Assert.IsTrue(mFiles.FolderExists(FProject.Folder));
  mFiles := nil;
end;

procedure TShellSbomTests.HostBringsNetworkAccess;
var
  mHost: TCoreSbomHost;
begin
  mHost := TShellSbom.Host;
  Assert.IsTrue(Assigned(mHost.Http));
  Assert.IsNotNull(mHost.Http());
end;

procedure TShellSbomTests.HostBuildsSbomOfProjectOnDisk;
var
  mRequest: TCoreSbomRequest;
  mEntries: TArray<TCoreSbomEntry>;
  mError: string;
begin
  mRequest := Default(TCoreSbomRequest);
  mRequest.Target := FProject.ProjectFile;
  mRequest.DryRun := True;
  Assert.IsTrue(TCoreSbom.Run(mRequest, TServerSettings.Default, TShellSbom.Host, mEntries, mError), mError);
  Assert.AreEqual(1, Integer(Length(mEntries)));
  Assert.AreEqual('Kasse', mEntries[0].Document.Root.Name);
  Assert.IsTrue(mEntries[0].Document.Timestamp > 0, 'Zeitstempel der Uhr des Rechners');
  mEntries := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellSbomTests);

end.
