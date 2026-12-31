unit Atlas.IDE.Tracker.Issues.Internals.BoardPlan.Tests;

// Entscheidungen des Fensters „Atlas-Board“ (#1272, #1967) ohne Fenster: Anzeige nach dem Laden, Grund je
// Fehler, Karten aus anderen Repositories, Prüfung vor dem Ziehen, Übergänge in der Fehlermeldung und
// Aktualisieren, Wiederfinden nach der Rückfrage und Stand des Ladens, Sperren der Karten ohne Recht (#2437).

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Internals.BoardPlan,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Hosting.BoardLayout.TestSupport;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBoardPlanTests = class
  public
    [Test]
    procedure LoadViewFreshCachedNoticeSilent;
    [Test]
    procedure ReasonPerError;
    /// <summary>GitHub „owner/repo#12“: nur im Browser, kein Beginnen und kein Zuweisen.</summary>
    [Test]
    procedure ForeignCardsOnlyInBrowser;
    [Test]
    procedure BrowsePagePrefersProvider;
    [Test]
    procedure TargetChangedIgnoresCase;
    [Test]
    procedure MoveCheckLockedAndWorkflow;
    [Test]
    procedure TransitionsOnlyWhenRejectedUnderStateMachine;
    [Test]
    procedure RefreshesOnlyWhenIdle;
    /// <summary>Nach der Rückfrage zum Verschieben: Karte und Spalte über Kennung und Namen, auch wenn der Stand
    /// inzwischen neu geladen ist und die Karte woanders steht.</summary>
    [Test]
    procedure RelocateByKeyAndColumnName;
    /// <summary>Ziel wechselt während des Ladens auf eins ohne Tracker: Das neue Laden beginnt ohne Ladezustand,
    /// die Antwort des alten zählt nicht und setzt ihn auch nicht.</summary>
    [Test]
    procedure LoadRunEndsWhenNextSkips;
    [Test]
    procedure LoadRunCountsOnlyLatestAnswer;
  end;

  /// <summary>Sperren der Karten ohne Recht im Tracker (#2437).</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBoardLockTests = class
  strict private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: TAtlasLanguage;
    /// <summary>Feste Rechte.</summary>
    FRights: TFixedRights;
    /// <summary>Rechte, Verbindung und Sperre von „Beginnen“ des Boards; hält FRights.</summary>
    FSource: TAtlasBoardLockSource;
    /// <summary>So oft wurde nach der Sperre von „Beginnen“ gefragt.</summary>
    FStartAsks: Integer;
    /// <summary>„Beginnen“ mit dem Grund AReason sperren.</summary>
    procedure LockStart(const AReason: string);
    /// <summary>„Prüfen …“ mit dem Grund AReason sperren.</summary>
    procedure LockReview(const AReason: string);
    /// <summary>Sperre der Karte AKey, angelegt von AAuthor.</summary>
    function LockOf(const AKey, AAuthor: string): TAtlasBoardCardLock;
  public
    /// <summary>Deutsch, in ATL fehlt „Issue bearbeiten“, „Beginnen“ ist frei.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurück, Rechte frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne „Issue bearbeiten“ ist die Karte mit Grund gesperrt, mit dem Recht wieder frei.</summary>
    [Test]
    procedure MissingRightLocksAndReleases;
    /// <summary>Ohne Dienst (nil) ist nichts gesperrt.</summary>
    [Test]
    procedure WithoutServiceNothingIsLocked;
    /// <summary>Nur eigene Issues: an fremden gesperrt, an eigenen und bei unbekanntem Verfasser frei.</summary>
    [Test]
    procedure OwnIssuesStayFree;
    /// <summary>GitHub weist auch das eigene Issue erst ab der Rolle Triage zu; ziehen (öffnen, schließen) geht ohne.
    /// </summary>
    [Test]
    procedure OwnGitHubIssueNeedsRoleToAssign;
    /// <summary>GitHub Projects v2 hat eigene Rechte: Karten mit Eintrag im Projekt lassen sich immer ziehen. Was das
    /// Issue selbst ändert, braucht das Recht im Repository.</summary>
    [Test]
    procedure ProjectItemsMoveFreely;
    /// <summary>Karten aus einem anderen Repository: Die Rechte des eigenen sagen dazu nichts.</summary>
    [Test]
    procedure ForeignCardsAreNeverLocked;
    /// <summary>„Beginnen“ ist nur gesperrt, wenn es den Tracker nachführt; sonst bleibt es lokal und frei.</summary>
    [Test]
    procedure StartFollowsItsOwnLock;
    /// <summary>„Prüfen …“ hat eine eigene Sperre: Steht der Zustand nur im Projekt, bleibt es frei.</summary>
    [Test]
    procedure ReviewFollowsItsOwnLock;
    /// <summary>Eine Sperre je Karte in ihrer Reihenfolge; nach „Beginnen“ wird je Grund nur einmal gefragt.</summary>
    [Test]
    procedure LocksPerCardAskStartOnce;
    /// <summary>Der Kommentar beim Verschieben braucht „Kommentieren“, auch wenn sich die Karte ziehen lässt; an Karten
    /// aus einem anderen Repository ist er frei.</summary>
    [Test]
    procedure CommentNeedsItsOwnRight;
    /// <summary>Ziehen ohne Recht: abgelehnt mit eigenem Grund, ohne Verbindung geht deren Grund vor.</summary>
    [Test]
    procedure MoveCheckWithoutRight;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

function PlanCard(const AKey, AState: string): TAtlasBoardCard;
begin
  Result := Default(TAtlasBoardCard);
  Result.Key := AKey;
  Result.State := AState;
end;

/// <summary>Drei Spalten, eine Karte in „Offen“ unter einer Zustandsmaschine mit dem Übergang „in-arbeit“.
/// </summary>
function PlanSnapshot: TAtlasBoardSnapshot;
begin
  Result := TAtlasBoardSnapshot.Empty;
  Result.Columns := [TAtlasBoardColumn.Create('Offen', TArray<string>.Create('Offen'), '', False),
    TAtlasBoardColumn.Create('In Arbeit', TArray<string>.Create('In Arbeit'), '', False),
    TAtlasBoardColumn.Create('Erledigt', TArray<string>.Create('Erledigt'), '', True)];
  Result.Cards := [PlanCard('ATL-1', 'Offen')];
  Result.Cards[0].Workflow.StateMachine := True;
  Result.Cards[0].Workflow.FieldId := '82-11';
  Result.Cards[0].Workflow.Transitions := [TAtlasTrackerTransition.Create('in-arbeit', '')];
end;

function ViewOf(ASucceeded, ADenied, ACache: Boolean; AError: TAtlasCiFetchError): Integer;
begin
  Result := Ord(TAtlasBoardPlan.LoadView(ASucceeded, ADenied, ACache, AError));
end;

{ TAtlasBoardPlanTests }

procedure TAtlasBoardPlanTests.LoadViewFreshCachedNoticeSilent;
begin
  Assert.AreEqual(Integer(Ord(TAtlasBoardLoadView.Fresh)), ViewOf(True, False, True, TAtlasCiFetchError.None));
  Assert.AreEqual(Integer(Ord(TAtlasBoardLoadView.FreshDenied)), ViewOf(True, True, False,
    TAtlasCiFetchError.None));
  Assert.AreEqual(Integer(Ord(TAtlasBoardLoadView.Cached)), ViewOf(False, False, True,
    TAtlasCiFetchError.Timeout));
  Assert.AreEqual(Integer(Ord(TAtlasBoardLoadView.Cached)), ViewOf(False, False, True,
    TAtlasCiFetchError.Cancelled), 'abgebrochen: letzter Stand bleibt');
  Assert.AreEqual(Integer(Ord(TAtlasBoardLoadView.Notice)), ViewOf(False, False, True,
    TAtlasCiFetchError.NotFound), 'kein Board: kein alter Stand');
  Assert.AreEqual(Integer(Ord(TAtlasBoardLoadView.Notice)), ViewOf(False, False, False,
    TAtlasCiFetchError.Network));
  Assert.AreEqual(Integer(Ord(TAtlasBoardLoadView.Silent)), ViewOf(False, False, False,
    TAtlasCiFetchError.Cancelled));
end;

procedure TAtlasBoardPlanTests.ReasonPerError;
begin
  Assert.AreEqual(Integer(Ord(TAtlasBoardReason.Token)),
    Integer(Ord(TAtlasBoardPlan.ReasonOf(TAtlasCiFetchError.Unauthorized))));
  Assert.AreEqual(Integer(Ord(TAtlasBoardReason.NoBoard)),
    Integer(Ord(TAtlasBoardPlan.ReasonOf(TAtlasCiFetchError.NotFound))));
  Assert.AreEqual(Integer(Ord(TAtlasBoardReason.Timeout)),
    Integer(Ord(TAtlasBoardPlan.ReasonOf(TAtlasCiFetchError.Timeout))));
  Assert.AreEqual(Integer(Ord(TAtlasBoardReason.NoTracker)),
    Integer(Ord(TAtlasBoardPlan.ReasonOf(TAtlasCiFetchError.NotConfigured))));
  Assert.AreEqual(Integer(Ord(TAtlasBoardReason.NoTracker)),
    Integer(Ord(TAtlasBoardPlan.ReasonOf(TAtlasCiFetchError.UnknownProvider))));
  Assert.AreEqual(Integer(Ord(TAtlasBoardReason.Invalid)),
    Integer(Ord(TAtlasBoardPlan.ReasonOf(TAtlasCiFetchError.Server))));
  Assert.AreEqual(Integer(Ord(TAtlasBoardReason.Network)),
    Integer(Ord(TAtlasBoardPlan.ReasonOf(TAtlasCiFetchError.Network))));
end;

procedure TAtlasBoardPlanTests.ForeignCardsOnlyInBrowser;
begin
  Assert.IsTrue(TAtlasBoardPlan.Foreign('owner/repo#12'));
  Assert.IsFalse(TAtlasBoardPlan.Foreign('#12'));
  Assert.IsTrue(TAtlasBoardPlan.Actionable('ATL-1'));
  Assert.IsFalse(TAtlasBoardPlan.Actionable('owner/repo#12'));
  Assert.IsFalse(TAtlasBoardPlan.Actionable(''));
  Assert.AreEqual(Integer(Ord(TAtlasBoardCardOpen.Preview)), Integer(Ord(TAtlasBoardPlan.CardOpen('ATL-1', True))));
  Assert.AreEqual(Integer(Ord(TAtlasBoardCardOpen.Browse)), Integer(Ord(TAtlasBoardPlan.CardOpen('ATL-1', False))),
    'ohne Vorschau');
  Assert.AreEqual(Integer(Ord(TAtlasBoardCardOpen.Browse)),
    Integer(Ord(TAtlasBoardPlan.CardOpen('owner/repo#12', True))));
  Assert.AreEqual(Integer(Ord(TAtlasBoardCardOpen.None)), Integer(Ord(TAtlasBoardPlan.CardOpen('', True))));
end;

procedure TAtlasBoardPlanTests.BrowsePagePrefersProvider;
begin
  Assert.AreEqual('https://tracker.example/issue/ATL-1', TAtlasBoardPlan.BrowsePage('ATL-1',
    'https://antwort.example/1', 'https://tracker.example/issue/ATL-1'));
  Assert.AreEqual('https://antwort.example/1', TAtlasBoardPlan.BrowsePage('ATL-1', 'https://antwort.example/1', ''));
  Assert.AreEqual('https://github.com/owner/repo/issues/12', TAtlasBoardPlan.BrowsePage('owner/repo#12',
    'https://github.com/owner/repo/issues/12', 'https://github.com/mein/repo/issues/12'), 'fremdes Repository');
end;

procedure TAtlasBoardPlanTests.TargetChangedIgnoresCase;
var
  mOld, mNew: TAtlasTrackerTarget;
begin
  mOld := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, '', 'owner/repo', '');
  mNew := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, '', 'Owner/Repo', '');
  Assert.IsFalse(TAtlasBoardPlan.TargetChanged(mOld, mNew));
  mNew := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, '', 'owner/anders', '');
  Assert.IsTrue(TAtlasBoardPlan.TargetChanged(mOld, mNew));
  Assert.IsTrue(TAtlasBoardPlan.TargetChanged(Default(TAtlasTrackerTarget), mNew), 'erster Tracker');
end;

procedure TAtlasBoardPlanTests.MoveCheckLockedAndWorkflow;
var
  mSnapshot: TAtlasBoardSnapshot;
begin
  mSnapshot := PlanSnapshot;
  Assert.AreEqual(Integer(Ord(TAtlasBoardMoveCheck.Locked)),
    Integer(Ord(TAtlasBoardPlan.MoveCheck(False, True, True, mSnapshot, 0, 1))), 'ohne Verbindung');
  Assert.AreEqual(Integer(Ord(TAtlasBoardMoveCheck.Locked)),
    Integer(Ord(TAtlasBoardPlan.MoveCheck(True, False, True, mSnapshot, 0, 1))), 'ohne Schreibweg');
  Assert.AreEqual(Integer(Ord(TAtlasBoardMoveCheck.Allowed)),
    Integer(Ord(TAtlasBoardPlan.MoveCheck(True, True, True, mSnapshot, 0, 1))));
  Assert.AreEqual(Integer(Ord(TAtlasBoardMoveCheck.NotAllowed)),
    Integer(Ord(TAtlasBoardPlan.MoveCheck(True, True, True, mSnapshot, 0, 2))), 'kein Übergang nach Erledigt');
  Assert.AreEqual(Integer(Ord(TAtlasBoardMoveCheck.Refused)),
    Integer(Ord(TAtlasBoardPlan.MoveCheck(True, True, True, mSnapshot, 0, 0))), 'gleiche Spalte, ohne Meldung');
  mSnapshot.Cards[0].Workflow.Transitions := nil;
  Assert.AreEqual(Integer(Ord(TAtlasBoardMoveCheck.NoTransition)),
    Integer(Ord(TAtlasBoardPlan.MoveCheck(True, True, True, mSnapshot, 0, 1))));
end;

procedure TAtlasBoardPlanTests.TransitionsOnlyWhenRejectedUnderStateMachine;
var
  mCard: TAtlasBoardCard;
  mRejected: TAtlasTrackerWriteResult;
begin
  mCard := PlanSnapshot.Cards[0];
  mRejected := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400, '');
  Assert.IsTrue(TAtlasBoardPlan.ShowsTransitions(mCard, mRejected));
  Assert.IsFalse(TAtlasBoardPlan.ShowsTransitions(mCard, TAtlasTrackerWriteResult.Failed(
    TAtlasCiFetchError.Network, 0, '')), 'Netzfehler');
  mCard.Workflow.Transitions := nil;
  Assert.IsFalse(TAtlasBoardPlan.ShowsTransitions(mCard, mRejected), 'keine Übergänge');
  mCard := PlanSnapshot.Cards[0];
  mCard.Workflow.StateMachine := False;
  Assert.IsFalse(TAtlasBoardPlan.ShowsTransitions(mCard, mRejected), 'ohne Zustandsmaschine');
end;

procedure TAtlasBoardPlanTests.RefreshesOnlyWhenIdle;
begin
  Assert.IsTrue(TAtlasBoardPlan.Refreshes(True, True, True, False, False));
  Assert.IsFalse(TAtlasBoardPlan.Refreshes(False, True, True, False, False), 'nicht gestartet');
  Assert.IsFalse(TAtlasBoardPlan.Refreshes(True, False, True, False, False), 'issues.board aus');
  Assert.IsFalse(TAtlasBoardPlan.Refreshes(True, True, False, False, False), 'Fenster zu');
  Assert.IsFalse(TAtlasBoardPlan.Refreshes(True, True, True, True, False), 'lädt schon');
  Assert.IsFalse(TAtlasBoardPlan.Refreshes(True, True, True, False, True), 'verschiebt');
end;

procedure TAtlasBoardPlanTests.RelocateByKeyAndColumnName;
var
  mSnapshot: TAtlasBoardSnapshot;
  mCard: Integer;
  mColumn: Integer;
begin
  mSnapshot := PlanSnapshot;
  Assert.IsTrue(TAtlasBoardPlan.Relocate(mSnapshot, 'ATL-1', 'In Arbeit', mCard, mColumn));
  Assert.AreEqual(0, mCard);
  Assert.AreEqual(1, mColumn);
  // Neu geladen: eine Karte davor, Spalten in anderer Reihenfolge.
  mSnapshot.Cards := TArray<TAtlasBoardCard>.Create(PlanCard('ATL-9', 'Offen')) + mSnapshot.Cards;
  mSnapshot.Columns := [mSnapshot.Columns[2], mSnapshot.Columns[0], mSnapshot.Columns[1]];
  Assert.IsTrue(TAtlasBoardPlan.Relocate(mSnapshot, 'atl-1', 'in arbeit', mCard, mColumn));
  Assert.AreEqual(1, mCard, 'Karte über die Kennung');
  Assert.AreEqual(2, mColumn, 'Spalte über den Namen');
  Assert.IsFalse(TAtlasBoardPlan.Relocate(mSnapshot, 'ATL-2', 'In Arbeit', mCard, mColumn), 'Karte weg');
  Assert.IsFalse(TAtlasBoardPlan.Relocate(mSnapshot, 'ATL-1', 'Prüfung', mCard, mColumn), 'Spalte weg');
end;

procedure TAtlasBoardPlanTests.LoadRunEndsWhenNextSkips;
var
  mRun: TAtlasBoardLoadRun;
  mOld: Integer;
begin
  mRun := Default(TAtlasBoardLoadRun);
  mOld := mRun.Next;
  mRun.Started;
  Assert.IsTrue(mRun.Loading);
  // Ziel ohne Tracker: neues Laden, aber keine Abfrage.
  mRun.Next;
  Assert.IsFalse(mRun.Loading, 'Ladezustand endet sichtbar');
  Assert.IsFalse(mRun.Answered(mOld), 'alte Antwort zählt nicht');
  Assert.IsFalse(mRun.Loading);
end;

procedure TAtlasBoardPlanTests.LoadRunCountsOnlyLatestAnswer;
var
  mRun: TAtlasBoardLoadRun;
  mFirst: Integer;
  mSecond: Integer;
begin
  mRun := Default(TAtlasBoardLoadRun);
  mFirst := mRun.Next;
  mRun.Started;
  mSecond := mRun.Next;
  mRun.Started;
  Assert.IsFalse(mRun.Answered(mFirst), 'veraltet');
  Assert.IsTrue(mRun.Loading, 'die neue läuft weiter');
  Assert.IsTrue(mRun.Answered(mSecond));
  Assert.IsFalse(mRun.Loading);
  Assert.AreEqual(mSecond, mRun.Generation);
end;

{ TAtlasBoardLockTests }

procedure TAtlasBoardLockTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FStartAsks := 0;
  FRights := TFixedRights.Create(ReadOnlyRights);
  FSource := Default(TAtlasBoardLockSource);
  FSource.Rights := FRights;
  FSource.Target := YouTrackTarget;
  LockStart('');
end;

procedure TAtlasBoardLockTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
  FRights := nil;
  FSource := Default(TAtlasBoardLockSource);
end;

procedure TAtlasBoardLockTests.LockStart(const AReason: string);
var
  mReason: string;
begin
  mReason := AReason;
  FSource.StartLock :=
    function(AIssue: TAtlasTrackerIssue): string
    begin
      Inc(FStartAsks);
      Result := mReason;
    end;
end;

procedure TAtlasBoardLockTests.LockReview(const AReason: string);
var
  mReason: string;
begin
  mReason := AReason;
  FSource.ReviewLock :=
    function(AIssue: TAtlasTrackerIssue): string
    begin
      Result := mReason;
    end;
end;

function TAtlasBoardLockTests.LockOf(const AKey, AAuthor: string): TAtlasBoardCardLock;
var
  mCard: TAtlasBoardCard;
begin
  mCard := PlanCard(AKey, 'Offen');
  mCard.Author := AAuthor;
  Result := TAtlasBoardPlan.CardLock(FSource, mCard);
end;

procedure TAtlasBoardLockTests.MissingRightLocksAndReleases;
begin
  Assert.AreEqual('Kein Recht „Issue bearbeiten“ in ATL', LockOf('ATL-1', '').Change);
  Assert.AreEqual('Kein Recht „Issue bearbeiten“ in ATL', LockOf('ATL-1', '').Move);
  Assert.AreEqual('', LockOf('WEB-1', '').Change, 'anderes Projekt: unbekannt');
  FRights.Rights := TAtlasTrackerRights.Unknown;
  Assert.AreEqual('', LockOf('ATL-1', '').Change, 'wieder frei');
  Assert.AreEqual('', LockOf('ATL-1', '').Move);
end;

procedure TAtlasBoardLockTests.WithoutServiceNothingIsLocked;
begin
  FSource.Rights := nil;
  FSource.StartLock := nil;
  Assert.AreEqual('', LockOf('ATL-1', '').Change);
  Assert.AreEqual('', LockOf('ATL-1', '').Start);
end;

procedure TAtlasBoardLockTests.OwnIssuesStayFree;
begin
  FRights.Rights := OwnIssuesRights;
  Assert.AreNotEqual('', LockOf('ATL-1', 'anna').Change, 'fremdes Issue');
  Assert.AreEqual('', LockOf('ATL-1', 'marco').Change, 'eigenes Issue');
  Assert.AreEqual('', LockOf('ATL-1', '').Change, 'Verfasser unbekannt');
end;

procedure TAtlasBoardLockTests.OwnGitHubIssueNeedsRoleToAssign;
var
  mLock: TAtlasBoardCardLock;
begin
  LockStart('gesperrt');
  LockReview('nicht prüfen');
  FRights.Rights := OwnIssuesRights;
  FSource.Target := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, '', 'ATL', '');
  mLock := LockOf('#12', 'marco');
  Assert.AreNotEqual('', mLock.Change);
  Assert.AreEqual('gesperrt', mLock.Start);
  Assert.AreEqual('nicht prüfen', mLock.Review);
  Assert.AreEqual('', mLock.Move);
end;

procedure TAtlasBoardLockTests.ProjectItemsMoveFreely;
var
  mCard: TAtlasBoardCard;
  mLock: TAtlasBoardCardLock;
begin
  LockStart('gesperrt');
  mCard := PlanCard('ATL-1', 'Offen');
  mCard.ItemId := 'PVTI_1';
  mLock := TAtlasBoardPlan.CardLock(FSource, mCard);
  Assert.AreEqual('', mLock.Move);
  Assert.AreEqual('Kein Recht „Issue bearbeiten“ in ATL', mLock.Change);
  Assert.AreEqual('gesperrt', mLock.Start);
end;

procedure TAtlasBoardLockTests.ForeignCardsAreNeverLocked;
var
  mLock: TAtlasBoardCardLock;
begin
  LockStart('gesperrt');
  LockReview('gesperrt');
  FSource.Target := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, '', 'ATL', '');
  Assert.AreNotEqual('', LockOf('#12', '').Change, 'eigenes Repository');
  mLock := LockOf('owner/repo#12', '');
  Assert.AreEqual('', mLock.Move);
  Assert.AreEqual('', mLock.Change);
  Assert.AreEqual('', mLock.Start);
  Assert.AreEqual('', mLock.Review);
end;

procedure TAtlasBoardLockTests.StartFollowsItsOwnLock;
begin
  Assert.AreEqual('', LockOf('ATL-1', '').Start, 'lokal und frei');
  LockStart('gesperrt');
  Assert.AreEqual('gesperrt', LockOf('ATL-1', '').Start);
  FRights.Rights := TAtlasTrackerRights.Unknown;
  FStartAsks := 0;
  Assert.AreEqual('', LockOf('ATL-1', '').Start, 'mit Recht frei');
  Assert.AreEqual(0, FStartAsks, 'mit Recht nicht gefragt');
  FRights.Rights := ReadOnlyRights;
  FSource.StartLock := nil;
  Assert.AreEqual('', LockOf('ATL-1', '').Start, 'ohne Frage frei');
end;

procedure TAtlasBoardLockTests.ReviewFollowsItsOwnLock;
begin
  Assert.AreEqual('', LockOf('ATL-1', '').Review, 'ohne Frage frei');
  LockReview('');
  Assert.AreEqual('', LockOf('ATL-1', '').Review, 'Zustand im Projekt');
  LockReview('gesperrt');
  Assert.AreEqual('gesperrt', LockOf('ATL-1', '').Review);
  FRights.Rights := TAtlasTrackerRights.Unknown;
  Assert.AreEqual('', LockOf('ATL-1', '').Review, 'mit Recht frei');
end;

procedure TAtlasBoardLockTests.LocksPerCardAskStartOnce;
var
  mCards: TArray<TAtlasBoardCard>;
  mLocks: TArray<TAtlasBoardCardLock>;
begin
  LockStart('gesperrt');
  LockReview('nicht prüfen');
  mCards := TArray<TAtlasBoardCard>.Create(PlanCard('ATL-1', ''), PlanCard('WEB-2', ''), PlanCard('ATL-3', ''),
    PlanCard('ATL-4', ''));
  mCards[3].ItemId := 'PVTI_4';
  mLocks := TAtlasBoardPlan.CardLocks(FSource, mCards);
  Assert.AreEqual(4, Integer(Length(mLocks)));
  Assert.AreEqual('Kein Recht „Issue bearbeiten“ in ATL', mLocks[0].Change);
  Assert.AreEqual('gesperrt', mLocks[0].Start);
  Assert.AreEqual('', mLocks[1].Change);
  Assert.AreEqual('', mLocks[1].Start);
  Assert.AreEqual(mLocks[0].Change, mLocks[2].Change);
  Assert.AreEqual('gesperrt', mLocks[2].Start);
  Assert.AreEqual('nicht prüfen', mLocks[2].Review);
  Assert.AreEqual(mLocks[0].Change, mLocks[2].Move);
  Assert.AreEqual('', mLocks[3].Move, 'Karte aus dem Projekt');
  Assert.AreEqual(mLocks[0].Change, mLocks[3].Change);
  Assert.AreEqual('gesperrt', mLocks[3].Start);
  Assert.AreEqual(1, FStartAsks, 'gleicher Grund: einmal fragen');
  FRights.Rights := TAtlasTrackerRights.Unknown;
  Assert.AreEqual('', TAtlasBoardPlan.CardLocks(FSource, mCards)[0].Change, 'wieder frei');
end;

procedure TAtlasBoardLockTests.CommentNeedsItsOwnRight;
var
  mCard: TAtlasBoardCard;
  mRights: TAskedRights;
begin
  mRights := TAskedRights.Create([TAtlasTrackerRight.Comment]);
  FSource.Rights := mRights;
  mCard := PlanCard('ATL-1', 'Offen');
  mCard.Author := 'anna';
  Assert.AreEqual('', TAtlasBoardPlan.CardLock(FSource, mCard).Move);
  Assert.AreEqual('Comment ATL-1 anna', TAtlasBoardPlan.CommentLock(FSource, mCard));
  mRights.Denied := [];
  Assert.AreEqual('', TAtlasBoardPlan.CommentLock(FSource, mCard), 'wieder frei');
  mRights.Denied := [TAtlasTrackerRight.Comment];
  Assert.AreEqual('', TAtlasBoardPlan.CommentLock(FSource, PlanCard('andere/repo#1', 'Offen')), 'fremdes Repository');
end;

procedure TAtlasBoardLockTests.MoveCheckWithoutRight;
var
  mSnapshot: TAtlasBoardSnapshot;
begin
  mSnapshot := PlanSnapshot;
  Assert.AreEqual(Integer(Ord(TAtlasBoardMoveCheck.NoRight)),
    Integer(Ord(TAtlasBoardPlan.MoveCheck(True, True, False, mSnapshot, 0, 1))));
  Assert.AreEqual(Integer(Ord(TAtlasBoardMoveCheck.NoRight)),
    Integer(Ord(TAtlasBoardPlan.MoveCheck(True, True, False, mSnapshot, 0, 2))), 'vor dem Workflow');
  Assert.AreEqual(Integer(Ord(TAtlasBoardMoveCheck.Locked)),
    Integer(Ord(TAtlasBoardPlan.MoveCheck(False, True, False, mSnapshot, 0, 1))), 'ohne Verbindung');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBoardPlanTests);
  TDUnitX.RegisterTestFixture(TAtlasBoardLockTests);

end.
