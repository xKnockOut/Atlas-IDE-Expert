unit Atlas.IDE.Base.Platform.Problems.NewCodeCache.Tests;

// Tests für das Zwischenhalten der geänderten Zeilen von „Nur neuer Code“ (#2374): wann atlas/changedLines neu
// gefragt wird (erstes Mal, andere Basis, Speichern, Commit oder Branchwechsel, Intervall, nach einem Fehler erst
// nach einer Pause), dass späte Antworten einer überholten Anfrage nicht gelten, die Zähler der Statusleiste, die Art
// der Versionsverwaltung und der Stand ihrer Ablage. Dazu die Texte offener Dateien: wann nur ihretwegen neu gefragt
// wird und wie die Bereiche bis zur Antwort mit dem Text der Befunde mitwandern.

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
    /// <summary>Nur nach Texten wird neben einer gültigen Antwort gefragt, nicht neben einer laufenden Anfrage oder
    /// nach einem Fehler.</summary>
    [Test]
    procedure TextsNeedASettledAnswer;
    /// <summary>Wer ständig tippt, verschiebt die ganze Anfrage nicht.</summary>
    [Test]
    procedure TextsDoNotDelayTheInterval;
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

  /// <summary>Bereiche offener Dateien und die Texte, zu denen sie gehören.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasNewCodeTextsTests = class
  public
    /// <summary>Ein neuer Block über den Bereichen verschiebt sie: Alte Zeilen werden nicht neu und neue nicht alt.
    /// </summary>
    [Test]
    procedure InsertedLinesMoveTheSpans;
    [Test]
    procedure DeletedLinesMoveTheSpans;
    [Test]
    procedure EditInsideASpanKeepsOneSpan;
    /// <summary>Mehrere Stellen zwischen zwei Takten: Unveränderte Zeilen dazwischen bleiben alt.</summary>
    [Test]
    procedure SeveralPlacesAreComparedLineByLine;
    [Test]
    procedure UnchangedFileGetsItsNewLines;
    [Test]
    procedure WholeNewFileStaysNew;
    /// <summary>Die Antwort gilt für den Text bei der Anfrage; was seither dazukam, verschiebt sie.</summary>
    [Test]
    procedure AnswerFollowsTheTextSinceTheQuery;
    /// <summary>Stehen die Befunde noch im alten Text, gehen die Bereiche zu ihm zurück.</summary>
    [Test]
    procedure SpansGoBackToTheTextOfTheFindings;
    [Test]
    procedure UnknownTextMovesNothing;
    /// <summary>Gleicher Text und gleiche Antwort: Der Filter wird nicht neu gebaut.</summary>
    [Test]
    procedure VersionRisesOnlyWithOtherSpans;
    [Test]
    procedure QuietTextIsDue;
    [Test]
    procedure ClosedFileIsDue;
    [Test]
    procedure ClearForgetsTheSpans;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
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

procedure TAtlasNewCodeCacheTests.TextsNeedASettledAnswer;
var
  mCache: TAtlasNewCodeCache;
  mSerial: Integer;
begin
  mCache := TAtlasNewCodeCache.Create;
  try
    Assert.IsFalse(mCache.Settled, 'noch nie gefragt');
    mSerial := mCache.Start(Query('branch'), 1000);
    Assert.IsFalse(mCache.Settled, 'unterwegs');
    mCache.Arrive(mSerial, True, AnswerFor(cFile, [Span(4, 6)]));
    Assert.IsTrue(mCache.Settled);
    mSerial := mCache.StartTexts;
    Assert.IsFalse(mCache.Settled, 'nach Texten gefragt');
    Assert.IsTrue(mCache.Have, 'die Antwort gilt weiter');
    Assert.IsTrue(mCache.Arrive(mSerial, False, Default(TAtlasChangedAnswer)));
    Assert.IsFalse(mCache.Settled, 'gescheitert');
  finally
    mCache.Free;
  end;
end;

procedure TAtlasNewCodeCacheTests.TextsDoNotDelayTheInterval;
var
  mCache: TAtlasNewCodeCache;
begin
  mCache := Answered('branch');
  try
    mCache.Arrive(mCache.StartTexts, True, AnswerFor(cFile, [Span(5, 7)]));
    Assert.AreEqual(5, mCache.Answer.Files[0].Spans[0].First);
    Assert.IsFalse(mCache.Due(Query('branch'), 1000 + TAtlasNewCodeCache.cRefreshMs - 1));
    Assert.IsTrue(mCache.Due(Query('branch'), 1000 + TAtlasNewCodeCache.cRefreshMs));
  finally
    mCache.Free;
  end;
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

{ TAtlasNewCodeTextsTests }

/// <summary>ACount Zeilen „APrefix0“, „APrefix1“ …, jede mit Zeilenende.</summary>
function Lines(const APrefix: string; ACount: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to ACount - 1 do
  begin
    Result := Result + APrefix + IntToStr(mIndex) + #13#10;
  end;
end;

/// <summary>Der Server kennt cFile mit dem Text AText.</summary>
function Known(const AText: string): TArray<TAtlasNewCodeText>;
begin
  SetLength(Result, 1);
  Result[0].FileName := cFile;
  Result[0].Text := AText;
end;

/// <summary>Bereiche ASpans von cFile, geantwortet zum Text AText.</summary>
function Texts(const AText: string; const ASpans: TArray<TAtlasChangedSpan>): TAtlasNewCodeTexts;
begin
  Result := TAtlasNewCodeTexts.Create;
  Result.Track(Known(AText), 0);
  Result.Ask;
  Result.Arrive(AnswerFor(cFile, ASpans));
end;

/// <summary>Die Befunde stehen im Text AText.</summary>
function Shown(const AText: string): TFunc<string, string>;
begin
  Result :=
    function(AFileName: string): string
    begin
      Result := '';
      if AFileName = cFile then
      begin
        Result := AText;
      end;
    end;
end;

/// <summary>Die Bereiche der ersten Datei als „4-6 9-9“.</summary>
function SpansOf(ATexts: TAtlasNewCodeTexts): string;
var
  mSpan: TAtlasChangedSpan;
begin
  Result := '';
  for mSpan in ATexts.Files[0].Spans do
  begin
    Result := Trim(Result + ' ' + IntToStr(mSpan.First) + '-' + IntToStr(mSpan.Last));
  end;
end;

procedure TAtlasNewCodeTextsTests.InsertedLinesMoveTheSpans;
var
  mTexts: TAtlasNewCodeTexts;
begin
  mTexts := Texts(Lines('a', 200), [Span(100, 110)]);
  try
    mTexts.Follow(Shown(Lines('neu', 20) + Lines('a', 200)));
    Assert.AreEqual('0-19 120-130', SpansOf(mTexts));
  finally
    mTexts.Free;
  end;
end;

procedure TAtlasNewCodeTextsTests.DeletedLinesMoveTheSpans;
var
  mTexts: TAtlasNewCodeTexts;
begin
  mTexts := Texts(Lines('x', 5) + Lines('a', 20), [Span(2, 7), Span(12, 14)]);
  try
    mTexts.Follow(Shown(Lines('a', 20)));
    Assert.AreEqual('0-2 7-9', SpansOf(mTexts));
  finally
    mTexts.Free;
  end;
end;

procedure TAtlasNewCodeTextsTests.EditInsideASpanKeepsOneSpan;
var
  mTexts: TAtlasNewCodeTexts;
begin
  mTexts := Texts(Lines('a', 5) + Lines('b', 5), [Span(3, 7)]);
  try
    mTexts.Follow(Shown(Lines('a', 5) + 'neu'#13#10 + Lines('b', 5)));
    Assert.AreEqual('3-8', SpansOf(mTexts));
  finally
    mTexts.Free;
  end;
end;

procedure TAtlasNewCodeTextsTests.SeveralPlacesAreComparedLineByLine;
var
  mTexts: TAtlasNewCodeTexts;
begin
  mTexts := Texts(Lines('a', 60), [Span(30, 31)]);
  try
    mTexts.Follow(Shown('neu'#13#10 + Lines('a', 60).Replace('a50'#13#10, 'anders'#13#10)));
    Assert.AreEqual('0-0 31-32 51-51', SpansOf(mTexts));
  finally
    mTexts.Free;
  end;
end;

procedure TAtlasNewCodeTextsTests.UnchangedFileGetsItsNewLines;
var
  mTexts: TAtlasNewCodeTexts;
begin
  mTexts := TAtlasNewCodeTexts.Create;
  try
    mTexts.Track(Known(Lines('a', 5)), 0);
    mTexts.Ask;
    mTexts.Arrive(Default(TAtlasChangedAnswer));
    mTexts.Follow(Shown(Lines('a', 5) + 'neu'#13#10));
    Assert.AreEqual(1, Integer(Length(mTexts.Files)));
    Assert.AreEqual(cFile, mTexts.Files[0].FileName);
    Assert.AreEqual('5-5', SpansOf(mTexts));
  finally
    mTexts.Free;
  end;
end;

procedure TAtlasNewCodeTextsTests.WholeNewFileStaysNew;
var
  mTexts: TAtlasNewCodeTexts;
  mAnswer: TAtlasChangedAnswer;
begin
  mTexts := TAtlasNewCodeTexts.Create;
  try
    mTexts.Track(Known(Lines('a', 5)), 0);
    mTexts.Ask;
    mAnswer := AnswerFor(cFile, [Span(0, MaxInt)]);
    mAnswer.Files[0].Whole := True;
    mTexts.Arrive(mAnswer);
    mTexts.Follow(Shown('neu'#13#10 + Lines('a', 5)));
    Assert.IsTrue(mTexts.Files[0].Whole);
    Assert.AreEqual('0-' + IntToStr(MaxInt), SpansOf(mTexts));
  finally
    mTexts.Free;
  end;
end;

procedure TAtlasNewCodeTextsTests.AnswerFollowsTheTextSinceTheQuery;
var
  mTexts: TAtlasNewCodeTexts;
begin
  mTexts := TAtlasNewCodeTexts.Create;
  try
    mTexts.Track(Known(Lines('a', 10)), 0);
    mTexts.Ask;
    // Während der Server rechnet, bekommt er schon den nächsten Text.
    mTexts.Track(Known('neu'#13#10 + Lines('a', 10)), 100);
    mTexts.Arrive(AnswerFor(cFile, [Span(4, 6)]));
    mTexts.Follow(Shown('neu'#13#10 + Lines('a', 10)));
    Assert.AreEqual('0-0 5-7', SpansOf(mTexts));
  finally
    mTexts.Free;
  end;
end;

procedure TAtlasNewCodeTextsTests.SpansGoBackToTheTextOfTheFindings;
var
  mTexts: TAtlasNewCodeTexts;
begin
  mTexts := Texts('neu'#13#10 + Lines('a', 10), [Span(0, 0), Span(5, 7)]);
  try
    mTexts.Follow(Shown(Lines('a', 10)));
    Assert.AreEqual('4-6', SpansOf(mTexts));
  finally
    mTexts.Free;
  end;
end;

procedure TAtlasNewCodeTextsTests.UnknownTextMovesNothing;
var
  mTexts: TAtlasNewCodeTexts;
begin
  mTexts := Texts(Lines('a', 10), [Span(4, 6)]);
  try
    mTexts.Follow(Shown(''));
    mTexts.Follow(nil);
    Assert.AreEqual('4-6', SpansOf(mTexts));
  finally
    mTexts.Free;
  end;
end;

procedure TAtlasNewCodeTextsTests.VersionRisesOnlyWithOtherSpans;
var
  mTexts: TAtlasNewCodeTexts;
  mVersion: Integer;
begin
  mTexts := Texts(Lines('a', 10), [Span(4, 6)]);
  try
    mVersion := mTexts.Version;
    mTexts.Follow(Shown(Lines('a', 10)));
    // Eine geänderte Zeile noch einmal geändert: dieselben Bereiche.
    mTexts.Follow(Shown(Lines('a', 10).Replace('a5', 'b')));
    mTexts.Arrive(AnswerFor(cFile, [Span(4, 6)]));
    Assert.AreEqual(mVersion, mTexts.Version);
    mTexts.Arrive(AnswerFor(cFile, [Span(4, 7)]));
    Assert.AreEqual(mVersion + 1, mTexts.Version);
  finally
    mTexts.Free;
  end;
end;

procedure TAtlasNewCodeTextsTests.QuietTextIsDue;
var
  mTexts: TAtlasNewCodeTexts;
begin
  mTexts := Texts('a', []);
  try
    Assert.IsFalse(mTexts.Due(100000), 'derselbe Text');
    mTexts.Track(Known('b'), 5000);
    mTexts.Track(Known('c'), 5900);
    Assert.IsFalse(mTexts.Due(5900 + TAtlasNewCodeTexts.cQuietMs - 1), 'noch keine Ruhe');
    mTexts.Track(Known('c'), 6500);
    Assert.IsTrue(mTexts.Due(5900 + TAtlasNewCodeTexts.cQuietMs));
    mTexts.Ask;
    Assert.IsFalse(mTexts.Due(100000), 'gefragt');
  finally
    mTexts.Free;
  end;
end;

procedure TAtlasNewCodeTextsTests.ClosedFileIsDue;
var
  mTexts: TAtlasNewCodeTexts;
begin
  mTexts := Texts('a', []);
  try
    // Ohne Speichern geschlossen: Jetzt gilt wieder die Datei.
    mTexts.Track(nil, 5000);
    Assert.IsTrue(mTexts.Due(5000 + TAtlasNewCodeTexts.cQuietMs));
  finally
    mTexts.Free;
  end;
end;

procedure TAtlasNewCodeTextsTests.ClearForgetsTheSpans;
var
  mTexts: TAtlasNewCodeTexts;
begin
  mTexts := Texts(Lines('a', 10), [Span(4, 6)]);
  try
    mTexts.Clear;
    mTexts.Follow(Shown('neu'#13#10 + Lines('a', 10)));
    Assert.AreEqual(0, Integer(Length(mTexts.Files)));
  finally
    mTexts.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNewCodeCacheTests);
  TDUnitX.RegisterTestFixture(TAtlasNewCodeTextsTests);

end.
