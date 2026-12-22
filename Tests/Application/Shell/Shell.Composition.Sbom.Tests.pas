unit Shell.Composition.Sbom.Tests;

// Tests der Komposition der Stückliste (#3613): Der Host bringt den Dateizugriff der Platte mit; über ihn bildet
// Core.Sbom die Stückliste eines Projekts auf der Platte, auch ohne Delphi-Installation.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.SbomDiskProject,
  Core.Sbom;

type
  [TestFixture]
  TShellSbomTests = class
  private
    FProject: TSbomDiskProject;
    FRunners: Integer;
    /// <summary>Der Host, wie die Shell ihn zusammensetzt.</summary>
    function Host: TCoreSbomHost;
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
    /// <summary>Der Host bringt Netzzugriff und Zwischenspeicher für den Abgleich mit OSV.dev mit (#3616); den
    /// Prozessläufer verlangt er erst, wenn der Netzzugriff gebraucht wird.</summary>
    [Test]
    procedure HostBringsNetworkAccessAndCache;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Sbom.Contract,
  Atlas.VersionControl.Repository.Contract,
  Core.Workspace.Setup,
  Shell.Composition.Sbom;

function TShellSbomTests.Host: TCoreSbomHost;
begin
  Result := TShellSbom.Host(Default(TCoreWorkspaceFactories),
    function: IAtlasVcsRunner
    begin
      Inc(FRunners);
      Result := nil;
    end);
end;

procedure TShellSbomTests.Setup;
begin
  FRunners := 0;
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
  mHost := Host;
  Assert.IsTrue(Assigned(mHost.Files));
  Assert.IsFalse(Assigned(mHost.Clock), 'ohne Uhr: die des Rechners');
  mFiles := mHost.Files();
  Assert.IsTrue(mFiles.FileExists(FProject.ProjectFile));
  Assert.IsFalse(mFiles.FileExists(FProject.Path('gibt-es-nicht.dproj')));
  Assert.IsTrue(mFiles.FolderExists(FProject.Folder));
  mFiles := nil;
end;

procedure TShellSbomTests.HostBringsNetworkAccessAndCache;
var
  mHost: TCoreSbomHost;
  mResponse, mError: string;
begin
  mHost := Host;
  Assert.IsNotNull(mHost.Http);
  Assert.IsTrue(Assigned(mHost.Repository));
  Assert.AreEqual(0, FRunners);
  Assert.AreEqual(Ord(TSbomHttpOutcome.Unreachable), Ord(mHost.Http.Post('', '', 1, mResponse, mError)),
    'ohne Prozessläufer');
  Assert.AreEqual(1, FRunners);
  mHost.Http.Post('', '', 1, mResponse, mError);
  Assert.AreEqual(1, FRunners, 'der Ausfall ist gemerkt');
  Assert.IsNotNull(mHost.Cache());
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
  Assert.IsTrue(TCoreSbom.Run(mRequest, TServerSettings.Default, Host, mEntries, mError), mError);
  Assert.AreEqual(1, Integer(Length(mEntries)));
  Assert.AreEqual('Kasse', mEntries[0].Document.Root.Name);
  Assert.IsTrue(mEntries[0].Document.Timestamp > 0, 'Zeitstempel der Uhr des Rechners');
  mEntries := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellSbomTests);

end.
