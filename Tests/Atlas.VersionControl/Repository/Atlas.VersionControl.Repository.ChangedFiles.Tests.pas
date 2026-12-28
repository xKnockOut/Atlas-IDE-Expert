/// <summary>Geänderte Dateien seit einem Stand unter Git und SVN (#2055): Aufrufe und Ergebnis.</summary>
unit Atlas.VersionControl.Repository.ChangedFiles.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>IAtlasVcsChangedFiles von Git und SVN mit aufgezeichneten Antworten.</summary>
  [TestFixture]
  TAtlasVcsChangedFilesTests = class
  public
    /// <summary>Git: Unterschied zum Stand mit Umbenennungen, dazu die unversionierten Dateien.</summary>
    [Test]
    procedure GitJoinsDiffAndUntracked;
    /// <summary>Git ohne Stand vergleicht mit HEAD; ein unsicherer Name startet nichts.</summary>
    [Test]
    procedure GitDefaultsToHead;
    /// <summary>Git: Nur aus dem Index entfernt (git rm --cached) heißt nicht gelöscht: ein Eintrag, geändert.
    /// </summary>
    [Test]
    procedure GitMergesRemovedFromIndexAndUntracked;
    /// <summary>SVN im Gesamt-Checkout: Verglichen wird nur der Ordner des Branches.</summary>
    [Test]
    procedure SvnFullCheckoutComparesOnlyTheBranchFolder;
    /// <summary>SVN: Dateien aus diff --summarize ohne Ordner und Eigenschaften, dazu die unversionierten.</summary>
    [Test]
    procedure SvnJoinsSummaryAndUnversioned;
    /// <summary>SVN ohne Stand vergleicht mit BASE; nur Zahlen gelten als Revision.</summary>
    [Test]
    procedure SvnDefaultsToBase;
    /// <summary>Früherer Name nach einer Umbenennung zwischen zwei Ständen; SVN kennt keinen.</summary>
    [Test]
    procedure NamesOldFileOfRename;
    /// <summary>Ein gescheiterter oder unlesbarer Aufruf liefert keine halbe Liste.</summary>
    [Test]
    procedure FailureHasNoFiles;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.ChangedFiles,
  Atlas.VersionControl.Repository.Providers.Git,
  Atlas.VersionControl.Repository.Providers.Svn,
  Atlas.VersionControl.Repository.TestSupport;

const
  cSvnSummary = '<?xml version="1.0" encoding="UTF-8"?>'#10'<diff>'#10'<paths>'#10 +
    '<path'#10'   props="none"'#10'   kind="file"'#10'   item="modified">src/B.pas</path>'#10 +
    '<path item="deleted" props="none" kind="file">C &amp; D.pas</path>'#10 +
    '<path item="added" props="none" kind="dir">src</path>'#10 +
    '<path item="none" props="modified" kind="file">src/E.pas</path>'#10 +
    '<path item="added" props="none" kind="file">N.pas</path>'#10'</paths>'#10'</diff>'#10;
  cSvnStatus = '<?xml version="1.0" encoding="UTF-8"?>'#10'<status>'#10'<target path=".">'#10 +
    '<entry path="src/B.pas"><wc-status item="modified" props="none" revision="3"></wc-status></entry>'#10 +
    '<entry path="U.pas"><wc-status item="unversioned" props="none"></wc-status></entry>'#10 +
    '</target>'#10'</status>'#10;

/// <summary>Geänderte Dateien von AVcs seit ARevision als „Art Pfad“ bzw. „Art Alt > Pfad“, mit | getrennt.</summary>
function Since(const AVcs: IAtlasVersionControl; const ARevision: string; AExpected: TAtlasVcsOutcome): string;
const
  cKinds: array[TAtlasVcsChangeKind] of string = ('M', 'A', 'D', 'R', 'C', 'T', 'X', 'U', '!', '?');
var
  mFiles: IAtlasVcsChangedFiles;
  mChanges: TArray<TAtlasVcsChange>;
  mChange: TAtlasVcsChange;
  mLine: string;
begin
  Result := '';
  Assert.IsTrue(Supports(AVcs, IAtlasVcsChangedFiles, mFiles), 'angeboten');
  Assert.AreEqual<TAtlasVcsOutcome>(AExpected, mFiles.ChangesSince(ARevision, mChanges));
  for mChange in mChanges do
  begin
    mLine := mChange.Path;
    if mChange.OldPath <> '' then
    begin
      mLine := mChange.OldPath + ' > ' + mLine;
    end;
    Result := Result + cKinds[mChange.Kind] + ' ' + mLine + '|';
  end;
end;

{ TAtlasVcsChangedFilesTests }

procedure TAtlasVcsChangedFilesTests.GitJoinsDiffAndUntracked;
var
  mRunner: TVcsPartRunner;
  mVcs: IAtlasVersionControl;
begin
  mRunner := TVcsPartRunner.Create;
  mVcs := TAtlasGitVersionControl.Create(Root, mRunner, 'git.exe');
  mRunner.Answer('diff', 'M'#0'src/A.pas'#0'R092'#0'Alt.pas'#0'Neu.pas'#0'D'#0'Weg.pas'#0);
  mRunner.Answer('ls-files', 'src/U.pas'#0'Ü.txt'#0);
  Assert.AreEqual('M ' + Under('src/A.pas') + '|R ' + Under('Alt.pas') + ' > ' + Under('Neu.pas') + '|D ' +
    Under('Weg.pas') + '|U ' + Under('src/U.pas') + '|U ' + Under('Ü.txt') + '|',
    Since(mVcs, 'a41f09c', TAtlasVcsOutcome.Ok));
  Assert.AreEqual(cGitPrefix + 'diff --name-status -z -M a41f09c --', mRunner.Calls[0]);
  Assert.AreEqual(cGitPrefix + 'ls-files -z --others --exclude-standard', mRunner.Calls[1]);
end;

procedure TAtlasVcsChangedFilesTests.GitMergesRemovedFromIndexAndUntracked;
var
  mRunner: TVcsPartRunner;
  mVcs: IAtlasVersionControl;
begin
  mRunner := TVcsPartRunner.Create;
  mVcs := TAtlasGitVersionControl.Create(Root, mRunner, 'git.exe');
  mRunner.Answer('diff', 'D'#0'A.pas'#0'D'#0'Weg.pas'#0);
  mRunner.Answer('ls-files', 'A.pas'#0'Neu.pas'#0);
  Assert.AreEqual('M ' + Under('A.pas') + '|D ' + Under('Weg.pas') + '|U ' + Under('Neu.pas') + '|',
    Since(mVcs, 'a41f09c', TAtlasVcsOutcome.Ok));
end;

procedure TAtlasVcsChangedFilesTests.SvnFullCheckoutComparesOnlyTheBranchFolder;
var
  mRunner: TVcsPartRunner;
  mVcs: IAtlasVersionControl;
begin
  mRunner := TVcsPartRunner.Create;
  mVcs := TAtlasSvnVersionControl.Create(Root, mRunner, 'svn.exe', 5000, Under('Kasse/branches/x/Src'));
  mRunner.Answer('relative-url ' + Under('Kasse/branches/x/Src'), '^/Kasse/branches/x/Src'#10);
  mRunner.Answer('relative-url', '^/'#10);
  mRunner.Answer('diff', cSvnSummary);
  mRunner.Answer('status', cSvnStatus);
  Since(mVcs, '3', TAtlasVcsOutcome.Ok);
  Assert.AreEqual('diff --summarize --xml -r 3 Kasse/branches/x@ --non-interactive',
    mRunner.Calls[High(mRunner.Calls) - 1]);
  Assert.AreEqual('status --xml Kasse/branches/x@ --non-interactive', mRunner.Calls[High(mRunner.Calls)]);
end;

procedure TAtlasVcsChangedFilesTests.GitDefaultsToHead;
var
  mRunner: TVcsPartRunner;
  mVcs: IAtlasVersionControl;
begin
  mRunner := TVcsPartRunner.Create;
  mVcs := TAtlasGitVersionControl.Create(Root, mRunner, 'git.exe');
  mRunner.Answer('diff', '');
  mRunner.Answer('ls-files', '');
  Assert.AreEqual('', Since(mVcs, '', TAtlasVcsOutcome.Ok));
  Assert.AreEqual(cGitPrefix + 'diff --name-status -z -M HEAD --', mRunner.Calls[0]);
  Assert.AreEqual('', Since(mVcs, '--output=x', TAtlasVcsOutcome.Failed));
  Assert.AreEqual<Integer>(2, Length(mRunner.Calls), 'kein Aufruf mit einer Option als Stand');
end;

procedure TAtlasVcsChangedFilesTests.SvnJoinsSummaryAndUnversioned;
var
  mRunner: TVcsPartRunner;
  mVcs: IAtlasVersionControl;
begin
  mRunner := TVcsPartRunner.Create;
  mVcs := TAtlasSvnVersionControl.Create(Root, mRunner, 'svn.exe');
  mRunner.Answer('diff', cSvnSummary);
  mRunner.Answer('status', cSvnStatus);
  Assert.AreEqual('M ' + Under('src/B.pas') + '|D ' + Under('C & D.pas') + '|A ' + Under('N.pas') + '|U ' +
    Under('U.pas') + '|', Since(mVcs, '3', TAtlasVcsOutcome.Ok));
  Assert.AreEqual('diff --summarize --xml -r 3 . --non-interactive', mRunner.Calls[0]);
end;

procedure TAtlasVcsChangedFilesTests.SvnDefaultsToBase;
var
  mRunner: TVcsPartRunner;
  mVcs: IAtlasVersionControl;
begin
  mRunner := TVcsPartRunner.Create;
  mVcs := TAtlasSvnVersionControl.Create(Root, mRunner, 'svn.exe');
  mRunner.Answer('diff', cSvnSummary);
  mRunner.Answer('status', cSvnStatus);
  Since(mVcs, '', TAtlasVcsOutcome.Ok);
  Assert.AreEqual('diff --summarize --xml -r BASE . --non-interactive', mRunner.Calls[0]);
  Assert.AreEqual('', Since(mVcs, '3:HEAD', TAtlasVcsOutcome.Failed));
  Assert.AreEqual<Integer>(2, Length(mRunner.Calls));
end;

procedure TAtlasVcsChangedFilesTests.NamesOldFileOfRename;
var
  mRunner: TVcsPartRunner;
  mVcs: IAtlasVersionControl;
  mFiles: IAtlasVcsChangedFiles;
  mOld: string;
begin
  mRunner := TVcsPartRunner.Create;
  mVcs := TAtlasGitVersionControl.Create(Root, mRunner, 'git.exe');
  mRunner.Answer('diff', 'R100'#0'X.pas'#0'Y.pas'#0'R092'#0'Alt.pas'#0'Neu.pas'#0);
  Assert.IsTrue(Supports(mVcs, IAtlasVcsChangedFiles, mFiles));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mFiles.RenamedFrom(Under('Neu.pas'), 'a41', 'b52', mOld));
  Assert.AreEqual(Under('Alt.pas'), mOld);
  Assert.AreEqual(cGitPrefix + 'diff --name-status -z -M --diff-filter=R a41 b52 --', mRunner.Calls[0]);
  mFiles.RenamedFrom(Under('Alt.pas'), '', '', mOld);
  Assert.AreEqual('', mOld);
  Assert.AreEqual(cGitPrefix + 'diff --name-status -z -M --diff-filter=R HEAD --', mRunner.Calls[1]);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, mFiles.RenamedFrom(Under('Neu.pas'), 'a41', '--output=x',
    mOld));
  mFiles := nil;
  mRunner := TVcsPartRunner.Create;
  mVcs := TAtlasSvnVersionControl.Create(Root, mRunner, 'svn.exe');
  Assert.IsTrue(Supports(mVcs, IAtlasVcsChangedFiles, mFiles));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mFiles.RenamedFrom(Under('Neu.pas'), '3', '4', mOld));
  Assert.AreEqual('', mOld);
  Assert.AreEqual<Integer>(0, Length(mRunner.Calls));
end;

procedure TAtlasVcsChangedFilesTests.FailureHasNoFiles;
var
  mGit, mSvn: TVcsPartRunner;
  mVcs: IAtlasVersionControl;
begin
  mGit := TVcsPartRunner.Create;
  mVcs := TAtlasGitVersionControl.Create(Root, mGit, 'git.exe');
  mGit.Answer('diff', 'M'#0'src/A.pas'#0);
  mGit.Fail('ls-files');
  Assert.AreEqual('', Since(mVcs, 'a41f09c', TAtlasVcsOutcome.Failed));
  mGit := TVcsPartRunner.Create;
  mVcs := TAtlasGitVersionControl.Create(Root, mGit, 'git.exe');
  mGit.Answer('diff', 'M'#0);
  Assert.AreEqual('', Since(mVcs, 'a41f09c', TAtlasVcsOutcome.Failed), 'abgeschnittene Ausgabe');
  mSvn := TVcsPartRunner.Create;
  mVcs := TAtlasSvnVersionControl.Create(Root, mSvn, 'svn.exe');
  mSvn.Answer('diff', '<diff><paths><path');
  mSvn.Answer('status', cSvnStatus);
  Assert.AreEqual('', Since(mVcs, '3', TAtlasVcsOutcome.Failed), 'unlesbares XML');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsChangedFilesTests);

end.
