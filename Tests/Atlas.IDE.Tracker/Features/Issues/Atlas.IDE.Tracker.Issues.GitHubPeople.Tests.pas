/// <summary>Tests der Personen aus GitHub (#2455): Bildadressen in Liste, Details, Kommentaren, Suche, Verlauf, Board
/// und Änderungen.</summary>
unit Atlas.IDE.Tracker.Issues.GitHubPeople.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Welche Bilder ankommen und welche nicht: github.com nur vom Bildserver, Enterprise nur vom eingetragenen
  /// Server.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubPeopleTests = class
  strict private
    /// <summary>Transport mit den Antworten des Tests; lebt über FKeep.</summary>
    FTransport: TFakeMethodTransport;
    /// <summary>Hält FTransport.</summary>
    FKeep: IAtlasCiTransport;
    /// <summary>Aufruf über FTransport beim Enterprise-Server der Tests.</summary>
    function EnterpriseCall: TAtlasTrackerCall;
  public
    /// <summary>Neuer Transport ohne Antworten.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Transport frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Benutzer mit Anmeldename und Bild, aus REST und GraphQL; ohne Objekt leer.</summary>
    [Test]
    procedure UserReadsBothSpellings;
    /// <summary>Fremder Rechner oder http: kein Bild, die Person bleibt.</summary>
    [Test]
    procedure ForeignAddressIsDropped;
    /// <summary>Erster Zuständiger aus "assignees", ersatzweise aus "assignee"; ohne leer.</summary>
    [Test]
    procedure AssigneeIsFirstOfList;
    /// <summary>Trefferliste: Bild des Zuständigen.</summary>
    [Test]
    procedure ListReadsAssignee;
    /// <summary>Details: Bild des ersten Zuständigen, auch im Eintrag der Liste.</summary>
    [Test]
    procedure DetailsReadAssignee;
    /// <summary>Kommentare: Bild des Urhebers.</summary>
    [Test]
    procedure CommentsReadAuthor;
    /// <summary>Personensuche: Bild je Person, Einträge ohne Anmeldenamen entfallen.</summary>
    [Test]
    procedure UsersReadAvatars;
    /// <summary>Verlauf: Bild der Person, die auch als Urheber dasteht.</summary>
    [Test]
    procedure HistoryReadsAuthor;
    /// <summary>Board: Bild des ersten Zuständigen aus GraphQL und REST; die Abfrage nennt es.</summary>
    [Test]
    procedure BoardReadsAssignee;
    /// <summary>Änderungen: Bild des Urhebers von Kommentar und Ereignis.</summary>
    [Test]
    procedure ChangesReadAuthor;
    /// <summary>Erwähnung in einer neuen Beschreibung (#2461): der Verfasser mit Bild.</summary>
    [Test]
    procedure MentionReadsAuthor;
    /// <summary>GitHub Enterprise: Bilder des eingetragenen Servers kommen über jede Abfrage des Anbieters an.
    /// </summary>
    [Test]
    procedure EnterpriseServerReachesList;
    /// <summary>GitHub Enterprise: Details, Kommentare und einzelnes Issue.</summary>
    [Test]
    procedure EnterpriseServerReachesDetails;
    /// <summary>GitHub Enterprise: Personensuche und Änderungen.</summary>
    [Test]
    procedure EnterpriseServerReachesPeople;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Internals.GitHubBoards,
  Atlas.IDE.Tracker.Issues.Internals.GitHubMentions,
  Atlas.IDE.Tracker.Issues.Internals.GitHubParse,
  Atlas.IDE.Tracker.Issues.Internals.GitHubHistory,
  Atlas.IDE.Tracker.Issues.Providers.GitHub;

const
  /// <summary>Bild auf dem Bildserver von github.com, ohne Nummer.</summary>
  cAvatar = 'https://avatars.githubusercontent.com/u/';
  /// <summary>Server der Tests zu github.com.</summary>
  cServer = 'https://github.com';
  /// <summary>Enterprise-Server der Tests.</summary>
  cEnterprise = 'https://git.firma.de';
  /// <summary>Repository der Tests beim Enterprise-Server.</summary>
  cEnterpriseRepo = cEnterprise + '/api/v3/repos/beispiel/atlas';
  /// <summary>Bild beim Enterprise-Server.</summary>
  cEnterpriseAvatar = cEnterprise + '/avatars/u/1?s=80';
  /// <summary>Person mit Bild beim Enterprise-Server.</summary>
  cEnterpriseUser = '{"login":"anna","avatar_url":"' + cEnterpriseAvatar + '"}';
  /// <summary>Zeitgrenze der Aufrufe.</summary>
  cTimeoutMs = 5000;

/// <summary>Person als „Anmeldename Bild“.</summary>
function Describe(const AUser: TAtlasTrackerUser): string;
begin
  Result := AUser.Login + ' ' + AUser.Avatar;
end;

/// <summary>Person aus dem JSON-Objekt AJson bei github.com.</summary>
function UserOf(const AJson: string): TAtlasTrackerUser;
var
  mUser: TJSONObject;
begin
  mUser := TJsonRead.ParseObject(AJson);
  try
    Result := TAtlasGitHubParse.UserOf(mUser, cServer);
  finally
    mUser.Free;
  end;
end;

/// <summary>Erster Zuständiger aus dem Issue AJson bei github.com.</summary>
function AssigneeOf(const AJson: string): TAtlasTrackerUser;
var
  mIssue: TJSONObject;
begin
  mIssue := TJsonRead.ParseObjectOrEmpty(AJson);
  try
    Result := TAtlasGitHubParse.AssigneeOf(mIssue, cServer);
  finally
    mIssue.Free;
  end;
end;

/// <summary>Stand vor allen Beispielen (UTC).</summary>
function Since: TDateTime;
begin
  Result := EncodeDate(2025, 1, 1);
end;

{ TAtlasGitHubPeopleTests }

procedure TAtlasGitHubPeopleTests.Setup;
begin
  FTransport := TFakeMethodTransport.Create;
  FKeep := FTransport;
end;

procedure TAtlasGitHubPeopleTests.TearDown;
begin
  FTransport := nil;
  FKeep := nil;
end;

function TAtlasGitHubPeopleTests.EnterpriseCall: TAtlasTrackerCall;
begin
  Result := TAtlasTrackerCall.Create(TAtlasTrackerTarget.Create('github', cEnterprise, 'beispiel/atlas', ''), FKeep,
    cTimeoutMs);
end;

procedure TAtlasGitHubPeopleTests.UserReadsBothSpellings;
begin
  Assert.AreEqual('anna ' + cAvatar + '1?v=4', Describe(UserOf('{"login":"anna","avatar_url":"' + cAvatar +
    '1?v=4"}')));
  Assert.AreEqual('ben ' + cAvatar + '2?v=4', Describe(UserOf('{"login":"ben","avatarUrl":"' + cAvatar +
    '2?v=4"}')));
  Assert.AreEqual('carla ', Describe(UserOf('{"login":"carla","avatar_url":null}')));
  Assert.AreEqual(' ', Describe(UserOf('null')));
  Assert.AreEqual(' ', Describe(UserOf('{"avatar_url":"' + cAvatar + '1"}')), 'ohne Anmeldenamen keine Person');
end;

procedure TAtlasGitHubPeopleTests.ForeignAddressIsDropped;
begin
  Assert.AreEqual('anna ', Describe(UserOf('{"login":"anna","avatar_url":"https://bilder.example/1.png"}')));
  Assert.AreEqual('anna ', Describe(UserOf(
    '{"login":"anna","avatar_url":"http://avatars.githubusercontent.com/u/1"}')), 'ohne https');
  Assert.AreEqual('anna ', Describe(UserOf('{"login":"anna","avatar_url":"' + cEnterpriseAvatar + '"}')));
end;

procedure TAtlasGitHubPeopleTests.AssigneeIsFirstOfList;
const
  cBen = '{"login":"ben","avatar_url":"' + cAvatar + '2"}';
begin
  Assert.AreEqual('ben ' + cAvatar + '2', Describe(AssigneeOf('{"assignees":[{"name":"ohne"},' + cBen +
    ',{"login":"anna"}],"assignee":{"login":"carla"}}')));
  Assert.AreEqual('ben ' + cAvatar + '2', Describe(AssigneeOf('{"assignees":[],"assignee":' + cBen + '}')));
  Assert.AreEqual(' ', Describe(AssigneeOf('{"assignees":[],"assignee":null}')));
end;

procedure TAtlasGitHubPeopleTests.ListReadsAssignee;
var
  mIssues: TArray<TAtlasTrackerIssue>;
begin
  Assert.IsTrue(TAtlasGitHubParse.ParseIssues(Fixture('GitHub', 'search-issues.json'), cServer, 20, mIssues));
  Assert.AreEqual('beispiel ' + cAvatar + '3?v=4', Describe(mIssues[0].AssigneeUser));
  Assert.AreEqual(' ', Describe(mIssues[1].AssigneeUser));
  Assert.IsTrue(TAtlasGitHubParse.ParseIssues(Fixture('GitHub', 'search-issues.json'), '', 20, mIssues));
  Assert.AreEqual('beispiel ', Describe(mIssues[0].AssigneeUser), 'ohne Server keine Prüfung, also kein Bild');
end;

procedure TAtlasGitHubPeopleTests.DetailsReadAssignee;
var
  mDetails: TAtlasTrackerDetails;
  mCount: Integer;
begin
  Assert.IsTrue(TAtlasGitHubParse.ParseDetails(Fixture('GitHub', 'issue-details.json'), cServer, mDetails, mCount));
  Assert.AreEqual('xKnockOut ' + cAvatar + '1?v=4', Describe(mDetails.AssigneeUser));
  Assert.AreEqual('xKnockOut ' + cAvatar + '1?v=4', Describe(mDetails.Issue.AssigneeUser));
end;

procedure TAtlasGitHubPeopleTests.CommentsReadAuthor;
var
  mComments: TArray<TAtlasTrackerComment>;
begin
  Assert.IsTrue(TAtlasGitHubParse.ParseComments(Fixture('GitHub', 'issue-comments.json'), cServer, mComments));
  Assert.AreEqual('xKnockOut', mComments[0].Author);
  Assert.AreEqual('xKnockOut ' + cAvatar + '1?v=4', Describe(mComments[0].User));
  Assert.AreEqual('kollege ' + cAvatar + '2?v=4', Describe(mComments[1].User));
end;

procedure TAtlasGitHubPeopleTests.UsersReadAvatars;
var
  mUsers: TArray<TAtlasTrackerUser>;
begin
  Assert.IsTrue(TAtlasGitHubParse.ParseUsers('[{"login":"anna","avatar_url":"' + cAvatar +
    '1"},{"id":3},{"login":"ben"}]', cServer, mUsers));
  Assert.AreEqual(2, Integer(Length(mUsers)));
  Assert.AreEqual('anna ' + cAvatar + '1', Describe(mUsers[0]));
  Assert.AreEqual('ben ', Describe(mUsers[1]));
  Assert.IsFalse(TAtlasGitHubParse.ParseUsers('{"message":"x"}', cServer, mUsers));
end;

procedure TAtlasGitHubPeopleTests.HistoryReadsAuthor;
const
  cEvents = '[{"event":"labeled","created_at":"2026-10-20T08:00:00Z","actor":' + cEnterpriseUser +
    ',"label":{"name":"bug"}},{"event":"assigned","created_at":"2026-10-20T09:00:00Z","assigner":' + cEnterpriseUser +
    ',"actor":{"login":"ben","avatar_url":"' + cEnterprise + '/avatars/u/2"},"assignee":{"login":"ben"}}]';
var
  mPage: TAtlasIssueActivityPage;
begin
  FTransport.Answer('GET', cEnterpriseRepo + '/issues/7/timeline', 200, cEvents);
  Assert.IsTrue(TAtlasGitHubHistory.Read(EnterpriseCall, '#7', '', TAtlasGitHubParse.UserOf, mPage).Succeeded);
  Assert.AreEqual(2, Integer(Length(mPage.Items)));
  Assert.AreEqual('anna ' + cEnterpriseAvatar, Describe(mPage.Items[0].Author), 'Zuweisender, nicht Zugewiesener');
  Assert.AreEqual('anna ' + cEnterpriseAvatar, Describe(mPage.Items[1].Author));
end;

procedure TAtlasGitHubPeopleTests.BoardReadsAssignee;
var
  mBoard: TAtlasBoardSnapshot;
begin
  Assert.IsTrue(Pos('assignees(first:5){nodes{login name avatarUrl}}', TAtlasGitHubBoards.cProjectQuery) > 0);
  mBoard := TAtlasBoardSnapshot.Empty;
  Assert.IsTrue(TAtlasGitHubBoards.ParseProject(Fixture('GitHub', 'project-v2.json'), GitHubTarget, 'it2',
    EncodeDate(2026, 10, 28), mBoard));
  Assert.AreEqual(cAvatar + '1?v=4', mBoard.Cards[0].Avatar);
  Assert.AreEqual('', mBoard.Cards[1].Avatar);
  mBoard := TAtlasBoardSnapshot.Empty;
  Assert.IsTrue(TAtlasGitHubBoards.ParseIssues('[{"number":7,"state":"open","assignees":[' + cEnterpriseUser +
    ',{"login":"ben","avatar_url":"' + cEnterprise + '/avatars/u/2"}]}]', EnterpriseCall.Target, mBoard));
  Assert.AreEqual(cEnterpriseAvatar, mBoard.Cards[0].Avatar, 'der erste, wie der Name auf der Karte');
end;

procedure TAtlasGitHubPeopleTests.ChangesReadAuthor;
const
  cAnna = '{"login":"anna","avatar_url":"' + cAvatar + '1"}';
  cStamp = '"created_at":"2026-01-01T00:00:10Z"';
var
  mThread: TAtlasGitHubThread;
  mChanges: TArray<TAtlasTrackerChange>;
begin
  mThread := Default(TAtlasGitHubThread);
  mThread.Repository := 'beispiel/atlas';
  mThread.Number := 12;
  mThread.Server := cServer;
  Assert.IsTrue(TAtlasGitHubParse.ParseCommentChanges('[{' + cStamp + ',"user":' + cAnna + ',"body":"Text"}]', mThread,
    TAtlasTrackerPoll.Create(Since, '', [TAtlasTrackerNotifyPart.Assigned]), mChanges));
  Assert.AreEqual('anna', mChanges[0].Author);
  Assert.AreEqual(cAvatar + '1', mChanges[0].AuthorAvatar);
  Assert.IsTrue(TAtlasGitHubParse.ParseEventChanges('[{"event":"closed",' + cStamp + ',"actor":' + cAnna +
    '},{"event":"assigned",' + cStamp + ',"actor":' + cAnna + ',"assignee":{"login":"ben"}},{"event":"reopened",' +
    cStamp + ',"actor":{"login":"ben"}}]', mThread, '', Since, mChanges));
  Assert.AreEqual(3, Integer(Length(mChanges)));
  Assert.AreEqual(cAvatar + '1', mChanges[0].AuthorAvatar);
  Assert.AreEqual(cAvatar + '1', mChanges[1].AuthorAvatar);
  Assert.AreEqual('', mChanges[2].AuthorAvatar);
end;

procedure TAtlasGitHubPeopleTests.MentionReadsAuthor;
var
  mThread: TAtlasGitHubThread;
  mChanges: TArray<TAtlasTrackerChange>;
begin
  mThread := Default(TAtlasGitHubThread);
  mThread.Repository := 'beispiel/atlas';
  mThread.Number := 12;
  mThread.Server := cServer;
  mChanges := TAtlasGitHubMentions.Select('{"created_at":"2026-01-01T00:00:10Z","user":{"login":"anna","avatar_url":"' +
    cAvatar + '1"},"body":"@marco bitte"}', mThread, TAtlasTrackerPoll.Create(Since, 'marco',
    [TAtlasTrackerNotifyPart.Mentioned]), nil, True);
  Assert.AreEqual(1, Integer(Length(mChanges)));
  Assert.AreEqual('anna', mChanges[0].Author);
  Assert.AreEqual(cAvatar + '1', mChanges[0].AuthorAvatar);
end;

procedure TAtlasGitHubPeopleTests.EnterpriseServerReachesList;
const
  cList = '{"items":[{"number":7,"title":"Liste","assignees":[' + cEnterpriseUser + ']}]}';
var
  mProvider: IAtlasTrackerProvider;
  mIssues: TArray<TAtlasTrackerIssue>;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitHubTracker.Create;
  FTransport.Answer('GET', cEnterprise + '/api/v3/search/issues', 200, cList);
  Assert.IsTrue(mProvider.Fetch(EnterpriseCall.Target, FKeep, cTimeoutMs, 10, mIssues, mError));
  Assert.AreEqual('anna ' + cEnterpriseAvatar, Describe(mIssues[0].AssigneeUser), 'Meine Issues');
  Assert.IsTrue(mProvider.Search(EnterpriseCall, 'Liste', 10, mIssues, mError));
  Assert.AreEqual('anna ' + cEnterpriseAvatar, Describe(mIssues[0].AssigneeUser), 'Suche');
end;

procedure TAtlasGitHubPeopleTests.EnterpriseServerReachesDetails;
var
  mProvider: IAtlasTrackerProvider;
  mDetails: TAtlasTrackerDetails;
  mIssue: TAtlasTrackerIssue;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitHubTracker.Create;
  FTransport.Answer('GET', cEnterpriseRepo + '/issues/7/comments', 200, '[{"id":1,"user":' + cEnterpriseUser + '}]');
  FTransport.Answer('GET', cEnterpriseRepo + '/issues/7/', 404, '');
  FTransport.Answer('GET', cEnterpriseRepo + '/issues/7', 200, '{"number":7,"comments":1,"assignees":[' +
    cEnterpriseUser + ']}');
  Assert.IsTrue(mProvider.Details(EnterpriseCall, '#7', True, mDetails, mError));
  Assert.AreEqual('anna ' + cEnterpriseAvatar, Describe(mDetails.AssigneeUser));
  Assert.AreEqual('anna ' + cEnterpriseAvatar, Describe(mDetails.Comments[0].User));
  Assert.IsTrue(mProvider.Lookup(EnterpriseCall.Target, FKeep, '#7', cTimeoutMs, mIssue, mError));
  Assert.AreEqual('anna ' + cEnterpriseAvatar, Describe(mIssue.AssigneeUser), 'einzelnes Issue');
end;

procedure TAtlasGitHubPeopleTests.EnterpriseServerReachesPeople;
var
  mProvider: IAtlasTrackerProvider;
  mPeople: IAtlasTrackerPeople;
  mUsers: TArray<TAtlasTrackerUser>;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerPeople, mPeople));
  FTransport.Answer('GET', cEnterpriseRepo + '/assignees', 200, '[' + cEnterpriseUser + ']');
  Assert.IsTrue(mPeople.Users(EnterpriseCall, 'an', 10, mUsers, mError));
  Assert.AreEqual('anna ' + cEnterpriseAvatar, Describe(mUsers[0]));
  FTransport.Answer('GET', cEnterprise + '/api/v3/notifications', 200, Fixture('GitHub', 'notifications.json'));
  FTransport.Answer('GET', cEnterpriseRepo + '/issues/12/comments', 200,
    '[{"created_at":"2026-01-01T00:00:10Z","user":' + cEnterpriseUser + ',"body":"Text"}]');
  mPoll := TAtlasTrackerPoll.Create(Since, 'marco', [TAtlasTrackerNotifyPart.Starred]);
  Assert.IsTrue(mProvider.Changes(EnterpriseCall.Target, FKeep, cTimeoutMs, mPoll, mChanges, mError));
  Assert.AreEqual('anna', mChanges[0].Author);
  Assert.AreEqual(cEnterpriseAvatar, mChanges[0].AuthorAvatar);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubPeopleTests);

end.
