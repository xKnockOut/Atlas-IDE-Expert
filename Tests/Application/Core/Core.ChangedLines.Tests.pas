unit Core.ChangedLines.Tests;

// Tests für die geänderten Zeilen eines Arbeitsbereichs (#2405): welche Basis wie an TVcsChanges.Load geht (Abzweig,
// nicht Übertragenes, letzte N Tage; SVN kennt keinen Abzweig), welcher Hauptzweig gilt, welche Arbeitskopie die
// Anfrage meint, welche Dateien in die Antwort kommen und wie die Tage begrenzt werden. Ein nachgestelltes TVcsChanges
// ersetzt git und svn; die Aufrufe von git bzw. svn prüft Core.VersionControlChanges.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreChangedLinesTests = class
  public
    [Test]
    procedure UncommittedComparesWithHead;
    [Test]
    procedure BranchUsesMergeBaseWithMainAndUncommitted;
    /// <summary>Ein eigener Zweig ersetzt main (#2053).</summary>
    [Test]
    procedure BranchUsesTheRequestedRef;
    /// <summary>Ist der Abzweig der letzte übertragene Stand, sagt die Antwort es; bei anderen Basen nie (#2053).
    /// </summary>
    [Test]
    procedure BranchWithoutOwnCommitsIsNamed;
    /// <summary>Ohne main gilt master; der von origin geht vor.</summary>
    [Test]
    procedure BranchFindsTheMainBranch;
    /// <summary>Der Hauptzweig aus vcs.projects geht vor; fehlt er in dieser Arbeitskopie, gelten die üblichen.
    /// </summary>
    [Test]
    procedure BranchPrefersTheConfiguredMainBranch;
    /// <summary>Ein Submodul unter dem Projektordner ist eine eigene Arbeitskopie.</summary>
    [Test]
    procedure FileOfASubmoduleUsesItsOwnWorkingCopy;
    /// <summary>Die Zeile von vcs.projects zum Ordner der Datei, sonst die zum Arbeitsordner.</summary>
    [Test]
    procedure MainBranchFollowsTheFolderOfTheFile;
    [Test]
    procedure BranchWithoutUncommitted;
    [Test]
    procedure DaysUseTheCommitBeforeTheDay;
    [Test]
    procedure SvnUncommittedComparesWithBase;
    [Test]
    procedure SvnHasNoBranchSoUncommittedApplies;
    [Test]
    procedure SvnDaysUseTheDateRevision;
    [Test]
    procedure OnlySourcesAreReported;
    [Test]
    procedure DaysAreLimited;
    [Test]
    procedure AnswerNamesRepositoryAndSystem;
    /// <summary>subst-Laufwerk oder Verknüpfung: Die Antwort nennt den Pfad des Aufrufers, nicht den von git.</summary>
    [Test]
    procedure AnswerKeepsTheRootOfTheCaller;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  Atlas.Common.History.ChangedFiles,
  Atlas.Common.History.ChangedLinesReport,
  Atlas.Tests.VcsChangesFake,
  Core.ChangedLines;

const
  cNow = 46000.5;

function Span(AFirst, ALast: Integer): TLineSpan;
begin
  Result.First := AFirst;
  Result.Last := ALast;
end;

/// <summary>Nachgestellte Änderungen von Git bzw. SVN (ASvn): zwei Quelltexte und eine Dokumentation.</summary>
function StubChanges(ASvn: Boolean): TVcsChangesFake;
var
  mLines: TArray<TChangedLines>;
  mFile: TChangedLines;
begin
  mLines := nil;
  mFile := Default(TChangedLines);
  mFile.Path := 'Src/A.pas';
  mFile.Spans := TArray<TLineSpan>.Create(Span(3, 4));
  mLines := mLines + [mFile];
  mFile.Path := 'Doku/Lies.md';
  mLines := mLines + [mFile];
  mFile.Path := 'Neu.pas';
  mLines := mLines + [mFile];
  Result := TVcsChangesFake.Create(ASvn);
  Result.SetChanges('C:\Repo', nil, mLines);
end;

function Query(ABase: TChangedBase; ADays: Integer; AUncommitted: Boolean): TCoreChangedQuery;
begin
  Result := Default(TCoreChangedQuery);
  Result.Base := ABase;
  Result.Days := ADays;
  Result.IncludeUncommitted := AUncommitted;
end;

{ TCoreChangedLinesTests }

procedure TCoreChangedLinesTests.UncommittedComparesWithHead;
var
  mChanges: TVcsChangesFake;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := StubChanges(False);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Uncommitted, 0, False), cNow);
    // Nicht Übertragenes gehört bei dieser Basis immer dazu, auch wenn die Anfrage es nicht verlangt.
    Assert.AreEqual('HEAD', mChanges.LoadedRef);
    Assert.IsFalse(mChanges.LoadedMergeBase);
    Assert.IsTrue(mChanges.LoadedUncommitted);
    Assert.IsTrue(mChanges.LoadedLines);
    Assert.IsTrue(TChangedBase.Uncommitted = mAnswer.Base);
    Assert.IsFalse(mAnswer.Substituted);
    Assert.AreEqual('HEAD', mAnswer.Ref);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.BranchUsesMergeBaseWithMainAndUncommitted;
var
  mChanges: TVcsChangesFake;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := StubChanges(False);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Branch, 0, True), cNow);
    Assert.AreEqual('main', mChanges.LoadedRef);
    Assert.IsTrue(mChanges.LoadedMergeBase);
    Assert.IsFalse(mChanges.LoadedDefaultBase);
    Assert.IsTrue(mChanges.LoadedUncommitted);
    Assert.IsTrue(TChangedBase.Branch = mAnswer.Base);
    Assert.AreEqual('main', mAnswer.Ref);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.BranchUsesTheRequestedRef;
var
  mChanges: TVcsChangesFake;
  mQuery: TCoreChangedQuery;
  mAnswer: TChangedLinesAnswer;
begin
  mQuery := Query(TChangedBase.Branch, 0, True);
  mQuery.Ref := 'develop';
  mChanges := TVcsChangesFake.Create(False);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, mQuery, cNow);
    Assert.AreEqual('develop', mChanges.LoadedRef);
    Assert.IsTrue(mChanges.LoadedMergeBase);
    Assert.AreEqual('develop', mAnswer.Ref);
  finally
    mChanges.Free;
  end;
end;

/// <summary>Zweig, mit dem verglichen wird, wenn es ABranches gibt und AMain eingestellt ist; Load und Antwort nennen
/// denselben.</summary>
function ComparedBranch(const ABranches: TArray<string>; const AMain: string): string;
var
  mChanges: TVcsChangesFake;
  mQuery: TCoreChangedQuery;
begin
  mQuery := Query(TChangedBase.Branch, 0, True);
  mQuery.MainBranch := AMain;
  mChanges := StubChanges(False);
  try
    mChanges.Branches := ABranches;
    Result := TCoreChangedLines.Determine(mChanges, mQuery, cNow).Ref;
    Assert.AreEqual(Result, mChanges.LoadedRef);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.BranchFindsTheMainBranch;
begin
  Assert.AreEqual('master', ComparedBranch(['master'], ''));
  Assert.AreEqual('origin/main', ComparedBranch(['origin/main', 'main'], ''));
  Assert.AreEqual('main', ComparedBranch(['origin/master', 'main'], ''));
  Assert.AreEqual('main', ComparedBranch(nil, ''), 'ohne Hauptzweig nennt git den Grund');
end;

procedure TCoreChangedLinesTests.BranchPrefersTheConfiguredMainBranch;
begin
  Assert.AreEqual('origin/develop', ComparedBranch(['origin/develop', 'main'], 'develop'));
  Assert.AreEqual('main', ComparedBranch(['main'], 'develop'));
  Assert.AreEqual('develop', ComparedBranch(nil, 'develop'));
end;

procedure TCoreChangedLinesTests.FileOfASubmoduleUsesItsOwnWorkingCopy;
var
  mProject, mLib, mLoose: string;
begin
  mProject := TPath.Combine(TPath.GetTempPath, 'Atlas-ChangedLines-' + IntToStr(Random(MaxInt)));
  mLib := TPath.Combine(mProject, 'Lib');
  mLoose := TPath.Combine(TPath.GetTempPath, 'Ohne.pas');
  try
    ForceDirectories(TPath.Combine(mProject, '.git'));
    ForceDirectories(TPath.Combine(mLib, 'Source'));
    TFile.WriteAllText(TPath.Combine(mLib, '.git'), 'gitdir: ../.git/modules/Lib');
    Assert.AreEqual(mLib, TCoreChangedLines.WorkingDirOf(TPath.Combine(TPath.Combine(mLib, 'Source'), 'A.pas'),
      mProject, 'auto'));
    Assert.AreEqual(mProject, TCoreChangedLines.WorkingDirOf(TPath.Combine(mProject, 'B.pas'), 'anderer', 'auto'));
    Assert.AreEqual('anderer', TCoreChangedLines.WorkingDirOf(mLoose, 'anderer', 'auto'), 'ohne Arbeitskopie');
    Assert.AreEqual('anderer', TCoreChangedLines.WorkingDirOf('', 'anderer', 'auto'), 'ohne Datei');
  finally
    TDirectory.Delete(mProject, True);
  end;
end;

/// <summary>APath mit dem Trenner des Systems, wie ihn eine URI ergibt.</summary>
function NativePath(const APath: string): string;
begin
  Result := StringReplace(APath, '/', PathDelim, [rfReplaceAll]);
end;

procedure TCoreChangedLinesTests.MainBranchFollowsTheFolderOfTheFile;
const
  cRows = '[{"match": "C:\\Projekte\\Kasse", "mainBranch": "develop"}]';
begin
  Assert.AreEqual('develop', TCoreChangedLines.MainBranchOf(cRows, NativePath('C:/Projekte/Kasse/Src/A.pas'), ''));
  Assert.AreEqual('develop', TCoreChangedLines.MainBranchOf(cRows, NativePath('C:/Projekte/Allgemein/A.pas'),
    'C:\Projekte'));
  Assert.AreEqual('', TCoreChangedLines.MainBranchOf(cRows, NativePath('C:/Lager/A.pas'), 'C:\Lager'));
end;

procedure TCoreChangedLinesTests.BranchWithoutOwnCommitsIsNamed;
var
  mChanges: TVcsChangesFake;
begin
  mChanges := TVcsChangesFake.Create(False);
  try
    Assert.IsFalse(TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Branch, 0, True), cNow).AtHead);
    mChanges.AtHead := True;
    Assert.IsTrue(TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Branch, 0, True), cNow).AtHead);
    Assert.IsFalse(TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Uncommitted, 0, True), cNow).AtHead);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.BranchWithoutUncommitted;
var
  mChanges: TVcsChangesFake;
begin
  mChanges := StubChanges(False);
  try
    TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Branch, 0, False), cNow);
    Assert.IsFalse(mChanges.LoadedUncommitted);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.DaysUseTheCommitBeforeTheDay;
var
  mChanges: TVcsChangesFake;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := StubChanges(False);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Days, 14, True), cNow);
    Assert.AreEqual(14, mChanges.BeforeDays);
    Assert.IsTrue(SameValue(cNow, mChanges.BeforeNow));
    Assert.AreEqual('vor14', mChanges.LoadedRef);
    // Kein Abzweig: Der Stand vor 14 Tagen ist selbst die Basis.
    Assert.IsFalse(mChanges.LoadedMergeBase);
    Assert.IsTrue(mChanges.LoadedUncommitted);
    Assert.AreEqual(14, mAnswer.Days);
    Assert.AreEqual('vor14', mAnswer.Ref);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.SvnUncommittedComparesWithBase;
var
  mChanges: TVcsChangesFake;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := StubChanges(True);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Uncommitted, 0, True), cNow);
    Assert.AreEqual('BASE', mChanges.LoadedRef);
    // SVN liest die geänderten Dateien aus svn status (Vorgabebasis).
    Assert.IsTrue(mChanges.LoadedDefaultBase);
    Assert.AreEqual('SVN', mAnswer.Vcs);
    Assert.IsFalse(mAnswer.Substituted);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.SvnHasNoBranchSoUncommittedApplies;
var
  mChanges: TVcsChangesFake;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := StubChanges(True);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Branch, 0, True), cNow);
    Assert.AreEqual('BASE', mChanges.LoadedRef);
    Assert.IsFalse(mChanges.LoadedMergeBase);
    Assert.IsTrue(mAnswer.Substituted);
    Assert.IsTrue(TChangedBase.Uncommitted = mAnswer.Base);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.SvnDaysUseTheDateRevision;
var
  mChanges: TVcsChangesFake;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := StubChanges(True);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Days, 30, True), cNow);
    Assert.AreEqual('vor30', mChanges.LoadedRef);
    Assert.IsFalse(mChanges.LoadedDefaultBase);
    Assert.IsFalse(mAnswer.Substituted);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.OnlySourcesAreReported;
var
  mChanges: TVcsChangesFake;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := StubChanges(False);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Branch, 0, True), cNow);
    Assert.AreEqual(2, Integer(Length(mAnswer.Files)));
    Assert.AreEqual('Src/A.pas', mAnswer.Files[0].Path);
    Assert.AreEqual('Neu.pas', mAnswer.Files[1].Path);
    Assert.AreEqual(3, mAnswer.Files[0].Spans[0].First);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.DaysAreLimited;
var
  mChanges: TVcsChangesFake;
begin
  mChanges := StubChanges(False);
  try
    TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Days, 0, True), cNow);
    Assert.AreEqual(1, mChanges.BeforeDays);
    TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Days, 9999, True), cNow);
    Assert.AreEqual(365, mChanges.BeforeDays);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.AnswerNamesRepositoryAndSystem;
var
  mChanges: TVcsChangesFake;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := StubChanges(False);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Uncommitted, 0, True), cNow);
    Assert.AreEqual('Git', mAnswer.Vcs);
    Assert.AreEqual('C:\Repo', mAnswer.RepoRoot);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.AnswerKeepsTheRootOfTheCaller;
var
  mChanges: TVcsChangesFake;
begin
  mChanges := StubChanges(False);
  try
    mChanges.FoundRoot := 'P:';
    Assert.AreEqual('P:', TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Branch, 0, True), cNow).RepoRoot);
  finally
    mChanges.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreChangedLinesTests);

end.
