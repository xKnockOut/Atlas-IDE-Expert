/// <summary>Weitere Tests von Core.TemporaryWorktree: Schalter des Benutzers und Wurzel des Repositorys.</summary>
/// <remarks>
/// Die Wurzel wird mit nachgestelltem git geprüft, der Wechsel mit Submodul mit echtem git; ohne git auf dem Rechner
/// bleibt dieser Test ohne Prüfung.</remarks>
unit Core.TemporaryWorktree.Regressions.Tests;

interface

uses
  DUnitX.TestFramework,
  Core.GitCall;

type
  /// <summary>Tests der Klasse TTemporaryWorktree zu Submodulen und Verknüpfungen.</summary>
  [TestFixture]
  TTemporaryWorktreeRegressionTests = class
  private
    /// <summary>Zahl der Aufrufe des nachgestellten git.</summary>
    FCalls: Integer;
    /// <summary>git, das in jedem Ordner ATop als Wurzel nennt, als Weg dorthin ACdup und im Ordner ACandidate
    /// die Wurzel ACandidateTop mit leerem Weg; ein anderer Ordner ist kein Repository.</summary>
    function LinkGit(const ATop, ACdup, ACandidate, ACandidateTop: string): TGitCall;
  public
    /// <summary>Noch kein Aufruf.</summary>
    [Setup]
    procedure Setup;
    /// <summary>submodule.recurse=true des Benutzers hält den Wechsel des Stands nicht auf, obwohl das Submodul im
    /// Worktree fehlt.</summary>
    [Test]
    procedure ChecksOutDespiteSubmoduleRecurse;
    /// <summary>Hinter einer Verknüpfung bleibt die Wurzel in der Schreibweise des Aufrufers; zeigt die Verknüpfung
    /// mitten ins Repository oder in ein anderes, gilt die Antwort von git.</summary>
    [Test]
    [TestCase('Verknüpfung', '/link/Tests,../,/link,/repo,/link')]
    [TestCase('Unterordner', '/linkD,../,/,,/repo')]
    [TestCase('Anderes Repository', '/link/Tests,../,/link,/anders,/repo')]
    procedure LinkedFolderKeepsCallersPath(const AFolder, ACdup, ACandidate, ACandidateTop, AExpected: string);
    /// <summary>Liegt der Ordner unter der genannten Wurzel, genügt ein Aufruf von git.</summary>
    [Test]
    procedure PlainFolderAsksOnce;
    /// <summary>git nennt Windows-Pfade mit Schrägstrichen; die Wurzel bekommt die Trenner von Windows.</summary>
    [Test]
    [TestCase('Laufwerk', 'C:/repo,C:\repo\Tests,C:\repo')]
    [TestCase('Freigabe', '//server/repo,\\server\repo\Tests,\\server\repo')]
    procedure WindowsRootHasBackslashes(const ATop, AFolder, AExpected: string);
    /// <summary>Ohne Repository gibt es keine Wurzel.</summary>
    [Test]
    procedure NoRepositoryFails;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Tests.VcsTools,
  Atlas.Tests.FakeGit,
  Core.CheckCi,
  Core.TemporaryWorktree,
  Core.VersionControl.TestSupport,
  Shell.Composition.Platform;

procedure TTemporaryWorktreeRegressionTests.Setup;
begin
  FCalls := 0;
end;

function TTemporaryWorktreeRegressionTests.LinkGit(const ATop, ACdup, ACandidate, ACandidateTop: string): TGitCall;
begin
  Result := TFakeGit.Call(
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    var
      mCall: string;
    begin
      Inc(FCalls);
      mCall := string.Join(' ', AArgs);
      AOutput := '';
      if mCall = 'rev-parse --show-toplevel' then
      begin
        AOutput := ATop + #10;
      end
      else if mCall = 'rev-parse --show-cdup' then
      begin
        AOutput := ACdup + #10;
      end
      else if (mCall = 'rev-parse --show-toplevel --show-cdup') and (ARoot = ACandidate) and (ACandidateTop <> '') then
      begin
        AOutput := ACandidateTop + #10#10;
      end;
      Result := AOutput <> '';
    end);
end;

procedure TTemporaryWorktreeRegressionTests.LinkedFolderKeepsCallersPath(const AFolder, ACdup, ACandidate,
  ACandidateTop, AExpected: string);
var
  mRoot: string;
begin
  Assert.IsTrue(TTemporaryWorktree.RootOf(LinkGit('/repo', ACdup, ACandidate, ACandidateTop), AFolder, mRoot));
  Assert.AreEqual(AExpected, mRoot);
end;

procedure TTemporaryWorktreeRegressionTests.PlainFolderAsksOnce;
var
  mRoot: string;
begin
  Assert.IsTrue(TTemporaryWorktree.RootOf(LinkGit('/repo', '', '', ''), '/repo/Tests', mRoot));
  Assert.AreEqual('/repo', mRoot);
  Assert.IsTrue(TTemporaryWorktree.RootOf(LinkGit('/repo', '', '', ''), '/repo', mRoot));
  Assert.AreEqual(2, FCalls);
end;

procedure TTemporaryWorktreeRegressionTests.WindowsRootHasBackslashes(const ATop, AFolder, AExpected: string);
var
  mRoot: string;
begin
  Assert.IsTrue(TTemporaryWorktree.RootOf(LinkGit(ATop, '', '', ''), AFolder, mRoot));
  Assert.AreEqual(AExpected, mRoot);
  Assert.AreEqual(1, FCalls);
end;

procedure TTemporaryWorktreeRegressionTests.NoRepositoryFails;
var
  mRoot: string;
begin
  Assert.IsFalse(TTemporaryWorktree.RootOf(TFakeGit.Call(
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      AOutput := 'fatal: not a git repository'#10;
      Result := False;
    end), '/leer', mRoot));
end;

/// <summary>Neues Repository in AFolder mit der Datei AName und einem Commit.</summary>
procedure NewRepository(const ARunner: IAtlasVcsRunner; const AGit, AFolder, AName: string);
begin
  ForceDirectories(AFolder);
  InitGit(ARunner, AGit, AFolder, 'Atlas Test');
  TFile.WriteAllText(TPath.Combine(AFolder, AName), '1');
  Exec(ARunner, AGit, ['add', '-A'], AFolder);
  Exec(ARunner, AGit, ['commit', '-q', '-m', 'Eins'], AFolder);
end;

procedure TTemporaryWorktreeRegressionTests.ChecksOutDespiteSubmoduleRecurse;
var
  mRunner: IAtlasVcsRunner;
  mGit, mFolder, mMain, mError: string;
  mWorktree: TTemporaryWorktree;
begin
  mGit := TNeededVcsTools.Git('Core.TemporaryWorktree.Regressions.Tests');
  if mGit = '' then
  begin
    Exit;
  end;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mFolder := TPath.Combine(TPath.GetTempPath, 'atlas-worktree-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  try
    NewRepository(mRunner, mGit, TPath.Combine(mFolder, 'teil'), 'Teil.pas');
    mMain := TPath.Combine(mFolder, 'haupt');
    NewRepository(mRunner, mGit, mMain, 'Haupt.pas');
    Exec(mRunner, mGit, ['-c', 'protocol.file.allow=always', 'submodule', '--quiet', 'add',
      TPath.Combine(mFolder, 'teil'), 'teil'], mMain);
    Exec(mRunner, mGit, ['commit', '-q', '-m', 'Zwei'], mMain);
    TFile.WriteAllText(TPath.Combine(mMain, 'Haupt.pas'), '3');
    Exec(mRunner, mGit, ['commit', '-q', '-a', '-m', 'Drei'], mMain);
    Exec(mRunner, mGit, ['config', 'submodule.recurse', 'true'], mMain);
    mWorktree := TTemporaryWorktree.Create(TGitCalls.New(mRunner, mGit, TCheckCi.cGitTimeoutMs, nil), mMain,
      TPath.Combine(mFolder, 'kopie'));
    try
      Assert.IsTrue(mWorktree.Add('HEAD', mError), mError);
      Assert.IsTrue(mWorktree.Checkout('HEAD^', mError), mError);
      Assert.AreEqual('1', TFile.ReadAllText(TPath.Combine(mWorktree.Folder, 'Haupt.pas')));
    finally
      mWorktree.Free;
    end;
  finally
    RemoveFolder(mFolder);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TTemporaryWorktreeRegressionTests);

end.
