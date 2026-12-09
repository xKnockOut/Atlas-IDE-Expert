unit Adapters.Mcp.AffectedTests.Tests;

// Tests für den Host-Adapter zwischen get_affected_tests und dem Host: Mit tests.affected = false, unbekanntem
// Format und ohne Arbeitskopie kommt der Grund statt eines Berichts.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Configuration.Contract;

type
  [TestFixture]
  TMcpAffectedTestsAdapterTests = class
  private
    FFolder: string;
    function Report(const ASettings: TServerSettings; const AFormat: string; out AError: string): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OffGivesReason;
    [Test]
    procedure UnknownFormatGivesChoice;
    [Test]
    procedure WithoutWorkingCopyGivesReason;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Semantics.Impact,
  Mcp.Contract.AffectedTests,
  Mcp.Contract.Workspace,
  Adapters.Mcp.AffectedTests,
  Core.AffectedTests,
  Core.VersionControlChanges,
  Atlas.Tests.McpWorkspace,
  Atlas.Tests.TempFolder,
  Shell.Composition.Platform;

function PlatformAccess: TCoreVcsAccess;
begin
  Result := TShellPlatformAdapters.VcsAccess;
end;

function DefaultImpactOptions(const AUri: string): TImpactOptions;
begin
  Result := TImpactOptions.Default;
end;

{ TMcpAffectedTestsAdapterTests }

procedure TMcpAffectedTestsAdapterTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-McpAffected-' + IntToStr(Random(MaxInt)));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TMcpAffectedTestsAdapterTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

function TMcpAffectedTestsAdapterTests.Report(const ASettings: TServerSettings; const AFormat: string;
  out AError: string): Boolean;
var
  mWorkspace: IMcpWorkspace;
  mTests: IMcpAffectedTests;
  mQuery: TMcpAffectedQuery;
  mText: string;
begin
  mWorkspace := TFakeMcpWorkspace.Create(ASettings);
  mTests := TMcpAffectedTestsAdapter.New(mWorkspace, PlatformAccess, DefaultImpactOptions);
  mQuery := Default(TMcpAffectedQuery);
  mQuery.Root := FFolder;
  mQuery.IncludeUncommitted := True;
  mQuery.Format := AFormat;
  Result := mTests.Report(mQuery, mText, AError);
  Assert.AreEqual('', mText, 'kein Bericht');
end;

procedure TMcpAffectedTestsAdapterTests.OffGivesReason;
var
  mSettings: TServerSettings;
  mError: string;
begin
  mSettings := TServerSettings.Default;
  mSettings.Tests.Affected := False;
  Assert.IsFalse(Report(mSettings, '', mError));
  Assert.AreEqual(TCoreAffectedTests.OffMessage, mError);
end;

procedure TMcpAffectedTestsAdapterTests.UnknownFormatGivesChoice;
var
  mSettings: TServerSettings;
  mError: string;
begin
  mSettings := TServerSettings.Default;
  mSettings.Tests.Affected := True;
  Assert.IsFalse(Report(mSettings, 'xml', mError));
  Assert.Contains(mError, 'dunitx');
end;

procedure TMcpAffectedTestsAdapterTests.WithoutWorkingCopyGivesReason;
var
  mSettings: TServerSettings;
  mError: string;
begin
  mSettings := TServerSettings.Default;
  mSettings.Tests.Affected := True;
  Assert.IsFalse(Report(mSettings, 'json', mError));
  Assert.Contains(mError, 'SVN');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpAffectedTestsAdapterTests);

end.
