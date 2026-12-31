/// <summary>Tests: Ablauf der Prüfung beim Beenden eines Issues mit einem Dialog als Attrappe.</summary>
/// <remarks>
/// Ablauf beim Beenden (#2053): Dialog öffnen, Antworten zeigen, nach der Entscheidung beenden, höchstens ein offener
/// Dialog, Anhalten. Dazu die Entscheidungen zwischen Prüfung und Beenden. Tracker, Server und Testliste sind Rückrufe
/// des Tests.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueFinish.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Tests.TestCatalogFake,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tracker.Issues.Internals.IssueFinish,
  Atlas.IDE.Tracker.Issues.Internals.FinishRun,
  Atlas.IDE.Tracker.Issues.Internals.FinishCheck,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck;

type
  /// <summary>Was die Attrappe des Dialogs erlebt hat.</summary>
  TFinishDialogLog = record
    /// <summary>So oft geöffnet, mit neuem Stand versorgt und verworfen.</summary>
    Opened, Updates, Discarded: Integer;
    /// <summary>Zuletzt gezeigter Stand.</summary>
    Outcome: TAtlasFinishResult;
    /// <summary>Ereignisse des zuletzt geöffneten Dialogs.</summary>
    Events: TAtlasFinishDialogEvents;
  end;

  /// <summary>Tests des Ablaufs beim Beenden.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFinishTests = class
  private
    FFinish: IAtlasIssueFinish;
    FLog: TFinishDialogLog;
    FWindow: Boolean;
    FEnded: Integer;
    /// <summary>Ist das geprüfte Issue noch das begonnene; so oft hieß es, dass es das nicht mehr ist.</summary>
    FStill: Boolean;
    FGone: Integer;
    /// <summary>Testliste des Moduls Tests und die Referenz, die sie hält.</summary>
    FCatalog: TTestCatalogFake;
    FKeep: IAtlasTestCatalog;
    /// <summary>Hinweise an den Benutzer.</summary>
    FNotices: string;
    FJumps: string;
    /// <summary>Antwortet der Server (keine betroffenen Tests)?</summary>
    FServer: Boolean;
    /// <summary>Rückruf der zuletzt verlangten Beschreibung.</summary>
    FDescribe: TProc<Boolean, string>;
    /// <summary>Gegenstand der Prüfung: AKey im Projekt „App“ gegen main.</summary>
    function Subject(const AKey: string): TAtlasFinishSubject;
    /// <summary>Umgebung mit Attrappen; ATests: Es gibt das Modul Tests.</summary>
    function Hooks(ATests: Boolean): TAtlasIssueFinishHooks;
    /// <summary>Beenden zählt in FEnded, ein inzwischen anderes Issue in FGone.</summary>
    function Ending: TAtlasFinishEnding;
    /// <summary>Beenden von AKey mit den Vorgaben der Einstellungen.</summary>
    function Check(const AKey: string; ATests: Boolean = False): Boolean;
    /// <summary>Entscheidung ADecision im offenen Dialog.</summary>
    procedure Decide(ADecision: TAtlasFinishDecision);
  public
    /// <summary>Leeres Protokoll, Fenster vorhanden.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Anhalten und Rückrufe lösen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Abgeschaltet: kein Dialog, Beenden wie bisher.</summary>
    [Test]
    procedure SwitchedOffEndsAsBefore;
    /// <summary>Ohne Fenster: Beenden wie bisher, nichts wird gefragt.</summary>
    [Test]
    procedure WithoutWindowEndsAsBefore;
    /// <summary>Der Dialog kommt sofort und zeigt, dass die Prüfung läuft.</summary>
    [Test]
    procedure OpensWhileChecking;
    /// <summary>Jede Antwort steht im Dialog.</summary>
    [Test]
    procedure AnswersReachTheDialog;
    /// <summary>„Beenden“ und „Ohne Prüfung beenden“ beenden, Abbrechen nicht.</summary>
    [Test]
    procedure DecisionEndsTheIssue;
    /// <summary>Nach der Entscheidung kommt nichts mehr an, und das nächste Beenden öffnet neu.</summary>
    [Test]
    procedure ClosedCheckIsForgotten;
    /// <summary>Ist inzwischen ein anderes Issue begonnen, beendet die Entscheidung es nicht, sondern sagt das.
    /// </summary>
    [Test]
    procedure OtherIssueStartedMeanwhile;
    /// <summary>Ein Fehler beim Beenden bleibt im Ablauf und erreicht den Dialog nicht.</summary>
    [Test]
    procedure FailingEndDoesNotReachTheDialog;
    /// <summary>Dasselbe Issue noch einmal: Die Prüfung beginnt neu, der alte Dialog schließt.</summary>
    [Test]
    procedure SameIssueStartsAgain;
    /// <summary>Ein anderes Issue ersetzt den Dialog; Antworten zum ersten zählen nicht mehr.</summary>
    [Test]
    procedure OtherIssueReplacesTheDialog;
    /// <summary>„Jetzt laufen lassen“ gibt es nur mit dem Modul Tests; der Dialog bleibt offen.</summary>
    [Test]
    procedure RunsAffectedTests;
    /// <summary>Nach einem Testlauf zeigt der Dialog den neuen Stand; ohne Dialog geschieht nichts.</summary>
    [Test]
    procedure TestRunRefreshesTheDialog;
    /// <summary>Klick auf einen Befund springt dorthin; der Dialog bleibt offen.</summary>
    [Test]
    procedure OpensFindings;
    /// <summary>Angehalten: Dialog verworfen, seine Ereignisse wirken nicht mehr, kein neuer Dialog.</summary>
    [Test]
    procedure StopDiscardsTheDialog;
  end;

  /// <summary>Tests der Entscheidungen zwischen Prüfung und Beenden.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueEndFlowTests = class
  private
    /// <summary>Kennung des begonnenen Issues; '' ohne.</summary>
    FCurrent: string;
    /// <summary>Gibt es eine Prüfung?</summary>
    FChecks: Boolean;
    /// <summary>Beenden, das die Prüfung bekam.</summary>
    FEnding: TAtlasFinishEnding;
    /// <summary>Aufrufe der Umgebung in ihrer Reihenfolge.</summary>
    FLog: string;
    /// <summary>Umgebung, die nach FLog mitschreibt.</summary>
    function Hooks: TAtlasIssueEndHooks;
  public
    /// <summary>ATL-7 ist begonnen, die Prüfung eingeschaltet.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Rückrufe lösen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Prüfung hat noch niemand gefragt.</summary>
    [Test]
    procedure WithoutCheckNobodyHasAsked;
    /// <summary>Der Dialog der Prüfung ist die Rückfrage: beendet wird erst mit ihm und ohne zweite Frage.</summary>
    [Test]
    procedure CheckReplacesTheQuestion;
    /// <summary>Ohne begonnenes Issue wird nichts geprüft und nichts beendet.</summary>
    [Test]
    procedure WithoutIssueNothingHappens;
    /// <summary>Beendet wird nach der Prüfung nur das geprüfte Issue, nie ein inzwischen begonnenes.</summary>
    [Test]
    procedure OnlyTheCheckedIssueIsStillTheSame;
    /// <summary>Mit Nachführen kommt der Dialog des Trackers, sonst die Rückfrage, nach der Prüfung keine.</summary>
    [Test]
    procedure StepFollowsCheckAndSync;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.FinishRequests;

type
  /// <summary>Zeiger auf das Protokoll des Tests.</summary>
  PFinishDialogLog = ^TFinishDialogLog;

  /// <summary>Dialog, der nur mitschreibt.</summary>
  TFakeFinishDialog = class(TInterfacedObject, IAtlasFinishDialog)
  private
    FLog: PFinishDialogLog;
  public
    /// <summary>Schreibt nach ALog.</summary>
    constructor Create(ALog: PFinishDialogLog);
    /// <inheritdoc/>
    procedure ShowResult(const AResult: TAtlasFinishResult);
    /// <inheritdoc/>
    procedure Discard;
  end;

  /// <summary>Öffnet TFakeFinishDialog.</summary>
  TFakeFinishDialogs = class(TInterfacedObject, IAtlasFinishDialogs)
  private
    FLog: PFinishDialogLog;
    FWindow: Boolean;
  public
    /// <summary>Dialoge schreiben nach ALog; AWindow = False: kein Fenster.</summary>
    constructor Create(ALog: PFinishDialogLog; AWindow: Boolean);
    /// <inheritdoc/>
    function Open(const AResult: TAtlasFinishResult; const AEvents: TAtlasFinishDialogEvents): IAtlasFinishDialog;
  end;

{ TFakeFinishDialog }

constructor TFakeFinishDialog.Create(ALog: PFinishDialogLog);
begin
  inherited Create;
  FLog := ALog;
end;

procedure TFakeFinishDialog.ShowResult(const AResult: TAtlasFinishResult);
begin
  Inc(FLog.Updates);
  FLog.Outcome := AResult;
end;

procedure TFakeFinishDialog.Discard;
begin
  Inc(FLog.Discarded);
end;

{ TFakeFinishDialogs }

constructor TFakeFinishDialogs.Create(ALog: PFinishDialogLog; AWindow: Boolean);
begin
  inherited Create;
  FLog := ALog;
  FWindow := AWindow;
end;

function TFakeFinishDialogs.Open(const AResult: TAtlasFinishResult;
  const AEvents: TAtlasFinishDialogEvents): IAtlasFinishDialog;
begin
  Result := nil;
  if FWindow then
  begin
    Inc(FLog.Opened);
    FLog.Outcome := AResult;
    FLog.Events := AEvents;
    Result := TFakeFinishDialog.Create(FLog);
  end;
end;

{ TAtlasIssueFinishTests }

procedure TAtlasIssueFinishTests.SetUp;
begin
  FLog := Default(TFinishDialogLog);
  FWindow := True;
  FServer := False;
  FEnded := 0;
  FStill := True;
  FGone := 0;
  FCatalog := TTestCatalogFake.Create(0);
  FKeep := FCatalog;
  FNotices := '';
  FJumps := '';
  FFinish := TAtlasIssueFinish.Create;
end;

procedure TAtlasIssueFinishTests.TearDown;
begin
  FFinish.Stop;
  FFinish := nil;
  FDescribe := nil;
  FJumps := '';
  FNotices := '';
  FCatalog := nil;
  FKeep := nil;
  FLog := Default(TFinishDialogLog);
end;

function TAtlasIssueFinishTests.Subject(const AKey: string): TAtlasFinishSubject;
begin
  Result := TAtlasFinishSubject.Create(AKey, '/src/App.dproj', TArray<string>.Create('main'));
end;

function TAtlasIssueFinishTests.Hooks(ATests: Boolean): TAtlasIssueFinishHooks;
begin
  Result := Default(TAtlasIssueFinishHooks);
  // Ohne Server: Tests und Befunde sind nicht geprüft, offen ist nur die Beschreibung.
  if FServer then
  begin
    Result.Sources.Request :=
      function(const AMethod, AParamsJson: string; ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>;
        const ADone: TProc<string>): Boolean
      begin
        Result := True;
        if AMethod = TAtlasFinishRequests.cAffectedTests then
        begin
          ADone('{"run":["TLaden"],"tests":[{"name":"' + TTestCatalogFake.cFixture + '"}]}');
        end
        else
        begin
          ADone('{"vcs":"Git","base":"branch","ref":"main","files":[]}');
        end;
      end;
  end;
  Result.Sources.Describe :=
    procedure(ADone: TProc<Boolean, string>)
    begin
      FDescribe := ADone;
    end;
  Result.Sources.StartTicker :=
    function(AIntervalMs: Integer; ATick: TProc): IInterface
    begin
      Result := nil;
    end;
  Result.Dialogs := TFakeFinishDialogs.Create(@FLog, FWindow);
  if ATests then
  begin
    Result.Sources.Tests.Catalog :=
      function: IAtlasTestCatalog
      begin
        Result := FKeep;
      end;
  end;
  Result.Notice :=
    procedure(AText: string)
    begin
      FNotices := FNotices + AText + ';';
    end;
  Result.OpenPlace :=
    procedure(AFileName: string; ALine: Integer)
    begin
      FJumps := FJumps + AFileName + ':' + ALine.ToString + ';';
    end;
end;

function TAtlasIssueFinishTests.Ending: TAtlasFinishEnding;
begin
  Result.Still :=
    function: Boolean
    begin
      Result := FStill;
    end;
  Result.Finish :=
    procedure
    begin
      Inc(FEnded);
    end;
  Result.Gone :=
    procedure
    begin
      Inc(FGone);
    end;
end;

function TAtlasIssueFinishTests.Check(const AKey: string; ATests: Boolean): Boolean;
begin
  Result := FFinish.Check(Subject(AKey), TAtlasFinishOptions.Defaults, Hooks(ATests), Ending);
end;

procedure TAtlasIssueFinishTests.Decide(ADecision: TAtlasFinishDecision);
var
  mEvents: TAtlasFinishDialogEvents;
begin
  // Wie der Dialog: Ereignisse lösen, dann melden.
  mEvents := FLog.Events;
  FLog.Events := Default(TAtlasFinishDialogEvents);
  mEvents.Closed(ADecision);
end;

procedure TAtlasIssueFinishTests.SwitchedOffEndsAsBefore;
var
  mOptions: TAtlasFinishOptions;
begin
  mOptions := TAtlasFinishOptions.Defaults;
  mOptions.Enabled := False;
  Assert.IsFalse(FFinish.Check(Subject('1'), mOptions, Hooks(False), Ending));
  Assert.AreEqual(0, FLog.Opened);
  Assert.IsFalse(Assigned(FDescribe), 'nichts gefragt');
end;

procedure TAtlasIssueFinishTests.WithoutWindowEndsAsBefore;
begin
  FWindow := False;
  Assert.IsFalse(Check('1'));
  Assert.IsFalse(Assigned(FDescribe), 'nichts gefragt');
  Assert.AreEqual(0, FEnded, 'das Beenden übernimmt der Aufrufer');
end;

procedure TAtlasIssueFinishTests.OpensWhileChecking;
begin
  Assert.IsTrue(Check('1'));
  Assert.AreEqual(1, FLog.Opened);
  Assert.IsTrue(FLog.Outcome.Verdict = TAtlasFinishVerdict.Running);
  Assert.IsTrue(Assigned(FDescribe), 'Beschreibung verlangt');
  Assert.AreEqual(0, FEnded);
end;

procedure TAtlasIssueFinishTests.AnswersReachTheDialog;
var
  mUpdates: Integer;
begin
  Check('1');
  mUpdates := FLog.Updates;
  FDescribe(True, '- [ ] Handtest');
  Assert.AreEqual(mUpdates + 1, FLog.Updates);
  Assert.IsTrue(FLog.Outcome.Checklist.State = TAtlasFinishState.Warning);
  Assert.IsTrue(FLog.Outcome.Verdict = TAtlasFinishVerdict.Warnings);
end;

procedure TAtlasIssueFinishTests.DecisionEndsTheIssue;
begin
  Check('1');
  Decide(TAtlasFinishDecision.Cancel);
  Assert.AreEqual(0, FEnded, 'Abbrechen');
  Check('1');
  Decide(TAtlasFinishDecision.Finish);
  Assert.AreEqual(1, FEnded, 'Beenden');
  Check('1');
  Decide(TAtlasFinishDecision.Skip);
  Assert.AreEqual(2, FEnded, 'Ohne Prüfung beenden');
end;

procedure TAtlasIssueFinishTests.ClosedCheckIsForgotten;
var
  mUpdates: Integer;
  mEvents: TAtlasFinishDialogEvents;
begin
  Check('1');
  mUpdates := FLog.Updates;
  mEvents := FLog.Events;
  Decide(TAtlasFinishDecision.Finish);
  FDescribe(True, '');
  mEvents.Closed(TAtlasFinishDecision.Finish);
  Assert.AreEqual(mUpdates, FLog.Updates, 'späte Antwort');
  Assert.AreEqual(1, FEnded, 'nur einmal beendet');
  Assert.IsTrue(Check('1'));
  Assert.AreEqual(2, FLog.Opened);
end;

procedure TAtlasIssueFinishTests.OtherIssueStartedMeanwhile;
begin
  Check('1');
  FStill := False;
  Decide(TAtlasFinishDecision.Finish);
  Assert.AreEqual(0, FEnded);
  Assert.AreEqual(1, FGone);
  Check('1');
  Decide(TAtlasFinishDecision.Cancel);
  Assert.AreEqual(1, FGone, 'Abbrechen sagt nichts');
end;

procedure TAtlasIssueFinishTests.FailingEndDoesNotReachTheDialog;
var
  mEnding: TAtlasFinishEnding;
begin
  mEnding := Ending;
  mEnding.Finish :=
    procedure
    begin
      raise EInvalidOpException.Create('Tracker nicht erreichbar');
    end;
  FFinish.Check(Subject('1'), TAtlasFinishOptions.Defaults, Hooks(False), mEnding);
  Decide(TAtlasFinishDecision.Finish);
  Assert.IsTrue(Check('1'), 'der Ablauf bleibt brauchbar');
end;

procedure TAtlasIssueFinishTests.SameIssueStartsAgain;
var
  mFirst: TAtlasFinishDialogEvents;
begin
  Check('1');
  mFirst := FLog.Events;
  Assert.IsTrue(Check('1'));
  Assert.AreEqual(2, FLog.Opened);
  Assert.AreEqual(1, FLog.Discarded);
  mFirst.Closed(TAtlasFinishDecision.Finish);
  Assert.AreEqual(0, FEnded, 'der alte Dialog entscheidet nichts mehr');
  Decide(TAtlasFinishDecision.Finish);
  Assert.AreEqual(1, FEnded);
end;

procedure TAtlasIssueFinishTests.OtherIssueReplacesTheDialog;
var
  mFirst: TProc<Boolean, string>;
  mUpdates: Integer;
begin
  Check('1');
  mFirst := FDescribe;
  Assert.IsTrue(Check('2'));
  Assert.AreEqual(1, FLog.Discarded);
  Assert.AreEqual(2, FLog.Opened);
  mUpdates := FLog.Updates;
  mFirst(True, '');
  Assert.AreEqual(mUpdates, FLog.Updates, 'Antwort zum ersten Issue');
  Decide(TAtlasFinishDecision.Finish);
  Assert.AreEqual(1, FEnded);
end;

procedure TAtlasIssueFinishTests.RunsAffectedTests;
begin
  FServer := True;
  Check('1');
  Assert.IsFalse(Assigned(FLog.Events.RunTests), 'ohne Modul Tests');
  Check('2', True);
  FLog.Events.RunTests();
  Assert.AreEqual(': TLaden;', FCatalog.Runs);
  FCatalog.Refusal := 'Läuft schon.';
  FLog.Events.RunTests();
  Assert.AreEqual(': TLaden;', FCatalog.Runs);
  Assert.AreEqual('Läuft schon.;', FNotices);
  Assert.AreEqual(0, FEnded);
end;

procedure TAtlasIssueFinishTests.TestRunRefreshesTheDialog;
var
  mUpdates: Integer;
begin
  FFinish.TestsFinished;
  FServer := True;
  Check('1', True);
  mUpdates := FLog.Updates;
  FFinish.TestsFinished;
  Assert.AreEqual(mUpdates + 1, FLog.Updates);
  Assert.IsTrue(FLog.Outcome.Tests.State = TAtlasFinishState.Ok);
  Decide(TAtlasFinishDecision.Cancel);
  FFinish.TestsFinished;
  Assert.AreEqual(mUpdates + 1, FLog.Updates, 'ohne Dialog');
end;

procedure TAtlasIssueFinishTests.OpensFindings;
begin
  Check('1');
  FLog.Events.OpenPlace('A.pas', 7);
  Assert.AreEqual('A.pas:7;', FJumps);
  Assert.AreEqual(0, FLog.Discarded);
end;

procedure TAtlasIssueFinishTests.StopDiscardsTheDialog;
begin
  Check('1', True);
  FFinish.Stop;
  Assert.AreEqual(1, FLog.Discarded);
  FLog.Events.RunTests();
  FLog.Events.Closed(TAtlasFinishDecision.Finish);
  Assert.AreEqual('', FCatalog.Runs);
  Assert.AreEqual(0, FEnded);
  Assert.IsFalse(Check('1'));
  Assert.AreEqual(1, FLog.Opened);
end;

{ TAtlasIssueEndFlowTests }

procedure TAtlasIssueEndFlowTests.SetUp;
begin
  FCurrent := 'ATL-7';
  FChecks := True;
  FLog := '';
end;

procedure TAtlasIssueEndFlowTests.TearDown;
begin
  FEnding := Default(TAtlasFinishEnding);
  FCurrent := '';
  FLog := '';
end;

function TAtlasIssueEndFlowTests.Hooks: TAtlasIssueEndHooks;
begin
  Result.Current :=
    function: string
    begin
      Result := FCurrent;
    end;
  Result.Check :=
    function(AKey: string; AEnding: TAtlasFinishEnding): Boolean
    begin
      FLog := FLog + 'prüfen ' + AKey + ';';
      Result := FChecks;
      if Result then
      begin
        FEnding := AEnding;
      end;
    end;
  Result.Finish :=
    procedure(AChecked: Boolean)
    begin
      FLog := FLog + 'beenden ' + BoolToStr(AChecked, True) + ';';
    end;
  Result.Gone :=
    procedure(AKey: string)
    begin
      FLog := FLog + 'weg ' + AKey + ';';
    end;
end;

procedure TAtlasIssueEndFlowTests.WithoutCheckNobodyHasAsked;
begin
  FChecks := False;
  TAtlasIssueEndFlow.Run(Hooks);
  Assert.AreEqual('prüfen ATL-7;beenden False;', FLog);
end;

procedure TAtlasIssueEndFlowTests.CheckReplacesTheQuestion;
begin
  TAtlasIssueEndFlow.Run(Hooks);
  Assert.AreEqual('prüfen ATL-7;', FLog, 'erst der Dialog entscheidet');
  Assert.IsTrue(FEnding.Still());
  FEnding.Finish();
  Assert.AreEqual('prüfen ATL-7;beenden True;', FLog);
end;

procedure TAtlasIssueEndFlowTests.WithoutIssueNothingHappens;
begin
  FCurrent := '';
  TAtlasIssueEndFlow.Run(Hooks);
  Assert.AreEqual('', FLog);
end;

procedure TAtlasIssueEndFlowTests.OnlyTheCheckedIssueIsStillTheSame;
begin
  TAtlasIssueEndFlow.Run(Hooks);
  FCurrent := 'atl-7';
  Assert.IsTrue(FEnding.Still(), 'andere Schreibweise');
  FCurrent := 'ATL-8';
  Assert.IsFalse(FEnding.Still(), 'inzwischen ein anderes begonnen');
  FCurrent := '';
  Assert.IsFalse(FEnding.Still(), 'inzwischen beendet');
  FLog := '';
  FEnding.Gone();
  Assert.AreEqual('weg ATL-7;', FLog, 'genannt wird das geprüfte');
end;

procedure TAtlasIssueEndFlowTests.StepFollowsCheckAndSync;
begin
  Assert.IsTrue(TAtlasIssueEndFlow.StepOf(False, False) = TAtlasIssueEndStep.Confirm);
  Assert.IsTrue(TAtlasIssueEndFlow.StepOf(True, False) = TAtlasIssueEndStep.Direct);
  Assert.IsTrue(TAtlasIssueEndFlow.StepOf(False, True) = TAtlasIssueEndStep.Tracker);
  Assert.IsTrue(TAtlasIssueEndFlow.StepOf(True, True) = TAtlasIssueEndStep.Tracker, 'auch nach der Prüfung');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueFinishTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueEndFlowTests);

end.
