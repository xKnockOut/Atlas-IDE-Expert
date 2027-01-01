unit Adapters.Mcp.CommitMessage.Tests;

// Tests für den Host-Adapter zwischen suggest_commit_message und dem Host (#2587): Ohne Arbeitskopie kommt der
// Grund statt eines Vorschlags. Den Vorschlag selbst prüft Core.CommitMessage.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpCommitMessageAdapterTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutWorkingCopyGivesReason;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Mcp.Contract.CommitMessage,
  Mcp.Contract.Workspace,
  Adapters.Mcp.CommitMessage,
  Core.VersionControlChanges,
  Atlas.Tests.McpWorkspace,
  Atlas.Tests.TempFolder,
  Shell.Composition.Platform;

function PlatformAccess: TCoreVcsAccess;
begin
  Result := TShellPlatformAdapters.VcsAccess(nil);
end;

{ TMcpCommitMessageAdapterTests }

procedure TMcpCommitMessageAdapterTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-McpCommit-' + IntToStr(Random(MaxInt)));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TMcpCommitMessageAdapterTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

procedure TMcpCommitMessageAdapterTests.WithoutWorkingCopyGivesReason;
var
  mWorkspace: IMcpWorkspace;
  mAdapter: IMcpCommitMessage;
  mQuery: TMcpCommitMessageQuery;
  mText, mError: string;
begin
  mWorkspace := TFakeMcpWorkspace.Create(TServerSettings.Default);
  mAdapter := TMcpCommitMessageAdapter.New(mWorkspace, PlatformAccess);
  mQuery.Root := FFolder;
  mQuery.Title := 'Titel';
  Assert.IsFalse(mAdapter.Suggest(mQuery, mText, mError));
  Assert.AreEqual('', mText, 'kein Vorschlag');
  Assert.Contains(mError, 'SVN');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpCommitMessageAdapterTests);

end.
