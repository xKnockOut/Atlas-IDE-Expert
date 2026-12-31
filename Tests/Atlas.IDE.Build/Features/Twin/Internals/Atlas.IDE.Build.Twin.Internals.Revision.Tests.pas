unit Atlas.IDE.Build.Twin.Internals.Revision.Tests;

// Tests der Frage nach Branch und Revision für die Auslöser des Bau-Zwillings (#2303) mit gefälschter
// Versionsverwaltung und von Hand zugestellten Antworten.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Build.Twin.Internals.Auto,
  Atlas.IDE.Build.Twin.Internals.Revision;

type
  /// <summary>Was die gefälschte Versionsverwaltung antwortet.</summary>
  TFakeRepository = class
  public
    Marker: string;
    Branch: string;
    Revision: string;
    /// <summary>Ausgabe von svnversion.</summary>
    Range: string;
    Outcome: TAtlasVcsOutcome;
    /// <summary>Marke, die während der Frage entsteht; '' = keine.</summary>
    MarkerDuringTheQuestion: string;
    /// <summary>Zahl der Fragen nach Branch und Revision.</summary>
    Asked: Integer;
  end;

  /// <summary>Arbeitskopie mit den Antworten eines TFakeRepository.</summary>
  TFakeVcs = class(TInterfacedObject, IAtlasVersionControl)
  protected
    FRepository: TFakeRepository;
  public
    /// <summary>Antwortet, was in ARepository steht.</summary>
    constructor Create(ARepository: TFakeRepository);
    /// <inheritdoc/>
    function Kind: TAtlasVcsKind;
    /// <inheritdoc/>
    function WorkingCopy: TAtlasVcsWorkingCopy;
    /// <inheritdoc/>
    function Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Blame(const AFileName: string; out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ChangeMarker: string;
  end;

  /// <summary>Wie TFakeVcs, dazu svnversion.</summary>
  TFakeSvn = class(TFakeVcs, IAtlasVcsSvnWorkingCopy)
  public
    /// <inheritdoc/>
    function WorkingRevisions(out AText: string): TAtlasVcsOutcome; overload;
    /// <inheritdoc/>
    function WorkingRevisions(const AFolder: string; out AText: string): TAtlasVcsOutcome; overload;
    /// <inheritdoc/>
    function ExternalsXml(out AText: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function RepositoryRoot(out AUrl: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ToolVersion(out AVersion: string): TAtlasVcsOutcome;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinRevisionWatchTests = class
  private
    FRepository: TFakeRepository;
    FWatch: TAtlasTwinRevisionWatch;
    FSvn: Boolean;
    FOpened: Integer;
    FWorks: TList<TProc>;
    FDones: TList<TProc>;
    /// <summary>Ein Takt im Ordner AFolder: Stand lesen, dann fragen.</summary>
    function Tick(const AFolder: string = 'App'): TAtlasTwinAutoState;
    /// <summary>Führt die letzte Frage aus und stellt ihre Antwort zu.</summary>
    procedure Answer;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AnswerArrivesInALaterTick;
    [Test]
    procedure AsksOnlyWhenTheMarkerChanged;
    [Test]
    procedure OneQuestionAtATime;
    [Test]
    procedure ChangeDuringTheQuestionAsksAgain;
    [Test]
    procedure MissingAnswersEndAfterSomeTries;
    [Test]
    procedure NewMarkerAsksAgainAfterMissingAnswers;
    [Test]
    procedure WithoutWorkingCopyNothingIsAsked;
    [Test]
    procedure OtherFolderForgetsTheAnswer;
    [Test]
    procedure LateAnswerAfterFreeIsIgnored;
    [Test]
    procedure SvnCountsTheRevisionsOfAllFiles;
    [Test]
    procedure NotStartedQuestionIsAskedAgain;
  end;

implementation

{ TFakeVcs }

constructor TFakeVcs.Create(ARepository: TFakeRepository);
begin
  inherited Create;
  FRepository := ARepository;
end;

function TFakeVcs.Kind: TAtlasVcsKind;
begin
  Result := TAtlasVcsKind.Git;
end;

function TFakeVcs.WorkingCopy: TAtlasVcsWorkingCopy;
begin
  Result := TAtlasVcsWorkingCopy.Empty;
end;

function TFakeVcs.Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
begin
  Inc(FRepository.Asked);
  AHead := TAtlasVcsHead.Empty;
  AHead.Branch := FRepository.Branch;
  AHead.Revision := FRepository.Revision;
  if FRepository.MarkerDuringTheQuestion <> '' then
  begin
    FRepository.Marker := FRepository.MarkerDuringTheQuestion;
    FRepository.MarkerDuringTheQuestion := '';
  end;
  Result := FRepository.Outcome;
end;

function TFakeVcs.Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
begin
  AChanges := nil;
  Result := TAtlasVcsOutcome.Failed;
end;

function TFakeVcs.FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
begin
  AContent := nil;
  Result := TAtlasVcsOutcome.Failed;
end;

function TFakeVcs.Blame(const AFileName: string; out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
begin
  ALines := nil;
  Result := TAtlasVcsOutcome.Failed;
end;

function TFakeVcs.ChangeMarker: string;
begin
  Result := FRepository.Marker;
end;

{ TFakeSvn }

function TFakeSvn.WorkingRevisions(out AText: string): TAtlasVcsOutcome;
begin
  AText := FRepository.Range;
  Result := FRepository.Outcome;
end;

function TFakeSvn.WorkingRevisions(const AFolder: string; out AText: string): TAtlasVcsOutcome;
begin
  Result := WorkingRevisions(AText);
end;

function TFakeSvn.ExternalsXml(out AText: string): TAtlasVcsOutcome;
begin
  AText := '';
  Result := TAtlasVcsOutcome.Failed;
end;

function TFakeSvn.RepositoryRoot(out AUrl: string): TAtlasVcsOutcome;
begin
  AUrl := '';
  Result := TAtlasVcsOutcome.Failed;
end;

function TFakeSvn.ToolVersion(out AVersion: string): TAtlasVcsOutcome;
begin
  AVersion := '';
  Result := TAtlasVcsOutcome.Failed;
end;

{ TAtlasTwinRevisionWatchTests }

procedure TAtlasTwinRevisionWatchTests.SetUp;
begin
  FRepository := TFakeRepository.Create;
  FRepository.Marker := 'a';
  FRepository.Branch := 'main';
  FRepository.Revision := '1';
  FRepository.Outcome := TAtlasVcsOutcome.Ok;
  FWorks := TList<TProc>.Create;
  FDones := TList<TProc>.Create;
  FSvn := False;
  FOpened := 0;
  FWatch := TAtlasTwinRevisionWatch.Create(
    function(AFolder: string): IAtlasVersionControl
    begin
      Inc(FOpened);
      if FSvn then
      begin
        Result := TFakeSvn.Create(FRepository);
      end
      else
      begin
        Result := TFakeVcs.Create(FRepository);
      end;
    end,
    function(const AWork, ADone: TProc): Boolean
    begin
      FWorks.Add(AWork);
      FDones.Add(ADone);
      Result := True;
    end);
end;

procedure TAtlasTwinRevisionWatchTests.TearDown;
begin
  FreeAndNil(FWatch);
  FreeAndNil(FWorks);
  FreeAndNil(FDones);
  FreeAndNil(FRepository);
end;

function TAtlasTwinRevisionWatchTests.Tick(const AFolder: string): TAtlasTwinAutoState;
begin
  Result := Default(TAtlasTwinAutoState);
  FWatch.Describe(AFolder, Result);
  FWatch.Ask;
end;

procedure TAtlasTwinRevisionWatchTests.Answer;
begin
  FWorks.Last()();
  FDones.Last()();
end;

procedure TAtlasTwinRevisionWatchTests.AnswerArrivesInALaterTick;
var
  mState: TAtlasTwinAutoState;
begin
  mState := Tick;
  Assert.AreEqual('App', mState.Folder);
  Assert.AreEqual('a', mState.Marker);
  Assert.AreEqual('', mState.AnsweredMarker);
  Assert.AreEqual(0, FRepository.Asked, 'nie im Takt selbst');
  Answer;
  mState := Tick;
  Assert.AreEqual('a', mState.AnsweredMarker);
  Assert.AreEqual('main 1', mState.Revision);
end;

procedure TAtlasTwinRevisionWatchTests.AsksOnlyWhenTheMarkerChanged;
begin
  Tick;
  Answer;
  Tick;
  Tick;
  Assert.AreEqual(1, Integer(FWorks.Count), 'die Marke ist der billige Vorfilter');
  Assert.AreEqual(1, FOpened);
  FRepository.Marker := 'b';
  Tick;
  Assert.AreEqual(2, Integer(FWorks.Count));
end;

procedure TAtlasTwinRevisionWatchTests.OneQuestionAtATime;
begin
  Tick;
  FRepository.Marker := 'b';
  Tick;
  Assert.AreEqual(1, Integer(FWorks.Count));
  Answer;
  Tick;
  Assert.AreEqual(2, Integer(FWorks.Count), 'dann die nächste zur neuen Marke');
end;

procedure TAtlasTwinRevisionWatchTests.ChangeDuringTheQuestionAsksAgain;
begin
  FRepository.MarkerDuringTheQuestion := 'b';
  Tick;
  Answer;
  Assert.AreEqual('', Tick.AnsweredMarker, 'die Antwort könnte schon zum neuen Stand gehören');
  FRepository.Revision := '2';
  Answer;
  Assert.AreEqual('b', Tick.AnsweredMarker);
  Assert.AreEqual('main 2', Tick.Revision);
end;

procedure TAtlasTwinRevisionWatchTests.MissingAnswersEndAfterSomeTries;
var
  mTry: Integer;
  mState: TAtlasTwinAutoState;
begin
  FRepository.Outcome := TAtlasVcsOutcome.TimedOut;
  for mTry := 1 to TAtlasTwinRevisionWatch.cMaxTries do
  begin
    Assert.AreEqual('', Tick.AnsweredMarker);
    Answer;
  end;
  mState := Tick;
  Assert.AreEqual('a', mState.AnsweredMarker, 'der Auslöser wartet nicht ewig');
  Assert.AreEqual('', mState.Revision);
  Assert.AreEqual(TAtlasTwinRevisionWatch.cMaxTries, Integer(FWorks.Count), 'und fragt nicht jeden Takt weiter');
end;

procedure TAtlasTwinRevisionWatchTests.NewMarkerAsksAgainAfterMissingAnswers;
begin
  MissingAnswersEndAfterSomeTries;
  FRepository.Outcome := TAtlasVcsOutcome.Ok;
  FRepository.Marker := 'b';
  Tick;
  Answer;
  Assert.AreEqual('main 1', Tick.Revision);
end;

procedure TAtlasTwinRevisionWatchTests.WithoutWorkingCopyNothingIsAsked;
begin
  Assert.AreEqual('', Tick('').Marker);
  Assert.AreEqual(0, FOpened, 'kein Projekt geöffnet');
  FRepository.Marker := '';
  Tick;
  Assert.AreEqual(0, Integer(FWorks.Count));
end;

procedure TAtlasTwinRevisionWatchTests.OtherFolderForgetsTheAnswer;
begin
  Tick;
  Answer;
  Assert.AreEqual('', Tick('Lib').AnsweredMarker);
  Assert.AreEqual(2, FOpened);
  Tick('App');
  Answer;
  Assert.AreEqual('a', Tick('App').AnsweredMarker);
  // Die Frage zu Lib blieb offen; ihre Antwort gehört zu keinem Ordner mehr.
  FRepository.Revision := '9';
  FWorks[1]();
  FDones[1]();
  Assert.AreEqual('main 1', Tick('App').Revision);
end;

procedure TAtlasTwinRevisionWatchTests.LateAnswerAfterFreeIsIgnored;
begin
  Tick;
  FreeAndNil(FWatch);
  Answer;
  Assert.AreEqual(1, FRepository.Asked, 'die Antwort kommt an, aber niemand braucht sie mehr');
end;

procedure TAtlasTwinRevisionWatchTests.SvnCountsTheRevisionsOfAllFiles;
begin
  FSvn := True;
  FRepository.Branch := 'trunk';
  FRepository.Range := '10:12M';
  Tick;
  Answer;
  Assert.AreEqual('trunk 10:12', Tick.Revision, 'lokale Änderungen sind kein neuer Stand');
  // Ein Commit hebt die Revision der Datei an, nicht die der Wurzel.
  FRepository.Range := '10:13';
  FRepository.Marker := 'b';
  Tick;
  Answer;
  Assert.AreEqual('trunk 10:13', Tick.Revision);
end;

procedure TAtlasTwinRevisionWatchTests.NotStartedQuestionIsAskedAgain;
var
  mWatch: TAtlasTwinRevisionWatch;
  mState: TAtlasTwinAutoState;
  mStarts: Integer;
begin
  mStarts := 0;
  mWatch := TAtlasTwinRevisionWatch.Create(
    function(AFolder: string): IAtlasVersionControl
    begin
      Result := TFakeVcs.Create(FRepository);
    end,
    function(const AWork, ADone: TProc): Boolean
    begin
      Inc(mStarts);
      Result := False;
    end);
  try
    mState := Default(TAtlasTwinAutoState);
    mWatch.Describe('App', mState);
    mWatch.Ask;
    mWatch.Ask;
    Assert.AreEqual(2, mStarts);
  finally
    mWatch.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinRevisionWatchTests);

end.
