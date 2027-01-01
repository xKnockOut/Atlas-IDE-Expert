unit Shell.Composition.RuntimeFiles.Tests;

// Tests der Komposition der Laufzeitdateien (#573): Der Host bringt den Dateizugriff der Stückliste und die
// Suchordner des Rechners mit; über ihn ermittelt Core die Laufzeitdateien eines Projekts auf der Platte.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.SbomDiskProject;

type
  [TestFixture]
  TShellRuntimeFilesTests = class
  private
    FProject: TSbomDiskProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure HostBringsFilesAndSearch;
    [Test]
    procedure HostFindsRuntimeFilesOfProjectOnDisk;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Core.RuntimeFiles,
  Shell.Composition.RuntimeFiles;

procedure TShellRuntimeFilesTests.Setup;
begin
  FProject := TSbomDiskProject.Create;
end;

procedure TShellRuntimeFilesTests.TearDown;
begin
  FreeAndNil(FProject);
end;

procedure TShellRuntimeFilesTests.HostBringsFilesAndSearch;
var
  mHost: TCoreRuntimeFilesHost;
begin
  mHost := TShellRuntimeFiles.Host(nil);
  Assert.IsTrue(Assigned(mHost.Sbom.Files));
  Assert.IsTrue(Assigned(mHost.Search));
  Assert.IsTrue(mHost.Sbom.Files().FileExists(FProject.ProjectFile));
end;

procedure TShellRuntimeFilesTests.HostFindsRuntimeFilesOfProjectOnDisk;
var
  mRequest: TCoreRuntimeFilesRequest;
  mEntries: TArray<TCoreRuntimeFilesEntry>;
  mError: string;
begin
  FProject.Add('Kasse' + PathDelim + 'Bin' + PathDelim + 'Win32' + PathDelim + 'Release' + PathDelim + 'helper.dll',
    'x');
  mRequest := Default(TCoreRuntimeFilesRequest);
  mRequest.Target := FProject.ProjectFile;
  Assert.IsTrue(TCoreRuntimeFiles.Run(mRequest, TServerSettings.Default, TShellRuntimeFiles.Host(nil), mEntries,
    mError),
    mError);
  Assert.AreEqual(1, Integer(Length(mEntries)));
  Assert.AreEqual('helper.dll', mEntries[0].Items[0].Info.Name);
  mEntries := nil;
end;

end.
