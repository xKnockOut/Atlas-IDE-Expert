unit Atlas.IDE.Tracker.Issues.Internals.SyncPlan.Tests;

// Tests der Entscheidungen von „Tracker nachführen“ (#1266, #1967) ohne IDE und Server: „Beginnen“ unter einer
// Zustandsmaschine gegen einen Anbieter, der jeden Aufruf mitschreibt (Übergang, blockiert, ohne Regeln), Werte für
// den Beenden-Dialog und für „Prüfen“, die Zeile nach „Beginnen“, was der Beenden-Dialog je Anbieter zeigt, die
// Einstellungen und die anonyme Protokollzeile; Sperren ohne Recht (#2437).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerSyncPlanTests = class
  public
    [Test]
    procedure RunStartFiresTransitionAndReadsState;
    [Test]
    procedure RunStartBlockedKeepsState;
    [Test]
    procedure RunStartWithoutRulesWritesValue;
    [Test]
    procedure EndValuesReadFieldsAndTime;
    [Test]
    procedure EndValuesWithoutFieldsOrTime;
    [Test]
    procedure ReviewValuesWithoutUsers;
    /// <summary>Steht der Zustand im GitHub-Projekt, stehen dessen Optionen zur Wahl, geschrieben wird dort; ohne
    /// lesbares Projekt und sonst die Labels (#4334).</summary>
    [Test]
    procedure StatesComeFromWhereTheyAreWritten;
    /// <summary>Scheitert das Lesen des Projekts nur gerade, gibt es keine Zustände statt der Labels; ohne Recht am
    /// Projekt sind es die Labels (#4334).</summary>
    [Test]
    procedure PassingProjectErrorOffersNoLabels;
    [Test]
    procedure StartNoteFailedSyncedAndBlocked;
    [Test]
    procedure ProviderDecidesEndDialog;
    [Test]
    procedure StartWritesOnlyWithWork;
    /// <summary>Das Recht „Issue bearbeiten“ braucht „Beginnen“ nur für Zustand oder Zuweisung am Issue (#2437).
    /// </summary>
    [Test]
    procedure UpdatesOnStartNeedsStateOrAssignee;
    /// <summary>„Prüfen“ ändert den Zustand: am Issue, nur bei GitHub mit Zustand im Projekt nicht.</summary>
    [Test]
    procedure UpdatesOnReviewUnlessStateIsInProject;
    /// <summary>Jeder Abschnitt fragt sein Recht; ohne Dienst und mit allen Rechten ist alles frei (#2437).</summary>
    [Test]
    procedure WriteLocksFollowRights;
    /// <summary>Ein Zustand im GitHub-Projekt bleibt frei, Abschluss und Zuweisung nicht (#2437).</summary>
    [Test]
    procedure WriteLocksLeaveProjectStateFree;
    /// <summary>Am eigenen Issue ohne Triage übergeht GitHub Zuständige und Labels still: gesperrt sind Zuweisung und
    /// Zustand als Label, Schließen bleibt frei.</summary>
    [Test]
    procedure GitHubNeedsRoleForAssignAndLabel;
    /// <summary>Ohne Zeiterfassung ginge die Zeit als Kommentar hinaus (#2437).</summary>
    [Test]
    procedure WriteLocksAskCommentForTimeAsComment;
    /// <summary>Der offene Dialog folgt den Rechten in beide Richtungen; nach dem Schließen kommt nichts mehr
    /// (#2437).</summary>
    [Test]
    procedure OpenDialogFollowsRights;
    /// <summary>Der offene Dialog behält Anbieter und Einstellungen: Zustand im GitHub-Projekt bleibt frei, Zeit als
    /// Kommentar gesperrt.</summary>
    [Test]
    procedure OpenDialogKeepsOptions;
    [Test]
    procedure OptionsFollowSettings;
    [Test]
    procedure LogLineIsAnonymous;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.SyncPlan,
  Atlas.IDE.Tracker.Issues.Internals.Workflow,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

type
  /// <summary>Anbieter, der jeden Zugriff als Zeile mitschreibt. Regeln: aktueller Zustand Open, Übergang „Start“
  /// nach In Progress; nach einem Übergang steht das Issue auf In Progress. RulesFail: Regeln nicht lesbar.</summary>
  TFakeIssueAccess = class(TInterfacedObject, IAtlasTrackerWriter, IAtlasTrackerStateRules, IAtlasTrackerFields,
    IAtlasTrackerTimeWriter)
  private
    FMoved: Boolean;
  public
    Calls: TArray<string>;
    RulesFail: Boolean;
    /// <summary>Das GitHub-Projekt hat keine Optionen (fehlt oder ist nicht lesbar).</summary>
    NoProject: Boolean;
    /// <summary>Warum sich die Optionen des Projekts nicht lesen lassen; None = lesbar.</summary>
    ProjectError: TAtlasCiFetchError;
    function Apply(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      const AChange: TAtlasTrackerWrite; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
    function Values(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
      AKind: TAtlasTrackerValueKind; const AField: string; ATimeoutMs: Integer;
      out AValues: TArray<string>): TAtlasTrackerWriteResult;
    function StateRules(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey,
      AField: string; ATimeoutMs: Integer; out ARules: TAtlasTrackerStateRules): TAtlasTrackerWriteResult;
    function FieldValues(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey,
      AField: string; ATimeoutMs: Integer; out AValues: TArray<string>): TAtlasTrackerWriteResult;
    function SetField(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey, AField,
      AValue: string; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
    function TimeSettings(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      ATimeoutMs: Integer; out ASettings: TAtlasTrackerTimeSettings): TAtlasTrackerWriteResult;
    function BookTime(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      const AItem: TAtlasTrackerWorkItem; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
    function IsTrackingOff(const AResult: TAtlasTrackerWriteResult): Boolean;
  end;

{ TFakeIssueAccess }

function TFakeIssueAccess.Apply(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey: string; const AChange: TAtlasTrackerWrite; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
begin
  Calls := Calls + ['apply ' + AKey + ' state=' + AChange.State + ' transition=' + AChange.Transition.Id];
  FMoved := AChange.Transition.Id <> '';
  Result := TAtlasTrackerWriteResult.Ok;
end;

function TFakeIssueAccess.Values(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  AKind: TAtlasTrackerValueKind; const AField: string; ATimeoutMs: Integer;
  out AValues: TArray<string>): TAtlasTrackerWriteResult;
begin
  Calls := Calls + ['values ' + IntToStr(Ord(AKind)) + ' ' + AField];
  AValues := TArray<string>.Create('v' + IntToStr(Ord(AKind)));
  if NoProject and (AKind = TAtlasTrackerValueKind.ProjectStates) then
  begin
    AValues := nil;
  end;
  Result := TAtlasTrackerWriteResult.Ok;
  if (ProjectError <> TAtlasCiFetchError.None) and (AKind = TAtlasTrackerValueKind.ProjectStates) then
  begin
    AValues := nil;
    Result := TAtlasTrackerWriteResult.Failed(ProjectError, 0, '');
  end;
end;

function TFakeIssueAccess.StateRules(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey, AField: string; ATimeoutMs: Integer; out ARules: TAtlasTrackerStateRules): TAtlasTrackerWriteResult;
begin
  Calls := Calls + ['rules ' + AKey + ' ' + AField];
  ARules := Default(TAtlasTrackerStateRules);
  if RulesFail then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, ''));
  end;
  ARules.StateMachine := True;
  ARules.FieldId := '82-11';
  ARules.Current := 'Open';
  if FMoved then
  begin
    ARules.Current := 'In Progress';
  end;
  ARules.Transitions := TArray<TAtlasTrackerTransition>.Create(TAtlasTrackerTransition.Create('start', 'In Progress'));
  Result := TAtlasTrackerWriteResult.Ok;
end;

function TFakeIssueAccess.FieldValues(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey, AField: string; ATimeoutMs: Integer; out AValues: TArray<string>): TAtlasTrackerWriteResult;
begin
  Calls := Calls + ['fields ' + AField];
  AValues := TArray<string>.Create(AField + '1', AField + '2');
  Result := TAtlasTrackerWriteResult.Ok;
end;

function TFakeIssueAccess.SetField(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey, AField, AValue: string; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
begin
  Calls := Calls + ['set ' + AField];
  Result := TAtlasTrackerWriteResult.Ok;
end;

function TFakeIssueAccess.TimeSettings(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey: string; ATimeoutMs: Integer; out ASettings: TAtlasTrackerTimeSettings): TAtlasTrackerWriteResult;
begin
  Calls := Calls + ['time'];
  ASettings.Enabled := True;
  ASettings.WorkTypes := TArray<string>.Create('Development');
  Result := TAtlasTrackerWriteResult.Ok;
end;

function TFakeIssueAccess.BookTime(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey: string; const AItem: TAtlasTrackerWorkItem; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
begin
  Calls := Calls + ['book'];
  Result := TAtlasTrackerWriteResult.Ok;
end;

function TFakeIssueAccess.IsTrackingOff(const AResult: TAtlasTrackerWriteResult): Boolean;
begin
  Result := False;
end;

/// <summary>Zugriff auf ATL-7 mit allen Verträgen von AAccess, Zustandsfeld State.</summary>
function CallOf(AAccess: TFakeIssueAccess): TAtlasTrackerIssueCall;
begin
  Result := Default(TAtlasTrackerIssueCall);
  Result.Writer := AAccess;
  Result.Rules := AAccess;
  Result.Fields := AAccess;
  Result.Time := AAccess;
  Result.Key := 'ATL-7';
  Result.Field := 'State';
end;

function StateChange(const AState: string): TAtlasTrackerWrite;
begin
  Result := TAtlasTrackerWrite.Empty;
  Result.State := AState;
end;

{ TAtlasTrackerSyncPlanTests }

procedure TAtlasTrackerSyncPlanTests.RunStartFiresTransitionAndReadsState;
var
  mAccess: TFakeIssueAccess;
  mKeep: IAtlasTrackerWriter;
  mStarted: TAtlasTrackerStarted;
begin
  mAccess := TFakeIssueAccess.Create;
  mKeep := mAccess;
  mStarted := TAtlasTrackerStarted.Create(StateChange('In Progress'));
  TAtlasTrackerSyncPlan.RunStart(CallOf(mAccess), mStarted);
  Assert.IsTrue(mStarted.Outcome.Succeeded);
  Assert.IsFalse(mStarted.Blocked);
  Assert.AreEqual('start', mStarted.Change.Transition.Id);
  Assert.AreEqual('82-11', mStarted.Change.FieldId);
  Assert.AreEqual('In Progress', mStarted.NewState, 'Zustand nach dem Übergang einmal gelesen');
  Assert.AreEqual('rules ATL-7 State|apply ATL-7 state= transition=start|rules ATL-7 State',
    string.Join('|', mAccess.Calls));
end;

procedure TAtlasTrackerSyncPlanTests.RunStartBlockedKeepsState;
var
  mAccess: TFakeIssueAccess;
  mKeep: IAtlasTrackerWriter;
  mStarted: TAtlasTrackerStarted;
  mNote: TAtlasTrackerStartNote;
begin
  mAccess := TFakeIssueAccess.Create;
  mKeep := mAccess;
  mStarted := TAtlasTrackerStarted.Create(StateChange('Fixed'));
  mStarted.Change.Comment := 'Begonnen';
  TAtlasTrackerSyncPlan.RunStart(CallOf(mAccess), mStarted);
  Assert.IsTrue(mStarted.Blocked);
  Assert.AreEqual('', mStarted.Change.State, 'Zustand entfällt, Kommentar bleibt');
  Assert.AreEqual('', mStarted.NewState, 'ohne Übergang nichts nachgelesen');
  Assert.AreEqual(Integer(2), Integer(Length(mAccess.Calls)));
  mNote := TAtlasTrackerSyncPlan.StartNote(mStarted);
  Assert.IsFalse(mNote.Failed);
  Assert.IsTrue(mNote.Synced, 'Kommentar geschrieben');
  Assert.AreEqual(Integer(Ord(TAtlasTrackerStartBlock.Transitions)), Integer(Ord(mNote.Block)));
  Assert.AreEqual('Open', mNote.Current);
  Assert.AreEqual('In Progress', string.Join(',', mNote.Transitions));
end;

procedure TAtlasTrackerSyncPlanTests.RunStartWithoutRulesWritesValue;
var
  mAccess: TFakeIssueAccess;
  mKeep: IAtlasTrackerWriter;
  mStarted: TAtlasTrackerStarted;
begin
  mAccess := TFakeIssueAccess.Create;
  mKeep := mAccess;
  mAccess.RulesFail := True;
  mStarted := TAtlasTrackerStarted.Create(StateChange('In Progress'));
  TAtlasTrackerSyncPlan.RunStart(CallOf(mAccess), mStarted);
  Assert.IsTrue(mStarted.Outcome.Succeeded);
  Assert.IsFalse(mStarted.Blocked);
  Assert.AreEqual('In Progress', mStarted.Change.State, 'Befehl mit dem Wert wie bisher');
  Assert.AreEqual('rules ATL-7 State|apply ATL-7 state=In Progress transition=', string.Join('|', mAccess.Calls));
end;

procedure TAtlasTrackerSyncPlanTests.EndValuesReadFieldsAndTime;
var
  mAccess: TFakeIssueAccess;
  mKeep: IAtlasTrackerWriter;
  mValues: TAtlasTrackerEndValues;
begin
  mAccess := TFakeIssueAccess.Create;
  mKeep := mAccess;
  mValues := Default(TAtlasTrackerEndValues);
  mValues.FieldNames := TArray<string>.Create('Priority', 'Fix version');
  mValues.WithTime := True;
  TAtlasTrackerSyncPlan.ReadEndValues(CallOf(mAccess), mValues);
  Assert.AreEqual('v' + IntToStr(Ord(TAtlasTrackerValueKind.Users)), string.Join(',', mValues.Users));
  Assert.AreEqual('v' + IntToStr(Ord(TAtlasTrackerValueKind.States)), string.Join(',', mValues.States));
  Assert.AreEqual('Open', mValues.Rules.Current);
  Assert.AreEqual(Integer(2), Integer(Length(mValues.FieldValues)));
  Assert.AreEqual('Fix version1,Fix version2', string.Join(',', mValues.FieldValues[1]));
  Assert.AreEqual('1,2', string.Join(',', mValues.KnownFields), 'Felder des Projekts mit leerem Namen');
  Assert.IsTrue(mValues.TimeRead);
  Assert.AreEqual('Development', string.Join(',', mValues.Time.WorkTypes));
end;

procedure TAtlasTrackerSyncPlanTests.EndValuesWithoutFieldsOrTime;
var
  mAccess: TFakeIssueAccess;
  mKeep: IAtlasTrackerWriter;
  mCall: TAtlasTrackerIssueCall;
  mValues: TAtlasTrackerEndValues;
begin
  mAccess := TFakeIssueAccess.Create;
  mKeep := mAccess;
  mCall := CallOf(mAccess);
  mCall.Rules := nil;
  mCall.Fields := nil;
  mValues := Default(TAtlasTrackerEndValues);
  mValues.FieldNames := TArray<string>.Create('Priority');
  TAtlasTrackerSyncPlan.ReadEndValues(mCall, mValues);
  Assert.AreEqual(Integer(0), Integer(Length(mValues.FieldValues)));
  Assert.IsFalse(mValues.TimeRead, 'Zeit nicht gefragt');
  Assert.IsFalse(mValues.Rules.StateMachine, 'ohne Regeln bleibt die Liste der Zustände');
  Assert.AreEqual(Integer(2), Integer(Length(mAccess.Calls)), 'nur Benutzer und Zustände');
end;

procedure TAtlasTrackerSyncPlanTests.ReviewValuesWithoutUsers;
var
  mAccess: TFakeIssueAccess;
  mKeep: IAtlasTrackerWriter;
  mValues: TAtlasTrackerEndValues;
begin
  mAccess := TFakeIssueAccess.Create;
  mKeep := mAccess;
  mValues := TAtlasTrackerSyncPlan.ReadReviewValues(CallOf(mAccess));
  Assert.AreEqual(Integer(0), Integer(Length(mValues.Users)));
  Assert.AreEqual(Integer(1), Integer(Length(mValues.States)));
  Assert.AreEqual('Open', mValues.Rules.Current);
  Assert.AreEqual('values ' + IntToStr(Ord(TAtlasTrackerValueKind.States)) + ' State|rules ATL-7 State',
    string.Join('|', mAccess.Calls));
end;

procedure TAtlasTrackerSyncPlanTests.StatesComeFromWhereTheyAreWritten;
var
  mAccess: TFakeIssueAccess;
  mCall: TAtlasTrackerIssueCall;
  mOptions: TAtlasTrackerSyncOptions;
  mStates: TArray<string>;
  mAsLabel: Boolean;
begin
  mAccess := TFakeIssueAccess.Create;
  mCall := Default(TAtlasTrackerIssueCall);
  mCall.Writer := mAccess;
  mCall.Target := GitHubTarget;
  mOptions := TAtlasTrackerSyncOptions.Create(True, 'State', '').WithGitHub(
    TAtlasTrackerSyncOptions.cStateTargetProject, ' beispiel/3 ', False);
  Assert.IsTrue(TAtlasTrackerSyncPlan.ReadStates(mCall, mOptions, mStates, mAsLabel));
  Assert.AreEqual('v5', string.Join(' ', mStates), 'Optionen des Projekts');
  Assert.IsFalse(mAsLabel);
  Assert.AreEqual('values 5 beispiel/3', string.Join('|', mAccess.Calls));
  mAccess.NoProject := True;
  Assert.IsTrue(TAtlasTrackerSyncPlan.ReadStates(mCall, mOptions, mStates, mAsLabel));
  Assert.AreEqual('v0', string.Join(' ', mStates), 'ohne Projekt die Labels');
  Assert.IsTrue(mAsLabel);
  mAccess.Calls := nil;
  mCall.Target := YouTrackTarget;
  mCall.Field := 'State';
  Assert.IsTrue(TAtlasTrackerSyncPlan.ReadStates(mCall, mOptions, mStates, mAsLabel));
  Assert.IsFalse(mAsLabel);
  Assert.AreEqual('values 0 State', string.Join('|', mAccess.Calls), 'YouTrack kennt kein Projekt');
end;

procedure TAtlasTrackerSyncPlanTests.PassingProjectErrorOffersNoLabels;
var
  mAccess: TFakeIssueAccess;
  mCall: TAtlasTrackerIssueCall;
  mOptions: TAtlasTrackerSyncOptions;
  mStates: TArray<string>;
  mAsLabel: Boolean;
  mError: TAtlasCiFetchError;
begin
  mAccess := TFakeIssueAccess.Create;
  mCall := Default(TAtlasTrackerIssueCall);
  mCall.Writer := mAccess;
  mCall.Target := GitHubTarget;
  mOptions := TAtlasTrackerSyncOptions.Create(True, 'State', '').WithGitHub(
    TAtlasTrackerSyncOptions.cStateTargetProject, 'beispiel/3', False);
  for mError in [TAtlasCiFetchError.Network, TAtlasCiFetchError.Timeout, TAtlasCiFetchError.Server,
    TAtlasCiFetchError.Cancelled, TAtlasCiFetchError.RateLimited] do
  begin
    mAccess.ProjectError := mError;
    Assert.IsFalse(TAtlasTrackerSyncPlan.ReadStates(mCall, mOptions, mStates, mAsLabel), IntToStr(Ord(mError)));
    Assert.IsFalse(mAsLabel);
    Assert.AreEqual(Integer(0), Integer(Length(mStates)));
  end;
  mAccess.ProjectError := TAtlasCiFetchError.Unauthorized;
  Assert.IsTrue(TAtlasTrackerSyncPlan.ReadStates(mCall, mOptions, mStates, mAsLabel));
  Assert.IsTrue(mAsLabel);
end;

procedure TAtlasTrackerSyncPlanTests.StartNoteFailedSyncedAndBlocked;
var
  mStarted: TAtlasTrackerStarted;
  mNote: TAtlasTrackerStartNote;
begin
  mStarted := TAtlasTrackerStarted.Create(StateChange('Fixed'));
  mNote := TAtlasTrackerSyncPlan.StartNote(mStarted);
  Assert.IsTrue(mNote.Failed, 'vor dem Lauf gilt Network');
  Assert.IsFalse(mNote.Synced);
  mStarted.Outcome := TAtlasTrackerWriteResult.Ok;
  mNote := TAtlasTrackerSyncPlan.StartNote(mStarted);
  Assert.IsTrue(mNote.Synced);
  Assert.AreEqual(Integer(Ord(TAtlasTrackerStartBlock.None)), Integer(Ord(mNote.Block)));
  mStarted.Change := TAtlasTrackerWrite.Empty;
  mStarted.Blocked := True;
  mStarted.Rules.Current := 'Verified';
  mNote := TAtlasTrackerSyncPlan.StartNote(mStarted);
  Assert.IsFalse(mNote.Synced, 'nichts geschrieben');
  Assert.AreEqual(Integer(Ord(TAtlasTrackerStartBlock.NoTransitions)), Integer(Ord(mNote.Block)));
  Assert.AreEqual('Verified', mNote.Current);
end;

procedure TAtlasTrackerSyncPlanTests.ProviderDecidesEndDialog;
var
  mGitHub, mYouTrack: IAtlasTrackerProvider;
  mOptions: TAtlasTrackerSyncOptions;
begin
  mGitHub := TAtlasGitHubTracker.Create;
  mYouTrack := TAtlasYouTrackTracker.Create;
  mOptions := TAtlasTrackerSyncOptions.Create(True, 'State', 'Assignee').WithEndSteps(['Priority'], True);
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasTrackerSyncPlan.EndOptions(mOptions, mGitHub).EndFields)));
  Assert.AreEqual('Priority', string.Join(',', TAtlasTrackerSyncPlan.EndOptions(mOptions, mYouTrack).EndFields));
  Assert.IsFalse(TAtlasTrackerSyncPlan.AsksEndTime(mOptions, mGitHub), 'GitHub bucht keine Zeit');
  Assert.IsTrue(TAtlasTrackerSyncPlan.AsksEndTime(mOptions, mYouTrack));
  Assert.IsFalse(TAtlasTrackerSyncPlan.AsksEndTime(mOptions.WithEndSteps(nil, False), mYouTrack));
  Assert.IsFalse(TAtlasTrackerSyncPlan.AsksEndTime(mOptions, nil));
  Assert.IsFalse(TAtlasTrackerSyncPlan.ShowsEndTime(59));
  Assert.IsTrue(TAtlasTrackerSyncPlan.ShowsEndTime(60));
  Assert.IsTrue(TAtlasTrackerSyncPlan.StartsWithRules(StateChange('In Progress'), mYouTrack));
  Assert.IsFalse(TAtlasTrackerSyncPlan.StartsWithRules(StateChange(''), mYouTrack), 'kein Zustand zu setzen');
  Assert.IsFalse(TAtlasTrackerSyncPlan.StartsWithRules(StateChange('In Progress'), mGitHub));
  Assert.IsNotNull(TAtlasTrackerSyncPlan.IssueCall(mYouTrack, Default(TAtlasTrackerTarget), 'ATL-7', 'State').Time);
  Assert.IsNull(TAtlasTrackerSyncPlan.IssueCall(mGitHub, Default(TAtlasTrackerTarget), '#7', 'State').Fields);
  Assert.IsNull(TAtlasTrackerSyncPlan.WriterOf(nil));
end;

procedure TAtlasTrackerSyncPlanTests.StartWritesOnlyWithWork;
var
  mOptions: TAtlasTrackerSyncOptions;
begin
  mOptions := TAtlasTrackerSyncOptions.Create(True, 'State', 'Assignee');
  Assert.IsFalse(TAtlasTrackerSyncPlan.WritesOnStart(mOptions, TAtlasTrackerSprintRef.None));
  Assert.IsTrue(TAtlasTrackerSyncPlan.WritesOnStart(mOptions, TAtlasTrackerSprintRef.Create('Board', 'Sprint 4', 0)),
    'Sprint allein reicht');
  Assert.IsTrue(TAtlasTrackerSyncPlan.WritesOnStart(mOptions.WithStart('In Progress', False, ''),
    TAtlasTrackerSprintRef.None));
end;

procedure TAtlasTrackerSyncPlanTests.UpdatesOnReviewUnlessStateIsInProject;
var
  mYouTrack, mGitHub: TAtlasTrackerTarget;
  mOptions: TAtlasTrackerSyncOptions;
begin
  mYouTrack := TAtlasTrackerTarget.Create('youtrack', 'https://yt.local', 'ATL', '');
  mGitHub := TAtlasTrackerTarget.Create('github', 'https://github.com', 'beispiel/atlas', '');
  mOptions := TAtlasTrackerSyncOptions.Create(True, 'State', 'Assignee');
  Assert.IsFalse(TAtlasTrackerSyncPlan.UpdatesOnReview(mOptions.WithGitHub('project', '', False), mGitHub), 'Projekt');
  Assert.IsTrue(TAtlasTrackerSyncPlan.UpdatesOnReview(mOptions.WithGitHub('label', '', False), mGitHub), 'Label');
  Assert.IsTrue(TAtlasTrackerSyncPlan.UpdatesOnReview(mOptions.WithGitHub('project', '', False), mYouTrack));
end;

procedure TAtlasTrackerSyncPlanTests.UpdatesOnStartNeedsStateOrAssignee;
var
  mYouTrack, mGitHub: TAtlasTrackerTarget;
  mOptions: TAtlasTrackerSyncOptions;
begin
  mYouTrack := TAtlasTrackerTarget.Create('youtrack', 'https://yt.local', 'ATL', '');
  mGitHub := TAtlasTrackerTarget.Create('github', 'https://github.com', 'beispiel/atlas', '');
  mOptions := TAtlasTrackerSyncOptions.Create(True, 'State', 'Assignee');
  Assert.IsFalse(TAtlasTrackerSyncPlan.UpdatesOnStart(mOptions, mYouTrack));
  Assert.IsFalse(TAtlasTrackerSyncPlan.UpdatesOnStart(mOptions.WithStart('', False, 'Los'), mYouTrack), 'Kommentar');
  Assert.IsTrue(TAtlasTrackerSyncPlan.UpdatesOnStart(mOptions.WithStart('In Arbeit', False, ''), mYouTrack));
  Assert.IsTrue(TAtlasTrackerSyncPlan.UpdatesOnStart(mOptions.WithStart('', True, ''), mGitHub), 'Zuweisung');
  mOptions := mOptions.WithStart('In Arbeit', False, '');
  Assert.IsFalse(TAtlasTrackerSyncPlan.UpdatesOnStart(mOptions.WithGitHub('project', '', False), mGitHub), 'Projekt');
  Assert.IsTrue(TAtlasTrackerSyncPlan.UpdatesOnStart(mOptions.WithGitHub('label', '', False), mGitHub), 'Label');
  Assert.IsTrue(TAtlasTrackerSyncPlan.UpdatesOnStart(mOptions.WithGitHub('project', '', False), mYouTrack));
  mOptions := TAtlasTrackerSyncOptions.Create(False, 'State', 'Assignee').WithStart('In Arbeit', True, '');
  Assert.IsFalse(TAtlasTrackerSyncPlan.UpdatesOnStart(mOptions, mYouTrack), 'issues.syncState aus: nur lokal');
end;

/// <summary>Sperren für ATL-7 von anna in YouTrack ohne die Rechte ADenied.</summary>
function YouTrackLocks(ADenied: TAtlasTrackerRightSet): TAtlasTrackerWriteLocks;
var
  mRights: IAtlasTrackerRights;
  mProvider: IAtlasTrackerProvider;
begin
  mRights := TAskedRights.Create(ADenied);
  mProvider := TAtlasYouTrackTracker.Create;
  Result := TAtlasTrackerSyncPlan.WriteLocks(mRights, TAtlasTrackerRightAsk.ForIssue(TAtlasTrackerTarget.Create(
    'youtrack', 'https://yt.local', 'ATL', ''), 'ATL-7', 'anna'), TAtlasTrackerSyncOptions.Create(True, 'State',
    'Assignee').WithGitHub('project', '', False), mProvider);
end;

/// <summary>Sperren für #7 in GitHub ohne die Rechte ADenied; Zustand nach AStateTarget.</summary>
function GitHubLocks(ADenied: TAtlasTrackerRightSet; const AStateTarget: string): TAtlasTrackerWriteLocks;
var
  mRights: IAtlasTrackerRights;
  mProvider: IAtlasTrackerProvider;
begin
  mRights := TAskedRights.Create(ADenied);
  mProvider := TAtlasGitHubTracker.Create;
  Result := TAtlasTrackerSyncPlan.WriteLocks(mRights, TAtlasTrackerRightAsk.ForIssue(TAtlasTrackerTarget.Create(
    'github', 'https://github.com', 'beispiel/atlas', ''), '#7', ''), TAtlasTrackerSyncOptions.Create(True, 'State',
    'Assignee').WithGitHub(AStateTarget, '', False), mProvider);
end;

/// <summary>Gründe in ALocks: Zeit, Felder, Zustand, Abschluss, Zuweisung, Kommentar; frei ist „-“.</summary>
function LockLine(const ALocks: TAtlasTrackerWriteLocks): string;
var
  mReasons: TArray<string>;
  mIndex: Integer;
begin
  mReasons := TArray<string>.Create(ALocks.Time, ALocks.Fields, ALocks.State, ALocks.Close, ALocks.Assign,
    ALocks.Comment);
  for mIndex := 0 to High(mReasons) do
  begin
    if mReasons[mIndex] = '' then
    begin
      mReasons[mIndex] := '-';
    end;
  end;
  Result := string.Join('|', mReasons);
end;

procedure TAtlasTrackerSyncPlanTests.WriteLocksFollowRights;
var
  mProvider: IAtlasTrackerProvider;
begin
  Assert.AreEqual('-|-|-|-|-|-', LockLine(YouTrackLocks([])), 'alle Rechte');
  // Der Grund nennt Issue und Autor: „nur eigene Issues“ lässt sich sonst nicht beantworten.
  Assert.AreEqual('-|UpdateIssue ATL-7 anna|UpdateIssue ATL-7 anna|UpdateIssue ATL-7 anna|UpdateIssue ATL-7 anna|-',
    LockLine(YouTrackLocks([TAtlasTrackerRight.UpdateIssue])));
  Assert.AreEqual('-|-|-|-|-|Comment ATL-7 anna', LockLine(YouTrackLocks([TAtlasTrackerRight.Comment])));
  Assert.AreEqual('LogTime ATL-7 anna|-|-|-|-|-', LockLine(YouTrackLocks([TAtlasTrackerRight.LogTime])));
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.AreEqual('-|-|-|-|-|-', LockLine(TAtlasTrackerSyncPlan.WriteLocks(nil, Default(TAtlasTrackerRightAsk),
    TAtlasTrackerSyncOptions.Create(True, 'State', 'Assignee'), mProvider)), 'issues.rights aus');
end;

procedure TAtlasTrackerSyncPlanTests.WriteLocksLeaveProjectStateFree;
begin
  Assert.AreEqual('-|UpdateIssue #7|-|UpdateIssue #7|LinkIssue #7|-',
    LockLine(GitHubLocks([TAtlasTrackerRight.UpdateIssue, TAtlasTrackerRight.LinkIssue], 'project')));
  Assert.AreEqual('-|UpdateIssue #7|LinkIssue #7|UpdateIssue #7|LinkIssue #7|-',
    LockLine(GitHubLocks([TAtlasTrackerRight.UpdateIssue, TAtlasTrackerRight.LinkIssue], 'label')));
end;

procedure TAtlasTrackerSyncPlanTests.GitHubNeedsRoleForAssignAndLabel;
begin
  Assert.AreEqual('-|-|LinkIssue #7|-|LinkIssue #7|-', LockLine(GitHubLocks([TAtlasTrackerRight.LinkIssue], 'label')));
  Assert.AreEqual('-|-|-|-|LinkIssue #7|-', LockLine(GitHubLocks([TAtlasTrackerRight.LinkIssue], 'project')));
  Assert.AreEqual('-|-|-|-|-|-', LockLine(YouTrackLocks([TAtlasTrackerRight.LinkIssue])),
    'YouTrack kennt den Unterschied nicht');
end;

procedure TAtlasTrackerSyncPlanTests.WriteLocksAskCommentForTimeAsComment;
begin
  Assert.AreEqual('Comment #7|-|-|-|-|Comment #7', LockLine(GitHubLocks([TAtlasTrackerRight.Comment], 'label')));
  Assert.AreEqual('-|-|-|-|-|-', LockLine(GitHubLocks([TAtlasTrackerRight.LogTime], 'label')));
end;

procedure TAtlasTrackerSyncPlanTests.OpenDialogFollowsRights;
var
  mWriteRights: TAtlasTrackerWriteRights;
  mFake: TAskedRights;
  mRights: IAtlasTrackerRights;
  mAsk: TAtlasTrackerRightAsk;
  mOptions: TAtlasTrackerSyncOptions;
  mProvider: IAtlasTrackerProvider;
  mShown: string;
begin
  mShown := '';
  mFake := TAskedRights.Create([]);
  mRights := mFake;
  mProvider := TAtlasYouTrackTracker.Create;
  mOptions := TAtlasTrackerSyncOptions.Create(True, 'State', 'Assignee');
  mAsk := TAtlasTrackerRightAsk.ForIssue(TAtlasTrackerTarget.Create('youtrack', 'https://yt.local', 'ATL', ''),
    'ATL-7', 'anna');
  mWriteRights := TAtlasTrackerWriteRights.Create;
  try
    mFake.Denied := [TAtlasTrackerRight.Comment];
    Assert.AreEqual('-|-|-|-|-|-', LockLine(mWriteRights.Locks(mAsk, mOptions, mProvider)), 'ohne Dienst frei');
    mWriteRights.Update;
    mWriteRights.Rights := mRights;
    Assert.AreEqual('-|-|-|-|-|Comment ATL-7 anna', LockLine(mWriteRights.Locks(mAsk, mOptions, mProvider)));
    mWriteRights.Follow(mAsk, mOptions, mProvider,
      procedure(const ALocks: TAtlasTrackerWriteLocks)
      begin
        mShown := mShown + LockLine(ALocks) + #10;
      end);
    Assert.AreEqual('', mShown, 'die Sperren beim Öffnen stehen in der Anfrage');
    mWriteRights.Update;
    mFake.Denied := [];
    mWriteRights.Update;
    Assert.AreEqual('-|-|-|-|-|Comment ATL-7 anna'#10'-|-|-|-|-|-'#10, mShown, 'sperren und wieder freigeben');
    mWriteRights.Release;
    mWriteRights.Update;
    Assert.AreEqual('-|-|-|-|-|Comment ATL-7 anna'#10'-|-|-|-|-|-'#10, mShown, 'Dialog zu');
  finally
    mWriteRights.Free;
  end;
end;

procedure TAtlasTrackerSyncPlanTests.OpenDialogKeepsOptions;
var
  mWriteRights: TAtlasTrackerWriteRights;
  mRights: IAtlasTrackerRights;
  mProvider: IAtlasTrackerProvider;
  mShown: string;
begin
  mShown := '';
  mRights := TAskedRights.Create([TAtlasTrackerRight.UpdateIssue, TAtlasTrackerRight.LinkIssue,
    TAtlasTrackerRight.Comment]);
  mProvider := TAtlasGitHubTracker.Create;
  mWriteRights := TAtlasTrackerWriteRights.Create;
  try
    mWriteRights.Rights := mRights;
    mWriteRights.Follow(TAtlasTrackerRightAsk.ForIssue(TAtlasTrackerTarget.Create('github', 'https://github.com',
      'beispiel/atlas', ''), '#7', ''), TAtlasTrackerSyncOptions.Create(True, 'State', 'Assignee').WithGitHub(
      'project', '', False), mProvider,
      procedure(const ALocks: TAtlasTrackerWriteLocks)
      begin
        mShown := LockLine(ALocks);
      end);
    mWriteRights.Update;
    Assert.AreEqual('Comment #7|UpdateIssue #7|-|UpdateIssue #7|LinkIssue #7|Comment #7', mShown);
  finally
    mWriteRights.Free;
  end;
end;

procedure TAtlasTrackerSyncPlanTests.OptionsFollowSettings;
var
  mSettings: TAtlasPluginSettings;
  mOptions: TAtlasTrackerSyncOptions;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'IssuesSyncState', True);
  PutSetting(mSettings, 'IssuesStartState', 'In Progress');
  PutSetting(mSettings, 'IssuesEndFields', 'Priority');
  PutSetting(mSettings, 'IssuesEndTime', True);
  mOptions := TAtlasTrackerSyncPlan.Options(mSettings, False, Default(TAtlasTrackerTarget));
  Assert.IsTrue(mOptions.SyncState);
  Assert.AreEqual('In Progress', mOptions.StartState);
  Assert.AreEqual('Priority', string.Join(',', mOptions.EndFields));
  Assert.IsTrue(mOptions.EndTime);
  Assert.AreEqual(TAtlasTrackerWorkflow.EndCommentFor(TAtlasTrackerIssuesSettings.From(mSettings).IssuesEndComment,
    False), mOptions.EndComment);
  Assert.AreEqual(TAtlasTrackerWorkflow.EndCommentFor(TAtlasTrackerIssuesSettings.From(mSettings).IssuesEndComment,
    True),
    TAtlasTrackerSyncPlan.Options(mSettings, True, Default(TAtlasTrackerTarget)).EndComment);
end;

procedure TAtlasTrackerSyncPlanTests.LogLineIsAnonymous;
var
  mYouTrack: IAtlasTrackerProvider;
  mLine: string;
begin
  mYouTrack := TAtlasYouTrackTracker.Create;
  mLine := TAtlasTrackerSyncPlan.LogLine(mYouTrack, 'Beginnen', TAtlasTrackerWriteResult.Ok);
  Assert.AreEqual('Tracker nachführen: ' + mYouTrack.Name + ' Beginnen geschrieben', mLine);
  mLine := TAtlasTrackerSyncPlan.LogLine(nil, 'Kommentar',
    TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 401, 'geheim'));
  Assert.AreEqual('Tracker nachführen:  Kommentar nicht geschrieben (' +
    TAtlasCiBuild.ErrorKey(TAtlasCiFetchError.Unauthorized) + ', 401)', mLine);
end;

end.
