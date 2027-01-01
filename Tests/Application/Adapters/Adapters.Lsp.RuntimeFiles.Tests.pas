unit Adapters.Lsp.RuntimeFiles.Tests;

// Tests für den Host-Adapter, der atlas.server.runtimeFiles die Laufzeitdateien aus Core gibt (#573): Anfrage an
// Core, Antwort als JSON, Fehler mit Grund, Einstellungen je Projektdatei.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.SbomDiskProject;

type
  [TestFixture]
  TLspRuntimeFilesAdapterTests = class
  private
    FProject: TSbomDiskProject;
    FAsked: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AnswersWithJson;
    [Test]
    procedure AsksSettingsOfTheProject;
    [Test]
    procedure PassesErrorOfCore;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Sbom.Contract,
  Adapters.Lsp.RuntimeFiles,
  Adapters.Sbom.Files,
  Core.RuntimeFiles,
  Lsp.Contract;

function DiskFiles: ISbomFiles;
begin
  Result := TSbomDiskFiles.New(nil);
end;

function Host: TCoreRuntimeFilesHost;
begin
  Result := Default(TCoreRuntimeFilesHost);
  Result.Sbom.Files := DiskFiles;
end;

procedure TLspRuntimeFilesAdapterTests.Setup;
begin
  FProject := TSbomDiskProject.Create;
  FAsked := '';
end;

procedure TLspRuntimeFilesAdapterTests.TearDown;
begin
  FreeAndNil(FProject);
  FAsked := '';
end;

function Request(const AProject: string): TLspRuntimeFilesRequest;
begin
  Result := Default(TLspRuntimeFilesRequest);
  Result.Project := AProject;
end;

procedure TLspRuntimeFilesAdapterTests.AnswersWithJson;
var
  mAdapter: ILspRuntimeFiles;
  mJson, mError: string;
begin
  FProject.Add('Kasse' + PathDelim + 'Bin' + PathDelim + 'Win32' + PathDelim + 'Release' + PathDelim + 'helper.dll',
    'x');
  mAdapter := TLspRuntimeFilesAdapter.New(
    function(const AProject: string): TServerSettings
    begin
      Result := TServerSettings.Default;
    end, Host);
  Assert.IsTrue(mAdapter.Run(Request(FProject.ProjectFile), mJson, mError), mError);
  Assert.Contains(mJson, '"entries"');
  Assert.Contains(mJson, 'helper.dll');
end;

procedure TLspRuntimeFilesAdapterTests.AsksSettingsOfTheProject;
var
  mAdapter: ILspRuntimeFiles;
  mJson, mError: string;
begin
  mAdapter := TLspRuntimeFilesAdapter.New(
    function(const AProject: string): TServerSettings
    begin
      FAsked := AProject;
      Result := TServerSettings.Default;
    end, Host);
  Assert.IsTrue(mAdapter.Run(Request(FProject.ProjectFile), mJson, mError), mError);
  Assert.AreEqual(FProject.ProjectFile, FAsked);
end;

procedure TLspRuntimeFilesAdapterTests.PassesErrorOfCore;
var
  mAdapter: ILspRuntimeFiles;
  mJson, mError: string;
begin
  mAdapter := TLspRuntimeFilesAdapter.New(
    function(const AProject: string): TServerSettings
    begin
      Result := TServerSettings.Default;
    end, Host);
  Assert.IsFalse(mAdapter.Run(Request(FProject.Path('Gibt' + PathDelim + 'Es.dproj')), mJson, mError));
  Assert.AreNotEqual('', mError);
  Assert.AreEqual('', mJson);
end;

end.
