unit Atlas.IDE.Build.Tasks.Internals.Setup.Workflows.Tests;

// Tests für die Befehle der CI (#2298): einzeilige und Block-Schritte (GitHub), script-Listen (GitLab), Namen,
// Fortsetzungszeilen, Wörter mit Anführungszeichen und unbrauchbare Befehle.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskWorkflowsTests = class
  public
    /// <summary>run: in einer Zeile mit dem name: des Schritts.</summary>
    [Test]
    procedure InlineRunTakesTheStepName;
    /// <summary>name: darf hinter run: stehen.</summary>
    [Test]
    procedure NameMayFollowRun;
    /// <summary>Ein | -Block: jede Zeile ein Befehl; Kommentarzeilen und leere Zeilen fallen weg.</summary>
    [Test]
    procedure LiteralBlockGivesOneCommandPerLine;
    /// <summary>Zeilen, die auf \ oder ` enden, gehören zur nächsten.</summary>
    [Test]
    procedure ContinuationLinesAreJoined;
    /// <summary>Schritte ohne run: (uses:) und Schlüssel in tieferen Ebenen zählen nicht.</summary>
    [Test]
    procedure StepsWithoutRunAreIgnored;
    /// <summary>Kommentar am Ende und Anführungszeichen um den Wert.</summary>
    [Test]
    procedure CommentAndQuotesAreRemoved;
    /// <summary>GitLab: script-Liste mit dem Namen des Jobs; auch ein | -Block als Element.</summary>
    [Test]
    procedure GitLabScriptListUsesTheJobName;
    /// <summary>GitLab: script: mit einem Wert in derselben Zeile.</summary>
    [Test]
    procedure GitLabInlineScript;
    /// <summary>Befehle der obersten Ebene (jobs:, env:) geben keinen Namen.</summary>
    [Test]
    procedure ReservedTopKeysAreNoJobs;
    [Test]
    procedure WordsHonourQuotes;
    [Test]
    procedure SecretsSudoAndAptAreUnusable;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Internals.Setup.Workflows;

const
  cNl = #10;

function Joined(const ACommands: TAtlasCiCommands): string;
var
  mCommand: TAtlasCiCommand;
begin
  Result := '';
  for mCommand in ACommands do
  begin
    if Result <> '' then
    begin
      Result := Result + ' | ';
    end;
    Result := Result + mCommand.StepName + '=' + mCommand.Line;
  end;
end;

procedure TAtlasTaskWorkflowsTests.InlineRunTakesTheStepName;
begin
  Assert.AreEqual('Delphi 12=pwsh Tools/Check-Delphi12.ps1', Joined(TAtlasTaskWorkflows.Commands(
    'jobs:' + cNl + '  check:' + cNl + '    steps:' + cNl + '      - uses: actions/checkout@v4' + cNl +
    '      - name: Delphi 12' + cNl + '        run: pwsh Tools/Check-Delphi12.ps1' + cNl)));
end;

procedure TAtlasTaskWorkflowsTests.NameMayFollowRun;
begin
  Assert.AreEqual('Prüfung=pwsh a.ps1', Joined(TAtlasTaskWorkflows.Commands(
    'jobs:' + cNl + '  x:' + cNl + '    steps:' + cNl + '      - run: pwsh a.ps1' + cNl +
    '        name: Prüfung' + cNl)));
end;

procedure TAtlasTaskWorkflowsTests.LiteralBlockGivesOneCommandPerLine;
begin
  Assert.AreEqual('Checks=pwsh Tools/a.ps1 | Checks=pwsh Tools/b.ps1 -Fast', Joined(TAtlasTaskWorkflows.Commands(
    'jobs:' + cNl + '  x:' + cNl + '    steps:' + cNl + '      - name: Checks' + cNl + '        run: |' + cNl +
    '          # erst a' + cNl + '          pwsh Tools/a.ps1' + cNl + cNl + '          pwsh Tools/b.ps1 -Fast' + cNl +
    '      - name: Nächster' + cNl + '        uses: foo/bar@v1' + cNl)));
end;

procedure TAtlasTaskWorkflowsTests.ContinuationLinesAreJoined;
begin
  Assert.AreEqual('S=pwsh Tools/a.ps1 -Base origin/main -Strict', Joined(TAtlasTaskWorkflows.Commands(
    'steps:' + cNl + '  - name: S' + cNl + '    run: |' + cNl + '      pwsh Tools/a.ps1 `' + cNl +
    '        -Base origin/main `' + cNl + '        -Strict' + cNl)));
end;

procedure TAtlasTaskWorkflowsTests.StepsWithoutRunAreIgnored;
begin
  Assert.AreEqual('', Joined(TAtlasTaskWorkflows.Commands(
    'steps:' + cNl + '  - name: Checkout' + cNl + '    uses: actions/checkout@v4' + cNl + '    with:' + cNl +
    '      fetch-depth: 0' + cNl)));
end;

procedure TAtlasTaskWorkflowsTests.CommentAndQuotesAreRemoved;
begin
  Assert.AreEqual('A=pwsh x.ps1 | B=python3 y.py', Joined(TAtlasTaskWorkflows.Commands(
    'steps:' + cNl + '  - name: A' + cNl + '    run: pwsh x.ps1 # nur ein Kommentar' + cNl + '  - name: "B"' + cNl +
    '    run: "python3 y.py"' + cNl)));
end;

procedure TAtlasTaskWorkflowsTests.GitLabScriptListUsesTheJobName;
begin
  Assert.AreEqual('build=pwsh Tools/Build.ps1 | build=cmd /c a.cmd | build=python3 t.py', Joined(
    TAtlasTaskWorkflows.Commands('stages:' + cNl + '  - build' + cNl + 'build:' + cNl + '  stage: build' + cNl +
    '  script:' + cNl + '    - pwsh Tools/Build.ps1' + cNl + '    - |' + cNl + '      cmd /c a.cmd' + cNl +
    '      python3 t.py' + cNl + '  artifacts:' + cNl + '    paths:' + cNl + '      - out' + cNl)));
end;

procedure TAtlasTaskWorkflowsTests.GitLabInlineScript;
begin
  Assert.AreEqual('lint=pwsh Tools/Check-A.ps1', Joined(TAtlasTaskWorkflows.Commands(
    'lint:' + cNl + '  script: pwsh Tools/Check-A.ps1' + cNl + 'other:' + cNl + '  image: x' + cNl)));
end;

procedure TAtlasTaskWorkflowsTests.ReservedTopKeysAreNoJobs;
begin
  Assert.AreEqual('=pwsh a.ps1', Joined(TAtlasTaskWorkflows.Commands(
    'jobs:' + cNl + '  x:' + cNl + '    steps:' + cNl + '      - run: pwsh a.ps1' + cNl)));
end;

procedure TAtlasTaskWorkflowsTests.WordsHonourQuotes;
var
  mWords: TArray<string>;
begin
  mWords := TAtlasTaskWorkflows.Words('pwsh  "Tools/My Script.ps1" -Name ''a b'' -X');
  Assert.AreEqual(5, Integer(Length(mWords)));
  Assert.AreEqual('Tools/My Script.ps1', mWords[1]);
  Assert.AreEqual('a b', mWords[3]);
end;

procedure TAtlasTaskWorkflowsTests.SecretsSudoAndAptAreUnusable;
begin
  Assert.IsTrue(TAtlasTaskWorkflows.Unusable('pwsh a.ps1 -Token ${{ secrets.TOKEN }}'));
  Assert.IsTrue(TAtlasTaskWorkflows.Unusable('sudo pwsh a.ps1'));
  Assert.IsTrue(TAtlasTaskWorkflows.Unusable('apt-get install x'));
  Assert.IsTrue(TAtlasTaskWorkflows.Unusable('apt install x'));
  Assert.IsFalse(TAtlasTaskWorkflows.Unusable('pwsh Tools/aptitude.ps1'));
end;

end.
