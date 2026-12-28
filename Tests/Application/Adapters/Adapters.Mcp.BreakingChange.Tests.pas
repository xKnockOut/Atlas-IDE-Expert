/// <summary>Tests von Adapters.Mcp.BreakingChange: Übersetzung von Anfrage, Probe und Bericht.</summary>
/// <remarks>
/// git und Arbeitskopie stellt TFakeWorktreeGit nach; der Arbeitsbereich ist eine Attrappe.</remarks>
unit Adapters.Mcp.BreakingChange.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.FakeWorktreeGit,
  Core.BreakingChange,
  Mcp.Contract.BreakingChange;

type
  /// <summary>Tests der Klasse TMcpBreakingChangeAdapter.</summary>
  [TestFixture]
  TMcpBreakingChangeAdapterTests = class
  private
    /// <summary>Repository mit nachgestelltem git.</summary>
    FGit: TFakeWorktreeGit;
    /// <summary>Host mit dem nachgestellten git und seinem Ordner für die Arbeitskopie.</summary>
    function Host: TBreakingChangeHost;
    /// <summary>Anfrage nach dem Test U.F.M als JSON.</summary>
    function Query: TMcpBreakingChangeQuery;
  public
    /// <summary>Repository mit einer geänderten Unit.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Repository frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>dryRun reicht Test und Ausgangsstand durch und schätzt mit der Dauer eines Baus.</summary>
    [Test]
    procedure PassesQueryAndAnswersJson;
    /// <summary>Die Probe der Anfrage entscheidet; sie bekommt Arbeitskopie, Repository und Test.</summary>
    [Test]
    procedure ProbeOfQueryDecides;
    /// <summary>Abbruch der Anfrage beendet die Suche.</summary>
    [Test]
    procedure PassesCancel;
    /// <summary>Kein Repository: Fehler mit Text, auch wenn JSON gewünscht war.</summary>
    [Test]
    procedure ReportsFailure;
    /// <summary>GitHost: je Lauf ein neuer Ordner im temporären Verzeichnis, keine Probe.</summary>
    [Test]
    procedure GitHostGivesFreshFolders;
    /// <summary>WorkspaceHost: Namen aus dem Index für die Kopplung; ohne tests.affected keine Vorauswahl.</summary>
    [Test]
    procedure WorkspaceHostReadsIndex;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.Impact,
  Atlas.Tests.McpWorkspace,
  Mcp.Contract.TestStates,
  Mcp.Contract.Workspace,
  Adapters.Mcp.BreakingChange,
  Atlas.Common.Testing.Settings;

const
  /// <summary>Geänderte Datei.</summary>
  cPath = 'A.pas';
  /// <summary>Ihr jetziger Text.</summary>
  cNew = 'unit A;'#10'a := 2;'#10'end.';

procedure TMcpBreakingChangeAdapterTests.Setup;
begin
  FGit := TFakeWorktreeGit.Create;
  FGit.Change(cPath, 'unit A;'#10'a := 1;'#10'end.', cNew);
end;

procedure TMcpBreakingChangeAdapterTests.TearDown;
begin
  FreeAndNil(FGit);
end;

function TMcpBreakingChangeAdapterTests.Host: TBreakingChangeHost;
begin
  Result := TMcpBreakingChangeAdapter.GitHost(FGit.Git());
  Result.Worktree :=
    function: string
    begin
      Result := FGit.Worktree;
    end;
end;

function TMcpBreakingChangeAdapterTests.Query: TMcpBreakingChangeQuery;
begin
  Result := Default(TMcpBreakingChangeQuery);
  Result.Root := FGit.Repo;
  Result.Tests := ['U.F.M'];
  Result.Json := True;
end;

procedure TMcpBreakingChangeAdapterTests.PassesQueryAndAnswersJson;
var
  mQuery: TMcpBreakingChangeQuery;
  mFailed: Boolean;
  mText: string;
begin
  mQuery := Query;
  mQuery.Base := 'v1';
  mQuery.DryRun := True;
  mQuery.StepSeconds := 10;
  mText := TMcpBreakingChangeAdapter.New(Host).Run(mQuery, mFailed);
  Assert.IsFalse(mFailed);
  Assert.Contains(mText, '"status":"dryRun"');
  Assert.Contains(mText, '"tests":["U.F.M"]');
  Assert.Contains(mText, '"base":"v1"');
  Assert.Contains(mText, '"estimatedSeconds":30');
end;

procedure TMcpBreakingChangeAdapterTests.ProbeOfQueryDecides;
var
  mQuery: TMcpBreakingChangeQuery;
  mFailed: Boolean;
  mText: string;
begin
  mQuery := Query;
  mQuery.MaxRuns := 10;
  mQuery.Probe :=
    function(const AState: TMcpTestState; out ADetail: string): TMcpTestOutcome
    begin
      Assert.AreEqual(FGit.Worktree, AState.Folder);
      Assert.AreEqual(FGit.Repo, AState.Origin);
      Assert.AreEqual('U.F.M', AState.Tests[0]);
      ADetail := 'Grund';
      Result := TMcpTestOutcome.Green;
      if FGit.Copied(cPath) = cNew then
      begin
        Result := TMcpTestOutcome.Red;
      end;
    end;
  mText := TMcpBreakingChangeAdapter.New(Host).Run(mQuery, mFailed);
  Assert.IsFalse(mFailed);
  Assert.Contains(mText, '"status":"found"');
  Assert.Contains(mText, '"file":"A.pas","line":2');
  Assert.Contains(mText, '"detail":"Grund"');
  mQuery.Json := False;
  Assert.Contains(TMcpBreakingChangeAdapter.New(Host).Run(mQuery, mFailed), 'A.pas:2');
end;

procedure TMcpBreakingChangeAdapterTests.PassesCancel;
var
  mQuery: TMcpBreakingChangeQuery;
  mFailed: Boolean;
begin
  mQuery := Query;
  mQuery.Probe :=
    function(const AState: TMcpTestState; out ADetail: string): TMcpTestOutcome
    begin
      ADetail := '';
      Result := TMcpTestOutcome.Unknown;
    end;
  mQuery.Cancelled :=
    function: Boolean
    begin
      Result := True;
    end;
  Assert.Contains(TMcpBreakingChangeAdapter.New(Host).Run(mQuery, mFailed), '"status":"cancelled"');
  Assert.IsFalse(mFailed);
end;

procedure TMcpBreakingChangeAdapterTests.ReportsFailure;
var
  mFailed: Boolean;
  mText: string;
begin
  FGit.Failing := 'rev-parse';
  mText := TMcpBreakingChangeAdapter.New(Host).Run(Query, mFailed);
  Assert.IsTrue(mFailed);
  Assert.Contains(mText, FGit.Repo);
end;

procedure TMcpBreakingChangeAdapterTests.GitHostGivesFreshFolders;
var
  mHost: TBreakingChangeHost;
  mFirst: string;
begin
  mHost := TMcpBreakingChangeAdapter.GitHost(FGit.Git());
  Assert.IsFalse(Assigned(mHost.Probe));
  mFirst := mHost.Worktree();
  Assert.IsTrue(mFirst.StartsWith(TPath.GetTempPath), mFirst);
  Assert.AreNotEqual(mFirst, mHost.Worktree());
  Assert.IsFalse(TDirectory.Exists(mFirst));
end;

procedure TMcpBreakingChangeAdapterTests.WorkspaceHostReadsIndex;
const
  cKasse = 'unit Kasse;'#10'interface'#10'type'#10'  TKasse = class'#10'    procedure Buchen;'#10'  end;'#10 +
    'implementation'#10'procedure Intern;'#10'begin'#10'end;'#10'end.';
var
  mSettings: TServerSettings;
  mOptions: TImpactOptionsProvider;
  mWorkspace: IMcpWorkspace;
  mHost: TBreakingChangeHost;
  mTests: TTestsSettings;
begin
  mOptions :=
    function(const AUri: string): TImpactOptions
    begin
      Result := TImpactOptions.Default;
    end;
  mSettings := TServerSettings.Default;
  mTests := TTestsSettings.From(mSettings);
  mTests.Affected := False;
  mTests.StoreIn(mSettings);
  mWorkspace := TFakeMcpWorkspace.Create(mSettings);
  mWorkspace.Index.AddUnit(TIndexExtractor.ExtractText(cKasse, 'Kasse.pas', nil, nil, True));
  mHost := TMcpBreakingChangeAdapter.WorkspaceHost(FGit.Git(), mWorkspace, mOptions);
  Assert.IsTrue(mHost.WaitIndex(0));
  Assert.AreEqual('TKasse Buchen', string.Join(' ', mHost.Exported('kasse')));
  Assert.AreEqual(0, Integer(Length(mHost.Exported('Fremd'))));
  Assert.AreEqual(0, Integer(Length(mHost.Reachable(FGit.Repo, nil, nil, ['U.F.M'], nil))));
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpBreakingChangeAdapterTests);

end.
