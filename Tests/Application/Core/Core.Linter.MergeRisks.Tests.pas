unit Core.Linter.MergeRisks.Tests;

// Tests von --merge-risks (#3637) über einen gefälschten Lauf: Ziel, Branch und Tiefe der Befehlszeile kommen als
// Anfrage an, ebenso der Hauptbranch aus vcs.projects; ungültige Tiefe und unbekanntes Format werden abgelehnt,
// Exit-Codes je Ausgang, Ausgabe als Text und JSON.

interface

uses
  DUnitX.TestFramework,
  Core.MergeRisks,
  Core.Linter.Host,
  Core.Linter.MergeRisks;

type
  [TestFixture]
  TLinterMergeRisksTests = class
  private
    FFolder: string;
    FOutput: string;
    FCalls: Integer;
    FRequest: TMergeRiskRequest;
    FResult: TMergeRiskResult;
    /// <summary>Persönliche Einstellungen des Arbeitsbereichs als JSON; '' ohne.</summary>
    FPersonal: string;
    /// <summary>Host der Kommandozeile, dessen Arbeitsbereich dazu FPersonal kennt.</summary>
    function Host: TCoreLinterHost;
    /// <summary>Gefälschter Lauf: merkt sich die Anfrage und liefert FResult.</summary>
    function FakeRun: TLinterMergeRiskRun;
    /// <summary>Exit-Code von --merge-risks mit AArguments über den leeren Testordner; Ausgabe in FOutput.</summary>
    function Run(const AArguments: TArray<string>): Integer;
    function OutputText: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>--merge-risks mit und ohne Ziel, --branch und --depth: bekannt und Befehl merge-risks.</summary>
    [Test]
    procedure CommandLineKnowsSwitches;
    /// <summary>Ziel, Branch und Tiefe gehen in die Anfrage, der Ordner ist der des Ziels aus --check.</summary>
    [Test]
    procedure PassesRequest;
    /// <summary>Ohne Angaben: Ziel und Branch leer, Tiefe 1.</summary>
    [Test]
    procedure DefaultsWithoutValues;
    /// <summary>Der Hauptbranch des Ordners aus vcs.projects (persönliche Einstellungen) geht in die Anfrage.</summary>
    [Test]
    procedure PassesMainBranchOfProject;
    /// <summary>Unbekanntes oder hier nicht mögliches --format: Exit-Code 3 ohne Lauf und Ausgabe, damit die CI kein
    /// grünes Ergebnis ohne Bericht bekommt.</summary>
    [Test]
    procedure RejectsUnknownFormat;
    /// <summary>--depth außerhalb 0 bis 3 oder keine Zahl: Exit-Code 3 ohne Lauf.</summary>
    [Test]
    procedure RejectsBadDepth;
    /// <summary>0 nur, wenn alles passt; 1 bei neuen Fehlern oder Textkonflikten; 3, wenn die Prüfung nicht möglich
    /// war (ohne RTL, zu viele Units, Git zu alt, Fehler).</summary>
    [Test]
    procedure ExitCodeFollowsResult;
    /// <summary>Text mit den Befunden bzw. mit --format json das JSON des Werkzeugs, je in --output.</summary>
    [Test]
    procedure WritesTextAndJson;
    /// <summary>Fehlt das Ziel aus --check: Exit-Code 3 ohne Lauf.</summary>
    [Test]
    procedure MissingTargetFails;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Index.Contract,
  Atlas.Tests.Files,
  Core.CommandLine,
  Core.WorkspaceGroup,
  Core.VersionControl.TestSupport,
  Shell.Linter;

/// <summary>Ergebnis eines Laufs, in dem alles passt.</summary>
function CleanResult: TMergeRiskResult;
begin
  Result := Default(TMergeRiskResult);
  Result.Status := TMergeRiskStatus.Done;
  Result.Branch := 'feature';
  Result.Target := 'main';
  Result.CheckAvailable := True;
end;

function FindingOf(const APath: string): TMergeRiskFinding;
begin
  Result := Default(TMergeRiskFinding);
  Result.Path := APath;
  Result.Line := 7;
  Result.Rule := 'unresolved-identifier';
  Result.Name := 'Alt';
  Result.Message := 'Undeklarierter Bezeichner "Alt"';
end;

{ TLinterMergeRisksTests }

procedure TLinterMergeRisksTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasMergeRisksCli-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(FFolder);
  FOutput := FFolder + '.txt';
  FCalls := 0;
  FRequest := Default(TMergeRiskRequest);
  FResult := CleanResult;
end;

procedure TLinterMergeRisksTests.TearDown;
begin
  RemoveLinterRun(FFolder, FOutput);
  FFolder := '';
  FOutput := '';
  FPersonal := '';
  FRequest := Default(TMergeRiskRequest);
  FResult := Default(TMergeRiskResult);
end;

function TLinterMergeRisksTests.Host: TCoreLinterHost;
var
  mNewGroup: TCoreLinterGroupFactory;
begin
  Result := TLinterShell.Host;
  mNewGroup := Result.NewGroup;
  Result.NewGroup :=
    function(const AConfigRoot: string; const AIndex: ISymbolIndex): TCoreWorkspaceGroup
    begin
      Result := mNewGroup(AConfigRoot, AIndex);
      Result.Main.Configuration.SetEditorSettings(FPersonal);
    end;
end;

function TLinterMergeRisksTests.FakeRun: TLinterMergeRiskRun;
begin
  Result :=
    function(AGroup: TCoreWorkspaceGroup; const ARequest: TMergeRiskRequest): TMergeRiskResult
    begin
      Assert.IsNotNull(AGroup);
      Inc(FCalls);
      FRequest := ARequest;
      Result := FResult;
    end;
end;

function TLinterMergeRisksTests.Run(const AArguments: TArray<string>): Integer;
begin
  Result := TLinterMergeRisks.Run(TCommandLineOptions.Parse(AArguments + TArray<string>.Create('--output', FOutput,
    '--index-cache', TPath.Combine(ExtractFilePath(ParamStr(0)), 'TestIndexCache'))), Host, FakeRun());
end;

function TLinterMergeRisksTests.OutputText: string;
begin
  Result := TTestData.TextOrEmpty(FOutput);
end;

procedure TLinterMergeRisksTests.CommandLineKnowsSwitches;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--merge-risks', 'main', '--branch', 'feature/x', '--depth', '2']);
  Assert.IsTrue(mOptions.MergeRisks);
  Assert.AreEqual('main', mOptions.MergeTarget);
  Assert.AreEqual('feature/x', mOptions.MergeBranch);
  Assert.AreEqual('2', mOptions.MergeDepthText);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual('merge-risks', mOptions.RunCommand);
  mOptions := TCommandLineOptions.Parse(['--check', 'Src', '--merge-risks']);
  Assert.IsTrue(mOptions.MergeRisks);
  Assert.AreEqual('', mOptions.MergeTarget);
  Assert.AreEqual('merge-risks', mOptions.RunCommand);
end;

procedure TLinterMergeRisksTests.PassesRequest;
begin
  Assert.AreEqual(0, Run(['--merge-risks', 'main', '--branch', 'feature', '--depth', '3', '--check', FFolder]));
  Assert.AreEqual(1, FCalls);
  Assert.AreEqual('main', FRequest.Target);
  Assert.AreEqual('feature', FRequest.Branch);
  Assert.AreEqual(3, FRequest.Depth);
  Assert.AreEqual(ExcludeTrailingPathDelimiter(FFolder), ExcludeTrailingPathDelimiter(FRequest.Folder));
end;

procedure TLinterMergeRisksTests.DefaultsWithoutValues;
begin
  Assert.AreEqual(0, Run(['--check', FFolder, '--merge-risks']));
  Assert.AreEqual('', FRequest.Target);
  Assert.AreEqual('', FRequest.Branch);
  Assert.AreEqual(1, FRequest.Depth);
end;

procedure TLinterMergeRisksTests.PassesMainBranchOfProject;
begin
  // vcs.projects gilt nur persönlich; in atlas.json wirkt der Schlüssel nicht.
  FPersonal := Format('{"vcs": {"projects": [{"match": %s, "mainBranch": "develop"}]}}', [TJsonText.Quote(FFolder)]);
  Assert.AreEqual(0, Run(['--merge-risks', '--check', FFolder]));
  Assert.AreEqual('develop', FRequest.MainBranch);
  Assert.AreEqual('', FRequest.Target);
end;

procedure TLinterMergeRisksTests.RejectsUnknownFormat;
begin
  Assert.AreEqual(3, Run(['--merge-risks', '--check', FFolder, '--format', 'jsn']));
  Assert.AreEqual(3, Run(['--merge-risks', '--check', FFolder, '--format', 'sarif']));
  Assert.AreEqual(3, Run(['--merge-risks', '--check', FFolder, '--format', 'diff']));
  Assert.AreEqual(0, FCalls);
  Assert.IsFalse(TFile.Exists(FOutput));
  Assert.AreEqual(0, Run(['--merge-risks', '--check', FFolder, '--format', 'text']));
  Assert.AreEqual(0, Run(['--merge-risks', '--check', FFolder, '--format', 'JSON']));
  Assert.AreEqual(2, FCalls);
end;

procedure TLinterMergeRisksTests.RejectsBadDepth;
begin
  Assert.AreEqual(3, Run(['--merge-risks', '--depth', '4', '--check', FFolder]));
  Assert.AreEqual(3, Run(['--merge-risks', '--depth', '-1', '--check', FFolder]));
  Assert.AreEqual(3, Run(['--merge-risks', '--depth', 'viel', '--check', FFolder]));
  Assert.AreEqual(0, FCalls);
end;

procedure TLinterMergeRisksTests.ExitCodeFollowsResult;
var
  mResult: TMergeRiskResult;
begin
  Assert.AreEqual(0, TLinterMergeRisks.ExitCodeOf(CleanResult));
  mResult := CleanResult;
  mResult.Findings := [FindingOf('Neu.pas')];
  Assert.AreEqual(1, TLinterMergeRisks.ExitCodeOf(mResult), 'neuer Fehler');
  mResult := CleanResult;
  mResult.Conflicts := ['Neu.pas'];
  Assert.AreEqual(1, TLinterMergeRisks.ExitCodeOf(mResult), 'Textkonflikt');
  mResult.CheckAvailable := False;
  Assert.AreEqual(1, TLinterMergeRisks.ExitCodeOf(mResult), 'Textkonflikt ohne RTL');
  mResult := CleanResult;
  mResult.CheckAvailable := False;
  Assert.AreEqual(3, TLinterMergeRisks.ExitCodeOf(mResult), 'ohne RTL');
  mResult := CleanResult;
  mResult.Omitted := 7;
  Assert.AreEqual(3, TLinterMergeRisks.ExitCodeOf(mResult), 'nicht alle Units geprüft');
  mResult.Findings := [FindingOf('Neu.pas')];
  Assert.AreEqual(1, TLinterMergeRisks.ExitCodeOf(mResult), 'neuer Fehler, nicht alle Units geprüft');
  mResult := CleanResult;
  mResult.Status := TMergeRiskStatus.OldGit;
  Assert.AreEqual(3, TLinterMergeRisks.ExitCodeOf(mResult), 'Git zu alt');
  mResult.Status := TMergeRiskStatus.Failed;
  Assert.AreEqual(3, TLinterMergeRisks.ExitCodeOf(mResult), 'Fehler');
end;

procedure TLinterMergeRisksTests.WritesTextAndJson;
var
  mRoot: TJSONObject;
begin
  FResult.Findings := [FindingOf('Src/Neu.pas')];
  Assert.AreEqual(1, Run(['--merge-risks', '--check', FFolder]));
  Assert.Contains(OutputText, 'Src/Neu.pas:7');
  Assert.AreEqual(1, Run(['--merge-risks', '--check', FFolder, '--format', 'json']));
  mRoot := TJsonRead.ParseObject(OutputText);
  try
    Assert.AreEqual('done', TJsonRead.Text(mRoot, 'status'));
    Assert.AreEqual(1, Integer(Length(TJsonRead.Objects(mRoot, 'findings'))));
  finally
    mRoot.Free;
  end;
end;

procedure TLinterMergeRisksTests.MissingTargetFails;
begin
  Assert.AreEqual(3, Run(['--merge-risks', '--check', TPath.Combine(FFolder, 'gibtsnicht')]));
  Assert.AreEqual(0, FCalls);
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterMergeRisksTests);

end.
