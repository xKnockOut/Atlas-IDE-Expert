unit Core.ChangedLines.Tests;

// Tests für die geänderten Zeilen eines Arbeitsbereichs (#2405): welche Basis wie an TVcsChanges.Load geht (Abzweig,
// nicht Übertragenes, letzte N Tage; SVN kennt keinen Abzweig), welche Dateien in die Antwort kommen und wie die
// Tage begrenzt werden. Ein nachgestelltes TVcsChanges ersetzt git und svn; die Aufrufe von git bzw. svn prüft
// Core.VersionControlChanges.Tests.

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
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Common.History.ChangedFiles,
  Atlas.Common.History.ChangedLinesReport,
  Core.ChangedLines,
  Core.VersionControlChanges;

type
  /// <summary>Statt git oder svn: merkt sich, wie Load gerufen wurde, und liefert feste Zeilen.</summary>
  TStubChanges = class(TVcsChanges)
  private
    FSvn: Boolean;
  public
    LoadedRef: string;
    LoadedMergeBase: Boolean;
    LoadedDefaultBase: Boolean;
    LoadedUncommitted: Boolean;
    LoadedLines: Boolean;
    BeforeDays: Integer;
    BeforeNow: TDateTime;
    constructor Create(ASvn: Boolean);
    procedure Load(const ARef: string; AMergeBase, ADefaultBase, AIncludeUncommitted, AWithLines: Boolean);
      override;
    function Name: string; override;
    function HeadRef: string; override;
    function HasMergeBase: Boolean; override;
    function RefBefore(ADays: Integer; ANow: TDateTime): string; override;
  end;

const
  cNow = 46000.5;

function Span(AFirst, ALast: Integer): TLineSpan;
begin
  Result.First := AFirst;
  Result.Last := ALast;
end;

{ TStubChanges }

constructor TStubChanges.Create(ASvn: Boolean);
begin
  inherited Create(nil, '');
  FSvn := ASvn;
end;

procedure TStubChanges.Load(const ARef: string; AMergeBase, ADefaultBase, AIncludeUncommitted, AWithLines: Boolean);
var
  mFile: TChangedLines;
begin
  LoadedRef := ARef;
  LoadedMergeBase := AMergeBase;
  LoadedDefaultBase := ADefaultBase;
  LoadedUncommitted := AIncludeUncommitted;
  LoadedLines := AWithLines;
  FRepoRoot := 'C:\Repo';
  FLines := nil;
  mFile := Default(TChangedLines);
  mFile.Path := 'Src/A.pas';
  mFile.Spans := TArray<TLineSpan>.Create(Span(3, 4));
  FLines := FLines + [mFile];
  mFile.Path := 'Doku/Lies.md';
  FLines := FLines + [mFile];
  mFile.Path := 'Neu.pas';
  FLines := FLines + [mFile];
end;

function TStubChanges.Name: string;
begin
  Result := 'Git';
  if FSvn then
  begin
    Result := 'SVN';
  end;
end;

function TStubChanges.HeadRef: string;
begin
  Result := 'HEAD';
  if FSvn then
  begin
    Result := 'BASE';
  end;
end;

function TStubChanges.HasMergeBase: Boolean;
begin
  Result := not FSvn;
end;

function TStubChanges.RefBefore(ADays: Integer; ANow: TDateTime): string;
begin
  BeforeDays := ADays;
  BeforeNow := ANow;
  Result := 'vor' + IntToStr(ADays);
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
  mChanges: TStubChanges;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := TStubChanges.Create(False);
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
  mChanges: TStubChanges;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := TStubChanges.Create(False);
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

procedure TCoreChangedLinesTests.BranchWithoutUncommitted;
var
  mChanges: TStubChanges;
begin
  mChanges := TStubChanges.Create(False);
  try
    TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Branch, 0, False), cNow);
    Assert.IsFalse(mChanges.LoadedUncommitted);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.DaysUseTheCommitBeforeTheDay;
var
  mChanges: TStubChanges;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := TStubChanges.Create(False);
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
  mChanges: TStubChanges;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := TStubChanges.Create(True);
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
  mChanges: TStubChanges;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := TStubChanges.Create(True);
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
  mChanges: TStubChanges;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := TStubChanges.Create(True);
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
  mChanges: TStubChanges;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := TStubChanges.Create(False);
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
  mChanges: TStubChanges;
begin
  mChanges := TStubChanges.Create(False);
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
  mChanges: TStubChanges;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := TStubChanges.Create(False);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Uncommitted, 0, True), cNow);
    Assert.AreEqual('Git', mAnswer.Vcs);
    Assert.AreEqual('C:\Repo', mAnswer.RepoRoot);
  finally
    mChanges.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreChangedLinesTests);

end.
