unit Atlas.IDE.Build.Tasks.Internals.Setup.Candidates.Tests;

// Tests für die Kandidatensuche der Projektaufgaben-Einrichtung (#2298) mit gefälschtem Dateisystem: Skripte in
// Tools/, Scripts/, Build/ und der Wurzel, Schritte der CI, Name, Gruppe, Muster, Befehl und Argumente.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Contract.Setup,
  Atlas.IDE.Build.Tasks.Setup.Fakes;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskCandidatesTests = class
  private
    FFake: TAtlasTaskSetupFake;
    FRoot: string;
    function Find: TAtlasTaskCandidates;
    function ByName(const ACandidates: TAtlasTaskCandidates; const AName: string): TAtlasTaskCandidate;
    procedure Script(const ARelative, AText: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Wie im Atlas-Repository: Check-Skripte in Tools/ werden zu Aufgaben der Gruppe check mit Muster pwsh.
    /// </summary>
    [Test]
    procedure PowerShellChecksBecomeCheckTasksWithPwsh;
    [Test]
    procedure PythonAndBatchScriptsGetTheirInterpreter;
    /// <summary>Gruppe nach Namen: Check-/Test-/Build-, sonst other; Check ohne Trenner ist kein Präfix.</summary>
    [Test]
    procedure GroupFollowsThePrefix;
    /// <summary>Ruft ein Skript außer PowerShell einen Compiler, nimmt der Vorschlag dessen Muster.</summary>
    [Test]
    procedure CompilerInAScriptSelectsTheCompilerMatcher;
    /// <summary>Skripte in Scripts/, Build/ und der Wurzel; andere Ordner nicht.</summary>
    [Test]
    procedure OnlyTheKnownFoldersAreSearched;
    /// <summary>Gleiche Namen in verschiedenen Ordnern werden unterschieden.</summary>
    [Test]
    procedure EqualNamesGetANumber;
    /// <summary>Pflichtparameter: Hinweis, nicht vorab angehakt.</summary>
    [Test]
    procedure MandatoryParametersAreFlagged;
    /// <summary>Argumente aus dem CI-Schritt ergänzen das Skript; mit Pflichtparametern entfällt der Hinweis.</summary>
    [Test]
    procedure ArgumentsComeFromTheWorkflow;
    /// <summary>Variablen der CI: Argument samt Option fällt weg, der Vorschlag trägt den Hinweis.</summary>
    /// <summary>Auch eine Batchdatei übernimmt die Argumente der CI, das erste Vorkommen zählt (#4364).</summary>
    [Test]
    procedure BatchScriptsTakeTheirArgumentsFromTheWorkflow;
    [Test]
    procedure CiVariablesAreDroppedWithAHint;
    /// <summary>secrets, sudo, apt und reine Linux-Befehle bleiben draußen.</summary>
    [Test]
    procedure UnusableStepsAreLeftOut;
    /// <summary>Ein Compiler in der CI wird eine Aufgabe der Gruppe build, benannt nach dem Schritt.</summary>
    [Test]
    procedure CompilerStepsBecomeBuildTasks;
    /// <summary>Ein Skript der CI in einem anderen Ordner: Vorschlag; gibt es das Skript nicht, entfällt er.</summary>
    [Test]
    procedure WorkflowScriptsOutsideTheFoldersNeedToExist;
    /// <summary>GitLab-CI: script-Liste.</summary>
    [Test]
    procedure GitLabScriptsAreRead;
    /// <summary>Der Arbeitsordner kommt in jeden Vorschlag.</summary>
    [Test]
    procedure CwdIsSetOnEveryCandidate;
    [Test]
    procedure LocationsCountPerPlace;
    [Test]
    procedure EmptyProjectHasNoCandidates;
    [Test]
    procedure SelectedByDefaultSkipsOtherAndMandatory;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Internals.Setup.Candidates;

procedure TAtlasTaskCandidatesTests.Setup;
begin
  FFake := TAtlasTaskSetupFake.Create;
  FRoot := TAtlasTaskSetupFake.Root('atlas');
end;

procedure TAtlasTaskCandidatesTests.TearDown;
begin
  FreeAndNil(FFake);
  FRoot := '';
end;

procedure TAtlasTaskCandidatesTests.Script(const ARelative, AText: string);
begin
  FFake.Add(TAtlasTaskSetupFake.Path(FRoot, ARelative), AText);
end;

function TAtlasTaskCandidatesTests.Find: TAtlasTaskCandidates;
begin
  Result := TAtlasTaskCandidateSearch.Find(FRoot, '', FFake.Files);
end;

function TAtlasTaskCandidatesTests.ByName(const ACandidates: TAtlasTaskCandidates; const AName: string):
  TAtlasTaskCandidate;
var
  mCandidate: TAtlasTaskCandidate;
begin
  Result := Default(TAtlasTaskCandidate);
  for mCandidate in ACandidates do
  begin
    if SameText(mCandidate.Name, AName) then
    begin
      Exit(mCandidate);
    end;
  end;
  Assert.Fail('Kandidat fehlt: ' + AName);
end;

procedure TAtlasTaskCandidatesTests.PowerShellChecksBecomeCheckTasksWithPwsh;
var
  mCandidates: TAtlasTaskCandidates;
  mCheck: TAtlasTaskCandidate;
begin
  Script('Tools/Check-Delphi12.ps1', 'param()');
  Script('Tools/Check-TestCoverage.ps1', 'param()');
  Script('Tools/Update-ConfigDoc.ps1', 'param()');
  mCandidates := Find;
  Assert.AreEqual(3, Integer(Length(mCandidates)));
  mCheck := ByName(mCandidates, 'Check-Delphi12');
  Assert.AreEqual('pwsh', mCheck.Command);
  Assert.AreEqual('pwsh Tools/Check-Delphi12.ps1', mCheck.CommandLine);
  Assert.IsTrue(mCheck.Group = TAtlasTaskGroup.Check);
  Assert.IsTrue(mCheck.Matcher = TAtlasTaskMatcherKind.Pwsh);
  Assert.AreEqual('Tools/', mCheck.Location);
  Assert.IsTrue(ByName(mCandidates, 'Update-ConfigDoc').Group = TAtlasTaskGroup.Other);
  // Nach Namen sortiert.
  Assert.AreEqual('Check-Delphi12', mCandidates[0].Name);
  Assert.AreEqual('Update-ConfigDoc', mCandidates[2].Name);
end;

procedure TAtlasTaskCandidatesTests.PythonAndBatchScriptsGetTheirInterpreter;
var
  mCandidates: TAtlasTaskCandidates;
begin
  Script('Tools/Check-ConstArrays.py', 'print(1)');
  Script('Tools/Build-All.cmd', '@echo off');
  mCandidates := Find;
  Assert.AreEqual('python3 Tools/Check-ConstArrays.py', ByName(mCandidates, 'Check-ConstArrays').CommandLine);
  Assert.IsTrue(ByName(mCandidates, 'Check-ConstArrays').Matcher = TAtlasTaskMatcherKind.Generic);
  Assert.AreEqual('Tools\Build-All.cmd', ByName(mCandidates, 'Build-All').CommandLine);
  Assert.IsTrue(ByName(mCandidates, 'Build-All').Group = TAtlasTaskGroup.Build);
end;

procedure TAtlasTaskCandidatesTests.GroupFollowsThePrefix;
begin
  Assert.IsTrue(TAtlasTaskCandidateSearch.GroupOf('Check-X') = TAtlasTaskGroup.Check);
  Assert.IsTrue(TAtlasTaskCandidateSearch.GroupOf('check_x') = TAtlasTaskGroup.Check);
  Assert.IsTrue(TAtlasTaskCandidateSearch.GroupOf('Test-All') = TAtlasTaskGroup.Test);
  Assert.IsTrue(TAtlasTaskCandidateSearch.GroupOf('Build-Release') = TAtlasTaskGroup.Build);
  Assert.IsTrue(TAtlasTaskCandidateSearch.GroupOf('Build') = TAtlasTaskGroup.Build);
  Assert.IsTrue(TAtlasTaskCandidateSearch.GroupOf('Checkout') = TAtlasTaskGroup.Other);
  Assert.IsTrue(TAtlasTaskCandidateSearch.GroupOf('Update-ConfigDoc') = TAtlasTaskGroup.Other);
end;

procedure TAtlasTaskCandidatesTests.CompilerInAScriptSelectsTheCompilerMatcher;
var
  mCandidates: TAtlasTaskCandidates;
begin
  Script('Build/make.bat', 'call "%BDS%\bin\rsvars.bat"' + #13#10 + 'DCC64.exe App.dpr');
  Script('Build/msb.cmd', 'MSBuild App.dproj /t:Build');
  Script('Build/Check-Tools.ps1', 'dcc64 steht hier nur als Text');
  mCandidates := Find;
  Assert.IsTrue(ByName(mCandidates, 'make').Matcher = TAtlasTaskMatcherKind.Dcc);
  Assert.IsTrue(ByName(mCandidates, 'msb').Matcher = TAtlasTaskMatcherKind.MsBuild);
  // PowerShell bleibt pwsh, auch wenn ein Compiler im Text steht.
  Assert.IsTrue(ByName(mCandidates, 'Check-Tools').Matcher = TAtlasTaskMatcherKind.Pwsh);
end;

procedure TAtlasTaskCandidatesTests.OnlyTheKnownFoldersAreSearched;
var
  mCandidates: TAtlasTaskCandidates;
begin
  Script('Scripts/a.ps1', '');
  Script('Build/b.ps1', '');
  Script('run.cmd', '');
  Script('src/c.ps1', '');
  Script('Tools/sub/d.ps1', '');
  Script('Tools/readme.md', '');
  mCandidates := Find;
  Assert.AreEqual(3, Integer(Length(mCandidates)));
  Assert.AreEqual('Scripts/', ByName(mCandidates, 'a').Location);
  Assert.AreEqual('Build/', ByName(mCandidates, 'b').Location);
  Assert.AreEqual('', ByName(mCandidates, 'run').Location);
  Assert.AreEqual('run.cmd', ByName(mCandidates, 'run').CommandLine);
end;

procedure TAtlasTaskCandidatesTests.EqualNamesGetANumber;
var
  mCandidates: TAtlasTaskCandidates;
begin
  Script('Tools/Check.ps1', '');
  Script('Scripts/Check.ps1', '');
  Script('Scripts/Check.py', '');
  mCandidates := Find;
  Assert.AreEqual(3, Integer(Length(mCandidates)));
  Assert.AreEqual('Check', mCandidates[0].Name);
  Assert.AreEqual('Tools/', mCandidates[0].Location);
  Assert.AreEqual('Check (2)', mCandidates[1].Name);
  Assert.AreEqual('Check (3)', mCandidates[2].Name);
end;

procedure TAtlasTaskCandidatesTests.MandatoryParametersAreFlagged;
var
  mCandidates: TAtlasTaskCandidates;
begin
  Script('Tools/Check-Base.ps1', 'param([Parameter(Mandatory)] [string] $Base)');
  Script('Tools/Check-Free.ps1', 'param([string] $Base = ''main'')');
  mCandidates := Find;
  Assert.IsTrue(ByName(mCandidates, 'Check-Base').Hint = TAtlasTaskCandidateHint.MandatoryParameters);
  Assert.IsFalse(TAtlasTaskCandidateSearch.SelectedByDefault(ByName(mCandidates, 'Check-Base')));
  Assert.IsTrue(ByName(mCandidates, 'Check-Free').Hint = TAtlasTaskCandidateHint.None);
  Assert.IsTrue(TAtlasTaskCandidateSearch.SelectedByDefault(ByName(mCandidates, 'Check-Free')));
end;

procedure TAtlasTaskCandidatesTests.ArgumentsComeFromTheWorkflow;
var
  mCandidates: TAtlasTaskCandidates;
begin
  Script('Tools/Check-Base.ps1', 'param([Parameter(Mandatory)] [string] $Base)');
  Script('.github/workflows/ci.yml', 'jobs:' + #10 + '  c:' + #10 + '    steps:' + #10 + '      - name: Basis' + #10 +
    '        run: pwsh -NoProfile -File .\Tools\Check-Base.ps1 -Base origin/main' + #10);
  mCandidates := Find;
  Assert.AreEqual(1, Integer(Length(mCandidates)));
  Assert.AreEqual('pwsh Tools/Check-Base.ps1 -Base origin/main', mCandidates[0].CommandLine);
  Assert.IsTrue(mCandidates[0].Hint = TAtlasTaskCandidateHint.None);
  Assert.IsTrue(mCandidates[0].Source = TAtlasTaskCandidateSource.Script);
  Assert.IsTrue(TAtlasTaskCandidateSearch.SelectedByDefault(mCandidates[0]));
end;

procedure TAtlasTaskCandidatesTests.BatchScriptsTakeTheirArgumentsFromTheWorkflow;
var
  mCandidates: TAtlasTaskCandidates;
begin
  Script('Tools/Build-All.cmd', '@echo off');
  Script('.github/workflows/ci.yml', 'steps:' + #10 + '  - run: cmd /c Tools\Build-All.cmd release' + #10 +
    '  - run: Tools\Build-All.cmd debug' + #10);
  mCandidates := Find;
  Assert.AreEqual(1, Integer(Length(mCandidates)));
  Assert.AreEqual('Tools\Build-All.cmd', mCandidates[0].Command);
  Assert.AreEqual('Tools\Build-All.cmd release', mCandidates[0].CommandLine);
end;

procedure TAtlasTaskCandidatesTests.CiVariablesAreDroppedWithAHint;
var
  mCandidates: TAtlasTaskCandidates;
begin
  Script('Tools/Check-Base.ps1', '');
  Script('.github/workflows/ci.yml', 'steps:' + #10 + '  - name: Basis' + #10 +
    '    run: pwsh Tools/Check-Base.ps1 -Fast -Base origin/${{ github.base_ref }}' + #10);
  mCandidates := Find;
  Assert.AreEqual('pwsh Tools/Check-Base.ps1 -Fast', mCandidates[0].CommandLine);
  Assert.IsTrue(mCandidates[0].Hint = TAtlasTaskCandidateHint.ArgumentsDropped);
end;

procedure TAtlasTaskCandidatesTests.UnusableStepsAreLeftOut;
var
  mCandidates: TAtlasTaskCandidates;
begin
  Script('Tools/Check-A.ps1', '');
  Script('.github/workflows/ci.yml', 'steps:' + #10 + '  - run: sudo apt-get install -y ninja-build' + #10 +
    '  - run: ls -la' + #10 + '  - run: pwsh Tools/Check-A.ps1 -Token ${{ secrets.TOKEN }}' + #10 +
    '  - run: echo done' + #10 + '  - run: chmod +x build.sh' + #10);
  mCandidates := Find;
  Assert.AreEqual(1, Integer(Length(mCandidates)));
  Assert.AreEqual('pwsh Tools/Check-A.ps1', mCandidates[0].CommandLine);
end;

procedure TAtlasTaskCandidatesTests.CompilerStepsBecomeBuildTasks;
var
  mCandidates: TAtlasTaskCandidates;
  mBuild: TAtlasTaskCandidate;
begin
  Script('.github/workflows/ci.yml', 'steps:' + #10 + '  - name: Bauen' + #10 +
    '    run: msbuild Atlas.groupproj /t:Build /p:Config=Release' + #10 + '  - name: Server' + #10 +
    '    run: dcc64.exe -B Server.dpr' + #10);
  mCandidates := Find;
  Assert.AreEqual(2, Integer(Length(mCandidates)));
  mBuild := ByName(mCandidates, 'Bauen');
  Assert.AreEqual('msbuild Atlas.groupproj /t:Build /p:Config=Release', mBuild.CommandLine);
  Assert.IsTrue(mBuild.Group = TAtlasTaskGroup.Build);
  Assert.IsTrue(mBuild.Matcher = TAtlasTaskMatcherKind.MsBuild);
  Assert.IsTrue(mBuild.Source = TAtlasTaskCandidateSource.Workflow);
  Assert.AreEqual('.github/workflows/ci.yml', mBuild.Location);
  Assert.AreEqual('dcc64 -B Server.dpr', ByName(mCandidates, 'Server').CommandLine);
  Assert.IsTrue(ByName(mCandidates, 'Server').Matcher = TAtlasTaskMatcherKind.Dcc);
end;

procedure TAtlasTaskCandidatesTests.WorkflowScriptsOutsideTheFoldersNeedToExist;
var
  mCandidates: TAtlasTaskCandidates;
begin
  Script('ci/Verify.ps1', '');
  Script('.github/workflows/ci.yml', 'steps:' + #10 + '  - run: pwsh ci/Verify.ps1 -All' + #10 +
    '  - run: pwsh ci/Missing.ps1' + #10 + '  - run: pwsh C:\Tools\Abs.ps1' + #10 +
    '  - run: pwsh ../Up.ps1' + #10);
  mCandidates := Find;
  Assert.AreEqual(1, Integer(Length(mCandidates)));
  Assert.AreEqual('Verify', mCandidates[0].Name);
  Assert.AreEqual('pwsh ci/Verify.ps1 -All', mCandidates[0].CommandLine);
  Assert.IsTrue(mCandidates[0].Source = TAtlasTaskCandidateSource.Workflow);
  Assert.IsTrue(mCandidates[0].Matcher = TAtlasTaskMatcherKind.Pwsh);
end;

procedure TAtlasTaskCandidatesTests.GitLabScriptsAreRead;
var
  mCandidates: TAtlasTaskCandidates;
begin
  Script('Tools/Check-A.ps1', '');
  Script('.gitlab-ci.yml', 'lint:' + #10 + '  script:' + #10 + '    - pwsh Tools/Check-A.ps1 -Strict' + #10 +
    '    - echo ok' + #10);
  mCandidates := Find;
  Assert.AreEqual(1, Integer(Length(mCandidates)));
  Assert.AreEqual('pwsh Tools/Check-A.ps1 -Strict', mCandidates[0].CommandLine);
end;

procedure TAtlasTaskCandidatesTests.CwdIsSetOnEveryCandidate;
var
  mCandidates: TAtlasTaskCandidates;
  mCandidate: TAtlasTaskCandidate;
begin
  Script('Tools/Check-A.ps1', '');
  Script('.github/workflows/ci.yml', 'steps:' + #10 + '  - name: B' + #10 + '    run: msbuild x.dproj' + #10);
  mCandidates := TAtlasTaskCandidateSearch.Find(FRoot, '${groupDir}', FFake.Files);
  Assert.AreEqual(2, Integer(Length(mCandidates)));
  for mCandidate in mCandidates do
  begin
    Assert.AreEqual('${groupDir}', mCandidate.Cwd);
  end;
end;

procedure TAtlasTaskCandidatesTests.LocationsCountPerPlace;
var
  mLocations: TAtlasTaskLocations;
begin
  Script('Tools/Check-A.ps1', '');
  Script('Tools/Check-B.ps1', '');
  Script('run.cmd', '');
  Script('.github/workflows/ci.yml', 'steps:' + #10 + '  - name: B' + #10 + '    run: msbuild x.dproj' + #10);
  mLocations := TAtlasTaskCandidateSearch.Locations(Find);
  Assert.AreEqual(3, Integer(Length(mLocations)));
  Assert.AreEqual('Tools/', mLocations[0].Name);
  Assert.AreEqual(2, mLocations[0].Count);
  Assert.AreEqual('./', mLocations[1].Name);
  Assert.AreEqual('.github/workflows/ci.yml', mLocations[2].Name);
end;

procedure TAtlasTaskCandidatesTests.EmptyProjectHasNoCandidates;
begin
  Assert.AreEqual(0, Integer(Length(Find)));
end;

procedure TAtlasTaskCandidatesTests.SelectedByDefaultSkipsOtherAndMandatory;
var
  mCandidate: TAtlasTaskCandidate;
begin
  mCandidate := Default(TAtlasTaskCandidate);
  mCandidate.Group := TAtlasTaskGroup.Test;
  Assert.IsTrue(TAtlasTaskCandidateSearch.SelectedByDefault(mCandidate));
  mCandidate.Group := TAtlasTaskGroup.Other;
  Assert.IsFalse(TAtlasTaskCandidateSearch.SelectedByDefault(mCandidate));
end;

end.
