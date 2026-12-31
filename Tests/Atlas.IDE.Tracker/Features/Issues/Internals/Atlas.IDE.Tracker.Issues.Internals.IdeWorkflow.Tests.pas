/// <summary>Tests zum Nachführen im Tracker (TAtlasIdeTrackerSync): Beginnen, Beenden mit Dialog, Kommentar, Zustände
/// und Zeit, gegen einen Tracker mit festen Antworten.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.SyncBench.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

type
  /// <summary>Beenden-Dialog ohne Fenster: wartet auf die nachgeladenen Werte, sendet Plan und schließt.</summary>
  TScriptedEndDialog = class(TInterfacedObject, IAtlasWorkflowDialogs, IAtlasEndView)
  strict private
    /// <summary>Nachgeladene Werte in der Reihenfolge ihres Eintreffens, je mit „|“ abgeschlossen.</summary>
    FLog: string;
    /// <summary>Anfrage des letzten Aufrufs.</summary>
    FRequest: TAtlasTrackerEndRequest;
    /// <summary>Alle Werte vom Tracker sind da.</summary>
    FLoaded: Boolean;
    /// <summary>Zuletzt gesetzte Sperren.</summary>
    FLocks: TAtlasTrackerWriteLocks;
  public
    /// <summary>Plan für „Senden“.</summary>
    Plan: TAtlasTrackerEndPlan;
    /// <summary>„Senden“ drücken; sonst schließt der Dialog mit Result.</summary>
    Sends: Boolean;
    /// <summary>Ergebnis des Dialogs; beim Senden Fortschritt aus dem Lauf.</summary>
    Shown: TAtlasTrackerEndOutcome;
    /// <summary>Läuft, solange der Dialog offen ist; nil ohne.</summary>
    WhileOpen: TProc;
    /// <summary>Auf die nachgeladenen Werte warten.</summary>
    AwaitsValues: Boolean;
    /// <inheritdoc/>
    function EndIssue(const ARequest: TAtlasTrackerEndRequest; const AOnSend: TAtlasTrackerEndSendEvent;
      const APrepare: TAtlasEndPrepared; out AOutcome: TAtlasTrackerEndOutcome): Boolean;
    /// <inheritdoc/>
    function AskState(const AKey: string; const ACaptions: TArray<string>; const AAssist: IAtlasCommentAssist;
      const AAudience: IAtlasAudienceChoice; out AEntry: Integer; out AComment: string): Boolean;
    /// <inheritdoc/>
    function AskComment(const ACaption: string; const AAudience: IAtlasAudienceChoice; var AComment: string): Boolean;
    /// <summary>Eine Feldzeile: Version.</summary>
    function FieldNames: TArray<string>;
    /// <inheritdoc/>
    function ShowsTime: Boolean;
    /// <inheritdoc/>
    procedure SetUsers(const AUsers: TArray<string>);
    /// <inheritdoc/>
    procedure SetStates(const AStates: TArray<string>);
    /// <inheritdoc/>
    procedure SetRules(const ARules: TAtlasTrackerStateRules);
    /// <inheritdoc/>
    procedure SetFieldValues(const AName: string; const AValues: TArray<string>);
    /// <inheritdoc/>
    procedure SetKnownFields(const ANames: TArray<string>);
    /// <inheritdoc/>
    procedure SetWorkTypes(const ATypes: TArray<string>);
    /// <inheritdoc/>
    procedure SetTimeOff;
    /// <inheritdoc/>
    procedure BindComment(const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice);
    /// <inheritdoc/>
    procedure SetLocks(const ALocks: TAtlasTrackerWriteLocks);
    /// <summary>Nachgeladene Werte, je mit „|“ abgeschlossen.</summary>
    property LogText: string read FLog;
    /// <summary>Anfrage des letzten Aufrufs.</summary>
    property Request: TAtlasTrackerEndRequest read FRequest;
    /// <summary>Zuletzt gesetzte Sperren.</summary>
    property Locks: TAtlasTrackerWriteLocks read FLocks;
  end;

  /// <summary>„Beginnen“ schreibt Zustand und Zuweisung und sagt, was geschah.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerStartTests = class(TTrackerSyncBench)
  private
    /// <summary>ATL-7 beginnen und auf AMessages Meldungen warten.</summary>
    procedure Start(AMessages: Integer);
  public
    /// <summary>Nachführung mit Token anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Anhalten, Einstellungen und Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Zustand geht nur die Zuweisung hinaus, danach läuft AWritten.</summary>
    [Test]
    procedure AssignsWithoutState;
    /// <summary>Ohne Zustandsmaschine wird der Zustand direkt gesetzt.</summary>
    [Test]
    procedure SetsTheStateWithoutRules;
    /// <summary>Unter einer Zustandsmaschine der passende Übergang; die Meldung nennt den Zustand danach.</summary>
    [Test]
    procedure TakesTheTransition;
    /// <summary>Führt kein Übergang hin, nennt die Meldung die erlaubten.</summary>
    [Test]
    procedure NamesTheAllowedTransitions;
    /// <summary>Gibt es gar keinen Übergang, sagt es die Meldung.</summary>
    [Test]
    procedure TellsWhenNoTransitionIsLeft;
    /// <summary>Abgelehnt, ohne Token oder mit Ausnahme: Meldung mit Grund, AWritten läuft nicht.</summary>
    [Test]
    procedure FailureNamesTheReason;
    /// <summary>Fehlt das Recht, geht nur der freie Teil hinaus; bleibt nichts, wird nichts geschrieben.</summary>
    [Test]
    procedure LockedPartStaysOut;
    /// <summary>issues.syncState aus oder nichts einzutragen: keine Anfrage.</summary>
    [Test]
    procedure NothingToWrite;
  end;

  /// <summary>Kommentar, Zustände und Zeit im Hintergrund: Ergebnis genau einmal, Fehler mit Grund.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerWritesTests = class(TTrackerSyncBench)
  private
    /// <summary>Kommentar AText an ATL-7 senden und auf das Ergebnis warten.</summary>
    procedure Comment(const AText: string);
    /// <summary>25 Minuten auf ATL-7 buchen und auf das Ergebnis warten.</summary>
    procedure Book;
  public
    /// <summary>Nachführung mit Token anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Anhalten, Einstellungen und Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gesendet: Meldung; abgelehnt: nur das Ergebnis; ohne Text gar nicht erst.</summary>
    [Test]
    procedure CommentIsSent;
    /// <summary>Ohne Token, mit Ausnahme und nach dem Anhalten nennt das Ergebnis den Grund.</summary>
    [Test]
    procedure CommentFailures;
    /// <summary>Zustände und Regeln für „Prüfen …“.</summary>
    [Test]
    procedure ReadsStates;
    /// <summary>Mit Ausnahme und nach dem Anhalten kommen leere Zustände.</summary>
    [Test]
    procedure StatesAreEmptyOnFailure;
    /// <summary>Zeit buchen: gelungen, ohne Token, mit Ausnahme.</summary>
    [Test]
    procedure BooksTime;
    /// <summary>GitHub bucht keine Zeit, liest keine Woche und hat keine Einstellungen dazu.</summary>
    [Test]
    procedure GitHubHasNoTime;
    /// <summary>Einstellungen der Zeiterfassung: gelesen, ohne Token, mit Ausnahme.</summary>
    [Test]
    procedure ReadsTimeSettings;
    /// <summary>Bricht das Lesen der Woche ab, gilt der Tracker als nicht erreichbar.</summary>
    [Test]
    procedure WeekFailsAsNetworkError;
  end;

  /// <summary>„Beenden“ mit Dialog.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerEndTests = class(TTrackerSyncBench)
  private
    FDialog: TScriptedEndDialog;
    /// <summary>Hält FDialog.</summary>
    FDialogRef: IAtlasWorkflowDialogs;
    /// <summary>Kommentar der beendeten Änderung; '-' = AEnded lief nicht.</summary>
    FEnded: string;
    /// <summary>ATL-7 auf feature/7 beenden.</summary>
    procedure Finish;
    /// <summary>Dialoge anmelden, dazu die Versionsverwaltung AVcs mit einem Commit bzw. keine.</summary>
    procedure UseWindows(AWithVcs: Boolean);
    /// <summary>Plan mit Zeit, Feld, Kommentar und Zustand.</summary>
    class function FullPlan: TAtlasTrackerEndPlan; static;
  public
    /// <summary>Nachführung anlegen, Dialog anmelden.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Dialog abmelden, Nachführung anhalten.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der offene Dialog bekommt Benutzer, Zustände, Felder und Arbeitstypen vom Tracker.</summary>
    [Test]
    procedure DialogGetsTheValues;
    /// <summary>Zeiterfassung im Projekt aus: Der Dialog sperrt „Zeit“.</summary>
    [Test]
    procedure DialogLocksTimeWhenOff;
    /// <summary>Kommentar, Zeit und Hinweise der Anfrage kommen aus den Anschlüssen und den Commits.</summary>
    [Test]
    procedure RequestCarriesCommitsTimeAndNotes;
    /// <summary>„Senden“ schreibt alle Schritte, meldet sie und die gebuchte Zeit.</summary>
    [Test]
    procedure SendWritesEveryStep;
    /// <summary>Ohne Token, mit Ausnahme oder angehalten bleibt der Lauf mit Grund stehen.</summary>
    [Test]
    procedure SendFailsWithReason;
    /// <summary>Abgebrochen nach einem Teil: Die Meldung sagt, was schon im Tracker steht.</summary>
    [Test]
    procedure CancelTellsWhatIsWritten;
    /// <summary>Projektstatus und Pull Request stehen in eigenen Zeilen.</summary>
    [Test]
    procedure ProjectAndPullRequestLines;
    /// <summary>Neu gelesene Rechte sperren den offenen Dialog; ein geschlossener bekommt nichts mehr.</summary>
    [Test]
    procedure RightsLockTheOpenDialog;
    /// <summary>issues.syncState aus: kein Dialog.</summary>
    [Test]
    procedure SwitchedOffShowsNoDialog;
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Tracker.Issues.Internals.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek,
  Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow,
  Atlas.IDE.Tracker.Issues.ScriptedTracker.TestSupport,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.Wait,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  /// <summary>Kommentar im Plan der Tests.</summary>
  cComment = 'Fertig gestellt';

{ TScriptedEndDialog }

/// <summary>Rückruf für „Senden“: Fortschritt und Abschluss in AOutcome von ADialog.</summary>
function SendDone(ADialog: TScriptedEndDialog; const AAnswered: TProc): TAtlasTrackerEndDone;
begin
  Result :=
    procedure(const AProgress: TAtlasTrackerEndProgress)
    begin
      ADialog.Shown.Progress := AProgress;
      ADialog.Shown.Finished := AProgress.Finished(ADialog.Plan);
      AAnswered();
    end;
end;

function TScriptedEndDialog.EndIssue(const ARequest: TAtlasTrackerEndRequest;
  const AOnSend: TAtlasTrackerEndSendEvent; const APrepare: TAtlasEndPrepared;
  out AOutcome: TAtlasTrackerEndOutcome): Boolean;
var
  mSent: Boolean;
begin
  FRequest := ARequest;
  FLocks := ARequest.Locks;
  APrepare(Self);
  if AwaitsValues then
  begin
    Assert.IsTrue(TTestWait.Synchronized(
      function: Boolean
      begin
        Result := FLoaded;
      end), 'Werte vom Tracker');
  end;
  if Assigned(WhileOpen) then
  begin
    WhileOpen();
  end;
  if Sends then
  begin
    mSent := False;
    Shown.Plan := Plan;
    AOnSend(Plan, TAtlasTrackerEndProgress.Empty, SendDone(Self,
      procedure
      begin
        mSent := True;
      end));
    Assert.IsTrue(TTestWait.Synchronized(
      function: Boolean
      begin
        Result := mSent;
      end), 'Ergebnis von „Senden“');
  end;
  AOutcome := Shown;
  Result := Shown.Finished;
end;

function TScriptedEndDialog.AskState(const AKey: string; const ACaptions: TArray<string>;
  const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice; out AEntry: Integer;
  out AComment: string): Boolean;
begin
  AEntry := -1;
  AComment := '';
  Result := False;
end;

function TScriptedEndDialog.AskComment(const ACaption: string; const AAudience: IAtlasAudienceChoice;
  var AComment: string): Boolean;
begin
  Result := False;
end;

function TScriptedEndDialog.FieldNames: TArray<string>;
begin
  Result := TArray<string>.Create('Version');
end;

function TScriptedEndDialog.ShowsTime: Boolean;
begin
  Result := True;
end;

procedure TScriptedEndDialog.SetUsers(const AUsers: TArray<string>);
begin
  FLog := FLog + 'Benutzer ' + string.Join(',', AUsers) + '|';
end;

procedure TScriptedEndDialog.SetStates(const AStates: TArray<string>);
begin
  FLog := FLog + 'Zustände ' + string.Join(',', AStates) + '|';
end;

procedure TScriptedEndDialog.SetRules(const ARules: TAtlasTrackerStateRules);
begin
  FLog := FLog + 'Regeln ' + ARules.Current + '|';
end;

procedure TScriptedEndDialog.SetFieldValues(const AName: string; const AValues: TArray<string>);
begin
  FLog := FLog + AName + ' ' + string.Join(',', AValues) + '|';
end;

procedure TScriptedEndDialog.SetKnownFields(const ANames: TArray<string>);
begin
  // Kommt nach den Feldzeilen; die Zeit folgt noch im selben Aufruf.
  FLog := FLog + 'Felder ' + string.Join(',', ANames) + '|';
  FLoaded := True;
end;

procedure TScriptedEndDialog.SetWorkTypes(const ATypes: TArray<string>);
begin
  FLog := FLog + 'Arbeitstypen ' + string.Join(',', ATypes) + '|';
end;

procedure TScriptedEndDialog.SetTimeOff;
begin
  FLog := FLog + 'Zeit aus|';
end;

procedure TScriptedEndDialog.BindComment(const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice);
begin
  if AAudience <> nil then
  begin
    FLog := FLog + 'Auswahl|';
  end;
end;

procedure TScriptedEndDialog.SetLocks(const ALocks: TAtlasTrackerWriteLocks);
begin
  FLocks := ALocks;
end;

{ TAtlasTrackerStartTests }

procedure TAtlasTrackerStartTests.Setup;
begin
  Open;
end;

procedure TAtlasTrackerStartTests.TearDown;
begin
  Close;
end;

procedure TAtlasTrackerStartTests.Start(AMessages: Integer);
var
  mIssue: TAtlasTrackerIssue;
begin
  mIssue := Issue(cKey, 7, 'Parser');
  FSaid := '';
  FSync.Started(FProvider, YouTrackTarget, mIssue, 'feature/7', TAtlasTrackerSprintRef.None,
    procedure
    begin
      Inc(FAnswers);
    end);
  Assert.IsTrue(TTestWait.Synchronized(
    function: Boolean
    begin
      // Split liefert für einen leeren Text je nach Compiler keinen oder einen Eintrag.
      Result := (AMessages = 0) or (Length(FSaid.Split(['|'])) > AMessages);
    end), 'Meldung');
end;

procedure TAtlasTrackerStartTests.AssignsWithoutState;
begin
  TAtlasSettings.Use(TTestSettings.Fixed(Values('')));
  Start(1);
  Await(1);
  Assert.AreEqual('ATL-7|', FTracker.TakeLog);
  Assert.AreEqual('Atlas: ATL-7 im Tracker nachgeführt (mir zugewiesen).|', FSaid);
end;

procedure TAtlasTrackerStartTests.SetsTheStateWithoutRules;
begin
  Start(1);
  Await(1);
  Assert.AreEqual('ATL-7 In Progress|', FTracker.TakeLog);
  Assert.AreEqual('Atlas: ATL-7 im Tracker nachgeführt (Zustand „In Progress“, mir zugewiesen).|', FSaid);
end;

procedure TAtlasTrackerStartTests.TakesTheTransition;
begin
  FTracker.Rules := NamedRules('stop');
  FTracker.Rules.Transitions := [TAtlasTrackerTransition.Create('begin', cInProgress)];
  FTracker.StateAfter := cInProgress;
  Start(1);
  Await(1);
  Assert.AreEqual('ATL-7 begin|', FTracker.TakeLog);
  Assert.AreEqual('Atlas: ATL-7 im Tracker nachgeführt (Übergang „In Progress“ → In Progress, mir zugewiesen).|',
    FSaid);
end;

procedure TAtlasTrackerStartTests.NamesTheAllowedTransitions;
begin
  FTracker.Rules := NamedRules('stop');
  Start(2);
  Assert.AreEqual('Atlas: ATL-7 im Tracker nachgeführt (mir zugewiesen).|' +
    'Atlas: ATL-7 bleibt „In Bearbeitung“: Ab hier erlaubt sind „Zur Prüfung geben“, „Zurückstellen“, „Abbrechen“.|',
    FSaid);
end;

procedure TAtlasTrackerStartTests.TellsWhenNoTransitionIsLeft;
begin
  FTracker.Rules := NamedRules('stop');
  FTracker.Rules.Transitions := nil;
  Start(2);
  Assert.IsTrue(FSaid.EndsWith('Atlas: ATL-7 bleibt „In Bearbeitung“: Ab hier ist kein Übergang erlaubt.|'), FSaid);
end;

procedure TAtlasTrackerStartTests.FailureNamesTheReason;
const
  cFailed = 'Atlas: ATL-7 im Tracker nicht nachgeführt, der Branch bleibt. ';
begin
  FTracker.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, '');
  Start(1);
  Assert.AreEqual(cFailed + 'Keine Schreibrechte für ATL-7 (403).|', FSaid, 'mit Regeln');
  TAtlasSettings.Use(TTestSettings.Fixed(Values('')));
  Start(1);
  Assert.AreEqual(cFailed + 'Keine Schreibrechte für ATL-7 (403).|', FSaid, 'ohne Regeln');
  TAtlasSettings.Use(TTestSettings.Fixed(Values(cInProgress)));
  FTracker.Crashes := True;
  Start(1);
  Assert.AreEqual(cFailed + 'Tracker nicht erreichbar.|', FSaid, 'Ausnahme');
  FTransport := nil;
  Start(1);
  Assert.AreEqual(cFailed + 'Kein Tracker oder kein Token für dieses Projekt.|', FSaid, 'ohne Token');
  Assert.AreEqual(0, FAnswers, 'nichts geschrieben');
end;

procedure TAtlasTrackerStartTests.LockedPartStaysOut;
var
  mValues: TAtlasPluginSettings;
begin
  FSync.WriteRights.Rights := TDeniedRights.Create([TAtlasTrackerRight.UpdateIssue]);
  Start(1);
  Assert.AreEqual('Atlas: ATL-7 im Tracker nicht nachgeführt, der Branch bleibt. UpdateIssue@ATL.|', FSaid);
  Assert.AreEqual('', FTracker.TakeLog, 'nichts geschrieben');
  mValues := Values(cInProgress);
  PutSetting(mValues, 'IssuesStartComment', 'Beginne {key}');
  TAtlasSettings.Use(TTestSettings.Fixed(mValues));
  Start(2);
  Assert.IsTrue(FSaid.StartsWith('Atlas: ATL-7 im Tracker nur teilweise nachgeführt. UpdateIssue@ATL.|'), FSaid);
  Assert.IsTrue(FTracker.TakeLog.StartsWith('ATL-7  Beginne'), 'der Kommentar geht hinaus');
end;

procedure TAtlasTrackerStartTests.NothingToWrite;
var
  mValues: TAtlasPluginSettings;
begin
  mValues := Values('');
  PutSetting(mValues, 'IssuesAssignOnStart', False);
  TAtlasSettings.Use(TTestSettings.Fixed(mValues));
  Start(0);
  mValues := Values(cInProgress);
  PutSetting(mValues, 'IssuesSyncState', False);
  TAtlasSettings.Use(TTestSettings.Fixed(mValues));
  Start(0);
  CheckSynchronize(20);
  Assert.AreEqual('', FTracker.TakeLog);
  Assert.AreEqual('', FSaid);
end;

{ TAtlasTrackerWritesTests }

procedure TAtlasTrackerWritesTests.Setup;
begin
  Open;
end;

procedure TAtlasTrackerWritesTests.TearDown;
begin
  Close;
end;

procedure TAtlasTrackerWritesTests.Comment(const AText: string);
var
  mExpected: Integer;
begin
  mExpected := FAnswers + 1;
  FSync.SendComment(FProvider, YouTrackTarget, cKey, TAtlasTrackerWrite.CommentOnly(AText), Done());
  Await(mExpected);
end;

procedure TAtlasTrackerWritesTests.Book;
var
  mExpected: Integer;
begin
  mExpected := FAnswers + 1;
  FSync.BookTime(FProvider, YouTrackTarget, cKey, TAtlasTrackerWorkItem.Create(25, 0, '', cComment), Done());
  Await(mExpected);
end;

procedure TAtlasTrackerWritesTests.CommentIsSent;
begin
  Comment(cComment);
  Assert.IsTrue(FResult.Succeeded);
  Assert.AreEqual('ATL-7  Fertig gestellt|', FTracker.TakeLog);
  Assert.AreEqual('Kommentar zu ATL-7 gesendet.|', FSaid);
  FSaid := '';
  FTracker.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Server, 500, '');
  Comment(cComment);
  Assert.AreEqual(500, FResult.Status);
  FTracker.TakeLog;
  Comment('  ');
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(FResult.Error), 'ohne Text');
  Assert.AreEqual('', FTracker.TakeLog);
  Assert.AreEqual('', FSaid, 'keine Meldung');
end;

procedure TAtlasTrackerWritesTests.CommentFailures;
begin
  FTracker.Crashes := True;
  Comment(cComment);
  Assert.AreEqual(Ord(TAtlasCiFetchError.Network), Ord(FResult.Error), 'Ausnahme');
  FTransport := nil;
  Comment(cComment);
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(FResult.Error), 'ohne Token');
  FSync.Stop;
  FSync.Apply(FProvider, YouTrackTarget, cKey, TAtlasTrackerWrite.CommentOnly(cComment), Done());
  Assert.AreEqual(3, FAnswers, 'sofort');
  Assert.AreEqual(Ord(TAtlasCiFetchError.UnknownProvider), Ord(FResult.Error), 'angehalten');
end;

procedure TAtlasTrackerWritesTests.ReadsStates;
var
  mStates, mCurrent: string;
begin
  FTracker.Rules := NamedRules('stop');
  FSync.ReadStates(FProvider, YouTrackTarget, cKey,
    procedure(const AStates: TArray<string>; const ARules: TAtlasTrackerStateRules)
    begin
      Inc(FAnswers);
      mStates := string.Join(',', AStates);
      mCurrent := ARules.Current;
    end);
  Await(1);
  Assert.AreEqual('Offen,Fertig', mStates);
  Assert.AreEqual('In Bearbeitung', mCurrent);
end;

procedure TAtlasTrackerWritesTests.StatesAreEmptyOnFailure;
var
  mCount: Integer;
  mDone: TAtlasIdeTrackerStatesDone;
begin
  mCount := -1;
  mDone :=
    procedure(const AStates: TArray<string>; const ARules: TAtlasTrackerStateRules)
    begin
      Inc(FAnswers);
      mCount := Length(AStates);
    end;
  FTracker.Crashes := True;
  FSync.ReadStates(FProvider, YouTrackTarget, cKey, mDone);
  Await(1);
  Assert.AreEqual(0, mCount, 'Ausnahme');
  FTracker.Crashes := False;
  FSync.Stop;
  mCount := -1;
  FSync.ReadStates(FProvider, YouTrackTarget, cKey, mDone);
  Await(2);
  Assert.AreEqual(0, mCount, 'angehalten');
end;

procedure TAtlasTrackerWritesTests.BooksTime;
begin
  Book;
  Assert.IsTrue(FResult.Succeeded);
  Assert.AreEqual('ATL-7 25 min Fertig gestellt|', FTracker.TakeLog);
  FTracker.Crashes := True;
  Book;
  Assert.AreEqual(Ord(TAtlasCiFetchError.Network), Ord(FResult.Error), 'Ausnahme');
  FTransport := nil;
  Book;
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(FResult.Error), 'ohne Token');
end;

procedure TAtlasTrackerWritesTests.GitHubHasNoTime;
var
  mError: TAtlasCiFetchError;
begin
  FProvider := ProviderNamed(TAtlasTrackerTarget.cGitHub);
  Book;
  Assert.AreEqual(Ord(TAtlasCiFetchError.UnknownProvider), Ord(FResult.Error), 'Buchen');
  mError := TAtlasCiFetchError.None;
  FSync.ReadTime(FProvider, GitHubTarget, 0, 6,
    procedure(const ARead: TAtlasTrackerTimeRead)
    begin
      mError := ARead.Error;
    end);
  Assert.AreEqual(Ord(TAtlasCiFetchError.UnknownProvider), Ord(mError), 'Woche');
  FSync.TimeSettings(FProvider, GitHubTarget, '#7',
    procedure(ASettings: TAtlasTrackerTimeSettings; AResult: TAtlasTrackerWriteResult)
    begin
      Inc(FAnswers);
    end);
  CheckSynchronize(20);
  Assert.AreEqual(1, FAnswers, 'keine Einstellungen');
end;

procedure TAtlasTrackerWritesTests.ReadsTimeSettings;
var
  mTypes: string;
  mDone: TProc<TAtlasTrackerTimeSettings, TAtlasTrackerWriteResult>;
begin
  mTypes := '';
  mDone :=
    procedure(ASettings: TAtlasTrackerTimeSettings; AResult: TAtlasTrackerWriteResult)
    begin
      Inc(FAnswers);
      FResult := AResult;
      mTypes := string.Join(',', ASettings.WorkTypes);
    end;
  FSync.TimeSettings(FProvider, YouTrackTarget, cKey, mDone);
  Await(1);
  Assert.IsTrue(FResult.Succeeded);
  Assert.AreEqual('Test', mTypes);
  FTracker.Crashes := True;
  FSync.TimeSettings(FProvider, YouTrackTarget, cKey, mDone);
  Await(2);
  Assert.AreEqual(Ord(TAtlasCiFetchError.Network), Ord(FResult.Error), 'Ausnahme');
  FTransport := nil;
  FSync.TimeSettings(FProvider, YouTrackTarget, cKey, mDone);
  Await(3);
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(FResult.Error), 'ohne Token');
end;

procedure TAtlasTrackerWritesTests.WeekFailsAsNetworkError;
var
  mSync: TAtlasIdeTrackerSync;
  mError: TAtlasCiFetchError;
begin
  mError := TAtlasCiFetchError.None;
  mSync := TAtlasIdeTrackerSync.Create(
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      raise ETrackerCrash.Create('Anmeldespeicher');
    end, nil, TTrackerTestEnvironment.Current);
  try
    mSync.ReadTime(FProvider, YouTrackTarget, 0, 6,
      procedure(const ARead: TAtlasTrackerTimeRead)
      begin
        Inc(FAnswers);
        mError := ARead.Error;
      end);
    Await(1);
  finally
    mSync.Free;
  end;
  Assert.AreEqual(Ord(TAtlasCiFetchError.Network), Ord(mError));
end;

{ TAtlasTrackerEndTests }

procedure TAtlasTrackerEndTests.Setup;
begin
  Open;
  FDialog := TScriptedEndDialog.Create;
  FDialogRef := FDialog;
  FEnded := '-';
  UseWindows(False);
end;

procedure TAtlasTrackerEndTests.TearDown;
begin
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  FDialog.WhileOpen := nil;
  FDialog := nil;
  FDialogRef := nil;
  FEnded := '';
  Close;
end;

procedure TAtlasTrackerEndTests.UseWindows(AWithVcs: Boolean);
var
  mWindows: TAtlasTrackerWindows;
begin
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Workflow := FDialogRef;
  if AWithVcs then
  begin
    mWindows.Services.Vcs :=
      function: IAtlasVcsService
      begin
        Result := TOneCommitService.Create;
      end;
  end;
  TTrackerTestEnvironment.Use(mWindows);
end;

procedure TAtlasTrackerEndTests.Finish;
begin
  FSync.EndIssue(FProvider, YouTrackTarget, TAtlasIdeTrackerEnd.Create(cKey, 'feature/7', '/projekt', 'main', ''),
    procedure(AChange: TAtlasTrackerWrite)
    begin
      FEnded := AChange.Comment;
    end);
end;

class function TAtlasTrackerEndTests.FullPlan: TAtlasTrackerEndPlan;
var
  mChange: TAtlasTrackerWrite;
begin
  mChange := TAtlasTrackerWrite.CommentOnly(cComment);
  mChange.State := 'Fertig';
  Result := TAtlasTrackerEndPlan.Create(mChange);
  Result.Time := TAtlasTrackerWorkItem.Create(85, 0, 'Test', '');
  Result.AddField('Version', '2.0');
end;

procedure TAtlasTrackerEndTests.DialogGetsTheValues;
begin
  FDialog.AwaitsValues := True;
  FTracker.Rules := NamedRules('stop');
  Finish;
  Assert.AreEqual('Benutzer anna,ben|Zustände Offen,Fertig|Regeln In Bearbeitung|Version 1.0,2.0|' +
    'Felder Version,Kunde|Arbeitstypen Test|', FDialog.LogText);
  Assert.AreEqual('-', FEnded, 'abgebrochen');
  Assert.AreEqual('', FSaid);
end;

procedure TAtlasTrackerEndTests.DialogLocksTimeWhenOff;
begin
  FDialog.AwaitsValues := True;
  FTracker.Time.Enabled := False;
  Finish;
  Assert.IsTrue(FDialog.LogText.EndsWith('Zeit aus|'), FDialog.LogText);
end;

procedure TAtlasTrackerEndTests.RequestCarriesCommitsTimeAndNotes;
var
  mTime: TAtlasIdeTrackerTimeHooks;
  mComments: TAtlasIdeTrackerComments;
  mHints: TAtlasIdeTrackerEndHints;
begin
  UseWindows(True);
  mTime := Default(TAtlasIdeTrackerTimeHooks);
  mTime.Text :=
    function(const AKey: string): string
    begin
      Result := '1 h 25 min';
    end;
  mTime.Seconds :=
    function(const AKey: string): Int64
    begin
      Result := 5100;
    end;
  FSync.Time := mTime;
  mHints.Notes :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string): TArray<string>
    begin
      Result := TArray<string>.Create('Punkt ohne Test in ' + AKey);
    end;
  mHints.Acceptance :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string): TAtlasTrackerEndNotice
    begin
      Result := Default(TAtlasTrackerEndNotice);
      Result.Text := 'Kriterien offen in ' + AKey;
    end;
  FSync.EndHints := mHints;
  mComments := Default(TAtlasIdeTrackerComments);
  mComments.Assist :=
    function(const ATarget: TAtlasTrackerTarget; const AKey, AField: string): IAtlasCommentAssist
    begin
      FSaid := FSaid + 'Editor ' + AKey + ' ' + AField + '|';
      Result := nil;
    end;
  mComments.Audience :=
    function(ATarget: TAtlasTrackerTarget; AKey: string): IAtlasAudienceChoice
    begin
      Result := TAtlasAudienceChoice.Create(FixedDefault(''), nil);
    end;
  FSync.Comments := mComments;
  Finish;
  Assert.AreEqual('0123456 ATL-7: Parser', FDialog.Request.Comment);
  Assert.AreEqual(Int64(5100), FDialog.Request.Time.Seconds);
  Assert.AreEqual('ATL-7: Parser', FDialog.Request.Time.Text);
  Assert.AreEqual('Punkt ohne Test in ATL-7', string.Join('|', FDialog.Request.Notes));
  Assert.AreEqual('Kriterien offen in ATL-7', FDialog.Request.Acceptance.Text);
  Assert.IsTrue(FDialog.LogText.StartsWith('Auswahl|'), FDialog.LogText);
  Assert.AreEqual('Editor ATL-7 end|', FSaid);
end;

procedure TAtlasTrackerEndTests.SendWritesEveryStep;
var
  mTime: TAtlasIdeTrackerTimeHooks;
  mBooked: string;
begin
  mBooked := '';
  mTime := Default(TAtlasIdeTrackerTimeHooks);
  mTime.Booked :=
    procedure(const AKey: string; ASeconds: Int64)
    begin
      mBooked := AKey + ' ' + IntToStr(ASeconds);
    end;
  FSync.Time := mTime;
  FDialog.AwaitsValues := True;
  FDialog.Plan := FullPlan;
  FDialog.Shown.TimeSeconds := 5100;
  FDialog.Sends := True;
  Finish;
  Assert.IsTrue(FTracker.TakeLog.EndsWith('ATL-7 85 min|ATL-7 Version=2.0|ATL-7  Fertig gestellt|ATL-7 Fertig|'));
  Assert.AreEqual('ATL-7 5100', mBooked);
  Assert.AreEqual(cComment, FEnded);
  Assert.AreEqual('Atlas: ATL-7 beendet (Zeit 1 h 25 min gebucht, Felder Version, Zustand „Fertig“, Kommentar).|',
    FSaid);
end;

procedure TAtlasTrackerEndTests.SendFailsWithReason;
begin
  FDialog.Plan := FullPlan;
  FDialog.Sends := True;
  FTracker.Crashes := True;
  Finish;
  Assert.AreEqual(Ord(TAtlasCiFetchError.Network), Ord(FDialog.Shown.Progress.Outcome.Error), 'Ausnahme');
  FTransport := nil;
  Finish;
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(FDialog.Shown.Progress.Outcome.Error), 'ohne Token');
  FDialog.WhileOpen :=
    procedure
    begin
      FSync.Stop;
    end;
  Finish;
  Assert.AreEqual(Ord(TAtlasCiFetchError.UnknownProvider), Ord(FDialog.Shown.Progress.Outcome.Error), 'angehalten');
  Assert.AreEqual('-', FEnded);
  Assert.AreEqual('', FSaid);
end;

procedure TAtlasTrackerEndTests.CancelTellsWhatIsWritten;
begin
  FDialog.Shown.Plan := FullPlan;
  FDialog.Shown.Progress := TAtlasTrackerEndProgress.Empty;
  FDialog.Shown.Progress.TimeBooked := True;
  Finish;
  Assert.AreEqual('Atlas: ATL-7 nur teilweise beendet (Zeit 1 h 25 min gebucht); der Rest ist nicht geschrieben.|',
    FSaid);
  Assert.AreEqual('-', FEnded);
end;

procedure TAtlasTrackerEndTests.ProjectAndPullRequestLines;
begin
  FDialog.Shown.Finished := True;
  FDialog.Shown.Progress := TAtlasTrackerEndProgress.Empty;
  FDialog.Shown.Progress.Project.Project := 'Roadmap';
  FDialog.Shown.Progress.Project.After := 'Done';
  FDialog.Shown.Progress.Pull := TAtlasTrackerPullResult.Make(TAtlasTrackerPullOutcome.Existing);
  FDialog.Shown.Progress.Pull.Number := 12;
  FDialog.Shown.Progress.Pull.Url := 'https://tracker.example/12';
  Finish;
  Assert.AreEqual('Atlas: ATL-7 beendet (Pull Request #12).|ATL-7: Status im Projekt „Roadmap“ auf Done gesetzt|' +
    'ATL-7: Branch gepusht; Pull Request #12 ist schon offen https://tracker.example/12|', FSaid);
  Assert.AreEqual('', FEnded, 'beendet ohne Kommentar');
end;

procedure TAtlasTrackerEndTests.RightsLockTheOpenDialog;
begin
  FDialog.WhileOpen :=
    procedure
    begin
      Assert.AreEqual('', FDialog.Locks.Comment, 'beim Öffnen frei');
      FSync.WriteRights.Rights := TDeniedRights.Create([TAtlasTrackerRight.Comment]);
      FSync.WriteRights.Update;
    end;
  Finish;
  Assert.AreEqual('Comment@ATL', FDialog.Locks.Comment);
  FSync.WriteRights.Rights := nil;
  FSync.WriteRights.Update;
  Assert.AreEqual('Comment@ATL', FDialog.Locks.Comment, 'nach dem Schließen unverändert');
end;

procedure TAtlasTrackerEndTests.SwitchedOffShowsNoDialog;
var
  mValues: TAtlasPluginSettings;
begin
  mValues := Values('');
  PutSetting(mValues, 'IssuesSyncState', False);
  TAtlasSettings.Use(TTestSettings.Fixed(mValues));
  Finish;
  Assert.AreEqual('', FDialog.Request.Key);
  Assert.AreEqual('-', FEnded);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerStartTests);
  TDUnitX.RegisterTestFixture(TAtlasTrackerWritesTests);
  TDUnitX.RegisterTestFixture(TAtlasTrackerEndTests);

end.
