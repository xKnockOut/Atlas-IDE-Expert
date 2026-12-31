unit Atlas.IDE.VersionControl.MergeRisks.Internals.Plan.Tests;

// Prüflauf und Entscheidungen der Merge-Risiken ohne Prozess (#3637): Aufruf des Servers, Bericht aus JSON, Fehler des
// Laufs und was je Auslöser folgt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasMergeRisksPlanTests = class
  public
    [Test]
    procedure ServerIsAskedForJson;
    [Test]
    procedure OtherBranchIsNamed;
    [Test]
    procedure GroupOfSameWorkingCopyIsChecked;
    [Test]
    procedure ReportHasFullPathsAndCommits;
    [Test]
    procedure ReportStates;
    [Test]
    procedure UnreadableReportFails;
    [Test]
    procedure CheckReadsReportOfAnyExitCode;
    [Test]
    procedure CheckNamesWhyItFailed;
    [Test]
    procedure RisksAlwaysShowBar;
    [Test]
    procedure CleanBranchIsMergedOnlyOnCommand;
    [Test]
    procedure UncheckedStateAsksBeforeMerge;
    [Test]
    procedure ProviderPassesThrough;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.MergeRisks.Contract,
  Atlas.IDE.VersionControl.MergeRisks.Internals.Plan,
  Atlas.IDE.VersionControl.MergeRisks.Providers.Plan;

const
  cCleanReport = '{"status":"done","branch":"feature/x","target":"origin/main","conflicts":[],' +
    '"checked":["Src/A.pas","Src/B.pas"],"checkAvailable":true,"findings":[],"milliseconds":12}';
  cRiskReport = '{"status":"done","branch":"feature/x","target":"origin/main","conflicts":["Src/Alt.pas"],' +
    '"checked":["Src/A.pas"],"checkAvailable":true,"findings":[{"path":"Src/Kasse/Bon.pas","line":42,' +
    '"rule":"argument-count","name":"Druck","message":"Zu wenig Argumente","commit":"1a2b3c4",' +
    '"commitTitle":"Druck: Kopien"}],"milliseconds":12}';

type
  /// <summary>Ersatz für den Prozess: merkt sich den Aufruf und liefert ein festes Ergebnis.</summary>
  TFakeRunner = class(TInterfacedObject, IAtlasVcsRunner)
  public
    FResult: TAtlasVcsRunResult;
    FExecutable: string;
    FArguments: TArray<string>;
    FFolder: string;
    FTimeoutMs: Cardinal;
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

function TFakeRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  FExecutable := AExecutable;
  FArguments := AArguments;
  FFolder := AWorkingDir;
  FTimeoutMs := ATimeoutMs;
  Result := FResult;
end;

function Root: string;
begin
  Result := PathDelim + 'Repo';
end;

function Target: TAtlasVcsMergeTarget;
begin
  Result := TAtlasVcsMergeTarget.Empty;
  Result.State := TAtlasVcsMergeState.Ready;
  Result.Root := Root;
  Result.Branch := 'feature/x';
  Result.Head := 'aaaa';
  Result.CheckedOut := True;
  Result.MainBranch := 'main';
  Result.Remote := 'origin';
  Result.Revision := 'bbbb';
end;

function Request: TAtlasMergeRiskRequest;
begin
  Result := Default(TAtlasMergeRiskRequest);
  Result.Server := 'C:\Atlas\AtlasServer.exe';
  Result.Project := 'C:\Repo\Kasse.groupproj';
  Result.Language := 'de';
  Result.Target := Target;
end;

/// <summary>Bericht zu AJson unter Root.</summary>
function ReportOf(const AJson: string): TAtlasMergeRiskReport;
begin
  Result := TAtlasMergeRisksPlan.ReportOf(AJson, Root);
end;

/// <summary>Prüflauf mit dem Prozessergebnis AResult.</summary>
function CheckWith(const AResult: TAtlasVcsRunResult): TAtlasMergeRiskReport;
var
  mFake: TFakeRunner;
  mRunner: IAtlasVcsRunner;
begin
  mFake := TFakeRunner.Create;
  mRunner := mFake;
  mFake.FResult := AResult;
  Result := TAtlasMergeRisksPlan.Check(mRunner, Request);
end;

function Next(ATrigger: TAtlasMergeRiskTrigger; const AReport: TAtlasMergeRiskReport): TAtlasMergeRiskNext;
begin
  Result := TAtlasMergeRisksPlan.Next(ATrigger, Target, AReport);
end;

{ TAtlasMergeRisksPlanTests }

procedure TAtlasMergeRisksPlanTests.ServerIsAskedForJson;
var
  mRequest: TAtlasMergeRiskRequest;
begin
  // Der volle Ref, damit ein Tag „origin/main“ oder „main“ nicht vorgeht.
  mRequest := Request;
  Assert.AreEqual('--check|C:\Repo\Kasse.groupproj|--merge-risks|refs/remotes/origin/main|--format|json|--locale|de',
    string.Join('|', TAtlasMergeRisksPlan.Arguments(mRequest)));
  mRequest.Target.Remote := '';
  Assert.AreEqual('refs/heads/main', TAtlasMergeRisksPlan.Arguments(mRequest)[3]);
end;

procedure TAtlasMergeRisksPlanTests.OtherBranchIsNamed;
var
  mRequest: TAtlasMergeRiskRequest;
begin
  mRequest := Request;
  mRequest.Target.CheckedOut := False;
  Assert.EndsWith('|--branch|aaaa', string.Join('|', TAtlasMergeRisksPlan.Arguments(mRequest)));
end;

procedure TAtlasMergeRisksPlanTests.GroupOfSameWorkingCopyIsChecked;
var
  mRequest: TAtlasMergeRiskRequest;
begin
  mRequest := Request;
  mRequest.Group := Root + PathDelim + 'Alles.groupproj';
  Assert.AreEqual(mRequest.Group, TAtlasMergeRisksPlan.Arguments(mRequest)[1]);
  mRequest.Group := PathDelim + 'Anderswo' + PathDelim + 'Alles.groupproj';
  Assert.AreEqual(mRequest.Project, TAtlasMergeRisksPlan.Arguments(mRequest)[1], 'anderes Repository');
end;

procedure TAtlasMergeRisksPlanTests.ReportHasFullPathsAndCommits;
var
  mReport: TAtlasMergeRiskReport;
begin
  mReport := ReportOf(cRiskReport);
  Assert.AreEqual<TAtlasMergeRiskState>(TAtlasMergeRiskState.Checked, mReport.State);
  Assert.AreEqual(1, Integer(Length(mReport.Conflicts)));
  Assert.AreEqual(Root + PathDelim + 'Src' + PathDelim + 'Alt.pas', mReport.Conflicts[0]);
  Assert.AreEqual(1, mReport.CheckedUnits);
  Assert.AreEqual(1, Integer(Length(mReport.Findings)));
  Assert.AreEqual(Root + PathDelim + 'Src' + PathDelim + 'Kasse' + PathDelim + 'Bon.pas',
    mReport.Findings[0].FileName);
  Assert.AreEqual(42, mReport.Findings[0].Line);
  Assert.AreEqual('Zu wenig Argumente', mReport.Findings[0].Message);
  Assert.AreEqual('1a2b3c4', mReport.Findings[0].Commit);
  Assert.AreEqual('Druck: Kopien', mReport.Findings[0].CommitTitle);
  Assert.IsTrue(mReport.HasRisks);
end;

procedure TAtlasMergeRisksPlanTests.ReportStates;
var
  mReport: TAtlasMergeRiskReport;
begin
  mReport := ReportOf(cCleanReport);
  Assert.AreEqual<TAtlasMergeRiskState>(TAtlasMergeRiskState.Checked, mReport.State);
  Assert.IsFalse(mReport.HasRisks);
  Assert.AreEqual(2, mReport.CheckedUnits);
  mReport := ReportOf('{"status":"done","checkAvailable":false}');
  Assert.AreEqual<TAtlasMergeRiskState>(TAtlasMergeRiskState.NamesUnchecked, mReport.State);
  // Der Server prüft höchstens 200 Units je Lauf: Der Rest kann neue Fehler haben.
  mReport := ReportOf('{"status":"done","checkAvailable":true,"checked":["Src/A.pas"],"omitted":3}');
  Assert.AreEqual<TAtlasMergeRiskState>(TAtlasMergeRiskState.Partial, mReport.State);
  mReport := ReportOf('{"status":"done","checkAvailable":true,"checked":["Src/A.pas"],"omitted":0}');
  Assert.AreEqual<TAtlasMergeRiskState>(TAtlasMergeRiskState.Checked, mReport.State);
  mReport := ReportOf('{"status":"oldGit","message":"Git 2.38 fehlt"}');
  Assert.AreEqual<TAtlasMergeRiskState>(TAtlasMergeRiskState.OldGit, mReport.State);
  mReport := ReportOf('{"status":"failed","message":" Branch unbekannt "}');
  Assert.AreEqual<TAtlasMergeRiskState>(TAtlasMergeRiskState.Failed, mReport.State);
  Assert.AreEqual('Branch unbekannt', mReport.Reason);
end;

procedure TAtlasMergeRisksPlanTests.UnreadableReportFails;
begin
  Assert.AreEqual<TAtlasMergeRiskState>(TAtlasMergeRiskState.Failed, ReportOf('').State);
  Assert.AreEqual<TAtlasMergeRiskState>(TAtlasMergeRiskState.Failed, ReportOf('kein JSON').State);
  Assert.AreEqual<TAtlasMergeRiskState>(TAtlasMergeRiskState.Failed, ReportOf('{"findings":[]}').State,
    'ohne status nie „alles passt“');
end;

procedure TAtlasMergeRisksPlanTests.CheckReadsReportOfAnyExitCode;
var
  mFake: TFakeRunner;
  mRunner: IAtlasVcsRunner;
  mReport: TAtlasMergeRiskReport;
begin
  mFake := TFakeRunner.Create;
  mRunner := mFake;
  mFake.FResult := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, 1, TEncoding.UTF8.GetBytes(cRiskReport));
  mReport := TAtlasMergeRisksPlan.Check(mRunner, Request);
  Assert.IsTrue(mReport.HasRisks);
  Assert.AreEqual('C:\Atlas\AtlasServer.exe', mFake.FExecutable);
  Assert.AreEqual(Root, mFake.FFolder);
  Assert.AreEqual<Cardinal>(TAtlasMergeRisksPlan.cCheckTimeoutMs, mFake.FTimeoutMs);
  Assert.IsTrue(mFake.FTimeoutMs > 30 * 60 * 1000, 'länger, als der Server auf seinen Index wartet');
  mReport := CheckWith(TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, 3,
    TEncoding.UTF8.GetBytes('{"status":"oldGit","message":"x"}')));
  Assert.AreEqual<TAtlasMergeRiskState>(TAtlasMergeRiskState.OldGit, mReport.State);
end;

procedure TAtlasMergeRisksPlanTests.CheckNamesWhyItFailed;
var
  mRun: TAtlasVcsRunResult;
  mReport: TAtlasMergeRiskReport;
begin
  Assert.AreEqual<TAtlasMergeRiskState>(TAtlasMergeRiskState.ServerMissing,
    CheckWith(TAtlasVcsRunResult.Make(TAtlasVcsOutcome.ToolMissing, 0, nil)).State);
  Assert.AreEqual<TAtlasMergeRiskState>(TAtlasMergeRiskState.TimedOut,
    CheckWith(TAtlasVcsRunResult.Make(TAtlasVcsOutcome.TimedOut, 0, nil)).State);
  mRun := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, 3, nil);
  mRun.ErrorText := 'Symbolindex: 12 Units'#13#10'Index nicht fertig'#13#10;
  mReport := CheckWith(mRun);
  Assert.AreEqual<TAtlasMergeRiskState>(TAtlasMergeRiskState.Failed, mReport.State);
  Assert.AreEqual('Index nicht fertig', mReport.Reason, 'letzte Zeile von stderr');
  Assert.AreEqual<TAtlasMergeRiskState>(TAtlasMergeRiskState.ServerMissing,
    TAtlasMergeRisksPlan.Check(nil, Request).State);
end;

procedure TAtlasMergeRisksPlanTests.RisksAlwaysShowBar;
var
  mTrigger: TAtlasMergeRiskTrigger;
  mReport: TAtlasMergeRiskReport;
begin
  mReport := ReportOf(cRiskReport);
  for mTrigger := Low(TAtlasMergeRiskTrigger) to High(TAtlasMergeRiskTrigger) do
  begin
    Assert.AreEqual<TAtlasMergeRiskNext>(TAtlasMergeRiskNext.Bar, Next(mTrigger, mReport));
  end;
  // Textkonflikte gelten auch ohne geprüfte Namen.
  mReport.State := TAtlasMergeRiskState.NamesUnchecked;
  Assert.AreEqual<TAtlasMergeRiskNext>(TAtlasMergeRiskNext.Bar, Next(TAtlasMergeRiskTrigger.IssueEnded, mReport));
end;

procedure TAtlasMergeRisksPlanTests.CleanBranchIsMergedOnlyOnCommand;
var
  mReport: TAtlasMergeRiskReport;
  mTarget: TAtlasVcsMergeTarget;
begin
  mReport := ReportOf(cCleanReport);
  Assert.AreEqual<TAtlasMergeRiskNext>(TAtlasMergeRiskNext.Merge, Next(TAtlasMergeRiskTrigger.Merge, mReport));
  Assert.AreEqual<TAtlasMergeRiskNext>(TAtlasMergeRiskNext.Report, Next(TAtlasMergeRiskTrigger.Check, mReport));
  Assert.AreEqual<TAtlasMergeRiskNext>(TAtlasMergeRiskNext.Report, Next(TAtlasMergeRiskTrigger.IssueEnded, mReport));
  mTarget := Target;
  mTarget.CheckedOut := False;
  Assert.AreEqual<TAtlasMergeRiskNext>(TAtlasMergeRiskNext.Report,
    TAtlasMergeRisksPlan.Next(TAtlasMergeRiskTrigger.Merge, mTarget, mReport), 'nicht ausgecheckt');
end;

procedure TAtlasMergeRisksPlanTests.UncheckedStateAsksBeforeMerge;
var
  mState: TAtlasMergeRiskState;
  mReport: TAtlasMergeRiskReport;
begin
  for mState := TAtlasMergeRiskState.NamesUnchecked to High(TAtlasMergeRiskState) do
  begin
    mReport := TAtlasMergeRiskReport.Failure(mState, '');
    Assert.AreEqual<TAtlasMergeRiskNext>(TAtlasMergeRiskNext.Bar, Next(TAtlasMergeRiskTrigger.Merge, mReport),
      'nie ungefragt ungeprüft zusammenführen');
    Assert.AreEqual<TAtlasMergeRiskNext>(TAtlasMergeRiskNext.Report, Next(TAtlasMergeRiskTrigger.Check, mReport));
    Assert.AreEqual<TAtlasMergeRiskNext>(TAtlasMergeRiskNext.Nothing,
      Next(TAtlasMergeRiskTrigger.IssueEnded, mReport), 'von selbst gestartet: still');
  end;
end;

procedure TAtlasMergeRisksPlanTests.ProviderPassesThrough;
var
  mPlan: IAtlasMergeRisksPlan;
begin
  mPlan := TAtlasMergeRisksPlanProvider.Create;
  Assert.AreEqual<TAtlasMergeRiskState>(TAtlasMergeRiskState.ServerMissing, mPlan.Check(nil, Request).State);
  Assert.AreEqual<TAtlasMergeRiskNext>(TAtlasMergeRiskNext.Merge,
    mPlan.Next(TAtlasMergeRiskTrigger.Merge, Target, ReportOf(cCleanReport)));
  Assert.AreEqual<TAtlasVcsMergeState>(TAtlasVcsMergeState.NoWorkingCopy, mPlan.TargetOf(nil, '', '', True).State);
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Failed, mPlan.Merge(nil, Target));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMergeRisksPlanTests);

end.
