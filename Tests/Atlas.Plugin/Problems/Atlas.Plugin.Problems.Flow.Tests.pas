unit Atlas.Plugin.Problems.Flow.Tests;

// Tests für den Ablauf der Probleme gegen die Fälschung von Server und IDE:
// wann eine Datei geholt wird (Tipp-Pause, unverändert, Anfrage läuft,
// Code nicht vorn, Bitte des Servers, neue Sitzung, Anforderung), was mit den
// Antworten geschieht (Speicher, Weitertippen, Projektdateien, Fehler der IDE,
// Zähler) und wann alles ruht oder verworfen wird (abgeschaltet, Debugger,
// weggefallene Projekte, gescheiterter Start, Ende der Sitzung) und wie die
// Haltefrist beim Tippen (#2573) neue Befunde der getippten Routine zurückhält
// und wieder freigibt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Contract.Sync,
  Atlas.Plugin.Problems.Flow,
  Atlas.Tests.ProblemsSyncFake;

type
  [TestFixture]
  TAtlasProblemsFlowTests = class
  private
    FFake: TAtlasProblemsServerFake;
    FIde: TAtlasProblemsEditorsFake;
    FServer: IAtlasProblemsServer;
    FEditors: IAtlasProblemsEditors;
    FFlow: TAtlasProblemsFlow;
    FSettings: TAtlasPluginSettings;
    FLogText: string;
    /// <summary>Uhr weiterstellen und einen Takt laufen lassen.</summary>
    procedure TickAfter(AMs: Cardinal);
    /// <summary>Wartende Aufträge holen und mit je einem Problem in Zeile ALine beantworten.</summary>
    procedure Answer(ALine: Integer);
    /// <summary>Dateien der Aufträge mit Compilerersatz als „Datei+“, durch Komma getrennt; leert sie nicht.</summary>
    function PullText(const APulls: TAtlasProblemsPulls): string;
    /// <summary>Den ersten wartenden Auftrag abholen.</summary>
    function FirstPull: TAtlasProblemsPull;
    /// <summary>Datei prüfen lassen (ein Befund in Zeile 1), dann in Zeile 2 tippen: ARoutine ist, was die
    /// Gliederung als Routine liefert, ACaretLine die Zeile der Schreibmarke (1-basiert); die Anfrage geht hinaus.
    /// </summary>
    procedure TypeInRoutine(const ARoutine: TAtlasLineRange; ACaretLine: Integer);
    /// <summary>Antwort auf die offene Anfrage: der alte Befund in Zeile 1 und ein neuer in ALine.</summary>
    procedure AnswerWithNew(ALine: Integer; ASeverity: TAtlasProblemSeverity);
    function ShownCount: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TypingPullsAfterQuietDelay;
    [Test]
    procedure AnswerFillsStoreAndFollowsTyping;
    [Test]
    procedure UnchangedTextIsNotPulledAgain;
    [Test]
    procedure BusyServerGetsNoSecondPull;
    [Test]
    procedure DesignerInFrontDoesNotPull;
    [Test]
    procedure RefreshPullsAllSyncedFiles;
    [Test]
    procedure SwitchSendsPreviousText;
    [Test]
    procedure DisabledDropsEverything;
    [Test]
    procedure DebuggerPausesAndResumes;
    [Test]
    procedure RemovedProjectsDropAndRestart;
    [Test]
    procedure NewSessionPullsAgain;
    [Test]
    procedure ClosedFilesAreClosedOnServer;
    [Test]
    procedure RequestedFilesAreSyncedAndPulled;
    [Test]
    procedure RequestedFilesWithoutServerAreDropped;
    [Test]
    procedure WorkspaceReportsSkipSyncedFiles;
    [Test]
    procedure WorkspaceRunRemembersFinish;
    [Test]
    procedure WorkspaceOnlyWhileProblemsShown;
    [Test]
    procedure IdeErrorsFollowEachCheck;
    [Test]
    procedure CountsAreReportedOnChange;
    [Test]
    procedure FailedStartWaitsBeforeRetry;
    [Test]
    procedure StoppedSessionStartsFresh;
    [Test]
    procedure CheckingWhilePullOpen;
    [Test]
    procedure PullsAskForFactsWithTheSetting;
    [Test]
    procedure PullsSkipFactsWithoutTheSetting;
    [Test]
    procedure UnitSummaryNeedsACompleteResult;
    [Test]
    procedure FactsArriveWithTheReport;
    [Test]
    procedure MissingFactsAreAskedOnceAfterSwitchingOn;
    [Test]
    procedure FactsOfAChangedReportAreDropped;
    [Test]
    procedure HoldKeepsNewWarningsOfTheTypedRoutine;
    [Test]
    procedure HoldReleasesAfterTheQuietPeriod;
    [Test]
    procedure HoldNeverKeepsErrors;
    [Test]
    procedure HoldShowsFindingsOutsideTheRoutineAtOnce;
    [Test]
    procedure HoldForHintsOnlyShowsWarnings;
    [Test]
    procedure HoldReleasesWhenTheCaretLeavesTheRoutine;
    [Test]
    procedure HoldReleasesOnSave;
    [Test]
    procedure HoldReleasesWhenAnotherFileComesInFront;
    [Test]
    procedure HoldIsOffWithZeroMilliseconds;
    [Test]
    procedure HoldReleasesWhenSwitchedOff;
    [Test]
    procedure HoldStopsWithSaveOrManualUpdate;
    [Test]
    procedure HoldAsksTheOutlineOnlyOutsideTheKnownRange;
    /// <summary>Startet der Server während des Debuggens neu, erfährt auch die neue Sitzung von der Pause
    /// (#4578).</summary>
    [Test]
    procedure NewSessionHearsOfTheDebugPause;
    /// <summary>Eine Sitzung, die nie von der Pause wusste, bekommt auch kein Ende gemeldet (#4578).</summary>
    [Test]
    procedure NewSessionAfterThePauseHearsNothing;
    /// <summary>Die Zähler sind die Summe über alle Dateien des Speichers (#4577).</summary>
    [Test]
    procedure CountsAddUpOverAllFiles;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.UnitSummary,
  Atlas.Plugin.Problems.UnitSummary,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Problems.Refresh,
  Atlas.Plugin.Problems.Store,
  Atlas.Plugin.Problems.InlineHints;

const
  cFileA = 'C:\p\A.pas';
  cFileB = 'C:\p\B.pas';
  cTextA = 'unit A;'#13#10'interface'#13#10'implementation'#13#10'end.';
  cDelayMs = 400;
  cHoldMs = 2000;
  // Zeile 2 getippt (Anhängsel hinter „implementation“).
  cTypedA = 'unit A;'#13#10'interface'#13#10'implementation '#13#10'end.';

var
  // Uhr der Tests (TAtlasTicks.SetClock).
  GNow: UInt64;

function TestClock: UInt64;
begin
  Result := GNow;
end;

function Problem(ALine: Integer; const AMessage: string): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.StartLine := ALine;
  Result.EndLine := ALine;
  Result.StartCharacter := 0;
  Result.EndCharacter := 4;
  Result.Severity := TAtlasProblemSeverity.Warning;
  Result.Code := 'rule';
  Result.Source := 'Atlas';
  Result.Message := AMessage;
end;

function Report(const AFileName: string; ALine: Integer; const AResultId: string): TLspDiagnosticReport;
begin
  Result := Default(TLspDiagnosticReport);
  Result.FileName := AFileName;
  Result.ResultId := AResultId;
  Result.Problems := TArray<TAtlasProblem>.Create(Problem(ALine, 'Befund'));
end;

{ TAtlasProblemsFlowTests }

procedure TAtlasProblemsFlowTests.TickAfter(AMs: Cardinal);
begin
  GNow := GNow + AMs;
  FFlow.Tick(FSettings);
end;

procedure TAtlasProblemsFlowTests.Answer(ALine: Integer);
var
  mPull: TAtlasProblemsPull;
begin
  for mPull in FFake.TakePulls do
  begin
    FFlow.Results.Document(FSettings, mPull, Report(mPull.FileName, ALine, 'r1'));
  end;
end;

function TAtlasProblemsFlowTests.PullText(const APulls: TAtlasProblemsPulls): string;
var
  mPull: TAtlasProblemsPull;
begin
  Result := '';
  for mPull in APulls do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + ExtractFileName(mPull.FileName);
    if mPull.ReplaceCompiler then
    begin
      Result := Result + '+';
    end;
  end;
end;

function TAtlasProblemsFlowTests.FirstPull: TAtlasProblemsPull;
var
  mPulls: TAtlasProblemsPulls;
begin
  mPulls := FFake.TakePulls;
  Assert.IsTrue(Length(mPulls) > 0, 'kein Auftrag');
  Result := mPulls[0];
end;

procedure TAtlasProblemsFlowTests.Setup;
begin
  GNow := 100000;
  TAtlasTicks.SetClock(TestClock);
  TAtlasProblemsCheckRequest.Clear;
  TAtlasProblemsCheckRequest.TakeFiles;
  FFake := TAtlasProblemsServerFake.Create;
  FServer := FFake;
  FIde := TAtlasProblemsEditorsFake.Create;
  FEditors := FIde;
  FSettings := TAtlasPluginSettings.Defaults;
  FSettings.Enabled := True;
  FSettings.Problems := True;
  FSettings.ProblemsLiveDelayMs := cDelayMs;
  // Nur die Probleme: Abblenden braucht ebenfalls Diagnosen und hielte den Ablauf an.
  FSettings.InactiveDim := False;
  FSettings.DimUnusedUses := False;
  FSettings.HighlightMovableUses := False;
  FLogText := '';
  FFlow := TAtlasProblemsFlow.Create(FServer, FEditors,
    procedure(const AMessage: string)
    begin
      FLogText := FLogText + AMessage + '|';
    end);
end;

procedure TAtlasProblemsFlowTests.TearDown;
begin
  FreeAndNil(FFlow);
  FFake := nil;
  FIde := nil;
  FServer := nil;
  FEditors := nil;
  FLogText := '';
  FSettings := Default(TAtlasPluginSettings);
  TAtlasTicks.SetClock(nil);
  TAtlasProblemsCheckRequest.Clear;
  TAtlasProblemsCheckRequest.TakeFiles;
end;

procedure TAtlasProblemsFlowTests.TypeInRoutine(const ARoutine: TAtlasLineRange; ACaretLine: Integer);
begin
  FIde.ShowEditor(cFileA, cTextA, False);
  TickAfter(0);
  TickAfter(cDelayMs);
  Answer(1);
  FIde.Routine := ARoutine;
  FIde.CaretLine := ACaretLine;
  FIde.ShowEditor(cFileA, cTypedA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
end;

procedure TAtlasProblemsFlowTests.AnswerWithNew(ALine: Integer; ASeverity: TAtlasProblemSeverity);
var
  mPull: TAtlasProblemsPull;
  mReport: TLspDiagnosticReport;
begin
  mPull := FirstPull;
  mReport := Report(mPull.FileName, 1, 'r2');
  SetLength(mReport.Problems, 2);
  mReport.Problems[1] := Problem(ALine, 'Neu');
  mReport.Problems[1].Severity := ASeverity;
  FFlow.Results.Document(FSettings, mPull, mReport);
end;

function TAtlasProblemsFlowTests.ShownCount: Integer;
begin
  Result := Length(FFlow.Results.Store.ForFile(cFileA));
end;

procedure TAtlasProblemsFlowTests.TypingPullsAfterQuietDelay;
var
  mPulls: TAtlasProblemsPulls;
begin
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  Assert.AreEqual('start+workspace,target', FFake.TakeCalls);
  Assert.IsTrue(FFake.Idle, 'vor der Tipp-Pause nichts holen');
  TickAfter(cDelayMs - 1);
  Assert.IsTrue(FFake.Idle, 'Pause noch nicht um');
  Assert.AreEqual('target', FFake.TakeCalls);
  TickAfter(1);
  Assert.AreEqual('target,sync:' + cFileA, FFake.TakeCalls);
  mPulls := FFake.TakePulls;
  Assert.AreEqual('A.pas+', PullText(mPulls), 'erste Prüfung ersetzt die Compilermeldungen');
  Assert.AreEqual(cTextA, mPulls[0].Text);
  Assert.AreEqual('', mPulls[0].PreviousId);
end;

procedure TAtlasProblemsFlowTests.AnswerFillsStoreAndFollowsTyping;
var
  mPulls: TAtlasProblemsPulls;
  mProblems: TArray<TAtlasProblem>;
begin
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
  mPulls := FFake.TakePulls;
  // Während der Anfrage eine Zeile oben eingefügt: Der Befund rutscht mit.
  FIde.ShowEditor(cFileA, '// neu'#13#10 + cTextA, True);
  TickAfter(10);
  FFlow.Results.Document(FSettings, mPulls[0], Report(cFileA, 1, 'r1'));
  mProblems := FFlow.Results.Store.ForFile(cFileA);
  Assert.AreEqual(1, Integer(Length(mProblems)));
  Assert.AreEqual(2, mProblems[0].StartLine, 'auf den aktuellen Text gebracht');
  Assert.AreEqual(cFileA, FFlow.Results.LastCheck.FileName);
  Assert.IsTrue(FFlow.Results.Store.Contains(cFileA));
end;

procedure TAtlasProblemsFlowTests.UnchangedTextIsNotPulledAgain;
var
  mPulls: TAtlasProblemsPulls;
begin
  FIde.ShowEditor(cFileA, cTextA, False);
  TickAfter(0);
  TickAfter(cDelayMs);
  Answer(1);
  TickAfter(cDelayMs * 3);
  Assert.IsTrue(FFake.Idle, 'gleicher Text: kein zweites Mal');
  FIde.ShowEditor(cFileA, cTextA + ' ', True);
  TickAfter(0);
  TickAfter(cDelayMs);
  mPulls := FFake.TakePulls;
  Assert.AreEqual('A.pas', PullText(mPulls), 'mit Ergebnis-Id, ohne Compilerersatz');
  Assert.AreEqual('r1', mPulls[0].PreviousId);
end;

procedure TAtlasProblemsFlowTests.BusyServerGetsNoSecondPull;
begin
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
  FIde.ShowEditor(cFileA, cTextA + ' ', True);
  TickAfter(0);
  TickAfter(cDelayMs);
  Assert.AreEqual(1, Integer(Length(FFake.TakePulls)), 'solange die Anfrage läuft, keine zweite');
  TickAfter(0);
  Assert.AreEqual(1, Integer(Length(FFake.TakePulls)), 'danach der neue Stand');
end;

procedure TAtlasProblemsFlowTests.DesignerInFrontDoesNotPull;
begin
  FIde.CodeInFront := False;
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
  Assert.IsTrue(FFake.Idle, 'im Designer nicht nachfragen');
  FIde.CodeInFront := True;
  TickAfter(0);
  Assert.IsFalse(FFake.Idle, 'zurück im Code');
end;

procedure TAtlasProblemsFlowTests.RefreshPullsAllSyncedFiles;
begin
  FFake.Sync(cFileB, 'unit B;');
  FIde.Open.Add(cFileB);
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
  Answer(1);
  FFake.TakeCalls;
  FFake.RefreshCounter := 1;
  TickAfter(0);
  Assert.AreEqual('A.pas+,B.pas+', PullText(FFake.TakePulls), 'nach dem Compile alle neu, mit dcc-Meldungen');
  TickAfter(0);
  Assert.IsTrue(FFake.Idle, 'eine Bitte des Servers zählt einmal');
end;

procedure TAtlasProblemsFlowTests.SwitchSendsPreviousText;
begin
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  FIde.ShowEditor(cFileB, 'unit B;', True);
  FFake.TakeCalls;
  TickAfter(0);
  Assert.AreEqual('target,sync:' + cFileA, FFake.TakeCalls, 'Getipptes der vorigen Unit sofort an den Server');
  TickAfter(0);
  Assert.AreEqual('target', FFake.TakeCalls, 'nur einmal');
end;

procedure TAtlasProblemsFlowTests.DisabledDropsEverything;
begin
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
  Answer(1);
  FFake.TakeCalls;
  FSettings.Problems := False;
  TickAfter(0);
  Assert.AreEqual('stop', FFake.TakeCalls);
  Assert.AreEqual(0, Integer(Length(FFlow.Results.Store.Files)), 'Speicher verworfen');
  TickAfter(0);
  Assert.AreEqual('', FFake.TakeCalls, 'angehalten bleibt angehalten');
  FFlow.Results.Document(FSettings, Default(TAtlasProblemsPull), Report(cFileA, 1, 'r2'));
  Assert.AreEqual(0, Integer(Length(FFlow.Results.Store.Files)), 'späte Antwort verfällt');
  FSettings.Problems := True;
  TickAfter(0);
  Assert.AreEqual('start+workspace,target', FFake.TakeCalls);
end;

procedure TAtlasProblemsFlowTests.DebuggerPausesAndResumes;
begin
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  FFake.TakeCalls;
  FIde.InDebugger := True;
  TickAfter(0);
  Assert.AreEqual('pause:an,stop', FFake.TakeCalls);
  TickAfter(cDelayMs);
  Assert.AreEqual('', FFake.TakeCalls, 'während des Debuggens ruht alles');
  Assert.IsTrue(FFake.Idle);
  FIde.InDebugger := False;
  TickAfter(0);
  Assert.AreEqual('pause:aus,start+workspace,target,sync:' + cFileA, FFake.TakeCalls,
    'danach geht es weiter; die Pause ist um');
end;

procedure TAtlasProblemsFlowTests.RemovedProjectsDropAndRestart;
begin
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
  Answer(1);
  FFake.TakeCalls;
  FFake.RemovedProjects := 1;
  TickAfter(0);
  Assert.StartsWith('stop,start+workspace', FFake.TakeCalls);
  Assert.Contains(FLogText, 'projects removed');
  Assert.IsFalse(FFlow.Results.Store.Contains(cFileA), 'Befunde verworfen');
  TickAfter(cDelayMs);
  Assert.AreEqual(1, Integer(Length(FFake.TakePulls)), 'und nach der Pause neu geholt');
end;

procedure TAtlasProblemsFlowTests.NewSessionPullsAgain;
begin
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
  Answer(1);
  FFake.TakeCalls;
  FFake.Restart;
  TickAfter(0);
  Assert.AreEqual('stop,start+workspace,target,sync:' + cFileA, FFake.TakeCalls);
  Assert.AreEqual('A.pas', PullText(FFake.TakePulls), 'gleicher Text, aber neue Sitzung');
end;

procedure TAtlasProblemsFlowTests.ClosedFilesAreClosedOnServer;
var
  mCalls: string;
begin
  FFake.Sync(cFileB, 'unit B;');
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  Assert.Contains(FFake.TakeCalls, 'close:' + cFileB, 'B ist in der IDE nicht offen');
  FFake.Sync(cFileB, 'unit B;');
  TickAfter(TAtlasProblemsFlow.cClosedCheckMs - 1);
  Assert.DoesNotContain(FFake.TakeCalls, 'close:', 'erst nach dem Abstand wieder suchen');
  TickAfter(1);
  mCalls := FFake.TakeCalls;
  Assert.Contains(mCalls, 'close:' + cFileB);
  Assert.DoesNotContain(mCalls, 'close:' + cFileA, 'A ist offen');
end;

procedure TAtlasProblemsFlowTests.RequestedFilesAreSyncedAndPulled;
begin
  FIde.Disk.Add(cFileB, 'unit B;');
  TAtlasProblemsCheckRequest.RequestFiles(TArray<string>.Create(cFileB, 'C:\p\Liesmich.txt', 'C:\p\Fehlt.pas'));
  TickAfter(0);
  Assert.AreEqual('start+workspace,sync:' + cFileB, FFake.TakeCalls, 'ohne offenen Editor; nur lesbare Quellen');
  Assert.AreEqual('B.pas+', PullText(FFake.TakePulls));
  TickAfter(0);
  Assert.AreEqual('', FFake.TakeCalls, 'einmal');
end;

procedure TAtlasProblemsFlowTests.RequestedFilesWithoutServerAreDropped;
begin
  FFake.Session := 0;
  FIde.Disk.Add(cFileB, 'unit B;');
  TAtlasProblemsCheckRequest.RequestFiles(TArray<string>.Create(cFileB));
  TickAfter(0);
  Assert.AreEqual('', FFake.TakeCalls);
  Assert.Contains(FLogText, 'requested check dropped');
  Assert.AreEqual(0, Integer(Length(TAtlasProblemsCheckRequest.TakeFiles)), 'verworfen, nicht aufgehoben');
end;

procedure TAtlasProblemsFlowTests.WorkspaceReportsSkipSyncedFiles;
var
  mRun: TLspWorkspaceRun;
begin
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  mRun := Default(TLspWorkspaceRun);
  FFlow.Results.Workspace(FSettings, TArray<TLspDiagnosticReport>.Create(Report(cFileA, 1, 'w1'),
    Report(cFileB, 0, 'w2')), mRun);
  Assert.IsFalse(FFlow.Results.Store.Contains(cFileA), 'abgeglichene Dateien kommen über textDocument/diagnostic');
  Assert.IsTrue(FFlow.Results.Store.Contains(cFileB));
  Assert.AreEqual(1, Integer(Length(FFlow.Results.Store.ForFile(cFileB))));
end;

procedure TAtlasProblemsFlowTests.WorkspaceRunRemembersFinish;
var
  mRun, mSeen: TLspWorkspaceRun;
  mAgo: UInt64;
begin
  Assert.IsFalse(FFlow.Results.ProjectRun(mSeen, mAgo), 'noch kein Stand');
  mRun := Default(TLspWorkspaceRun);
  mRun.Known := True;
  mRun.Active := True;
  mRun.Done := 3;
  mRun.Total := 10;
  FFlow.Results.Workspace(FSettings, nil, mRun);
  Assert.IsTrue(FFlow.Results.ProjectRun(mSeen, mAgo));
  Assert.AreEqual(3, mSeen.Done);
  Assert.AreEqual<UInt64>(High(UInt64), mAgo, 'noch kein Lauf zu Ende');
  mRun.Active := False;
  mRun.Done := 10;
  FFlow.Results.Workspace(FSettings, nil, mRun);
  GNow := GNow + 1500;
  Assert.IsTrue(FFlow.Results.ProjectRun(mSeen, mAgo));
  Assert.AreEqual<UInt64>(1500, mAgo, 'seit dem Ende des Laufs');
end;

procedure TAtlasProblemsFlowTests.WorkspaceOnlyWhileProblemsShown;
var
  mRun: TLspWorkspaceRun;
begin
  FSettings.Problems := False;
  FSettings.InactiveDim := True;
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  Assert.AreEqual('start,target', FFake.TakeCalls, 'Abblenden braucht nur die geöffneten Dateien');
  mRun := Default(TLspWorkspaceRun);
  FFlow.Results.Workspace(FSettings, TArray<TLspDiagnosticReport>.Create(Report(cFileB, 0, 'w2')), mRun);
  Assert.IsFalse(FFlow.Results.Store.Contains(cFileB));
end;

procedure TAtlasProblemsFlowTests.IdeErrorsFollowEachCheck;
var
  mPull: TAtlasProblemsPull;
  mIde: TAtlasProblem;
begin
  FIde.IdeErrorsOn := True;
  mIde := Problem(3, 'Undeklarierter Bezeichner');
  mIde.Source := TAtlasProblem.cIdeSource;
  mIde.Severity := TAtlasProblemSeverity.Error;
  FIde.SetIdeErrors(cFileA, TArray<TAtlasProblem>.Create(mIde));
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
  mPull := FFake.TakePulls[0];
  FFlow.Results.Document(FSettings, mPull, Report(cFileA, 1, 'r1'));
  Assert.AreEqual(2, Integer(Length(FFlow.Results.Store.WithIde(cFileA))), 'Befund und Fehler der IDE');
  FIde.IdeErrorsOn := False;
  TickAfter(0);
  Assert.AreEqual(1, Integer(Length(FFlow.Results.Store.WithIde(cFileA))), 'ausgeschaltet verworfen');
end;

procedure TAtlasProblemsFlowTests.CountsAreReportedOnChange;
var
  mShow: Boolean;
  mCounts: TAtlasProblemCounts;
begin
  FSettings.ProblemsStatusCounter := True;
  // Ohne Atlas-Statusleiste am Editor, sonst zeigt diese die Befunde.
  FSettings.EditorStatusBar := False;
  Assert.IsTrue(FFlow.Results.CountsDue(FSettings, mShow, mCounts), 'erste Meldung');
  Assert.IsTrue(mShow);
  Assert.IsFalse(FFlow.Results.CountsDue(FSettings, mShow, mCounts), 'unverändert');
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
  Answer(1);
  Assert.IsTrue(FFlow.Results.CountsDue(FSettings, mShow, mCounts));
  Assert.AreEqual(1, mCounts.Warnings);
  FSettings.Problems := False;
  Assert.IsTrue(FFlow.Results.CountsDue(FSettings, mShow, mCounts));
  Assert.IsFalse(mShow, 'ausgeschaltet: Feld entfernen');
end;

procedure TAtlasProblemsFlowTests.FailedStartWaitsBeforeRetry;
begin
  FFake.Session := 0;
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  Assert.AreEqual('', FFake.TakeCalls, 'Start gescheitert');
  FFake.Startable := True;
  TickAfter(1000);
  Assert.AreEqual(0, FFake.Session, 'nicht gleich wieder starten');
  TickAfter(TAtlasProblemsFlow.cStartRetryMs);
  Assert.AreEqual(1, FFake.Session, 'nach der Wartezeit erneut');
  Assert.StartsWith('start+workspace', FFake.TakeCalls);
end;

procedure TAtlasProblemsFlowTests.StoppedSessionStartsFresh;
begin
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
  Answer(1);
  FFake.TakeCalls;
  FFlow.StopPulls;
  FFlow.Stopped;
  Assert.AreEqual('stop', FFake.TakeCalls);
  TickAfter(0);
  Assert.AreEqual('start+workspace,target,sync:' + cFileA, FFake.TakeCalls);
  Assert.AreEqual('A.pas', PullText(FFake.TakePulls), 'Stände der alten Sitzung verworfen');
end;

procedure TAtlasProblemsFlowTests.CheckingWhilePullOpen;
begin
  Assert.IsFalse(FFlow.Checking);
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
  Assert.IsTrue(FFlow.Checking);
  Answer(1);
  Assert.IsFalse(FFlow.Checking);
end;

procedure TAtlasProblemsFlowTests.PullsAskForFactsWithTheSetting;
begin
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
  Assert.IsTrue(FirstPull.WantFacts, 'problems.unitSummary ist an: der Server zählt mit');
end;

procedure TAtlasProblemsFlowTests.PullsSkipFactsWithoutTheSetting;
begin
  FSettings.ProblemsUnitSummary := False;
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
  Assert.IsFalse(FirstPull.WantFacts, 'ohne die Leiste keine zweite Anfrage');
end;

procedure TAtlasProblemsFlowTests.UnitSummaryNeedsACompleteResult;
var
  mPull: TAtlasProblemsPull;
  mView: TAtlasUnitSummaryView;
begin
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
  mPull := FirstPull;
  Assert.IsFalse(FFlow.Results.UnitSummary(cFileA, mView), 'noch keine Prüfung');
  FFlow.Results.Document(FSettings, mPull, Report(cFileA, 1, 'r1' + TAtlasUnitSummaryPlan.cPartialSuffix));
  Assert.IsFalse(FFlow.Results.UnitSummary(cFileA, mView), 'ein Teilergebnis zählt nicht');
  FFlow.Results.Document(FSettings, mPull, Report(cFileA, 1, 'r1'));
  Assert.IsTrue(FFlow.Results.UnitSummary(cFileA, mView), 'vollständig');
  Assert.AreEqual(1, mView.Counts.Warnings);
  Assert.IsFalse(mView.Facts.Known, 'der Server hat noch keine Zahlen geliefert');
end;

procedure TAtlasProblemsFlowTests.FactsArriveWithTheReport;
var
  mPull: TAtlasProblemsPull;
  mView: TAtlasUnitSummaryView;
begin
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
  mPull := FirstPull;
  mPull.Facts := TAtlasUnitFacts.Create(9, 31);
  FFlow.Results.Document(FSettings, mPull, Report(cFileA, 1, 'r1'));
  Assert.IsTrue(FFlow.Results.UnitSummary(cFileA, mView));
  Assert.IsTrue(mView.Facts.Known);
  Assert.AreEqual(9, mView.Facts.Fixable);
  Assert.AreEqual(31, mView.Facts.Baselined);
  Assert.IsFalse(FFlow.Results.FactsDue(cFileA), 'die Zahlen sind da');
end;

procedure TAtlasProblemsFlowTests.MissingFactsAreAskedOnceAfterSwitchingOn;
var
  mPull: TAtlasProblemsPull;
  mPulls: TAtlasProblemsPulls;
  mReport: TLspDiagnosticReport;
begin
  FSettings.ProblemsUnitSummary := False;
  FIde.ShowEditor(cFileA, cTextA, False);
  TickAfter(0);
  TickAfter(cDelayMs);
  mPull := FirstPull;
  FFlow.Results.Document(FSettings, mPull, Report(cFileA, 1, 'r1'));
  Assert.IsTrue(FFlow.Results.FactsDue(cFileA), 'ohne die Einstellung gefragt hat niemand');
  TickAfter(cDelayMs * 3);
  Assert.IsTrue(FFake.Idle, 'solange sie aus ist, geht nichts hinaus');
  FSettings.ProblemsUnitSummary := True;
  TickAfter(0);
  mPulls := FFake.TakePulls;
  Assert.AreEqual(1, Integer(Length(mPulls)), 'eine Anfrage nur für die Zahlen');
  Assert.AreEqual('r1', mPulls[0].PreviousId, 'ohne Änderung des Befundstands');
  Assert.AreEqual(cTextA, mPulls[0].Text);
  Assert.IsTrue(mPulls[0].WantFacts);
  // Antwort „unverändert“, der Server hatte die Treffer noch nicht: nicht in jedem Takt neu fragen.
  mReport := Report(cFileA, 1, 'r1');
  mReport.Unchanged := True;
  FFlow.Results.Document(FSettings, mPulls[0], mReport);
  TickAfter(cDelayMs * 3);
  Assert.IsTrue(FFake.Idle, 'einmal je Prüfung');
  Assert.IsFalse(FFlow.Results.FactsDue(cFileA));
end;

procedure TAtlasProblemsFlowTests.FactsOfAChangedReportAreDropped;
var
  mPull: TAtlasProblemsPull;
  mView: TAtlasUnitSummaryView;
begin
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  TickAfter(cDelayMs);
  mPull := FirstPull;
  mPull.Facts := TAtlasUnitFacts.Create(9, 31);
  FFlow.Results.Document(FSettings, mPull, Report(cFileA, 1, 'r1'));
  mPull := Default(TAtlasProblemsPull);
  mPull.FileName := cFileA;
  mPull.Text := cTextA + ' ';
  mPull.WantFacts := True;
  FFlow.Results.Document(FSettings, mPull, Report(cFileA, 1, 'r2'));
  Assert.IsTrue(FFlow.Results.UnitSummary(cFileA, mView));
  Assert.IsFalse(mView.Facts.Known, 'Zahlen einer älteren Prüfung stehen nicht mehr da');
end;

procedure TAtlasProblemsFlowTests.HoldKeepsNewWarningsOfTheTypedRoutine;
begin
  TypeInRoutine(TAtlasLineRange.Create(0, 3), 2);
  AnswerWithNew(2, TAtlasProblemSeverity.Warning);
  Assert.AreEqual(1, ShownCount, 'der alte Befund bleibt, der neue wartet');
  Assert.IsTrue(FFlow.Results.Hold.Holding(cFileA));
end;

procedure TAtlasProblemsFlowTests.HoldReleasesAfterTheQuietPeriod;
begin
  TypeInRoutine(TAtlasLineRange.Create(0, 3), 2);
  AnswerWithNew(2, TAtlasProblemSeverity.Warning);
  TickAfter(cHoldMs - cDelayMs - 1);
  Assert.AreEqual(1, ShownCount, 'noch keine Ruhe');
  TickAfter(1);
  Assert.AreEqual(2, ShownCount, 'seit der letzten Änderung ist die Ruhezeit um');
  Assert.IsFalse(FFlow.Results.Hold.Holding(cFileA));
end;

procedure TAtlasProblemsFlowTests.HoldNeverKeepsErrors;
begin
  TypeInRoutine(TAtlasLineRange.Create(0, 3), 2);
  AnswerWithNew(2, TAtlasProblemSeverity.Error);
  Assert.AreEqual(2, ShownCount, 'Fehler erscheinen sofort');
  Assert.IsFalse(FFlow.Results.Hold.Holding(cFileA));
end;

procedure TAtlasProblemsFlowTests.HoldShowsFindingsOutsideTheRoutineAtOnce;
begin
  TypeInRoutine(TAtlasLineRange.Create(1, 2), 2);
  AnswerWithNew(0, TAtlasProblemSeverity.Warning);
  Assert.AreEqual(2, ShownCount, 'Zeile 0 liegt nicht in der getippten Routine');
  Assert.IsFalse(FFlow.Results.Hold.Holding(cFileA));
end;

procedure TAtlasProblemsFlowTests.HoldForHintsOnlyShowsWarnings;
begin
  FSettings.ProblemsTypingHoldSeverity := 'hints';
  TypeInRoutine(TAtlasLineRange.Create(0, 3), 2);
  AnswerWithNew(2, TAtlasProblemSeverity.Warning);
  Assert.AreEqual(2, ShownCount, 'Warnungen gehören nicht zur Wahl');
end;

procedure TAtlasProblemsFlowTests.HoldReleasesWhenTheCaretLeavesTheRoutine;
begin
  TypeInRoutine(TAtlasLineRange.Create(1, 2), 2);
  AnswerWithNew(2, TAtlasProblemSeverity.Warning);
  Assert.AreEqual(1, ShownCount);
  TickAfter(10);
  Assert.AreEqual(1, ShownCount, 'Schreibmarke noch in der Routine');
  FIde.CaretLine := 4;
  TickAfter(10);
  Assert.AreEqual(2, ShownCount, 'Schreibmarke außerhalb: der Befund erscheint');
end;

procedure TAtlasProblemsFlowTests.HoldReleasesOnSave;
begin
  TypeInRoutine(TAtlasLineRange.Create(0, 3), 2);
  AnswerWithNew(2, TAtlasProblemSeverity.Warning);
  Assert.AreEqual(1, ShownCount);
  FIde.ShowEditor(cFileA, cTypedA, False);
  TickAfter(10);
  Assert.AreEqual(2, ShownCount, 'gespeichert: der Befund erscheint');
end;

procedure TAtlasProblemsFlowTests.HoldReleasesWhenAnotherFileComesInFront;
begin
  TypeInRoutine(TAtlasLineRange.Create(0, 3), 2);
  AnswerWithNew(2, TAtlasProblemSeverity.Warning);
  Assert.AreEqual(1, ShownCount);
  FIde.ShowEditor(cFileB, 'unit B;', False);
  TickAfter(10);
  Assert.AreEqual(2, ShownCount, 'andere Datei vorn: der Befund erscheint');
end;

procedure TAtlasProblemsFlowTests.HoldIsOffWithZeroMilliseconds;
begin
  FSettings.ProblemsTypingHoldMs := 0;
  TypeInRoutine(TAtlasLineRange.Create(0, 3), 2);
  AnswerWithNew(2, TAtlasProblemSeverity.Warning);
  Assert.AreEqual(2, ShownCount, 'mit 0 gilt die Prüfung wie bisher');
  Assert.IsFalse(FFlow.Results.Hold.Enabled);
  Assert.AreEqual(0, FIde.RoutineAsked, 'ohne Haltefrist fragt niemand die Gliederung');
end;

procedure TAtlasProblemsFlowTests.HoldReleasesWhenSwitchedOff;
begin
  TypeInRoutine(TAtlasLineRange.Create(0, 3), 2);
  AnswerWithNew(2, TAtlasProblemSeverity.Warning);
  Assert.AreEqual(1, ShownCount);
  FSettings.ProblemsTypingHoldMs := 0;
  TickAfter(10);
  Assert.AreEqual(2, ShownCount, 'ausgeschaltet: Zurückgehaltenes erscheint');
  Assert.IsFalse(FFlow.Results.Hold.Enabled);
end;

procedure TAtlasProblemsFlowTests.HoldStopsWithSaveOrManualUpdate;
begin
  TypeInRoutine(TAtlasLineRange.Create(0, 3), 2);
  AnswerWithNew(2, TAtlasProblemSeverity.Warning);
  Assert.AreEqual(1, ShownCount);
  FSettings.ProblemsUpdate := 'save';
  TickAfter(10);
  Assert.AreEqual(2, ShownCount, 'nur mit Live-Prüfung zurückhalten');
  Assert.IsFalse(FFlow.Results.Hold.Enabled);
  FSettings.ProblemsUpdate := 'live';
  TickAfter(10);
  Assert.IsTrue(FFlow.Results.Hold.Enabled, 'wieder live: die Haltefrist gilt wieder');
end;

procedure TAtlasProblemsFlowTests.HoldAsksTheOutlineOnlyOutsideTheKnownRange;
begin
  TypeInRoutine(TAtlasLineRange.Create(1, 2), 2);
  Assert.AreEqual(1, FIde.RoutineAsked, 'die erste Änderung fragt nach der Routine');
  FIde.ShowEditor(cFileA, 'unit A;'#13#10'interface '#13#10'implementation '#13#10'end.', True);
  TickAfter(10);
  Assert.AreEqual(1, FIde.RoutineAsked, 'Zeile 1 liegt im bekannten Bereich');
  FIde.ShowEditor(cFileA, 'unit A; '#13#10'interface '#13#10'implementation '#13#10'end.', True);
  TickAfter(10);
  Assert.AreEqual(2, FIde.RoutineAsked, 'Zeile 0 liegt außerhalb: neue Frage');
end;

procedure TAtlasProblemsFlowTests.NewSessionHearsOfTheDebugPause;
begin
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  FIde.InDebugger := True;
  TickAfter(0);
  FFake.TakeCalls;
  FFake.Restart;
  TickAfter(0);
  Assert.AreEqual('pause:an', FFake.TakeCalls);
  FIde.InDebugger := False;
  TickAfter(0);
  Assert.StartsWith('pause:aus,', FFake.TakeCalls);
end;

procedure TAtlasProblemsFlowTests.NewSessionAfterThePauseHearsNothing;
begin
  FIde.ShowEditor(cFileA, cTextA, True);
  TickAfter(0);
  FIde.InDebugger := True;
  TickAfter(0);
  FFake.TakeCalls;
  FFake.Restart;
  FIde.InDebugger := False;
  TickAfter(0);
  Assert.DoesNotContain(FFake.TakeCalls, 'pause');
end;

procedure TAtlasProblemsFlowTests.CountsAddUpOverAllFiles;
var
  mStore: TAtlasProblemStore;
  mError, mHint: TAtlasProblem;
  mCounts: TAtlasProblemCounts;
begin
  mError := Problem(1, 'Fehler');
  mError.Severity := TAtlasProblemSeverity.Error;
  mHint := Problem(2, 'Hinweis');
  mHint.Severity := TAtlasProblemSeverity.Information;
  mStore := FFlow.Results.Store;
  mStore.Update('C:\p\UEins.pas', '', False, [mError, Problem(3, 'Warnung')], '', False);
  mStore.Update('C:\p\UZwei.pas', '', False, [mError, mHint, Problem(3, 'Warnung')], '', False);
  mStore.Update('C:\p\ULeer.pas', '', False, nil, '', False);
  mCounts := TAtlasProblemsResults.CountsOf(mStore);
  Assert.AreEqual(2, mCounts.Errors);
  Assert.AreEqual(2, mCounts.Warnings);
  Assert.AreEqual(1, mCounts.Hints);
  Assert.AreEqual(0, TAtlasProblemsResults.CountsOf(nil).Total);
end;

end.
