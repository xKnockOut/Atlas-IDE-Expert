/// <summary>Tests von Core.CheckCi.Base: Vergleichsstand von check_ci und get_generated_files mit echtem git.</summary>
/// <remarks>Fehlt git, enden die Tests ohne Prüfung.</remarks>
unit Core.CheckCi.Base.Tests;

interface

uses
  DUnitX.TestFramework,
  Core.CheckCi,
  Core.GeneratedFiles,
  Core.CheckCi.TestSupport;

type
  [TestFixture]
  TCheckCiBaseTests = class
  private
    /// <summary>Repository mit ausgechecktem Branch feature.</summary>
    FRepo: TCheckCiRepository;
    /// <summary>check_ci seit ASince.</summary>
    function Check(const ASince: string): TCheckCiResult;
    /// <summary>get_generated_files seit ASince.</summary>
    function Listed(const ASince: string): TGeneratedFilesResult;
  public
    /// <summary>Repository anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Repository löschen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die alten Fassungen aller geänderten Quelldateien kommen aus einem Aufruf statt aus einem „git show“
    /// je Datei (#4322); geänderte uses-Klauseln werden weiter erkannt.</summary>
    [Test]
    procedure OldSourcesComeFromOneCall;
    /// <summary>Ein Wert mit Bindestrich am Anfang ist kein Stand: git läse ihn als Option und überschriebe mit
    /// --output die genannte Datei.</summary>
    [Test]
    procedure OptionAsSinceIsRejected;
    /// <summary>Unbekannter Stand: Fehler mit dem Wert statt „nichts geändert“.</summary>
    [Test]
    procedure UnknownSinceIsAnError;
    /// <summary>Tag, Branch und Kurzform werden zum Commit.</summary>
    [Test]
    procedure SinceBecomesCommit;
    /// <summary>Ohne since zählt der nächste Abzweig, also Prepare und nicht main-merging: Was die CI auf Prepare
    /// erzeugt hat, ist keine eigene Änderung.</summary>
    [Test]
    procedure DefaultIsNearestFork;
    /// <summary>Gleicher Abstand: Prepare geht vor, davon die höchste Version (v2.10.0 nach v2.9.0).</summary>
    [Test]
    procedure HighestPrepareWins;
    /// <summary>Zwei Prepare-Branches in verschiedenem Abstand (#4353): Es zählt der nähere, auch wenn es eine höhere
    /// Version gibt; sonst gälten fremde Änderungen als eigene.</summary>
    [Test]
    procedure NearestPrepareBeatsHigherVersion;
    /// <summary>Ein Prepare-Branch nur auf dem eigenen Rechner zählt neben denen unter origin.</summary>
    [Test]
    procedure LocalPrepareCountsBesideOrigin;
    /// <summary>Genannter Branch, der inzwischen weiter ist: Es zählt der Abzweig, nicht die Spitze.</summary>
    [Test]
    procedure NamedBranchMeansItsFork;
    /// <summary>Branch von main-merging: Dorthin gehören erzeugte Dateien mit in den Pull Request.</summary>
    [Test]
    procedure MainMergingAllowsGeneratedFiles;
    /// <summary>Auf Prepare gemeldet, auch gegenüber einem genannten Commit ab dem Abzweig; ein älterer Stand enthielte
    /// die Commits der CI.</summary>
    [Test]
    procedure PrepareForbidsGeneratedFiles;
    /// <summary>Pfad mit Umlaut bleibt lesbar: Eine neue Doku-Datei betrifft kein Package.</summary>
    [Test]
    procedure UmlautPathStaysReadable;
  end;

implementation

uses
  System.Classes,
  Core.GitCall,
  Core.CheckCi.Plan,
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Findings.Output;

/// <summary>AGit, das jeden Aufruf nach ACalls schreibt; eigene Routine, damit sich die Methodenreferenz nicht selbst
/// festhält.</summary>
function Recording(const AGit: TGitCall; const ACalls: TStrings): TGitCall;
begin
  Result :=
    function(const AFolder: string; const AArgs: TArray<string>): TToolResult
    begin
      ACalls.Add(AArgs[0]);
      Result := AGit(AFolder, AArgs);
    end;
end;

{ TCheckCiBaseTests }

procedure TCheckCiBaseTests.OldSourcesComeFromOneCall;
var
  mCalls: TStringList;
  mHost: TCheckCiHost;
  mRequest: TCheckCiRequest;
  mResult: TCheckCiResult;
begin
  if not FRepo.HasGit then
  begin
    Exit;
  end;
  FRepo.Put('Application/A.pas', 'unit A; interface uses B; implementation end.');
  FRepo.Put('Application/B.pas', 'unit B; interface implementation end.');
  FRepo.Put(TCheckCiPlan.cTableFile, '{"scripts":[{"script":"Tools/Nur-Uses.ps1","when":["uses"]}]}');
  mRequest := Default(TCheckCiRequest);
  mRequest.Folder := FRepo.Folder;
  mRequest.Since := FRepo.Commit('Units');
  FRepo.Put('Application/B.pas', 'unit B; interface implementation begin end.');
  FRepo.Put('Application/A.pas', 'unit A; interface uses B ; implementation end.');
  mCalls := TStringList.Create;
  try
    mHost := FRepo.Host;
    mHost.Git := Recording(mHost.Git, mCalls);
    mResult := TCheckCi.Run(mRequest, mHost);
    Assert.AreEqual('', mResult.Error);
    Assert.AreEqual(0, Integer(Length(mResult.Scripts)), 'gleiche uses-Klauseln');
    FRepo.Put('Application/A.pas', 'unit A; interface uses B, C; implementation end.');
    mResult := TCheckCi.Run(mRequest, mHost);
    Assert.AreEqual(1, Integer(Length(mResult.Scripts)), 'uses geändert');
    Assert.AreEqual(-1, mCalls.IndexOf('show'), mCalls.CommaText);
  finally
    mCalls.Free;
  end;
end;

procedure TCheckCiBaseTests.Setup;
begin
  FRepo := TCheckCiRepository.Create;
end;

procedure TCheckCiBaseTests.TearDown;
begin
  FreeAndNil(FRepo);
end;

function TCheckCiBaseTests.Check(const ASince: string): TCheckCiResult;
var
  mRequest: TCheckCiRequest;
begin
  mRequest := Default(TCheckCiRequest);
  mRequest.Folder := FRepo.Folder;
  mRequest.Since := ASince;
  Result := TCheckCi.Run(mRequest, FRepo.Host);
end;

function TCheckCiBaseTests.Listed(const ASince: string): TGeneratedFilesResult;
begin
  Result := TGeneratedFiles.Run(FRepo.Folder, ASince, FRepo.Host.Git);
end;

procedure TCheckCiBaseTests.OptionAsSinceIsRejected;
var
  mFile: string;
begin
  if not FRepo.HasGit then
  begin
    Exit;
  end;
  FRepo.Put('opfer.txt', 'wichtig');
  mFile := TPath.Combine(FRepo.Folder, 'opfer.txt');
  Assert.AreEqual(TFindingsOutput.cExitFailure, Check('--output=' + mFile).ExitCode);
  Assert.Contains(Check('--output=' + mFile).Error, '--output=');
  Assert.Contains(Listed(' --output=' + mFile).Error, '--output=');
  Assert.AreEqual('wichtig', TFile.ReadAllText(mFile, TEncoding.UTF8));
end;

procedure TCheckCiBaseTests.UnknownSinceIsAnError;
begin
  if not FRepo.HasGit then
  begin
    Exit;
  end;
  Assert.Contains(Listed('gibtesnicht').Error, 'gibtesnicht');
  Assert.Contains(Check('gibtesnicht').Error, 'gibtesnicht');
  Assert.AreEqual(TFindingsOutput.cExitFailure, Check('gibtesnicht').ExitCode);
end;

procedure TCheckCiBaseTests.SinceBecomesCommit;
begin
  if not FRepo.HasGit then
  begin
    Exit;
  end;
  FRepo.Git(['tag', 'v2.5.9', FRepo.Start]);
  Assert.AreEqual(FRepo.Start, Check('v2.5.9').Base.Commit);
  Assert.AreEqual(FRepo.Fork, Listed('HEAD~1').Base.Commit);
  Assert.AreEqual(FRepo.Fork, Check(' ' + FRepo.Fork.Substring(0, 10) + ' ').Base.Commit);
end;

procedure TCheckCiBaseTests.DefaultIsNearestFork;
var
  mResult: TCheckCiResult;
begin
  if not FRepo.HasGit then
  begin
    Exit;
  end;
  mResult := Check('');
  Assert.AreEqual(FRepo.Fork, mResult.Base.Commit);
  Assert.AreEqual(0, Integer(Length(mResult.Generated)));
  Assert.AreEqual(TFindingsOutput.cExitClean, mResult.ExitCode);
  Assert.AreEqual(0, Listed('').ChangedCount);
end;

procedure TCheckCiBaseTests.HighestPrepareWins;
begin
  if not FRepo.HasGit then
  begin
    Exit;
  end;
  FRepo.Git(['update-ref', 'refs/remotes/origin/Prepare/v2.9.0', FRepo.Fork]);
  FRepo.Git(['update-ref', 'refs/remotes/origin/Prepare/v2.10.0', FRepo.Fork]);
  Assert.AreEqual('origin/Prepare/v2.10.0', Check('').Base.Origin);
  Assert.Contains(TCheckCi.Text(Check('')), '(origin/Prepare/v2.10.0)');
  FRepo.Git(['checkout', '-q', 'main-merging']);
  Assert.AreEqual('origin/Prepare/v2.10.0', Check('').Base.Origin);
end;

procedure TCheckCiBaseTests.NearestPrepareBeatsHigherVersion;
var
  mResult: TCheckCiResult;
begin
  if not FRepo.HasGit then
  begin
    Exit;
  end;
  FRepo.Git(['checkout', '-q', '-b', 'Prepare/v2.99.0', FRepo.Start]);
  FRepo.Put('docs/Neu.md', 'nächste Version');
  FRepo.Commit('Nächste Version');
  FRepo.Publish('Prepare/v2.99.0');
  FRepo.Git(['checkout', '-q', 'feature']);
  mResult := Check('');
  Assert.AreEqual(FRepo.Fork, mResult.Base.Commit);
  Assert.AreEqual('origin/' + TCheckCiRepository.cPrepare, mResult.Base.Origin);
  Assert.AreEqual(0, Integer(Length(mResult.Generated)), 'die erzeugten Dateien von Prepare sind keine eigenen');
  // Umgekehrt zählt auf einem Branch der höheren Version diese.
  FRepo.Git(['checkout', '-q', '-b', 'weiter', 'Prepare/v2.99.0']);
  Assert.AreEqual('origin/Prepare/v2.99.0', Check('').Base.Origin);
end;

procedure TCheckCiBaseTests.LocalPrepareCountsBesideOrigin;
begin
  if not FRepo.HasGit then
  begin
    Exit;
  end;
  FRepo.Git(['branch', 'Prepare/v2.0.0']);
  FRepo.Put('docs/Neu.md', 'neu');
  FRepo.Commit('Neu');
  Assert.AreEqual('Prepare/v2.0.0', Check('').Base.Origin);
end;

procedure TCheckCiBaseTests.NamedBranchMeansItsFork;
var
  mResult: TCheckCiResult;
begin
  if not FRepo.HasGit then
  begin
    Exit;
  end;
  FRepo.AdvancePrepare;
  mResult := Check(TCheckCiRepository.cPrepare);
  Assert.AreEqual(FRepo.Fork, mResult.Base.Commit);
  Assert.AreEqual(TFindingsOutput.cExitClean, mResult.ExitCode);
  Assert.AreEqual(0, Listed('origin/' + TCheckCiRepository.cPrepare).ChangedCount);
  Assert.AreEqual(FRepo.Fork, Check('').Base.Commit);
end;

procedure TCheckCiBaseTests.MainMergingAllowsGeneratedFiles;
var
  mStart: string;
  mResult: TCheckCiResult;
begin
  if not FRepo.HasGit then
  begin
    Exit;
  end;
  FRepo.Git(['checkout', '-q', 'main-merging']);
  FRepo.Put('README.md', 'Atlas');
  mStart := FRepo.Commit('Readme');
  FRepo.Publish('main-merging');
  FRepo.Git(['checkout', '-q', '-b', 'abgleich']);
  FRepo.Put(TCheckCiRepository.cGenerated, 'Regeln 1b');
  FRepo.Commit('Regeln');
  mResult := Check('');
  Assert.AreEqual(mStart, mResult.Base.Commit);
  Assert.AreEqual(0, Integer(Length(mResult.Generated)));
  Assert.AreEqual(TFindingsOutput.cExitClean, mResult.ExitCode);
  Assert.AreEqual(TFindingsOutput.cExitClean, Check('main-merging').ExitCode);
  // Der Änderungsstand bleibt eine Auskunft, ein Zurücksetzen wäre hier falsch.
  Assert.AreEqual(1, Listed('').ChangedCount);
  Assert.DoesNotContain(TGeneratedFiles.Text(Listed('')), 'git checkout');
end;

procedure TCheckCiBaseTests.PrepareForbidsGeneratedFiles;
begin
  if not FRepo.HasGit then
  begin
    Exit;
  end;
  FRepo.Put(TCheckCiRepository.cGenerated, 'Regeln von Hand');
  FRepo.Commit('Regeln');
  Assert.AreEqual(1, Integer(Length(Check('').Generated)));
  Assert.AreEqual(1, Integer(Length(Check(FRepo.Fork).Generated)));
  Assert.AreEqual(1, Integer(Length(Check('HEAD~1').Generated)));
  Assert.AreEqual(0, Integer(Length(Check(FRepo.Start).Generated)));
  Assert.Contains(TGeneratedFiles.Text(Listed('')), 'git checkout ' + FRepo.Fork);
end;

procedure TCheckCiBaseTests.UmlautPathStaysReadable;
var
  mResult: TCheckCiResult;
begin
  if not FRepo.HasGit then
  begin
    Exit;
  end;
  FRepo.Put('docs/Übersicht.md', 'neu');
  mResult := Check('');
  Assert.IsFalse(mResult.Scope.All, mResult.Scope.AllReason);
  Assert.IsTrue(mResult.Scope.IsChanged('docs/Übersicht.md'));
end;

initialization
  TDUnitX.RegisterTestFixture(TCheckCiBaseTests);

end.
