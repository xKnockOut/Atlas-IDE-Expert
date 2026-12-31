unit Atlas.IDE.Tracker.Issues.Internals.SprintLoad.Tests;

// Abfrage des Bereichs „Sprint“ (#1277, #1967) ohne IDE: gewähltes Board und Rückfall auf das erste, Arbeitstage,
// Vorsprints nur mit Vergleich, Bericht des Trackers nur auf Wunsch (#2441), Stand der Kachel nach Antwort und Fehler,
// wann neu geladen wird.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasSprintLoadTests = class
  public
    /// <summary>Dateien auf der Platte: Der Zwischenspeicher ist ein echter Ordner.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Dateizugriff lösen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Board gelöscht bzw. ohne Zugriff (NotFound): das erste des Projekts.</summary>
    [Test]
    procedure MissingBoardFallsBackToFirst;
    [Test]
    procedure WorkDaysAndPreviousWithCompare;
    [Test]
    procedure NoPreviousWithoutCompare;
    [Test]
    procedure FailureKeepsError;
    [Test]
    procedure StateTakesAndFails;
    [Test]
    procedure RestoreWithoutCacheIsEmpty;
    /// <summary>Der Bericht kommt nach den Arbeitstagen und vor den Vorsprints, für genau den gezeigten Sprint.
    /// </summary>
    [Test]
    procedure ReportBeforePrevious;
    /// <summary>issues.sprint.report aus: keine Anfrage nach dem Bericht.</summary>
    [Test]
    procedure NoReportWithoutWish;
    /// <summary>Anbieter ohne Berichte (GitHub): Der Wunsch gilt als erfüllt, sonst fragte die Kachel endlos.</summary>
    [Test]
    procedure ProviderWithoutReportsCountsAsAsked;
    /// <summary>Sprint ohne Zeitraum: Es gibt kein Diagramm, also auch keine Anfrage.</summary>
    [Test]
    procedure SprintWithoutRangeAsksNoReport;
    /// <summary>Eine Ausnahme im Bericht verwirft nur ihn, nicht Sprint und Vorsprints.</summary>
    [Test]
    procedure AbortedReportKeepsSprint;
    /// <summary>Nur „gerade nicht zu haben“ lässt einen früheren Bericht gelten, „es gibt keinen“ nicht.</summary>
    [Test]
    procedure OnlyPendingWaitsForTheReport;
    /// <summary>Ist der Bericht gerade nicht zu haben, gilt der letzte dieses Sprints weiter, als überholt.</summary>
    [Test]
    procedure TakeKeepsFittingReportAsOutdated;
    /// <summary>Gibt es keinen Bericht mehr (anderes Diagramm, kein Recht), fällt auch der letzte weg.</summary>
    [Test]
    procedure TakeDropsReportThatIsGone;
    /// <summary>Der Bericht eines anderen Sprints fällt weg, ebenso jeder, wenn keiner mehr gewünscht ist.</summary>
    [Test]
    procedure TakeDropsOtherReports;
    /// <summary>Gewünscht, aber bei der letzten Abfrage nicht geladen.</summary>
    [Test]
    procedure LacksWhatWasNotLoaded;
    /// <summary>Bericht aus dem Zwischenspeicher nur zum gespeicherten Sprint, und immer als überholt.</summary>
    [Test]
    procedure RestoreReadsFittingReport;
    /// <summary>Ein leerer Bericht heißt „keiner mehr“: Auch der gespeicherte ist dann weg, sonst wäre er nach dem
    /// nächsten Start wieder da. Ohne Ordner geschieht nichts.</summary>
    [Test]
    procedure EmptyReportForgetsTheSavedOne;
    [Test]
    procedure DueAfterIntervalOrLack;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Board,
  Atlas.IDE.Tracker.Issues.Internals.Sprint,
  Atlas.IDE.Tracker.Issues.Internals.SprintLoad,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.SprintReport,
  Atlas.IDE.Tracker.Issues.Contract.Sprint,
  Atlas.Tests.Files,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

type
  /// <summary>Fehler des Berichts, den der Abruf nicht kennt.</summary>
  EReportBroken = class(Exception);

  /// <summary>Board mit einem aktuellen und zwei früheren Sprints; schreibt die Anfragen mit.</summary>
  TFakeSprintBoards = class(TInterfacedObject, IAtlasTrackerBoards, IAtlasTrackerWorkDays, IAtlasTrackerSprintReports)
  private
    FCalls: string;
    FMissing: string;
    FFails: Boolean;
    /// <summary>Der Sprint hat keinen Zeitraum.</summary>
    FNoRange: Boolean;
    /// <summary>Der Bericht bricht mit einer Ausnahme ab.</summary>
    FReportBreaks: Boolean;
    /// <summary>Antwort auf die Frage nach dem Bericht.</summary>
    FReportAnswer: TAtlasSprintReportAnswer;
    /// <summary>Zeitgrenze der Anfrage nach dem Bericht.</summary>
    FReportTimeout: Integer;
  public
    /// <summary>Board mit einem Bericht.</summary>
    constructor Create;
    function LoadBoard(const ARequest: TAtlasBoardRequest; out ASnapshot: TAtlasBoardSnapshot;
      out AError: TAtlasCiFetchError): Boolean;
    function MoveCard(const AMove: TAtlasBoardMove; const ASnapshot: TAtlasBoardSnapshot): TAtlasTrackerWriteResult;
    function WorkDays(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; ATimeoutMs: Integer;
      out ADays: TArray<Integer>): Boolean;
    function SprintReport(const ARequest: TAtlasBoardRequest;
      out AReport: TAtlasSprintReport): TAtlasSprintReportAnswer;
    property Calls: string read FCalls;
  end;

/// <summary>Bericht zum Sprint ASprintId auf Board b1 mit einem Tag.</summary>
function ReportOf(const ASprintId: string): TAtlasSprintReport;
begin
  Result := Default(TAtlasSprintReport);
  Result.BoardId := 'b1';
  Result.SprintId := ASprintId;
  SetLength(Result.Points, 1);
  Result.Points[0].Day := Trunc(EncodeDate(2026, 11, 2));
  Result.Points[0].Value := 7;
end;

function Sprint(const AId: string; AStart: TDateTime): TAtlasBoardSprint;
begin
  Result := Default(TAtlasBoardSprint);
  Result.Id := AId;
  Result.Name := AId;
  Result.Start := AStart;
  Result.Finish := IncDay(AStart, 14);
end;

constructor TFakeSprintBoards.Create;
begin
  inherited Create;
  FReportAnswer := TAtlasSprintReportAnswer.Ready;
end;

function TFakeSprintBoards.LoadBoard(const ARequest: TAtlasBoardRequest; out ASnapshot: TAtlasBoardSnapshot;
  out AError: TAtlasCiFetchError): Boolean;
var
  mStart: TDateTime;
begin
  FCalls := FCalls + '[' + ARequest.BoardId + '/' + ARequest.SprintId + ']';
  ASnapshot := TAtlasBoardSnapshot.Empty;
  AError := TAtlasCiFetchError.None;
  if FFails then
  begin
    AError := TAtlasCiFetchError.Timeout;
    Exit(False);
  end;
  if (FMissing <> '') and (ARequest.BoardId = FMissing) then
  begin
    AError := TAtlasCiFetchError.NotFound;
    Exit(False);
  end;
  mStart := EncodeDate(2026, 11, 2);
  ASnapshot.Board := TAtlasBoardRef.Create('b1', 'Board');
  ASnapshot.Sprints := [Sprint('s1', IncDay(mStart, -28)), Sprint('s2', IncDay(mStart, -14)), Sprint('s3', mStart)];
  ASnapshot.Sprint := ASnapshot.Sprints[2];
  if ARequest.SprintId <> '' then
  begin
    ASnapshot.Sprint := Sprint(ARequest.SprintId, IncDay(mStart, -14));
  end;
  if FNoRange then
  begin
    ASnapshot.Sprint.Finish := 0;
  end;
  Result := True;
end;

function TFakeSprintBoards.MoveCard(const AMove: TAtlasBoardMove;
  const ASnapshot: TAtlasBoardSnapshot): TAtlasTrackerWriteResult;
begin
  Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 0, '');
end;

function TFakeSprintBoards.WorkDays(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  ATimeoutMs: Integer; out ADays: TArray<Integer>): Boolean;
begin
  FCalls := FCalls + '[Tage]';
  ADays := [1, 2, 3, 4];
  Result := True;
end;

function TFakeSprintBoards.SprintReport(const ARequest: TAtlasBoardRequest;
  out AReport: TAtlasSprintReport): TAtlasSprintReportAnswer;
begin
  FCalls := FCalls + '[Bericht ' + ARequest.BoardId + '/' + ARequest.SprintId + ']';
  FReportTimeout := ARequest.TimeoutMs;
  if FReportBreaks then
  begin
    raise EReportBroken.Create('Bericht');
  end;
  AReport := Default(TAtlasSprintReport);
  if FReportAnswer = TAtlasSprintReportAnswer.Ready then
  begin
    AReport := ReportOf(ARequest.SprintId);
  end;
  Result := FReportAnswer;
end;

function Job(const ABoards: TFakeSprintBoards; const ABoardId: string; ACompare: Boolean): TAtlasSprintJob;
begin
  Result := Default(TAtlasSprintJob);
  Result.Target := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://firma.youtrack.cloud', 'ATL',
    '');
  Result.Boards := ABoards;
  Result.WorkDays := ABoards;
  Result.Reports := ABoards;
  Result.BoardId := ABoardId;
  Result.Compare := ACompare;
  Result.Outcome := TAtlasSprintResult.Failed(TAtlasSprintCalendar.WorkWeek, TAtlasCiFetchError.Network);
end;

/// <summary>Antwort mit Board b1 und Sprint ASprintId, nach dem Bericht gefragt, aber es gibt keinen.</summary>
function Answer(const ASprintId: string): TAtlasSprintResult;
begin
  Result := TAtlasSprintResult.Failed(TAtlasSprintCalendar.WorkWeek, TAtlasCiFetchError.None);
  Result.Succeeded := True;
  Result.Snapshot := TAtlasBoardSnapshot.Empty;
  Result.Snapshot.Board := TAtlasBoardRef.Create('b1', 'Board');
  Result.Snapshot.Sprint := Sprint(ASprintId, EncodeDate(2026, 11, 2));
  Result.WithReport := True;
end;

{ TAtlasSprintLoadTests }

procedure TAtlasSprintLoadTests.SetUp;
begin
  TTrackerTestEnvironment.Install(TAtlasTrackerLocalFiles.Create, nil);
end;

procedure TAtlasSprintLoadTests.TearDown;
begin
  TTrackerTestEnvironment.Uninstall;
end;

procedure TAtlasSprintLoadTests.MissingBoardFallsBackToFirst;
var
  mFake: TFakeSprintBoards;
  mKeep: IAtlasTrackerBoards;
  mJob: TAtlasSprintJob;
begin
  mFake := TFakeSprintBoards.Create;
  mKeep := mFake;
  mFake.FMissing := 'weg';
  mJob := Job(mFake, 'weg', False);
  mJob.Execute;
  Assert.IsTrue(mJob.Outcome.Succeeded);
  Assert.AreEqual('[weg/][/][Tage]', mFake.Calls);
  Assert.AreEqual('b1', mJob.Outcome.Snapshot.Board.Id);
  Assert.IsNull(mJob.Transport);
end;

procedure TAtlasSprintLoadTests.WorkDaysAndPreviousWithCompare;
var
  mFake: TFakeSprintBoards;
  mKeep: IAtlasTrackerBoards;
  mJob: TAtlasSprintJob;
begin
  mFake := TFakeSprintBoards.Create;
  mKeep := mFake;
  mJob := Job(mFake, '', True);
  mJob.Execute;
  Assert.IsTrue(mJob.Outcome.Succeeded);
  Assert.IsTrue(mJob.Outcome.CalendarKnown);
  Assert.AreEqual('1,2,3,4', mJob.Outcome.Calendar.Text);
  Assert.IsTrue(mJob.Outcome.WithPrevious);
  // Ohne Zwischenspeicher (Ordner '') wird jeder Vorsprint gefragt, ältester zuerst.
  Assert.AreEqual('[/][Tage][b1/s1][b1/s2]', mFake.Calls);
  Assert.AreEqual(2, Integer(Length(mJob.Outcome.Previous)));
  Assert.AreEqual('s1', mJob.Outcome.Previous[0].Id);
end;

procedure TAtlasSprintLoadTests.NoPreviousWithoutCompare;
var
  mFake: TFakeSprintBoards;
  mKeep: IAtlasTrackerBoards;
  mJob: TAtlasSprintJob;
begin
  mFake := TFakeSprintBoards.Create;
  mKeep := mFake;
  mJob := Job(mFake, 'b1', False);
  mJob.Execute;
  Assert.AreEqual('[b1/][Tage]', mFake.Calls);
  Assert.IsFalse(mJob.Outcome.WithPrevious);
  Assert.AreEqual(0, Integer(Length(mJob.Outcome.Previous)));
end;

procedure TAtlasSprintLoadTests.FailureKeepsError;
var
  mFake: TFakeSprintBoards;
  mKeep: IAtlasTrackerBoards;
  mJob: TAtlasSprintJob;
begin
  mFake := TFakeSprintBoards.Create;
  mKeep := mFake;
  mFake.FFails := True;
  mJob := Job(mFake, 'b1', True);
  mJob.Execute;
  Assert.IsFalse(mJob.Outcome.Succeeded);
  Assert.AreEqual(Integer(Ord(TAtlasCiFetchError.Timeout)), Integer(Ord(mJob.Outcome.Error)));
  Assert.AreEqual('[b1/]', mFake.Calls, 'kein Rückfall bei Zeitgrenze, keine Arbeitstage');
end;

procedure TAtlasSprintLoadTests.StateTakesAndFails;
var
  mState: TAtlasSprintState;
  mResult: TAtlasSprintResult;
  mNow: TDateTime;
begin
  mNow := EncodeDateTime(2026, 11, 15, 10, 0, 0, 0);
  mState := Default(TAtlasSprintState);
  mState.Calendar := TAtlasSprintCalendar.WorkWeek;
  mResult := TAtlasSprintResult.Failed(TAtlasSprintCalendar.Create([1, 2]), TAtlasCiFetchError.None);
  mResult.Succeeded := True;
  mResult.Snapshot := TAtlasBoardSnapshot.Empty;
  mResult.Snapshot.Board := TAtlasBoardRef.Create('b1', 'Board');
  mResult.WithPrevious := True;
  mState.Take(mResult, mNow);
  Assert.IsTrue(mState.HasSnapshot);
  Assert.AreEqual(Double(mNow), Double(mState.Snapshot.Fetched), 1E-9);
  Assert.AreEqual(TAtlasSprintCalendar.WorkWeek.Text, mState.Calendar.Text, 'Arbeitstage unbekannt: Kalender bleibt');
  mResult.CalendarKnown := True;
  mState.Take(mResult, mNow);
  Assert.AreEqual('1,2', mState.Calendar.Text);
  mState.Fail(TAtlasCiFetchError.Timeout);
  Assert.IsTrue(mState.Stale);
  Assert.IsTrue(mState.HasSnapshot, 'letzter Stand bleibt');
  Assert.AreEqual(Integer(Ord(TAtlasCiFetchError.Timeout)), Integer(Ord(mState.Error)));
  mState.Take(mResult, mNow);
  Assert.IsFalse(mState.Stale);
  Assert.AreEqual(Integer(Ord(TAtlasCiFetchError.None)), Integer(Ord(mState.Error)));
end;

procedure TAtlasSprintLoadTests.RestoreWithoutCacheIsEmpty;
var
  mState: TAtlasSprintState;
begin
  mState := Default(TAtlasSprintState);
  mState.Stale := True;
  mState.WithPrevious := True;
  mState.Restore(TTrackerTestEnvironment.Files, '',
    TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, '', 'owner/repo', ''), 'sprint',
    'workdays');
  Assert.IsFalse(mState.HasSnapshot);
  Assert.IsFalse(mState.Stale);
  Assert.IsFalse(mState.WithPrevious);
  Assert.AreEqual(TAtlasSprintCalendar.WorkWeek.Text, mState.Calendar.Text);
end;

procedure TAtlasSprintLoadTests.ReportBeforePrevious;
var
  mFake: TFakeSprintBoards;
  mKeep: IAtlasTrackerBoards;
  mJob: TAtlasSprintJob;
begin
  mFake := TFakeSprintBoards.Create;
  mKeep := mFake;
  mJob := Job(mFake, '', True);
  mJob.WithReport := True;
  mJob.Execute;
  Assert.AreEqual('[/][Tage][Bericht b1/s3][b1/s1][b1/s2]', mFake.Calls);
  Assert.IsTrue(mJob.Outcome.Report.Fits('b1', 's3'));
  Assert.IsTrue(mJob.Outcome.WithReport);
  Assert.IsTrue((mFake.FReportTimeout > 0) and (mFake.FReportTimeout <= TAtlasSprintLoad.cReportTimeoutMs));
end;

procedure TAtlasSprintLoadTests.NoReportWithoutWish;
var
  mFake: TFakeSprintBoards;
  mKeep: IAtlasTrackerBoards;
  mJob: TAtlasSprintJob;
begin
  mFake := TFakeSprintBoards.Create;
  mKeep := mFake;
  mJob := Job(mFake, '', False);
  mJob.Execute;
  Assert.AreEqual('[/][Tage]', mFake.Calls);
  Assert.IsFalse(mJob.Outcome.WithReport);
  Assert.AreEqual(0, Integer(Length(mJob.Outcome.Report.Points)));
end;

procedure TAtlasSprintLoadTests.ProviderWithoutReportsCountsAsAsked;
var
  mFake: TFakeSprintBoards;
  mKeep: IAtlasTrackerBoards;
  mJob: TAtlasSprintJob;
begin
  mFake := TFakeSprintBoards.Create;
  mKeep := mFake;
  mJob := Job(mFake, '', False);
  mJob.Reports := nil;
  mJob.WithReport := True;
  mJob.Execute;
  Assert.IsTrue(mJob.Outcome.Succeeded);
  Assert.IsTrue(mJob.Outcome.WithReport);
  Assert.AreEqual('', mJob.Outcome.Aborted);
end;

procedure TAtlasSprintLoadTests.SprintWithoutRangeAsksNoReport;
var
  mFake: TFakeSprintBoards;
  mKeep: IAtlasTrackerBoards;
  mJob: TAtlasSprintJob;
begin
  mFake := TFakeSprintBoards.Create;
  mKeep := mFake;
  mFake.FNoRange := True;
  mJob := Job(mFake, '', False);
  mJob.WithReport := True;
  mJob.Execute;
  Assert.IsTrue(mJob.Outcome.Succeeded);
  Assert.AreEqual('[/][Tage]', mFake.Calls);
end;

procedure TAtlasSprintLoadTests.AbortedReportKeepsSprint;
var
  mFake: TFakeSprintBoards;
  mKeep: IAtlasTrackerBoards;
  mJob: TAtlasSprintJob;
begin
  mFake := TFakeSprintBoards.Create;
  mKeep := mFake;
  mFake.FReportBreaks := True;
  mJob := Job(mFake, '', True);
  mJob.WithReport := True;
  mJob.Execute;
  Assert.IsTrue(mJob.Outcome.Succeeded);
  Assert.AreEqual('EReportBroken', mJob.Outcome.Aborted);
  Assert.AreEqual(0, Integer(Length(mJob.Outcome.Report.Points)));
  Assert.IsFalse(mJob.Outcome.ReportPending, 'kein Grund, auf ihn zu warten');
  Assert.AreEqual(2, Integer(Length(mJob.Outcome.Previous)), 'Vorsprints trotzdem');
end;

procedure TAtlasSprintLoadTests.OnlyPendingWaitsForTheReport;
var
  mFake: TFakeSprintBoards;
  mKeep: IAtlasTrackerBoards;
  mJob: TAtlasSprintJob;
  mAnswer: TAtlasSprintReportAnswer;
begin
  mFake := TFakeSprintBoards.Create;
  mKeep := mFake;
  for mAnswer := Low(TAtlasSprintReportAnswer) to High(TAtlasSprintReportAnswer) do
  begin
    mFake.FReportAnswer := mAnswer;
    mJob := Job(mFake, '', False);
    mJob.WithReport := True;
    mJob.Execute;
    Assert.IsTrue(mJob.Outcome.Succeeded);
    Assert.AreEqual(mAnswer = TAtlasSprintReportAnswer.Pending, mJob.Outcome.ReportPending, IntToStr(Ord(mAnswer)));
    Assert.AreEqual(mAnswer = TAtlasSprintReportAnswer.Ready, mJob.Outcome.Report.Fits('b1', 's3'),
      IntToStr(Ord(mAnswer)));
  end;
end;

procedure TAtlasSprintLoadTests.TakeKeepsFittingReportAsOutdated;
var
  mState: TAtlasSprintState;
  mResult: TAtlasSprintResult;
begin
  mState := Default(TAtlasSprintState);
  mResult := Answer('s3');
  mResult.Report := ReportOf('s3');
  mState.Take(mResult, EncodeDate(2026, 11, 3));
  Assert.IsTrue(mState.Report.Fits('b1', 's3'));
  Assert.IsFalse(mState.Report.Outdated, 'frisch, wie geliefert');
  Assert.IsTrue(mState.WithReport);
  mResult := Answer('s3');
  mResult.ReportPending := True;
  mState.Take(mResult, EncodeDate(2026, 11, 4));
  Assert.IsTrue(mState.Report.Fits('b1', 's3'), 'der letzte gilt weiter');
  Assert.IsTrue(mState.Report.Outdated);
end;

procedure TAtlasSprintLoadTests.TakeDropsReportThatIsGone;
var
  mState: TAtlasSprintState;
begin
  mState := Default(TAtlasSprintState);
  mState.Report := ReportOf('s3');
  mState.Take(Answer('s3'), EncodeDate(2026, 11, 3));
  Assert.AreEqual(0, Integer(Length(mState.Report.Points)));
  Assert.IsTrue(mState.WithReport, 'gefragt ist gefragt: erst zur nächsten Abfrage wieder');
end;

procedure TAtlasSprintLoadTests.TakeDropsOtherReports;
var
  mState: TAtlasSprintState;
  mResult: TAtlasSprintResult;
begin
  mState := Default(TAtlasSprintState);
  mState.Report := ReportOf('s2');
  mResult := Answer('s3');
  mResult.ReportPending := True;
  mState.Take(mResult, EncodeDate(2026, 11, 3));
  Assert.AreEqual(0, Integer(Length(mState.Report.Points)), 'anderer Sprint');
  mState.Report := ReportOf('s3');
  mResult := Answer('s3');
  mResult.WithReport := False;
  mState.Take(mResult, EncodeDate(2026, 11, 3));
  Assert.AreEqual(0, Integer(Length(mState.Report.Points)), 'nicht mehr gewünscht');
  Assert.IsFalse(mState.WithReport);
end;

procedure TAtlasSprintLoadTests.LacksWhatWasNotLoaded;
var
  mState: TAtlasSprintState;
begin
  mState := Default(TAtlasSprintState);
  Assert.IsFalse(mState.Lacks(False, False));
  Assert.IsTrue(mState.Lacks(True, False), 'Vergleich');
  Assert.IsTrue(mState.Lacks(False, True), 'Bericht');
  mState.WithPrevious := True;
  Assert.IsFalse(mState.Lacks(True, False));
  Assert.IsTrue(mState.Lacks(True, True));
  mState.WithReport := True;
  Assert.IsFalse(mState.Lacks(True, True));
end;

/// <summary>Tracker des Zwischenspeichers.</summary>
function CacheTarget: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://firma.youtrack.cloud', 'ATL', '');
end;

procedure TAtlasSprintLoadTests.RestoreReadsFittingReport;
var
  mFolder: string;
  mState: TAtlasSprintState;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'atlas-sprint-' + TGUID.NewGuid.ToString);
  try
    TAtlasTrackerBoard.Save(TTrackerTestEnvironment.Files, mFolder, CacheTarget, 'sprint', Answer('s3').Snapshot);
    mState := Default(TAtlasSprintState);
    mState.WithReport := True;
    mState.Report := ReportOf('s3');
    mState.Restore(TTrackerTestEnvironment.Files, mFolder, CacheTarget, 'sprint', 'workdays');
    Assert.IsTrue(mState.HasSnapshot);
    Assert.AreEqual(0, Integer(Length(mState.Report.Points)), 'ohne Datei keiner, auch nicht der alte');
    Assert.IsFalse(mState.WithReport, 'die nächste Abfrage fragt danach');
    TAtlasSprintLoad.SaveReport(TTrackerTestEnvironment.Files, mFolder, CacheTarget, ReportOf('s3'));
    mState.Restore(TTrackerTestEnvironment.Files, mFolder, CacheTarget, 'sprint', 'workdays');
    Assert.IsTrue(mState.Report.Fits('b1', 's3'));
    Assert.IsTrue(mState.Report.Outdated, 'von früher');
    TAtlasSprintLoad.SaveReport(TTrackerTestEnvironment.Files, mFolder, CacheTarget, ReportOf('s2'));
    mState.Restore(TTrackerTestEnvironment.Files, mFolder, CacheTarget, 'sprint', 'workdays');
    Assert.AreEqual(0, Integer(Length(mState.Report.Points)), 'anderer Sprint');
  finally
    TTestData.DeleteFolder(mFolder);
  end;
end;

procedure TAtlasSprintLoadTests.EmptyReportForgetsTheSavedOne;
var
  mFolder: string;
  mReport: TAtlasSprintReport;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'atlas-sprint-' + TGUID.NewGuid.ToString);
  try
    TAtlasSprintLoad.SaveReport(TTrackerTestEnvironment.Files, mFolder, CacheTarget, ReportOf('s3'));
    Assert.IsTrue(TAtlasSprintLoad.CachedReport(TTrackerTestEnvironment.Files, mFolder, CacheTarget, mReport));
    Assert.IsTrue(mReport.Fits('b1', 's3'));
    TAtlasSprintLoad.SaveReport(TTrackerTestEnvironment.Files, mFolder, CacheTarget, Default(TAtlasSprintReport));
    Assert.IsFalse(TAtlasSprintLoad.CachedReport(TTrackerTestEnvironment.Files, mFolder, CacheTarget, mReport));
    TAtlasSprintLoad.SaveReport(TTrackerTestEnvironment.Files, mFolder, CacheTarget, Default(TAtlasSprintReport));
    TAtlasSprintLoad.SaveReport(TTrackerTestEnvironment.Files, '', CacheTarget, ReportOf('s3'));
    Assert.IsFalse(TAtlasSprintLoad.CachedReport(TTrackerTestEnvironment.Files, '', CacheTarget, mReport));
  finally
    TTestData.DeleteFolder(mFolder);
  end;
end;

procedure TAtlasSprintLoadTests.DueAfterIntervalOrLack;
var
  mMinute: UInt64;
begin
  mMinute := TAtlasSprintLoad.cMsPerMinute;
  Assert.IsTrue(TAtlasSprintLoad.Due(0, 5, 10, False), 'noch nie geladen');
  Assert.IsFalse(TAtlasSprintLoad.Due(1000, 1000 + 9 * mMinute, 10, False));
  Assert.IsTrue(TAtlasSprintLoad.Due(1000, 1000 + 10 * mMinute, 10, False));
  Assert.IsTrue(TAtlasSprintLoad.Due(1000, 2000, 10, True), 'Vergleich oder Bericht eingeschaltet');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSprintLoadTests);

end.
