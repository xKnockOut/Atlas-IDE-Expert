unit Atlas.IDE.Base.Platform.Problems.NewCodeCache.Tests;

// Tests für das Zwischenhalten der geänderten Zeilen von „Nur neuer Code“ (#2374): wann atlas/changedLines neu
// gefragt wird (erstes Mal, andere Basis, Speichern, Commit oder Branchwechsel, Intervall, nach einem Fehler erst
// nach einer Pause), dass späte Antworten einer überholten Anfrage nicht gelten, ungespeicherte Zeilen aus den
// Änderungsmarken, die Zähler der Statusleiste, die Art der Versionsverwaltung und der Stand ihrer Ablage.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasNewCodeCacheTests = class
  public
    [Test]
    procedure FirstQueryIsDue;
    [Test]
    procedure WithoutVcsNothingIsDue;
    [Test]
    procedure AnswerIsKeptUntilTheInterval;
    [Test]
    procedure IntervalAsksAgain;
    [Test]
    procedure OtherBaseAsksAgainEvenWhilePending;
    [Test]
    procedure CommitOrBranchSwitchAsksAgain;
    [Test]
    procedure PendingQueryIsNotRepeated;
    [Test]
    procedure LateAnswerOfAnOlderQueryIsIgnored;
    [Test]
    procedure FailureKeepsTheOldAnswer;
    /// <summary>Andere Basis oder Arbeitskopie: Die alte Antwort gilt schon ab der Anfrage nicht mehr.</summary>
    [Test]
    procedure OtherSubjectForgetsTheAnswer;
    [Test]
    procedure FailureWithoutAnswerWaitsBeforeRetry;
    [Test]
    procedure FailureBesideAnAnswerIsRetriedSoon;
    [Test]
    procedure ClearForgetsTheAnswer;
    [Test]
    procedure BufferChangesAddSpans;
    [Test]
    procedure BufferChangesOfANewFileAreAdded;
    [Test]
    procedure DeletedBlocksAddNothing;
    [Test]
    procedure NewOnlyKeepsProblemsInChangedLines;
    [Test]
    procedure NewOnlyWithoutLinesKeepsAll;
    [Test]
    procedure VcsNamesMatchTheServer;
    [Test]
    procedure ProviderFollowsTheSetting;
    [Test]
    procedure StampFollowsTheGitStore;
    /// <summary>Worktree und Submodul: Ihre HEAD und logs liegen nicht unter der Wurzel.</summary>
    [Test]
    procedure StampReadsTheLinkedGitDir;
    [Test]
    procedure StampFollowsTheSvnStore;
    [Test]
    procedure StampWithoutWorkingCopyIsEmpty;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Base.Platform.Problems.NewCodeCache;

const
  cFile = 'C:\Work\Atlas\Source\Main.pas';

function Query(const ABase: string; const AStamp: string = 's1'): TAtlasNewCodeQuery;
begin
  Result := Default(TAtlasNewCodeQuery);
  Result.Vcs := 'Git';
  Result.Root := 'C:\Work\Atlas';
  Result.FileName := cFile;
  Result.Base := ABase;
  Result.Days := 30;
  Result.Stamp := AStamp;
end;

function Span(AFirst, ALast: Integer): TAtlasChangedSpan;
begin
  Result.First := AFirst;
  Result.Last := ALast;
end;

function AnswerFor(const AFileName: string; const ASpans: TArray<TAtlasChangedSpan>): TAtlasChangedAnswer;
var
  mFile: TAtlasChangedFile;
begin
  Result := Default(TAtlasChangedAnswer);
  Result.Vcs := 'Git';
  Result.Base := 'branch';
  Result.Ref := 'main';
  mFile := Default(TAtlasChangedFile);
  mFile.FileName := AFileName;
  mFile.Spans := ASpans;
  Result.Files := [mFile];
end;

function Change(AKind: TAtlasLineChangeKind; ALine, ACount: Integer): TAtlasLineChange;
begin
  Result := Default(TAtlasLineChange);
  Result.Kind := AKind;
  Result.Line := ALine;
  Result.Count := ACount;
end;

function Problem(AStart, AEnd: Integer): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.StartLine := AStart;
  Result.EndLine := AEnd;
end;

/// <summary>Cache mit einer angekommenen Antwort, gefragt zur Zeit 1000.</summary>
function Answered(const ABase: string): TAtlasNewCodeCache;
begin
  Result := TAtlasNewCodeCache.Create;
  Result.Arrive(Result.Start(Query(ABase), 1000), True, AnswerFor(cFile, [Span(4, 6)]));
end;

{ TAtlasNewCodeCacheTests }

procedure TAtlasNewCodeCacheTests.FirstQueryIsDue;
var
  mCache: TAtlasNewCodeCache;
begin
  mCache := TAtlasNewCodeCache.Create;
  try
    Assert.IsTrue(mCache.Due(Query('branch'), 0));
    Assert.IsFalse(mCache.Have);
  finally
    mCache.Free;
  end;
end;

procedure TAtlasNewCodeCacheTests.WithoutVcsNothingIsDue;
var
  mCache: TAtlasNewCodeCache;
  mQuery: TAtlasNewCodeQuery;
begin
  mCache := TAtlasNewCodeCache.Create;
  try
    mQuery := Query('branch');
    mQuery.Vcs := '';
    Assert.IsFalse(mCache.Due(mQuery, 0));
  finally
    mCache.Free;
  end;
end;

procedure TAtlasNewCodeCacheTests.AnswerIsKeptUntilTheInterval;
var
  mCache: TAtlasNewCodeCache;
begin
  mCache := Answered('branch');
  try
    Assert.IsTrue(mCache.Have);
    Assert.AreEqual('main', mCache.Answer.Ref);
    Assert.IsFalse(mCache.Due(Query('branch'), 1000 + TAtlasNewCodeCache.cRefreshMs - 1));
  finally
    mCache.Free;
  end;
end;

procedure TAtlasNewCodeCacheTests.IntervalAsksAgain;
var
  mCache: TAtlasNewCodeCache;
begin
  mCache := Answered('branch');
  try
    Assert.IsTrue(mCache.Due(Query('branch'), 1000 + TAtlasNewCodeCache.cRefreshMs));
  finally
    mCache.Free;
  end;
end;

procedure TAtlasNewCodeCacheTests.OtherBaseAsksAgainEvenWhilePending;
var
  mCache: TAtlasNewCodeCache;
begin
  mCache := TAtlasNewCodeCache.Create;
  try
    mCache.Start(Query('branch'), 1000);
    Assert.IsTrue(mCache.Due(Query('days'), 1001));
  finally
    mCache.Free;
  end;
end;

procedure TAtlasNewCodeCacheTests.CommitOrBranchSwitchAsksAgain;
var
  mCache: TAtlasNewCodeCache;
begin
  mCache := Answered('branch');
  try
    Assert.IsTrue(mCache.Due(Query('branch', 's2'), 1001));
  finally
    mCache.Free;
  end;
end;

procedure TAtlasNewCodeCacheTests.PendingQueryIsNotRepeated;
var
  mCache: TAtlasNewCodeCache;
begin
  mCache := TAtlasNewCodeCache.Create;
  try
    mCache.Start(Query('branch'), 1000);
    Assert.IsTrue(mCache.Pending);
    Assert.IsFalse(mCache.Due(Query('branch'), 1000 + 10 * TAtlasNewCodeCache.cRefreshMs));
  finally
    mCache.Free;
  end;
end;

procedure TAtlasNewCodeCacheTests.LateAnswerOfAnOlderQueryIsIgnored;
var
  mCache: TAtlasNewCodeCache;
  mOld, mNew: Integer;
begin
  mCache := TAtlasNewCodeCache.Create;
  try
    mOld := mCache.Start(Query('branch'), 1000);
    mNew := mCache.Start(Query('days'), 1001);
    Assert.IsFalse(mCache.Arrive(mOld, True, AnswerFor(cFile, [Span(1, 1)])));
    Assert.IsFalse(mCache.Have);
    Assert.IsTrue(mCache.Pending);
    Assert.IsTrue(mCache.Arrive(mNew, True, AnswerFor(cFile, [Span(2, 2)])));
    Assert.IsFalse(mCache.Pending);
    Assert.AreEqual(2, mCache.Answer.Files[0].Spans[0].First);
  finally
    mCache.Free;
  end;
end;

procedure TAtlasNewCodeCacheTests.FailureKeepsTheOldAnswer;
var
  mCache: TAtlasNewCodeCache;
begin
  mCache := Answered('branch');
  try
    Assert.IsTrue(mCache.Arrive(mCache.Start(Query('branch'), 2000), False, Default(TAtlasChangedAnswer)));
    Assert.IsTrue(mCache.Have);
    Assert.IsTrue(mCache.Failed);
    Assert.AreEqual('main', mCache.Answer.Ref);
  finally
    mCache.Free;
  end;
end;

procedure TAtlasNewCodeCacheTests.OtherSubjectForgetsTheAnswer;
var
  mCache: TAtlasNewCodeCache;
  mQuery: TAtlasNewCodeQuery;
begin
  mCache := Answered('branch');
  try
    mCache.Start(Query('branch', 's2'), 2000);
    Assert.IsTrue(mCache.Have, 'nur ein neuer Stand');
    mQuery := Query('branch', 's2');
    mQuery.Root := 'C:\Work\Lib';
    mCache.Start(mQuery, 3000);
    Assert.IsFalse(mCache.Have, 'andere Arbeitskopie');
    mCache.Arrive(mCache.Start(mQuery, 4000), True, AnswerFor(cFile, [Span(4, 6)]));
    mQuery.Base := 'uncommitted';
    mCache.Arrive(mCache.Start(mQuery, 5000), False, Default(TAtlasChangedAnswer));
    Assert.IsFalse(mCache.Have, 'andere Basis und Fehler');
    Assert.IsTrue(mCache.Failed);
  finally
    mCache.Free;
  end;
end;

procedure TAtlasNewCodeCacheTests.FailureBesideAnAnswerIsRetriedSoon;
var
  mCache: TAtlasNewCodeCache;
begin
  mCache := Answered('branch');
  try
    mCache.Arrive(mCache.Start(Query('branch'), 2000), False, Default(TAtlasChangedAnswer));
    Assert.IsFalse(mCache.Due(Query('branch'), 2000 + TAtlasNewCodeCache.cRetryMs - 1));
    Assert.IsTrue(mCache.Due(Query('branch'), 2000 + TAtlasNewCodeCache.cRetryMs));
  finally
    mCache.Free;
  end;
end;

procedure TAtlasNewCodeCacheTests.FailureWithoutAnswerWaitsBeforeRetry;
var
  mCache: TAtlasNewCodeCache;
begin
  mCache := TAtlasNewCodeCache.Create;
  try
    mCache.Arrive(mCache.Start(Query('branch'), 1000), False, Default(TAtlasChangedAnswer));
    Assert.IsFalse(mCache.Due(Query('branch'), 1000 + TAtlasNewCodeCache.cRetryMs - 1));
    Assert.IsTrue(mCache.Due(Query('branch'), 1000 + TAtlasNewCodeCache.cRetryMs));
  finally
    mCache.Free;
  end;
end;

procedure TAtlasNewCodeCacheTests.ClearForgetsTheAnswer;
var
  mCache: TAtlasNewCodeCache;
begin
  mCache := Answered('branch');
  try
    mCache.Clear;
    Assert.IsFalse(mCache.Have);
    Assert.IsTrue(mCache.Due(Query('branch'), 1001));
  finally
    mCache.Free;
  end;
end;

procedure TAtlasNewCodeCacheTests.BufferChangesAddSpans;
var
  mAnswer: TAtlasChangedAnswer;
  mLines: IAtlasNewCodeLines;
begin
  mAnswer := TAtlasNewCodeCache.WithBuffer(AnswerFor(cFile, [Span(4, 6)]), cFile,
    [Change(TAtlasLineChangeKind.Added, 20, 2), Change(TAtlasLineChangeKind.Modified, 30, 1)]);
  mLines := TAtlasNewCodeLines.Create(mAnswer);
  Assert.IsTrue(mLines.Touches(cFile, 5, 5), 'Bereich des Servers bleibt');
  Assert.IsTrue(mLines.Touches(cFile, 21, 21), 'ungespeichert hinzugefügt');
  Assert.IsFalse(mLines.Touches(cFile, 22, 22), 'nach dem Block');
  Assert.IsTrue(mLines.Touches(cFile, 30, 30), 'ungespeichert geändert');
  Assert.IsFalse(mLines.Touches(cFile, 31, 31));
end;

procedure TAtlasNewCodeCacheTests.BufferChangesOfANewFileAreAdded;
var
  mLines: IAtlasNewCodeLines;
begin
  mLines := TAtlasNewCodeLines.Create(TAtlasNewCodeCache.WithBuffer(AnswerFor(cFile, [Span(4, 6)]),
    'C:\Work\Atlas\Source\Other.pas', [Change(TAtlasLineChangeKind.Modified, 9, 3)]));
  Assert.IsTrue(mLines.Touches('C:/Work/Atlas/Source/Other.pas', 11, 11));
  Assert.IsFalse(mLines.Touches('C:\Work\Atlas\Source\Other.pas', 8, 8));
  Assert.IsTrue(mLines.Touches(cFile, 4, 4));
end;

procedure TAtlasNewCodeCacheTests.DeletedBlocksAddNothing;
var
  mAnswer: TAtlasChangedAnswer;
begin
  mAnswer := TAtlasNewCodeCache.WithBuffer(AnswerFor(cFile, [Span(4, 6)]), cFile,
    [Change(TAtlasLineChangeKind.Deleted, 12, 0)]);
  Assert.AreEqual(1, Integer(Length(mAnswer.Files[0].Spans)));
end;

procedure TAtlasNewCodeCacheTests.NewOnlyKeepsProblemsInChangedLines;
var
  mLines: IAtlasNewCodeLines;
  mShown: TArray<TAtlasProblem>;
begin
  mLines := TAtlasNewCodeLines.Create(AnswerFor(cFile, [Span(4, 6)]));
  mShown := TAtlasNewCodeCache.NewOnly(cFile, [Problem(1, 1), Problem(5, 5), Problem(2, 4), Problem(7, 9)], mLines);
  Assert.AreEqual(2, Integer(Length(mShown)));
  Assert.AreEqual(5, mShown[0].StartLine);
  Assert.AreEqual(2, mShown[1].StartLine, 'mehrzeilig, letzte Zeile geändert');
end;

procedure TAtlasNewCodeCacheTests.NewOnlyWithoutLinesKeepsAll;
begin
  Assert.AreEqual(2, Integer(Length(TAtlasNewCodeCache.NewOnly(cFile, [Problem(1, 1), Problem(5, 5)], nil))));
end;

procedure TAtlasNewCodeCacheTests.VcsNamesMatchTheServer;
begin
  Assert.AreEqual('Git', TAtlasNewCodeCache.VcsName(TAtlasVcsKind.Git));
  Assert.AreEqual('SVN', TAtlasNewCodeCache.VcsName(TAtlasVcsKind.Svn));
  Assert.AreEqual('', TAtlasNewCodeCache.VcsName(TAtlasVcsKind.None));
end;

procedure TAtlasNewCodeCacheTests.ProviderFollowsTheSetting;
begin
  Assert.AreEqual(Ord(TAtlasVcsProvider.Git), Ord(TAtlasNewCodeCache.ProviderOf('git')));
  Assert.AreEqual(Ord(TAtlasVcsProvider.Svn), Ord(TAtlasNewCodeCache.ProviderOf('SVN')));
  Assert.AreEqual(Ord(TAtlasVcsProvider.Off), Ord(TAtlasNewCodeCache.ProviderOf('off')));
  Assert.AreEqual(Ord(TAtlasVcsProvider.Auto), Ord(TAtlasNewCodeCache.ProviderOf('')));
  Assert.AreEqual(Ord(TAtlasVcsProvider.Auto), Ord(TAtlasNewCodeCache.ProviderOf('auto')));
end;

/// <summary>Alter einer Ablagedatei: AHead für HEAD bzw. wc.db, ALog für logs/HEAD.</summary>
function Ages(AHead, ALog: Int64): TFunc<string, Int64>;
begin
  Result :=
    function(APath: string): Int64
    begin
      if SameText(ExtractFileName(APath), 'HEAD') and SameText(ExtractFileName(ExtractFileDir(APath)), 'logs') then
      begin
        Result := ALog;
      end
      else
      begin
        Result := AHead;
      end;
    end;
end;

function WorkingCopy(AKind: TAtlasVcsKind): TAtlasVcsWorkingCopy;
begin
  Result.Kind := AKind;
  Result.Root := 'C:\Work\Atlas';
end;

procedure TAtlasNewCodeCacheTests.StampFollowsTheGitStore;
var
  mStamp: string;
begin
  mStamp := TAtlasNewCodeCache.Stamp(WorkingCopy(TAtlasVcsKind.Git), '', Ages(1, 1));
  Assert.AreNotEqual('', mStamp);
  Assert.AreEqual(mStamp, TAtlasNewCodeCache.Stamp(WorkingCopy(TAtlasVcsKind.Git), '', Ages(1, 1)));
  Assert.AreNotEqual(mStamp, TAtlasNewCodeCache.Stamp(WorkingCopy(TAtlasVcsKind.Git), '', Ages(2, 1)), 'Branchwechsel');
  Assert.AreNotEqual(mStamp, TAtlasNewCodeCache.Stamp(WorkingCopy(TAtlasVcsKind.Git), '', Ages(1, 2)), 'Commit');
end;

procedure TAtlasNewCodeCacheTests.StampReadsTheLinkedGitDir;
const
  cGitDir = 'C:\Work\Haupt\.git\worktrees\w';
var
  mAsked: TArray<string>;
begin
  mAsked := nil;
  TAtlasNewCodeCache.Stamp(WorkingCopy(TAtlasVcsKind.Git), cGitDir,
    function(APath: string): Int64
    begin
      Result := 1;
      mAsked := mAsked + [APath];
    end);
  Assert.AreEqual(2, Integer(Length(mAsked)));
  Assert.AreEqual(IncludeTrailingPathDelimiter(cGitDir) + 'HEAD', mAsked[0]);
  Assert.AreEqual(IncludeTrailingPathDelimiter(cGitDir) + 'logs' + PathDelim + 'HEAD', mAsked[1]);
end;

procedure TAtlasNewCodeCacheTests.StampFollowsTheSvnStore;
var
  mStamp: string;
begin
  mStamp := TAtlasNewCodeCache.Stamp(WorkingCopy(TAtlasVcsKind.Svn), '', Ages(1, 1));
  Assert.AreNotEqual(mStamp, TAtlasNewCodeCache.Stamp(WorkingCopy(TAtlasVcsKind.Svn), '',
    Ages(5, 1)), 'Commit, Update');
end;

procedure TAtlasNewCodeCacheTests.StampWithoutWorkingCopyIsEmpty;
begin
  Assert.AreEqual('', TAtlasNewCodeCache.Stamp(TAtlasVcsWorkingCopy.Empty, '', Ages(1, 1)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNewCodeCacheTests);

end.
