/// <summary>Tests: Ursprung einer Zeile hinter einem Merge (#2588) mit einem Prozessläufer-Ersatz und mit echtem git und
/// svn; fehlt eines, endet der Test damit ohne Prüfung.</summary>
unit Atlas.VersionControl.Repository.LineOrigin.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Core.VersionControl.TestSupport;

type
  /// <summary>Beide Umsetzungen von IAtlasVcsLineOrigin.</summary>
  [TestFixture]
  TAtlasVcsLineOriginTests = class
  private
    /// <summary>Prozessläufer-Ersatz; FRunnerRef hält ihn am Leben.</summary>
    FRunner: TVcsPartRunner;
    /// <summary>Referenz auf FRunner.</summary>
    FRunnerRef: IAtlasVcsRunner;
    /// <summary>Umsetzung für AKind mit FRunner.</summary>
    function OriginOf(AKind: TAtlasVcsKind): IAtlasVcsLineOrigin;
    /// <summary>Antworten von svn zum Merge r8, der r4 und r5 aus dem Branch nach src/A.pas übernimmt.</summary>
    procedure AnswerMerge;
    /// <summary>Ursprung der Zeile ALine von src/A.pas in AFolder, für die blame ARevision nennt.</summary>
    function RealOrigin(const AVcs: IAtlasVersionControl; const AFolder: string; ALine: Integer;
      const ARevision: string): TAtlasVcsLineOrigin;
  public
    /// <summary>Frischer Prozessläufer-Ersatz.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Prozessläufer-Ersatz frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Zeile aus einem Branch: Revision, Autor, Nachricht und Pfad dort, dazu der Merge.</summary>
    [Test]
    procedure SvnOriginNamesBranchRevision;
    /// <summary>Hat die Revision nichts übernommen, bleibt es bei zwei Aufrufen.</summary>
    [Test]
    procedure SvnPlainCommitAsksOnlyLog;
    /// <summary>Zeile, die der Merge selbst geändert hat, fehlende Zeile und unlesbare Datei im Branch: kein Ursprung.
    /// </summary>
    [Test]
    procedure SvnUnknownLineHasNoOrigin;
    /// <summary>Scheitert svn log oder ist seine Ausgabe unlesbar, scheitert die Frage.</summary>
    [Test]
    procedure SvnFailedLogFails;
    /// <summary>Echtes svn: zwei Revisionen im Branch, svn:mergeinfo am Ordner über der Datei, dieselbe Datei
    /// dazwischen auch auf trunk geändert.</summary>
    [Test]
    procedure SvnFindsRevisionBehindRealMerge;
    /// <summary>Echtes git: Commits am Anfang, in der Mitte und am Ende eines Branches, zwei Branches nacheinander.
    /// </summary>
    [Test]
    procedure GitFindsRealMerge;
    /// <summary>Git: Merge ist der älteste Commit der Hauptlinie, der die Änderung enthält, auch wenn ihr Commit mitten
    /// im Branch liegt.</summary>
    [Test]
    procedure GitNamesMergeOfBranchCommit;
    /// <summary>Git: Eine Änderung direkt auf der Hauptlinie und die an der Spitze haben keinen Merge.</summary>
    [Test]
    procedure GitMainLineCommitHasNoMerge;
    /// <summary>Ungültige Revision, Zeile oder Datei startet keinen Prozess.</summary>
    [Test]
    procedure InvalidArgumentsStartNoProcess;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.VersionControl.Repository.Internals.SvnMerge.Tests,
  Atlas.VersionControl.Repository.Providers.Git,
  Atlas.VersionControl.Repository.Providers.Svn,
  Core.VersionControl.TestSupport,
  Core.VersionControlChanges,
  Shell.Composition.Platform;

const
  /// <summary>src/A.pas in der Arbeitskopie und im Branch.</summary>
  cTrunkFile = 'EINS'#13#10'mehr'#13#10'zwei'#13#10'DREI'#13#10'sechs'#13#10'SIEBEN'#13#10;
  cBranchFile = 'eins'#10'zwei'#10'DREI'#10'vier'#10'SIEBEN'#10;
  /// <summary>Stände von src/A.pas für die Tests mit echtem git und svn.</summary>
  cStart = 'eins'#10'zwei'#10'drei'#10'vier'#10'fuenf'#10;
  cHashBranch = '8d10d4043522f3b7c5a1e9d0f2b4c6a8e0d1f3b5';
  cHashMerge = '66dfddceaa12f3b7c5a1e9d0f2b4c6a8e0d1f3b5';
  cHashMain = '11aa22bbcc12f3b7c5a1e9d0f2b4c6a8e0d1f3b5';
  cHashLater = '99ff88eedd12f3b7c5a1e9d0f2b4c6a8e0d1f3b5';
  cHashBranchTip = '77cc88eedd12f3b7c5a1e9d0f2b4c6a8e0d1f3b5';

/// <summary>svn blame --xml mit je einer Zeile für ARevisions.</summary>
function BlameXml(const ARevisions: TArray<string>): string;
var
  mIndex: Integer;
begin
  Result := '<?xml version="1.0" encoding="UTF-8"?>'#10'<blame>'#10'<target'#10'   path="A.pas">'#10;
  for mIndex := 0 to High(ARevisions) do
  begin
    Result := Result + '<entry'#10'   line-number="' + IntToStr(mIndex + 1) + '">'#10'<commit'#10'   revision="' +
      ARevisions[mIndex] + '">'#10'<author>bernd</author>'#10'<date>2026-12-21T10:30:04.932777Z</date>'#10 +
      '</commit>'#10'</entry>'#10;
  end;
  Result := Result + '</target>'#10'</blame>'#10;
end;

/// <summary>Neuer Testordner.</summary>
function NewFolder: string;
begin
  Result := TPath.Combine(TPath.GetTempPath, 'Atlas-Origin-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(TPath.Combine(Result, 'src'));
end;

{ TAtlasVcsLineOriginTests }

procedure TAtlasVcsLineOriginTests.Setup;
begin
  FRunner := TVcsPartRunner.Create;
  FRunnerRef := FRunner;
end;

procedure TAtlasVcsLineOriginTests.TearDown;
begin
  FRunner := nil;
  FRunnerRef := nil;
end;

function TAtlasVcsLineOriginTests.OriginOf(AKind: TAtlasVcsKind): IAtlasVcsLineOrigin;
var
  mVcs: IAtlasVersionControl;
begin
  if AKind = TAtlasVcsKind.Git then
  begin
    mVcs := TAtlasGitVersionControl.Create(Root, FRunnerRef, 'git.exe', 5000);
  end
  else
  begin
    mVcs := TAtlasSvnVersionControl.Create(Root, FRunnerRef, 'svn.exe', 5000, '');
  end;
  Assert.IsTrue(Supports(mVcs, IAtlasVcsLineOrigin, Result), 'bietet IAtlasVcsLineOrigin');
end;

procedure TAtlasVcsLineOriginTests.AnswerMerge;
begin
  FRunner.Answer('info --xml', '<?xml version="1.0"?><info><entry path="."><relative-url>^/trunk</relative-url>' +
    '</entry></info>');
  FRunner.Answer('log -g', SvnMergeLog);
  FRunner.Answer('cat src/A.pas@BASE', cTrunkFile);
  FRunner.Answer('cat ^/', cBranchFile);
  FRunner.Answer('blame --xml', BlameXml(['2', '2', '4', '2', '5']));
end;

function TAtlasVcsLineOriginTests.RealOrigin(const AVcs: IAtlasVersionControl; const AFolder: string; ALine: Integer;
  const ARevision: string): TAtlasVcsLineOrigin;
begin
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, (AVcs as IAtlasVcsLineOrigin).LineOrigin(
    TPath.Combine(TPath.Combine(AFolder, 'src'), 'A.pas'), ALine, ARevision, Result));
end;

procedure TAtlasVcsLineOriginTests.SvnOriginNamesBranchRevision;
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  AnswerMerge;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin(Under('src/A.pas'), 4, '8', mOrigin));
  Assert.AreEqual('4', mOrigin.Revision);
  Assert.AreEqual('bernd', mOrigin.Author);
  Assert.AreEqual('/branches/b/src/A.pas', mOrigin.Path);
  Assert.AreEqual('8', mOrigin.Merge);
  Assert.AreEqual('ATL-7 drei'#10#10'Zweite Zeile', mOrigin.Message);
  Assert.AreEqual('2026-12-22 13:22', FormatDateTime('yyyy-mm-dd hh:nn', mOrigin.Date));
  Assert.AreEqual(5, Integer(Length(FRunner.Calls)));
  Assert.AreEqual('log -g -v --xml -c 8 ^/@8 --non-interactive', FRunner.Calls[1]);
  Assert.AreEqual('cat src/A.pas@BASE --non-interactive', FRunner.Calls[2]);
  Assert.AreEqual('blame --xml ^/branches/b/src/A.pas@5 --non-interactive', FRunner.Calls[3]);
  Assert.AreEqual('cat ^/branches/b/src/A.pas@5 --non-interactive', FRunner.Calls[4]);
end;

procedure TAtlasVcsLineOriginTests.SvnPlainCommitAsksOnlyLog;
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  FRunner.Answer('info --xml', '<?xml version="1.0"?><info><entry path="."><relative-url>^/Kasse/trunk/lib' +
    '</relative-url></entry></info>');
  FRunner.Answer('log -g', '<?xml version="1.0"?><log><logentry revision="9"><msg>acht</msg></logentry></log>');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin(Under('src/A.pas'), 1, '9', mOrigin));
  Assert.AreEqual('', mOrigin.Merge);
  Assert.AreEqual(2, Integer(Length(FRunner.Calls)));
  Assert.AreEqual('log -g -v --xml -c 9 ^/Kasse@9 --non-interactive', FRunner.Calls[1]);
end;

procedure TAtlasVcsLineOriginTests.SvnUnknownLineHasNoOrigin;
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  AnswerMerge;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin(Under('src/A.pas'), 5, '8', mOrigin));
  Assert.AreEqual('', mOrigin.Merge, 'vom Merge selbst');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin(Under('src/A.pas'), 99, '8', mOrigin));
  Assert.AreEqual('', mOrigin.Merge, 'gibt es nicht');
  Setup;
  FRunner.Fail('blame');
  AnswerMerge;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin(Under('src/A.pas'), 4, '8', mOrigin));
  Assert.AreEqual('', mOrigin.Merge, 'im Branch nicht lesbar');
end;

procedure TAtlasVcsLineOriginTests.SvnFailedLogFails;
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  FRunner.Fail('log -g');
  AnswerMerge;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin(Under('src/A.pas'), 4, '8', mOrigin));
  Setup;
  FRunner.Answer('log -g', '<log><logentry revision="8"><logentry/></logentry></log>');
  AnswerMerge;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin(Under('src/A.pas'), 4, '8', mOrigin));
  Assert.AreEqual('', mOrigin.Merge);
end;

procedure TAtlasVcsLineOriginTests.SvnFindsRevisionBehindRealMerge;
var
  mRunner: IAtlasVcsRunner;
  mSvn, mFolder, mFile: string;
  mVcs: IAtlasVersionControl;

  procedure Svn(const AArguments: TArray<string>);
  begin
    Exec(mRunner, mSvn, AArguments + ['--non-interactive'], mFolder);
  end;

  procedure Commit(const AText, AMessage: string);
  begin
    TFile.WriteAllText(mFile, AText);
    Svn(['commit', '-q', '-m', AMessage, '--username', 'atlas']);
  end;

begin
  mSvn := TVcsChanges.ToolFor(TAtlasVcsKind.Svn, '');
  if SvnAdminOf(mSvn) = '' then
  begin
    Exit;
  end;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mFolder := NewFolder;
  try
    mFile := TPath.Combine(TPath.Combine(mFolder, 'src'), 'A.pas');
    CreateSvnWorkingCopy(mRunner, mSvn, mFolder, mFolder + '-svn', mFolder);
    TFile.WriteAllText(mFile, cStart);
    Svn(['add', '-q', 'src']);
    Commit(cStart, 'Start');
    Svn(['copy', '-q', '--parents', '-m', 'Branch', '^/trunk', '^/branches/b', '--username', 'atlas']);
    Svn(['switch', '-q', '^/branches/b']);
    Commit(cStart.Replace('zwei', 'ZWEI'), 'ATL-7 zwei');
    Commit(cStart.Replace('zwei', 'ZWEI').Replace('vier', 'VIER'), 'ATL-8 vier');
    Svn(['switch', '-q', '^/trunk']);
    Commit('neu'#10 + cStart, 'trunk');
    Svn(['update', '-q']);
    Svn(['merge', '-q', '^/branches/b']);
    Svn(['commit', '-q', '-m', 'Merge b', '--username', 'atlas']);
    Svn(['update', '-q']);
    mVcs := TAtlasSvnVersionControl.Create(mFolder, mRunner, mSvn);
    Assert.AreEqual('4', RealOrigin(mVcs, mFolder, 3, '7').Revision);
    Assert.AreEqual('ATL-8 vier', RealOrigin(mVcs, mFolder, 5, '7').Message);
    Assert.AreEqual('/branches/b/src/A.pas', RealOrigin(mVcs, mFolder, 5, '7').Path);
    Assert.AreEqual('', RealOrigin(mVcs, mFolder, 1, '6').Merge, 'direkt auf trunk');
  finally
    mVcs := nil;
    RemoveFolder(mFolder);
    RemoveFolder(mFolder + '-svn');
  end;
end;

procedure TAtlasVcsLineOriginTests.GitFindsRealMerge;
var
  mRunner: IAtlasVcsRunner;
  mGit, mFolder, mFirst, mMerge, mOther, mLast: string;
  mVcs: IAtlasVersionControl;

  function Git(const AArguments: TArray<string>): string;
  begin
    Result := Exec(mRunner, mGit, AArguments, mFolder);
  end;

  // Hash des neuen Commits, der AName ändert.
  function Commit(const AName, AText: string): string;
  begin
    TFile.WriteAllText(TPath.Combine(TPath.Combine(mFolder, 'src'), AName), AText);
    Git(['add', '-A']);
    Git(['commit', '-q', '-m', AText]);
    Result := Git(['rev-parse', 'HEAD']);
  end;

  function Merged(const ABranch: string): string;
  begin
    Git(['merge', '-q', '--no-ff', '-m', 'Merge', ABranch]);
    Result := Git(['rev-parse', 'HEAD']);
  end;

begin
  mGit := TVcsChanges.ToolFor(TAtlasVcsKind.Git, '');
  if mGit = '' then
  begin
    Exit;
  end;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mFolder := NewFolder;
  try
    InitGit(mRunner, mGit, mFolder, 'Atlas Test');
    Commit('B.pas', 'Start');
    Git(['branch', 'haupt']);
    Git(['branch', 'zwei']);
    Git(['checkout', '-q', '-b', 'eins']);
    mFirst := Commit('A.pas', 'a1');
    Commit('A.pas', 'a2');
    Git(['checkout', '-q', 'zwei']);
    mOther := Commit('C.pas', 'c1');
    Git(['checkout', '-q', 'haupt']);
    Commit('B.pas', 'b1');
    mMerge := Merged('eins');
    Commit('B.pas', 'b2');
    mVcs := TAtlasGitVersionControl.Create(mFolder, mRunner, mGit);
    Assert.AreEqual(mMerge, RealOrigin(mVcs, mFolder, 1, mFirst).Merge, 'erster Commit des Branches');
    Assert.AreEqual(mMerge, RealOrigin(mVcs, mFolder, 1, Git(['rev-parse', 'eins'])).Merge, 'letzter');
    Assert.AreEqual('', RealOrigin(mVcs, mFolder, 1, Git(['rev-parse', 'zwei^'])).Merge, 'auf der Hauptlinie');
    Assert.AreEqual('', RealOrigin(mVcs, mFolder, 1, mOther).Merge, 'noch nicht übernommen');
    mLast := Merged('zwei');
    Assert.AreEqual(mLast, RealOrigin(mVcs, mFolder, 1, mOther).Merge, 'zweiter Branch');
    Assert.AreEqual(mMerge, RealOrigin(mVcs, mFolder, 1, mFirst).Merge, 'der eigene, nicht der letzte Merge');
  finally
    mVcs := nil;
    RemoveFolder(mFolder);
  end;
end;

procedure TAtlasVcsLineOriginTests.GitNamesMergeOfBranchCommit;
const
  cPrefix = '--no-optional-locks -c core.quotepath=off -c color.ui=false ';
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  FRunner.Answer('log', cHashLater + ' ' + cHashMerge + #10 + cHashMerge + ' ' + cHashMain + ' ' + cHashBranchTip +
    #10 + cHashBranchTip + ' ' + cHashBranch + #10);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OriginOf(TAtlasVcsKind.Git).LineOrigin(Under('src/A.pas'), 2, cHashBranch, mOrigin));
  Assert.AreEqual(cPrefix + 'log --ancestry-path --format=%H %P ' + cHashBranch + '..HEAD --', FRunner.Calls[0]);
  Assert.AreEqual(cHashMerge, mOrigin.Merge);
  Assert.AreEqual('', mOrigin.Revision, 'blame nennt den Commit schon');
end;

procedure TAtlasVcsLineOriginTests.GitMainLineCommitHasNoMerge;
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  FRunner.Answer('log', cHashLater + ' ' + cHashMain + #10);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OriginOf(TAtlasVcsKind.Git).LineOrigin(Under('src/A.pas'), 2, cHashMain, mOrigin));
  Assert.AreEqual('', mOrigin.Merge, 'direkt auf der Hauptlinie');
  FRunner := TVcsPartRunner.Create;
  FRunnerRef := FRunner;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OriginOf(TAtlasVcsKind.Git).LineOrigin(Under('src/A.pas'), 2, cHashMain, mOrigin));
  Assert.AreEqual('', mOrigin.Merge, 'Spitze: keine Ausgabe');
end;

procedure TAtlasVcsLineOriginTests.InvalidArgumentsStartNoProcess;
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    OriginOf(TAtlasVcsKind.Git).LineOrigin(Under('A.pas'), 2, '--all', mOrigin));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin(Under('A.pas'), 2, '-r', mOrigin));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin(Under('A.pas'), 0, '6', mOrigin));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin('/anderswo/A.pas', 2, '6', mOrigin));
  Assert.AreEqual(0, Integer(Length(FRunner.Calls)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsLineOriginTests);

end.
