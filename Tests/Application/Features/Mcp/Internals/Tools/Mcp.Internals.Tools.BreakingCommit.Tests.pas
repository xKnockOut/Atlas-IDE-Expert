/// <summary>Tests von Mcp.Internals.Tools.BreakingCommit: Argumente und Antwort von find_breaking_commit (#3932).</summary>
unit Mcp.Internals.Tools.BreakingCommit.Tests;

// Tests des Werkzeugs find_breaking_commit (#3932) über eine Attrappe des Hosts: Argumente kommen als Anfrage an
// (Vorgaben für dryRun, maxSteps und Format; Tests als Liste oder einzelner Name), fehlende Tests und maxSteps
// außerhalb des Bereichs sind Fehler, ein Fehler des Laufs ist ein Fehler des Werkzeugs.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests des Werkzeugs find_breaking_commit.</summary>
  [TestFixture]
  TMcpBreakingCommitToolTests = class
  private
    /// <summary>Arbeitsordner.</summary>
    FFolder: string;
  public
    /// <summary>Arbeitsordner mit einem Testprojekt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Entfernt den Arbeitsordner.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne dryRun bringt die Anfrage Probe und Abbruch mit, mit dryRun nur den Abbruch.</summary>
    [Test]
    procedure QueryCarriesProbeAndCancel;
    /// <summary>Vorgaben: kein dryRun, maxSteps 20, Text; Arbeitsordner als Root.</summary>
    [Test]
    procedure PassesArgumentsWithDefaults;
    /// <summary>Alle Argumente gesetzt, ein einzelner Testname als Zeichenkette.</summary>
    [Test]
    procedure PassesAllArguments;
    /// <summary>Ohne tests und mit maxSteps außerhalb 1..50: Fehler, der Host wird nicht gefragt.</summary>
    [Test]
    procedure RejectsMissingTestsAndBadMaxSteps;
    /// <summary>Fehler des Laufs: Fehler des Werkzeugs mit dem Text des Hosts.</summary>
    [Test]
    procedure ReportsFailedRun;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Tests.FakeTestProject,
  Atlas.Tests.TempFolder,
  Mcp.Internals.Paths,
  Mcp.Internals.Server,
  Mcp.Internals.Tools.Context,
  Mcp.Contract.BreakingCommit,
  Mcp.Internals.Tools.BreakingCommit;

type
  /// <summary>Attrappe des Hosts: merkt sich die Anfrage und antwortet mit festem Text.</summary>
  TFakeBreakingCommits = class(TInterfacedObject, IMcpBreakingCommits)
  public
    /// <summary>Zahl der Aufrufe.</summary>
    Calls: Integer;
    /// <summary>Letzte Anfrage.</summary>
    Query: TMcpBreakingCommitQuery;
    /// <summary>Was Run als AFailed meldet.</summary>
    Failed: Boolean;
    /// <inheritdoc/>
    function Run(const AQuery: TMcpBreakingCommitQuery; out AFailed: Boolean): string;
  end;

function TFakeBreakingCommits.Run(const AQuery: TMcpBreakingCommitQuery; out AFailed: Boolean): string;
begin
  Inc(Calls);
  Query := AQuery;
  AFailed := Failed;
  Result := 'Antwort';
end;

/// <summary>Ruft find_breaking_commit im Arbeitsordner ARoot mit AArguments (JSON-Text) auf; False bei einem Fehler
/// des Werkzeugs.</summary>
function Invoke(const ARoot: string; const AFake: TFakeBreakingCommits; const AArguments: string;
  out AText: string): Boolean;
var
  mServer: TMcpServer;
  mGuard: TMcpPathGuard;
  mContext: TMcpToolContext;
  mArguments: TJSONObject;
begin
  mGuard := nil;
  mServer := TMcpServer.Create('Atlas', '0');
  try
    mGuard := TMcpPathGuard.Create(ARoot);
    mContext := Default(TMcpToolContext);
    mContext.Server := mServer;
    mContext.Guard := mGuard;
    mContext.Root := ARoot;
    mContext.Adapters.BreakingCommits := AFake;
    RegisterBreakingCommitTool(mContext);
    mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONObject;
    try
      Result := mServer.InvokeTool('find_breaking_commit', mArguments, AText);
    finally
      mArguments.Free;
    end;
  finally
    mServer.Free;
    mGuard.Free;
  end;
end;

procedure TMcpBreakingCommitToolTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-breaking-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TFakeTestProject.Write(FFolder, TFakeTestProject.cExeOutput);
end;

procedure TMcpBreakingCommitToolTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

procedure TMcpBreakingCommitToolTests.QueryCarriesProbeAndCancel;
var
  mFake: TFakeBreakingCommits;
  mKeep: IMcpBreakingCommits;
  mText: string;
begin
  mFake := TFakeBreakingCommits.Create;
  mKeep := mFake;
  Assert.IsTrue(Invoke(FFolder, mFake, '{"tests":"U.F.M","project":"Pruefung"}', mText), mText);
  Assert.IsTrue(Assigned(mFake.Query.Probe));
  Assert.IsFalse(mFake.Query.Cancelled());
  Assert.IsTrue(Invoke(FFolder, mFake, '{"tests":"U.F.M","dryRun":true}', mText), mText);
  Assert.IsFalse(Assigned(mFake.Query.Probe));
  Assert.IsTrue(Assigned(mFake.Query.Cancelled));
end;

procedure TMcpBreakingCommitToolTests.PassesArgumentsWithDefaults;
var
  mFake: TFakeBreakingCommits;
  mKeep: IMcpBreakingCommits;
  mText: string;
begin
  mFake := TFakeBreakingCommits.Create;
  mKeep := mFake;
  Assert.IsTrue(Invoke(FFolder, mFake, '{"tests":["U.F.M", " U.F.N "]}', mText), mText);
  Assert.AreEqual('Antwort', mText);
  Assert.AreEqual(FFolder, mFake.Query.Root);
  Assert.AreEqual(2, Integer(Length(mFake.Query.Tests)));
  Assert.AreEqual('U.F.N', mFake.Query.Tests[1]);
  Assert.IsFalse(mFake.Query.DryRun);
  Assert.AreEqual(20, mFake.Query.MaxSteps);
  Assert.IsFalse(mFake.Query.Json);
  Assert.AreEqual('', mFake.Query.Good);
end;

procedure TMcpBreakingCommitToolTests.PassesAllArguments;
var
  mFake: TFakeBreakingCommits;
  mKeep: IMcpBreakingCommits;
  mText: string;
begin
  mFake := TFakeBreakingCommits.Create;
  mKeep := mFake;
  Assert.IsTrue(Invoke(FFolder, mFake, '{"tests":"U.F.M","good":"v2.4.2","bad":"main","project":"Tests/T.dproj",' +
    '"maxSteps":5,"dryRun":true,"format":"json"}', mText), mText);
  Assert.AreEqual('U.F.M', mFake.Query.Tests[0]);
  Assert.AreEqual('v2.4.2', mFake.Query.Good);
  Assert.AreEqual('main', mFake.Query.Bad);
  Assert.AreEqual('Tests/T.dproj', mFake.Query.Project);
  Assert.AreEqual(5, mFake.Query.MaxSteps);
  Assert.IsTrue(mFake.Query.DryRun);
  Assert.IsTrue(mFake.Query.Json);
end;

procedure TMcpBreakingCommitToolTests.RejectsMissingTestsAndBadMaxSteps;
var
  mFake: TFakeBreakingCommits;
  mKeep: IMcpBreakingCommits;
  mText: string;
begin
  mFake := TFakeBreakingCommits.Create;
  mKeep := mFake;
  Assert.IsFalse(Invoke(FFolder, mFake, '{}', mText));
  Assert.Contains(mText, 'tests');
  Assert.IsFalse(Invoke(FFolder, mFake, '{"tests":["U.F.M"],"maxSteps":0}', mText));
  Assert.Contains(mText, 'maxSteps');
  Assert.IsFalse(Invoke(FFolder, mFake, '{"tests":["U.F.M"],"maxSteps":51}', mText));
  Assert.IsFalse(Invoke(FFolder, mFake, '{"tests":["U.F.M"],"format":"xml"}', mText));
  Assert.AreEqual(0, mFake.Calls);
end;

procedure TMcpBreakingCommitToolTests.ReportsFailedRun;
var
  mFake: TFakeBreakingCommits;
  mKeep: IMcpBreakingCommits;
  mText: string;
begin
  mFake := TFakeBreakingCommits.Create;
  mKeep := mFake;
  mFake.Failed := True;
  Assert.IsFalse(Invoke(FFolder, mFake, '{"tests":["U.F.M"]}', mText));
  Assert.AreEqual('Antwort', mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpBreakingCommitToolTests);

end.
