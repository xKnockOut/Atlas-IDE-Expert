unit Atlas.IDE.Tracker.Issues.Internals.NotifyPlan.Tests;

// Entscheidungen der Meldungen zu meinen Issues (#1271, #1967) ohne IDE: Fälligkeit, Anmeldename, Fehlermeldung,
// Ein- und Ausschalten, Tracker und Sprungstelle einer Meldung, Punkte je Tracker, Meldungen im Verlauf (#3743).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasNotifyPlanTests = class
  public
    [Test]
    procedure DueFollowsTickOrDemand;
    [Test]
    procedure AsksLoginOnceWithProbe;
    /// <summary>#2645: „Mir zugewiesen“ braucht den Anmeldenamen auch ohne Meldungen.</summary>
    [Test]
    procedure AsksAndKeepsLogin;
    [Test]
    procedure ReportsFirstErrorNotCancel;
    /// <summary>Beim Einschalten gilt „jetzt“: Altes kommt nicht als neu, Punkte und Last-Modified verschwinden.
    /// </summary>
    [Test]
    procedure SwitchResetsConnections;
    [Test]
    procedure NoticeTargetUsesNoticeRepository;
    /// <summary>#2127: Wieder geöffnet springt zum Kommentar seit dem Beenden.</summary>
    [Test]
    procedure AnchorPrefersReopenComment;
    /// <summary>#3743: Geöffnet wird am ältesten ungesehenen Kommentar, aber nie nach dem der Meldung.</summary>
    [Test]
    procedure OpenAnchorIsTheEarlier;
    [Test]
    procedure UnseenPerRepository;
    /// <summary>#3743: Mit Verlauf kommt jede Meldung einzeln, sonst fasst die Sammelmeldung zusammen.</summary>
    [Test]
    procedure HistoryTakesEveryNotice;
    /// <summary>#3743: Eine gespeicherte Meldung öffnet über die Verbindung von heute, mit ihrem Repository.</summary>
    [Test]
    procedure StoredTargetUsesKnownConnection;
    /// <summary>#2461: Der allgemeine Stand und der der Erwähnungen steigen jeder für sich; wer keine eigene Abfrage
    /// hat, hat auch keinen eigenen Stand.</summary>
    [Test]
    procedure AcceptKeepsBothStands;
    /// <summary>#2461: Lehnt der Tracker die Erwähnungen dauerhaft ab (400, 403, 404), beginnen sie bei „jetzt“, sonst
    /// bleibt ihr Stand.</summary>
    [Test]
    procedure RejectedMentionsStartNow;
    /// <summary>#2461: Fragt der Umfang nur nach Erwähnungen, gilt alles andere als gesehen.</summary>
    [Test]
    procedure OnlyMentionsLeaveNothingBehind;
    /// <summary>#2461: Ein Kommentar, den erst die eine und später die andere Abfrage nennt, meldet sich einmal.
    /// </summary>
    [Test]
    procedure SameCommentIsToldOnce;
    /// <summary>#2461: Ohne Anmeldename kam die Erwähnung schon als Kommentar.</summary>
    [Test]
    procedure CommentWithoutLoginIsToldOnce;
    /// <summary>#2461: Nach einem anderen Zugang beginnt ein anderer Benutzer bei „jetzt“, ohne Punkte und Meldungen
    /// des alten; derselbe macht weiter, wo er aufhörte.</summary>
    [Test]
    procedure OtherAccessAsksForTheUser;
    /// <summary>#2461: Nennt „Meine Issues“ den neuen Benutzer zuerst, gilt dasselbe.</summary>
    [Test]
    procedure KeptLoginOfOtherUserStartsNow;
    /// <summary>#2461: Gemerkt wird nur, was noch einmal kommen kann, und davon höchstens 100.</summary>
    [Test]
    procedure ToldStaysSmall;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Notify,
  Atlas.IDE.Tracker.Issues.Internals.NotifyPlan,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

function Unseen(const AKey, AProject: string; AAnchor: TDateTime): TAtlasTrackerUnseen;
begin
  Result := Default(TAtlasTrackerUnseen);
  Result.Key := AKey;
  Result.Project := AProject;
  Result.Anchor := AAnchor;
end;

function Repository(const AProject: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, '', AProject, '');
end;

/// <summary>Zeitpunkt der Beispiele: AMinute Minuten nach dem 15.11.2026 10:00 UTC.</summary>
function At(AMinute: Integer): TDateTime;
begin
  Result := IncMinute(EncodeDateTime(2026, 11, 15, 10, 0, 0, 0), AMinute);
end;

/// <summary>Abfrage für marco im Umfang „zugewiesen und Erwähnungen“: gelesen bis ALatest, Erwähnungen bis AMentions.
/// </summary>
function Polled(ALatest, AMentions: TDateTime): TAtlasTrackerPoll;
begin
  Result := TAtlasTrackerPoll.Create(At(0), 'marco', [TAtlasTrackerNotifyPart.Assigned,
    TAtlasTrackerNotifyPart.Mentioned]);
  Result.Latest := ALatest;
  Result.MentionLatest := AMentions;
end;

/// <summary>Neuer Kommentar von anna in AKey um ATime, AMention: mit Erwähnung.</summary>
function Comment(const AKey: string; ATime: TDateTime; AMention: Boolean): TAtlasTrackerChange;
begin
  Result := TAtlasTrackerChange.Create(AKey, TAtlasTrackerChangeKind.Comment, 'anna', ATime);
  Result.Anchor := ATime;
  Result.Mention := AMention;
end;

{ TAtlasNotifyPlanTests }

procedure TAtlasNotifyPlanTests.DueFollowsTickOrDemand;
var
  mPlan, mDirect: TAtlasTrackerNotifySchedule;
begin
  mPlan := Default(TAtlasTrackerNotifySchedule);
  mPlan.Started(1000);
  mDirect := mPlan;
  Assert.AreEqual(Integer(Ord(mDirect.Due(400000, True, 5))),
    Integer(Ord(TAtlasNotifyPlan.IsDue(mPlan, False, True, 400000, 5))));
  Assert.AreEqual(Integer(Ord(mDirect.Due(400000, False, 5))),
    Integer(Ord(TAtlasNotifyPlan.IsDue(mPlan, False, False, 400000, 5))));
  Assert.AreEqual(Integer(Ord(mDirect.DueOnDemand(2000))), Integer(Ord(TAtlasNotifyPlan.IsDue(mPlan, True, True, 2000,
    5))));
  Assert.AreEqual(Integer(Ord(mDirect.DueOnDemand(400000))),
    Integer(Ord(TAtlasNotifyPlan.IsDue(mPlan, True, False, 400000, 5))));
  Assert.IsFalse(TAtlasNotifyPlan.IsDue(mPlan, True, True, 2000, 5), 'eben erst gefragt');
end;

procedure TAtlasNotifyPlanTests.AsksLoginOnceWithProbe;
begin
  Assert.IsTrue(TAtlasNotifyPlan.AsksLogin('', 'https://api.github.com/user'));
  Assert.IsFalse(TAtlasNotifyPlan.AsksLogin('marco', 'https://api.github.com/user'), 'schon bekannt');
  Assert.IsFalse(TAtlasNotifyPlan.AsksLogin('', ''), 'Anbieter ohne Adresse');
end;

procedure TAtlasNotifyPlanTests.AsksAndKeepsLogin;
const
  cProbe = 'https://api.github.com/user';
var
  mFake: TFakeTransport;
  mTransport: IAtlasCiTransport;
  mFile: TAtlasTrackerNotifyFile;
  mTarget: TAtlasTrackerTarget;
  mConnection: TAtlasTrackerNotifyConnection;
begin
  mFake := TFakeTransport.Create;
  mTransport := mFake;
  mFake.Answer(cProbe, 200, '{"login":"anna"}');
  Assert.AreEqual('anna', TAtlasNotifyPlan.AskLogin('', cProbe, mTransport));
  Assert.AreEqual('berta', TAtlasNotifyPlan.AskLogin('berta', cProbe, mTransport), 'schon bekannt');
  Assert.AreEqual('', TAtlasNotifyPlan.AskLogin('', '', mTransport), 'Anbieter ohne Adresse');
  mFile := TAtlasTrackerNotifyFile.Empty;
  mTarget := TAtlasTrackerTarget.Create('github', 'https://github.com', 'o/r', '');
  Assert.IsFalse(TAtlasNotifyPlan.KeepLogin(mFile, mTarget, '', 5), 'unbekannt');
  Assert.IsTrue(TAtlasNotifyPlan.KeepLogin(mFile, mTarget, 'anna', 5));
  Assert.IsFalse(TAtlasNotifyPlan.KeepLogin(mFile, mTarget, 'anna', 9), 'unverändert');
  Assert.IsTrue(mFile.Find(TAtlasTrackerNotify.ConnectionId(mTarget), mConnection));
  Assert.AreEqual('anna', mConnection.Me);
  Assert.AreEqual(Double(5), Double(mConnection.Since), 1E-9, 'eine neue Verbindung meldet nichts Altes');
  // Eine vorhandene Verbindung behält ihren Stand.
  mConnection.Me := '';
  mConnection.LastModified := 'gestern';
  mFile.Put(mConnection);
  Assert.IsTrue(TAtlasNotifyPlan.KeepLogin(mFile, mTarget, 'anna', 9));
  Assert.IsTrue(mFile.Find(TAtlasTrackerNotify.ConnectionId(mTarget), mConnection));
  Assert.AreEqual('gestern', mConnection.LastModified);
end;

procedure TAtlasNotifyPlanTests.ReportsFirstErrorNotCancel;
begin
  Assert.IsTrue(TAtlasNotifyPlan.ReportsError(True, TAtlasCiFetchError.Network));
  Assert.IsFalse(TAtlasNotifyPlan.ReportsError(False, TAtlasCiFetchError.Network), 'schon gemeldet');
  Assert.IsFalse(TAtlasNotifyPlan.ReportsError(True, TAtlasCiFetchError.Cancelled));
end;

procedure TAtlasNotifyPlanTests.SwitchResetsConnections;
var
  mFile: TAtlasTrackerNotifyFile;
  mNow: TDateTime;
begin
  mNow := EncodeDateTime(2026, 11, 15, 10, 0, 0, 0);
  mFile := TAtlasTrackerNotifyFile.Empty;
  mFile.Put(TAtlasTrackerNotifyConnection.Create('github|https://github.com', IncDay(mNow, -3)));
  mFile.Connections[0].LastModified := 'Sat, 14 Nov 2026 10:00:00 GMT';
  mFile.Connections[0].Unseen := [Unseen('#12', 'owner/repo', 0)];
  mFile.Connections[0].MentionsSince := IncDay(mNow, -3);
  SetLength(mFile.Connections[0].Told, 1);
  Assert.IsFalse(TAtlasNotifyPlan.Switch(mFile, mFile.Enabled, mNow), 'unverändert');
  Assert.AreEqual(Double(IncDay(mNow, -3)), Double(mFile.Connections[0].MentionsSince), 1E-9);
  Assert.AreEqual(1, Integer(Length(mFile.Connections[0].Unseen)));
  Assert.IsTrue(TAtlasNotifyPlan.Switch(mFile, True, mNow));
  Assert.IsTrue(mFile.Enabled);
  Assert.AreEqual(Double(mNow), Double(mFile.Connections[0].Since), 1E-9);
  Assert.AreEqual('', mFile.Connections[0].LastModified);
  Assert.AreEqual(0, Integer(Length(mFile.Connections[0].Unseen)));
  Assert.AreEqual(0.0, Double(mFile.Connections[0].MentionsSince), 1E-9, 'Erwähnungen aus der Pause sind nicht neu');
  Assert.AreEqual(0, Integer(Length(mFile.Connections[0].Told)));
  Assert.IsTrue(TAtlasNotifyPlan.Switch(mFile, False, mNow));
  Assert.IsFalse(mFile.Enabled);
end;

procedure TAtlasNotifyPlanTests.NoticeTargetUsesNoticeRepository;
var
  mNotice: TAtlasTrackerNotice;
begin
  mNotice := Default(TAtlasTrackerNotice);
  mNotice.Key := '#12';
  Assert.AreEqual('owner/repo', TAtlasNotifyPlan.NoticeTarget(Repository('owner/repo'), mNotice).Project);
  mNotice.Project := 'owner/anders';
  Assert.AreEqual('owner/anders', TAtlasNotifyPlan.NoticeTarget(Repository('owner/repo'), mNotice).Project);
end;

procedure TAtlasNotifyPlanTests.AnchorPrefersReopenComment;
var
  mNotice: TAtlasTrackerNotice;
  mReopen: TAtlasTrackerReopen;
  mFirst, mComment: TDateTime;
begin
  mFirst := EncodeDateTime(2026, 11, 15, 9, 0, 0, 0);
  mComment := EncodeDateTime(2026, 11, 15, 9, 30, 0, 0);
  mNotice := Default(TAtlasTrackerNotice);
  mNotice.Anchor := mFirst;
  mReopen := Default(TAtlasTrackerReopen);
  Assert.AreEqual(Double(mFirst), Double(TAtlasNotifyPlan.NoticeAnchor(mNotice, True, mReopen)), 1E-9,
    'ohne Kommentar');
  mReopen.CommentAt := mComment;
  Assert.AreEqual(Double(mComment), Double(TAtlasNotifyPlan.NoticeAnchor(mNotice, True, mReopen)), 1E-9);
  Assert.AreEqual(Double(mFirst), Double(TAtlasNotifyPlan.NoticeAnchor(mNotice, False, mReopen)), 1E-9,
    'nicht wieder geöffnet');
end;

procedure TAtlasNotifyPlanTests.OpenAnchorIsTheEarlier;
const
  cEarly: TDateTime = 46000.25;
  cLate: TDateTime = 46002.5;
begin
  Assert.AreEqual(Double(cEarly), Double(TAtlasNotifyPlan.OpenAnchor(cLate, cEarly)), 'ungesehen vor der Meldung');
  Assert.AreEqual(Double(cEarly), Double(TAtlasNotifyPlan.OpenAnchor(cEarly, cLate)), 'erst nach der Meldung gekommen');
  Assert.AreEqual(Double(cEarly), Double(TAtlasNotifyPlan.OpenAnchor(cEarly, 0)), 'nichts ungesehen');
  Assert.AreEqual(Double(cLate), Double(TAtlasNotifyPlan.OpenAnchor(0, cLate)), 'Meldung ohne Kommentar');
  Assert.AreEqual(Double(0), Double(TAtlasNotifyPlan.OpenAnchor(0, 0)));
end;

procedure TAtlasNotifyPlanTests.UnseenPerRepository;
var
  mConnection: TAtlasTrackerNotifyConnection;
  mAnchor: TDateTime;
begin
  mAnchor := EncodeDateTime(2026, 11, 15, 9, 0, 0, 0);
  mConnection := TAtlasTrackerNotifyConnection.Create('github|https://github.com', mAnchor);
  mConnection.Unseen := [Unseen('#12', 'owner/repo', mAnchor), Unseen('#13', 'owner/anders', 0),
    Unseen('#14', 'Owner/Repo', 0)];
  Assert.AreEqual('#12,#14', string.Join(',', TAtlasNotifyPlan.UnseenKeys(mConnection, Repository('owner/repo'))));
  Assert.AreEqual(Double(mAnchor), Double(TAtlasNotifyPlan.UnseenAnchor(mConnection, Repository('owner/repo'), '#12')),
    1E-9);
  Assert.AreEqual(Double(0), Double(TAtlasNotifyPlan.UnseenAnchor(mConnection, Repository('owner/repo'), '#13')),
    1E-9, 'anderes Repository');
end;

procedure TAtlasNotifyPlanTests.HistoryTakesEveryNotice;
begin
  Assert.AreEqual(TAtlasTrackerNotify.cMaxNotices, TAtlasNotifyPlan.NoticeLimit(False));
  Assert.IsTrue(TAtlasNotifyPlan.NoticeLimit(True) < 0);
end;

procedure TAtlasNotifyPlanTests.StoredTargetUsesKnownConnection;
var
  mYouTrack, mFound: TAtlasTrackerTarget;
begin
  mYouTrack := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://firma.example/youtrack', 'ATL', '');
  mYouTrack.Language := 'de';
  mFound := TAtlasNotifyPlan.KnownTarget([Repository('firma/a'), mYouTrack],
    TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://firma.example', '', ''));
  Assert.AreEqual('https://firma.example/youtrack', mFound.Url);
  Assert.AreEqual('ATL', mFound.Project, 'ohne eigenes Projekt das der Verbindung');
  Assert.AreEqual('de', mFound.Language);
  mFound := TAtlasNotifyPlan.KnownTarget([mYouTrack, Repository('firma/a')], Repository('firma/b'));
  Assert.AreEqual(TAtlasTrackerTarget.cGitHub, mFound.Provider);
  Assert.AreEqual('firma/b', mFound.Project);
  mFound := TAtlasNotifyPlan.KnownTarget([Repository('firma/a')],
    TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://weg.example', '', ''));
  Assert.AreEqual('https://weg.example', mFound.Url, 'Verbindung gibt es nicht mehr');
end;

procedure TAtlasNotifyPlanTests.AcceptKeepsBothStands;
var
  mConnection: TAtlasTrackerNotifyConnection;
  mPoll: TAtlasTrackerPoll;
  mOwn: TAtlasTrackerChange;
  mNew: TArray<TAtlasTrackerChange>;
begin
  mConnection := TAtlasTrackerNotifyConnection.Create('youtrack|x', At(0));
  mPoll := Polled(At(9), At(2));
  mPoll.Language := 'de';
  mPoll.LastModified := 'heute';
  mOwn := Comment('ATL-1', At(1), False);
  mOwn.Author := 'Marco';
  mNew := TAtlasNotifyPlan.Accept(mConnection, mPoll, [mOwn, Comment('ATL-2', At(1), False)], At(30));
  Assert.AreEqual(1, Integer(Length(mNew)), 'ohne eigene Änderungen');
  Assert.AreEqual('ATL-2', mNew[0].Key);
  Assert.AreEqual('marco', mConnection.Me);
  Assert.AreEqual('de', mConnection.Language);
  Assert.AreEqual('heute', mConnection.LastModified);
  Assert.AreEqual(Double(At(9)), Double(mConnection.Since), 1E-9);
  Assert.AreEqual(Double(At(2)), Double(mConnection.MentionsSince), 1E-9);
  // Erwähnungen zuletzt weiter gelesen als die geänderten Issues.
  TAtlasNotifyPlan.Accept(mConnection, Polled(0, At(20)), [], At(30));
  Assert.AreEqual(Double(At(9)), Double(mConnection.Since), 1E-9, 'nie zurück');
  Assert.AreEqual(Double(At(20)), Double(mConnection.MentionsSince), 1E-9);
  TAtlasNotifyPlan.Accept(mConnection, Polled(At(25), 0), [], At(30));
  Assert.AreEqual(Double(0), Double(mConnection.MentionsSince), 'nicht gefragt: später gilt der allgemeine Stand');
end;

procedure TAtlasNotifyPlanTests.RejectedMentionsStartNow;
const
  cKept: array [0 .. 3] of Integer = (0, 401, 429, 503);
  cRejected: array [0 .. 2] of Integer = (400, 403, 404);
var
  mConnection: TAtlasTrackerNotifyConnection;
  mFile: TAtlasTrackerNotifyFile;
  mPoll: TAtlasTrackerPoll;
  mStatus: Integer;
begin
  mPoll := Polled(At(9), At(1));
  for mStatus in cKept do
  begin
    mPoll.MentionStatus := mStatus;
    mConnection := TAtlasTrackerNotifyConnection.Create('youtrack|x', At(0));
    TAtlasNotifyPlan.Accept(mConnection, mPoll, [], At(30));
    Assert.AreEqual(Double(At(1)), Double(mConnection.MentionsSince), 1E-9, 'HTTP ' + mStatus.ToString);
    mFile := TAtlasTrackerNotifyFile.Empty;
    mFile.Put(mConnection);
    Assert.IsFalse(TAtlasNotifyPlan.KeepRejection(mFile, 'youtrack|x', mPoll, At(40)), 'HTTP ' + mStatus.ToString);
  end;
  for mStatus in cRejected do
  begin
    mPoll.MentionStatus := mStatus;
    mConnection := TAtlasTrackerNotifyConnection.Create('youtrack|x', At(0));
    TAtlasNotifyPlan.Accept(mConnection, mPoll, [], At(30));
    Assert.AreEqual(Double(At(30)), Double(mConnection.MentionsSince), 1E-9, 'HTTP ' + mStatus.ToString);
    Assert.AreEqual(Double(At(9)), Double(mConnection.Since), 1E-9);
    // Ebenso, wenn nur Erwähnungen gefragt waren und damit die ganze Abfrage scheitert.
    mFile := TAtlasTrackerNotifyFile.Empty;
    mFile.Put(mConnection);
    Assert.IsTrue(TAtlasNotifyPlan.KeepRejection(mFile, 'youtrack|x', mPoll, At(40)), 'HTTP ' + mStatus.ToString);
    Assert.AreEqual(Double(At(40)), Double(mFile.Connections[0].MentionsSince), 1E-9);
    Assert.AreEqual(Double(At(9)), Double(mFile.Connections[0].Since), 1E-9);
    Assert.IsFalse(TAtlasNotifyPlan.KeepRejection(mFile, 'youtrack|weg', mPoll, At(40)), 'unbekannte Verbindung');
  end;
  // Der Status gehört zur Frage nach dem Anmeldenamen, nicht zu den Erwähnungen.
  mPoll.Me := '';
  mConnection := TAtlasTrackerNotifyConnection.Create('youtrack|x', At(0));
  TAtlasNotifyPlan.Accept(mConnection, mPoll, [], At(30));
  Assert.AreEqual(Double(At(1)), Double(mConnection.MentionsSince), 1E-9);
end;

procedure TAtlasNotifyPlanTests.OnlyMentionsLeaveNothingBehind;
var
  mConnection: TAtlasTrackerNotifyConnection;
  mPoll: TAtlasTrackerPoll;
begin
  mConnection := TAtlasTrackerNotifyConnection.Create('youtrack|x', At(0));
  mPoll := Polled(0, At(2));
  mPoll.Scope := [TAtlasTrackerNotifyPart.Mentioned];
  TAtlasNotifyPlan.Accept(mConnection, mPoll, [], At(30));
  Assert.AreEqual(Double(At(30)), Double(mConnection.Since), 1E-9);
  Assert.AreEqual(Double(At(2)), Double(mConnection.MentionsSince), 1E-9);
  // GitHub liest beides mit einer Abfrage: Der Stand kommt von dort.
  mConnection := TAtlasTrackerNotifyConnection.Create('github|x', At(0));
  mPoll.MentionLatest := 0;
  mPoll.Latest := At(5);
  TAtlasNotifyPlan.Accept(mConnection, mPoll, [], At(30));
  Assert.AreEqual(Double(At(5)), Double(mConnection.Since), 1E-9);
end;

procedure TAtlasNotifyPlanTests.SameCommentIsToldOnce;
var
  mConnection: TAtlasTrackerNotifyConnection;
  mMention, mState: TAtlasTrackerChange;
  mNew: TArray<TAtlasTrackerChange>;
begin
  // Die Erwähnungen scheiterten, der Kommentar kam mit den geänderten Issues.
  mMention := Comment('ATL-1', At(5), True);
  mConnection := TAtlasTrackerNotifyConnection.Create('youtrack|x', At(0));
  mNew := TAtlasNotifyPlan.Accept(mConnection, Polled(At(9), At(0)), [mMention, Comment('ATL-2', At(6), False)],
    At(30));
  Assert.AreEqual(2, Integer(Length(mNew)));
  Assert.AreEqual(1, Integer(Length(mConnection.Told)), 'nur die Erwähnung kann noch einmal kommen');
  mNew := TAtlasNotifyPlan.Accept(mConnection, Polled(0, At(6)), [mMention, Comment('WEB-7', At(6), True)], At(40));
  Assert.AreEqual(1, Integer(Length(mNew)));
  Assert.AreEqual('WEB-7', mNew[0].Key);
  Assert.AreEqual(0, Integer(Length(mConnection.Told)), 'beide Stände sind vorbei');

  // Der Kommentar entstand, als die geänderten Issues schon gelesen waren.
  mMention := Comment('ATL-1', At(12), True);
  mNew := TAtlasNotifyPlan.Accept(mConnection, Polled(0, At(12)), [mMention], At(50));
  Assert.AreEqual(1, Integer(Length(mNew)));
  mState := mMention;
  mState.Kind := TAtlasTrackerChangeKind.State;
  mState.Mention := False;
  mMention.Key := 'atl-1';
  mNew := TAtlasNotifyPlan.Accept(mConnection, Polled(At(12), At(12)), [mMention, mState,
    Comment('ATL-1', At(11), True), Comment('ATL-3', At(12), True)], At(60));
  Assert.AreEqual(3, Integer(Length(mNew)), 'anderer Zeitpunkt, anderes Issue, anderes Ereignis');
  Assert.AreEqual<TAtlasTrackerChangeKind>(TAtlasTrackerChangeKind.State, mNew[0].Kind);
  Assert.AreEqual(0, Integer(Length(mConnection.Told)));
end;

/// <summary>Datei mit einer Verbindung zu YouTrack von marco, Stand At(0), einem Punkt und eigenem Stand der
/// Erwähnungen, nach einem Wechsel des Zugangs.</summary>
function FileOfOtherAccess: TAtlasTrackerNotifyFile;
var
  mConnection: TAtlasTrackerNotifyConnection;
begin
  mConnection := TAtlasTrackerNotifyConnection.Create(TAtlasTrackerNotify.ConnectionId(YouTrackTarget), At(0));
  mConnection.Me := 'marco';
  mConnection.MentionsSince := At(1);
  mConnection.LastModified := 'gestern';
  mConnection.Language := 'de';
  mConnection.Unseen := [Unseen('ATL-1', '', 0)];
  Result := TAtlasTrackerNotifyFile.Empty;
  Result.Put(mConnection);
  Assert.IsTrue(TAtlasNotifyPlan.ForgetLogins(Result));
  Assert.IsFalse(TAtlasNotifyPlan.ForgetLogins(Result), 'nichts mehr zu vergessen');
end;

procedure TAtlasNotifyPlanTests.OtherAccessAsksForTheUser;
var
  mConnection: TAtlasTrackerNotifyConnection;
  mPoll: TAtlasTrackerPoll;
begin
  mConnection := FileOfOtherAccess.Connections[0];
  Assert.AreEqual('', mConnection.Me, 'wird neu gefragt');
  Assert.AreEqual('', mConnection.LastModified, 'gehört zum Zugang');
  mPoll := Polled(At(9), At(9));
  mPoll.Me := '';
  Assert.AreEqual(1, Integer(Length(TAtlasNotifyPlan.Accept(mConnection, mPoll, [Comment('ATL-2', At(6), False)],
    At(30)))), 'Anmeldename nicht gelesen');
  Assert.AreEqual(1, Integer(Length(mConnection.Unseen)));

  mPoll.Me := 'Marco';
  Assert.AreEqual(1, Integer(Length(TAtlasNotifyPlan.Accept(mConnection, mPoll, [Comment('ATL-3', At(7), False)],
    At(30)))), 'derselbe Benutzer');
  Assert.AreEqual(1, Integer(Length(mConnection.Unseen)));
  Assert.AreEqual(Double(At(9)), Double(mConnection.Since), 1E-9);

  mConnection := FileOfOtherAccess.Connections[0];
  mPoll.Me := 'anna';
  mPoll.Language := '';
  Assert.AreEqual(0, Integer(Length(TAtlasNotifyPlan.Accept(mConnection, mPoll, [Comment('ATL-3', At(7), False)],
    At(30)))), 'gefragt ab dem Stand des alten');
  Assert.AreEqual('anna', mConnection.Me);
  Assert.AreEqual(Double(At(30)), Double(mConnection.Since), 1E-9);
  Assert.AreEqual(Double(0), Double(mConnection.MentionsSince), 'es gilt der allgemeine Stand');
  Assert.AreEqual(0, Integer(Length(mConnection.Unseen)));
  Assert.AreEqual('de', mConnection.Language, 'gehört zum Server');
  mPoll.Me := 'marco';
  Assert.AreEqual(1, Integer(Length(TAtlasNotifyPlan.Accept(mConnection, mPoll, [Comment('ATL-4', At(31), False)],
    At(40)))), 'nur einmal je Wechsel');
end;

procedure TAtlasNotifyPlanTests.KeptLoginOfOtherUserStartsNow;
var
  mFile: TAtlasTrackerNotifyFile;
begin
  mFile := FileOfOtherAccess;
  Assert.IsTrue(TAtlasNotifyPlan.KeepLogin(mFile, YouTrackTarget, 'anna', At(30)));
  Assert.AreEqual('anna', mFile.Connections[0].Me);
  Assert.AreEqual(Double(At(30)), Double(mFile.Connections[0].Since), 1E-9);
  mFile := FileOfOtherAccess;
  Assert.IsTrue(TAtlasNotifyPlan.KeepLogin(mFile, YouTrackTarget, 'marco', At(30)));
  Assert.AreEqual(Double(At(0)), Double(mFile.Connections[0].Since), 1E-9);
  Assert.AreEqual('', mFile.Connections[0].FormerMe);
end;

procedure TAtlasNotifyPlanTests.CommentWithoutLoginIsToldOnce;
var
  mConnection: TAtlasTrackerNotifyConnection;
  mPoll: TAtlasTrackerPoll;
begin
  mConnection := TAtlasTrackerNotifyConnection.Create('youtrack|x', At(0));
  mPoll := Polled(At(9), At(0));
  mPoll.Me := '';
  Assert.AreEqual(1, Integer(Length(TAtlasNotifyPlan.Accept(mConnection, mPoll, [Comment('ATL-1', At(5), False)],
    At(30)))));
  Assert.AreEqual(0, Integer(Length(TAtlasNotifyPlan.Accept(mConnection, Polled(0, At(6)),
    [Comment('ATL-1', At(5), True)], At(40)))));
end;

procedure TAtlasNotifyPlanTests.ToldStaysSmall;
const
  cMany = 130;
  cKept = 100;
var
  mConnection: TAtlasTrackerNotifyConnection;
  mChanges: TArray<TAtlasTrackerChange>;
  mIndex: Integer;
begin
  mChanges := nil;
  SetLength(mChanges, cMany);
  for mIndex := 0 to High(mChanges) do
  begin
    mChanges[mIndex] := Comment('ATL-' + mIndex.ToString, At(mIndex + 1), True);
  end;
  mConnection := TAtlasTrackerNotifyConnection.Create('youtrack|x', At(0));
  TAtlasNotifyPlan.Accept(mConnection, Polled(At(cMany), At(0)), mChanges, At(500));
  Assert.AreEqual(cKept, Integer(Length(mConnection.Told)));
  Assert.AreEqual('ATL-129', mConnection.Told[cKept - 1].Key, 'die neuesten');
  TAtlasNotifyPlan.Accept(mConnection, Polled(At(cMany), At(cMany - 1)), [], At(500));
  Assert.AreEqual(1, Integer(Length(mConnection.Told)), 'nur, was nach dem älteren Stand kam');
  // GitHub nennt jeden Kommentar nur einmal.
  mConnection := TAtlasTrackerNotifyConnection.Create('github|x', At(0));
  TAtlasNotifyPlan.Accept(mConnection, Polled(At(0), 0), mChanges, At(500));
  Assert.AreEqual(0, Integer(Length(mConnection.Told)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNotifyPlanTests);

end.
