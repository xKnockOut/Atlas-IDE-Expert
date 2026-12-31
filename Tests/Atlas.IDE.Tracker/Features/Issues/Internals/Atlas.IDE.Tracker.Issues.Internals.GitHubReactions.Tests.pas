/// <summary>Tests der Stimmen und Reaktionen bei GitHub (#2457): Zahlen aus REST, eigene Reaktionen aus GraphQL und
/// Schreiben gegen einen Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubReactions.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Lesen, Ergänzen und Schreiben.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubReactionsTests = class
  strict private
    /// <summary>Transport mit den Antworten des Tests; lebt über FKeep.</summary>
    FTransport: TFakeMethodTransport;
    /// <summary>Hält FTransport.</summary>
    FKeep: IAtlasCiTransport;
    /// <summary>Aufruf über FTransport bei beispiel/atlas auf AServer ('' = github.com).</summary>
    function Call(const AServer: string = ''): TAtlasTrackerCall;
    /// <summary>Reagiert mit AName auf den Kommentar AId bzw. nimmt die Reaktion (AOwnId) zurück.</summary>
    function React(const AId, AName, AOwnId: string; AOn: Boolean): TAtlasTrackerWriteResult;
    /// <summary>Gesendete Aufrufe, durch „ | “ getrennt.</summary>
    function Calls: string;
    /// <summary>Antworten auf Issue #753 mit zwei Kommentaren, ohne GraphQL.</summary>
    procedure AnswerIssue;
    /// <summary>Lädt Issue #753 über den Anbieter, mit AComments samt Kommentaren; AOwn fragt nach der eigenen
    /// Stimme.</summary>
    function Details(AComments: Boolean; AOwn: Boolean = False): TAtlasTrackerDetails;
  public
    /// <summary>Neuer Transport ohne Antworten.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Transport frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Alle acht Namen von GitHub, Daumen zuerst.</summary>
    [Test]
    procedure NamesInOrder;
    /// <summary>REST liefert die Zahlen; ohne Personen fällt eine Reaktion weg, ein unbekannter Name bleibt.</summary>
    [Test]
    procedure CountsFromRest;
    /// <summary>Stimmen sind die Reaktionen "+1"; ohne "reactions" sind sie unbekannt.</summary>
    [Test]
    procedure VotesFromRest;
    /// <summary>Die Abfrage nennt das Issue und die neuesten 100 Kommentare, die auch das Fenster zeigt.</summary>
    [Test]
    procedure QueryAsksForLatestComments;
    /// <summary>GraphQL ergänzt eigene Stimme, eigene Reaktionen und Personen am richtigen Kommentar.</summary>
    [Test]
    procedure CompleteAddsOwnAndPeople;
    /// <summary>Ohne Issue in der Antwort bleiben die Zahlen aus REST.</summary>
    [Test]
    procedure CompleteWithoutIssueKeepsCounts;
    /// <summary>Lehnt GitHub die Abfrage ab, bleiben die Zahlen aus REST.</summary>
    [Test]
    procedure LoadFailureKeepsCounts;
    /// <summary>Abstimmen ist eine Anfrage mit der Reaktion "+1" am Issue.</summary>
    [Test]
    procedure VotePostsThumbsUp;
    /// <summary>Zurücknehmen fragt die ID mit derselben Reaktion ab und löscht sie.</summary>
    [Test]
    procedure UnvoteDeletesReturnedId;
    /// <summary>Reagieren geht an den Kommentar.</summary>
    [Test]
    procedure ReactPostsToComment;
    /// <summary>Mit bekannter ID wird sofort gelöscht.</summary>
    [Test]
    procedure KnownIdIsDeletedAtOnce;
    /// <summary>GitHub Enterprise: Adresse unter dem eingetragenen Server.</summary>
    [Test]
    procedure EnterpriseUsesItsServer;
    /// <summary>Lehnt GitHub ab, kommen Status und Text an, und nichts wird gelöscht.</summary>
    [Test]
    procedure RejectionKeepsMessage;
    /// <summary>Antwort ohne ID beim Zurücknehmen: ungültig, nichts wird gelöscht.</summary>
    [Test]
    procedure MissingIdIsInvalid;
    /// <summary>Kommentar ohne lesbare ID bzw. Reaktion ohne Namen: ungültig, ohne Anfrage.</summary>
    [Test]
    procedure UnknownCommentIsInvalid;
    /// <summary>Ohne Kennung oder Verbindung geht nichts hinaus.</summary>
    [Test]
    procedure WithoutTargetIsNotConfigured;
    /// <summary>Trefferliste: Zahl der Stimmen je Issue; ohne "reactions" 0.</summary>
    [Test]
    procedure ListReadsVotes;
    /// <summary>Kommentare tragen ihre ID (über 32 Bit) und die Zahlen ihrer Reaktionen.</summary>
    [Test]
    procedure CommentsReadIdAndCounts;
    /// <summary>Mit Kommentaren ergänzt der Anbieter eigene Stimme, eigene Reaktionen und Personen.</summary>
    [Test]
    procedure DetailsWithCommentsAskGraphQl;
    /// <summary>Mit Kommentaren, aber ohne die Frage nach dem Eigenen (issues.reactions aus): keine GraphQL-Abfrage.
    /// </summary>
    [Test]
    procedure DetailsWithCommentsKeepRest;
    /// <summary>Ohne Kommentare (Hover) keine GraphQL-Abfrage; die Stimmen stehen trotzdem da.</summary>
    [Test]
    procedure DetailsWithoutCommentsKeepRest;
    /// <summary>Ohne Kommentare nach der eigenen Stimme gefragt: GraphQL nur zum Issue.</summary>
    [Test]
    procedure DetailsWithoutCommentsAskForOwn;
    /// <summary>Lehnt GitHub die Ergänzung ab, gelingt das Laden mit den Zahlen aus REST.</summary>
    [Test]
    procedure DetailsSurviveGraphQlFailure;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Diagnostics,
  Atlas.Text.Json,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.GitHubParse,
  Atlas.IDE.Tracker.Issues.Internals.GitHubReactions,
  Atlas.IDE.Tracker.Issues.Providers.GitHub;

const
  /// <summary>Adresse der Issues der Tests.</summary>
  cIssues = 'https://api.github.com/repos/beispiel/atlas/issues/';
  /// <summary>Reaktionen des Issues der Tests.</summary>
  cIssueReactions = cIssues + '753/reactions';
  /// <summary>Reaktionen des Kommentars der Tests; seine ID passt nicht in 32 Bit.</summary>
  cCommentReactions = cIssues + 'comments/3000000001/reactions';
  /// <summary>Adresse der GraphQL-Schnittstelle.</summary>
  cGraphQl = 'https://api.github.com/graphql';
  /// <summary>ID des Kommentars der Tests.</summary>
  cCommentId = '3000000001';
  /// <summary>Zeitgrenze der Aufrufe.</summary>
  cTimeoutMs = 5000;

/// <summary>Reaktion als „Name=Zahl“, eigene mit „*“, danach die Personen in Klammern.</summary>
function Describe(const AReaction: TAtlasTrackerReaction): string;
begin
  Result := Format('%s=%d', [AReaction.Name, AReaction.Count]);
  if AReaction.Own then
  begin
    Result := Result + '*';
  end;
  if Length(AReaction.People) > 0 then
  begin
    Result := Result + '(' + string.Join(',', AReaction.People) + ')';
  end;
end;

/// <summary>AReactions wie Describe, durch ein Leerzeichen getrennt.</summary>
function DescribeAll(const AReactions: TArray<TAtlasTrackerReaction>): string;
var
  mReaction: TAtlasTrackerReaction;
begin
  Result := '';
  for mReaction in AReactions do
  begin
    Result := Trim(Result + ' ' + Describe(mReaction));
  end;
end;

/// <summary>Reaktion AName, ACount-mal, ohne Personen.</summary>
function Counted(const AName: string; ACount: Integer): TAtlasTrackerReaction;
begin
  Result := Default(TAtlasTrackerReaction);
  Result.Name := AName;
  Result.Count := ACount;
end;

/// <summary>Issue #753 mit zwei Stimmen und zwei Kommentaren; der erste mit elf Daumen.</summary>
function DetailsOfTest: TAtlasTrackerDetails;
begin
  Result := TAtlasTrackerDetails.Empty;
  Result.Number := 753;
  Result.Key := '#753';
  Result.Votes.Known := True;
  Result.Votes.Count := 2;
  SetLength(Result.Comments, 2);
  Result.Comments[0] := Default(TAtlasTrackerComment);
  Result.Comments[0].Id := cCommentId;
  Result.Comments[0].Reactions := [Counted('+1', 11)];
  Result.Comments[1] := Default(TAtlasTrackerComment);
  Result.Comments[1].Id := '3000000002';
  Result.Comments[1].Reactions := [Counted('eyes', 1)];
end;

{ TAtlasGitHubReactionsTests }

procedure TAtlasGitHubReactionsTests.Setup;
begin
  FTransport := TFakeMethodTransport.Create;
  FKeep := FTransport;
end;

procedure TAtlasGitHubReactionsTests.TearDown;
begin
  FTransport := nil;
  FKeep := nil;
end;

function TAtlasGitHubReactionsTests.Call(const AServer: string): TAtlasTrackerCall;
begin
  Result := TAtlasTrackerCall.Create(TAtlasTrackerTarget.Create('github', AServer, 'beispiel/atlas', ''), FKeep,
    cTimeoutMs);
end;

function TAtlasGitHubReactionsTests.React(const AId, AName, AOwnId: string; AOn: Boolean): TAtlasTrackerWriteResult;
var
  mComment: TAtlasTrackerComment;
  mReaction: TAtlasTrackerReaction;
begin
  mComment := Default(TAtlasTrackerComment);
  mComment.Id := AId;
  mReaction := Counted(AName, 1);
  mReaction.OwnId := AOwnId;
  Result := TAtlasGitHubReactions.React(Call, mComment, mReaction, AOn);
end;

function TAtlasGitHubReactionsTests.Calls: string;
begin
  Result := string.Join(' | ', FTransport.Calls);
end;

procedure TAtlasGitHubReactionsTests.NamesInOrder;
begin
  Assert.AreEqual('+1 -1 laugh hooray confused heart rocket eyes', string.Join(' ', TAtlasGitHubReactions.Names));
end;

procedure TAtlasGitHubReactionsTests.CountsFromRest;
var
  mOwner: TJSONObject;
begin
  mOwner := TJsonRead.ParseObjectOrEmpty('{"reactions":{"url":"https://api.github.com/x","total_count":6,"+1":3,' +
    '"-1":0,"laugh":0,"heart":2,"party":1}}');
  try
    Assert.AreEqual('+1=3 heart=2 party=1', DescribeAll(TAtlasGitHubReactions.CountsOf(mOwner)));
  finally
    mOwner.Free;
  end;
  Assert.AreEqual('', DescribeAll(TAtlasGitHubReactions.CountsOf(nil)));
end;

procedure TAtlasGitHubReactionsTests.VotesFromRest;
var
  mOwner: TJSONObject;
  mVotes: TAtlasTrackerVotes;
begin
  mOwner := TJsonRead.ParseObjectOrEmpty('{"reactions":{"total_count":8,"+1":7,"heart":1}}');
  try
    mVotes := TAtlasGitHubReactions.VotesOf(mOwner);
    Assert.IsTrue(mVotes.Known);
    Assert.AreEqual(7, mVotes.Count);
    Assert.IsFalse(mVotes.Own or mVotes.Mine, 'eigene Stimme erst aus GraphQL, eigenes Issue bei GitHub egal');
    Assert.IsFalse(mVotes.OwnKnown, 'REST nennt sie nicht');
  finally
    mOwner.Free;
  end;
  Assert.IsFalse(TAtlasGitHubReactions.VotesOf(nil).Known);
end;

procedure TAtlasGitHubReactionsTests.QueryAsksForLatestComments;
begin
  Assert.IsTrue(Pos('issue(number:753)', TAtlasGitHubReactions.Query(753, True)) > 0);
  Assert.IsTrue(Pos('comments(last:100)', TAtlasGitHubReactions.Query(753, True)) > 0);
  Assert.AreEqual(TAtlasGitHubReactions.Query(753, True).CountChar('{'),
    TAtlasGitHubReactions.Query(753, True).CountChar('}'), 'Klammern gehen auf');
end;

procedure TAtlasGitHubReactionsTests.CompleteAddsOwnAndPeople;
var
  mDetails: TAtlasTrackerDetails;
begin
  mDetails := DetailsOfTest;
  Assert.IsTrue(TAtlasGitHubReactions.Complete(Fixture('GitHub', 'issue-reactions.json'), mDetails));
  Assert.IsTrue(mDetails.Votes.Known);
  Assert.IsTrue(mDetails.Votes.Own);
  Assert.IsTrue(mDetails.Votes.OwnKnown);
  Assert.AreEqual(3, mDetails.Votes.Count, 'der neuere Stand gilt');
  Assert.AreEqual('+1=12(anna,ben) heart=1*(marco) party=1(ben)', DescribeAll(mDetails.Comments[0].Reactions));
  Assert.AreEqual('eyes=1', DescribeAll(mDetails.Comments[1].Reactions), 'fehlt in der Antwort: bleibt');
end;

procedure TAtlasGitHubReactionsTests.CompleteWithoutIssueKeepsCounts;
var
  mDetails: TAtlasTrackerDetails;
begin
  mDetails := DetailsOfTest;
  Assert.IsFalse(TAtlasGitHubReactions.Complete('{"data":{"repository":{"issue":null}}}', mDetails));
  Assert.IsFalse(TAtlasGitHubReactions.Complete('kein json', mDetails));
  Assert.IsTrue(TAtlasGitHubReactions.Complete('{"data":{"repository":{"issue":{}}}}', mDetails));
  Assert.AreEqual(2, mDetails.Votes.Count);
  Assert.AreEqual('+1=11', DescribeAll(mDetails.Comments[0].Reactions));
end;

procedure TAtlasGitHubReactionsTests.LoadFailureKeepsCounts;
var
  mDetails: TAtlasTrackerDetails;
begin
  mDetails := DetailsOfTest;
  FTransport.Answer('POST', cGraphQl, 200, '{"data":null,"errors":[{"message":"kaputt"}]}');
  TAtlasGitHubReactions.Load(Call, TStopwatch.StartNew, mDetails);
  Assert.AreEqual('POST ' + cGraphQl, Calls);
  Assert.AreEqual(2, mDetails.Votes.Count);
  Assert.IsFalse(mDetails.Votes.Own);
  Assert.AreEqual('+1=11', DescribeAll(mDetails.Comments[0].Reactions));
end;

procedure TAtlasGitHubReactionsTests.VotePostsThumbsUp;
begin
  FTransport.Answer('POST', cIssueReactions, 201, '{"id":1,"content":"+1"}');
  Assert.IsTrue(TAtlasGitHubReactions.Vote(Call, '#753', True).Succeeded);
  Assert.AreEqual('POST ' + cIssueReactions, Calls);
  Assert.AreEqual('{"content":"+1"}', FTransport.Bodies[0]);
end;

procedure TAtlasGitHubReactionsTests.UnvoteDeletesReturnedId;
begin
  FTransport.Answer('POST', cIssueReactions, 200, '{"id":5000000007,"content":"+1"}');
  FTransport.Answer('DELETE', cIssueReactions + '/5000000007', 204, '');
  Assert.IsTrue(TAtlasGitHubReactions.Vote(Call, '#753', False).Succeeded);
  Assert.AreEqual('POST ' + cIssueReactions + ' | DELETE ' + cIssueReactions + '/5000000007', Calls);
end;

procedure TAtlasGitHubReactionsTests.ReactPostsToComment;
begin
  FTransport.Answer('POST', cCommentReactions, 201, '{"id":1,"content":"heart"}');
  Assert.IsTrue(React(cCommentId, 'heart', '', True).Succeeded);
  Assert.AreEqual('POST ' + cCommentReactions, Calls);
  Assert.AreEqual('{"content":"heart"}', FTransport.Bodies[0]);
end;

procedure TAtlasGitHubReactionsTests.KnownIdIsDeletedAtOnce;
begin
  FTransport.Answer('DELETE', cCommentReactions + '/42', 204, '');
  Assert.IsTrue(React(cCommentId, 'heart', '42', False).Succeeded);
  Assert.AreEqual('DELETE ' + cCommentReactions + '/42', Calls);
end;

procedure TAtlasGitHubReactionsTests.EnterpriseUsesItsServer;
const
  cUrl = 'https://git.firma.de/api/v3/repos/beispiel/atlas/issues/753/reactions';
begin
  FTransport.Answer('POST', cUrl, 201, '{"id":1}');
  Assert.IsTrue(TAtlasGitHubReactions.Vote(Call('https://git.firma.de/'), '#753', True).Succeeded);
  Assert.AreEqual('POST ' + cUrl, Calls);
end;

procedure TAtlasGitHubReactionsTests.RejectionKeepsMessage;
var
  mResult: TAtlasTrackerWriteResult;
begin
  FTransport.Answer('POST', cIssueReactions, 403, '{"message":"Unable to create reaction because issue is locked."}');
  mResult := TAtlasGitHubReactions.Vote(Call, '#753', False);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mResult.Error);
  Assert.AreEqual(403, mResult.Status);
  Assert.AreEqual('Unable to create reaction because issue is locked.', mResult.Message);
  Assert.AreEqual('POST ' + cIssueReactions, Calls);
end;

procedure TAtlasGitHubReactionsTests.MissingIdIsInvalid;
begin
  FTransport.Answer('POST', cIssueReactions, 200, '{}');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid,
    TAtlasGitHubReactions.Vote(Call, '#753', False).Error);
  Assert.AreEqual('POST ' + cIssueReactions, Calls);
end;

procedure TAtlasGitHubReactionsTests.UnknownCommentIsInvalid;
begin
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, React('', 'heart', '', True).Error);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, React('1/../2', 'heart', '', True).Error);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, React(cCommentId, '', '', True).Error);
  Assert.AreEqual('', Calls);
end;

procedure TAtlasGitHubReactionsTests.WithoutTargetIsNotConfigured;
begin
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured,
    TAtlasGitHubReactions.Vote(Call, 'abc', True).Error);
  Assert.AreEqual('', Calls);
  FKeep := nil;
  FTransport := nil;
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured,
    TAtlasGitHubReactions.Vote(Call, '#753', True).Error);
end;

procedure TAtlasGitHubReactionsTests.ListReadsVotes;
var
  mIssues: TArray<TAtlasTrackerIssue>;
begin
  Assert.IsTrue(TAtlasGitHubParse.ParseIssues(Fixture('GitHub', 'search-issues.json'), '', 20, mIssues));
  Assert.AreEqual(4, mIssues[0].Votes);
  Assert.AreEqual(0, mIssues[1].Votes);
end;

procedure TAtlasGitHubReactionsTests.CommentsReadIdAndCounts;
var
  mComments: TArray<TAtlasTrackerComment>;
begin
  Assert.IsTrue(TAtlasGitHubParse.ParseComments(Fixture('GitHub', 'issue-comments.json'), '', mComments));
  Assert.AreEqual(cCommentId, mComments[0].Id);
  Assert.AreEqual('+1=11 heart=1', DescribeAll(mComments[0].Reactions));
  Assert.AreEqual('3000000002', mComments[1].Id);
  Assert.AreEqual('', DescribeAll(mComments[1].Reactions));
  Assert.IsTrue(TAtlasGitHubParse.ParseComments('[{"body":"alt"}]', '', mComments));
  Assert.AreEqual('', mComments[0].Id, 'ohne ID unbekannt');
end;

procedure TAtlasGitHubReactionsTests.AnswerIssue;
begin
  // Längere Anfänge zuerst: Der Transport nimmt den ersten passenden.
  FTransport.Answer('GET', cIssues + '753/comments', 200, Fixture('GitHub', 'issue-comments.json'));
  FTransport.Answer('GET', cIssues + '753/', 404, '');
  FTransport.Answer('GET', cIssues + '753', 200, Fixture('GitHub', 'issue-details.json'));
end;

function TAtlasGitHubReactionsTests.Details(AComments, AOwn: Boolean): TAtlasTrackerDetails;
var
  mProvider: IAtlasTrackerProvider;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsTrue(mProvider.Details(Call.WithOwn(AOwn), '#753', AComments, Result, mError));
end;

procedure TAtlasGitHubReactionsTests.DetailsWithCommentsAskGraphQl;
var
  mDetails: TAtlasTrackerDetails;
begin
  AnswerIssue;
  FTransport.Answer('POST', cGraphQl, 200, Fixture('GitHub', 'issue-reactions.json'));
  mDetails := Details(True, True);
  Assert.IsTrue(mDetails.Votes.Own);
  Assert.AreEqual(3, mDetails.Votes.Count);
  Assert.AreEqual('+1=12(anna,ben) heart=1*(marco) party=1(ben)', DescribeAll(mDetails.Comments[0].Reactions));
  Assert.AreEqual(1, Integer(Length(FTransport.Bodies)), 'eine Abfrage je Laden');
  Assert.IsTrue(Pos('"owner":"beispiel"', FTransport.Bodies[0]) > 0);
end;

procedure TAtlasGitHubReactionsTests.DetailsWithCommentsKeepRest;
var
  mDetails: TAtlasTrackerDetails;
begin
  AnswerIssue;
  FTransport.Answer('POST', cGraphQl, 200, Fixture('GitHub', 'issue-reactions.json'));
  mDetails := Details(True);
  Assert.AreEqual('+1=11 heart=1', DescribeAll(mDetails.Comments[0].Reactions));
  Assert.AreEqual(0, Integer(Length(FTransport.Bodies)));
end;

procedure TAtlasGitHubReactionsTests.DetailsWithoutCommentsKeepRest;
var
  mDetails: TAtlasTrackerDetails;
begin
  AnswerIssue;
  FTransport.Answer('POST', cGraphQl, 200, Fixture('GitHub', 'issue-reactions.json'));
  mDetails := Details(False);
  Assert.IsTrue(mDetails.Votes.Known);
  Assert.AreEqual(2, mDetails.Votes.Count);
  Assert.IsFalse(mDetails.Votes.Own);
  Assert.AreEqual(0, Integer(Length(FTransport.Bodies)));
end;

procedure TAtlasGitHubReactionsTests.DetailsWithoutCommentsAskForOwn;
var
  mDetails: TAtlasTrackerDetails;
  mQuery: string;
begin
  AnswerIssue;
  FTransport.Answer('POST', cGraphQl, 200, Fixture('GitHub', 'issue-reactions.json'));
  mDetails := Details(False, True);
  Assert.IsTrue(mDetails.Votes.Own);
  Assert.AreEqual(3, mDetails.Votes.Count);
  Assert.AreEqual(1, Integer(Length(FTransport.Bodies)));
  Assert.AreEqual(0, Pos('comments(', FTransport.Bodies[0]), 'keine Kommentare gefragt');
  mQuery := TAtlasGitHubReactions.Query(753, False);
  Assert.IsTrue(Pos('viewerHasReacted', mQuery) > 0);
  Assert.AreEqual(mQuery.CountChar('{'), mQuery.CountChar('}'), 'Klammern gehen auf');
end;

procedure TAtlasGitHubReactionsTests.DetailsSurviveGraphQlFailure;
var
  mDetails: TAtlasTrackerDetails;
begin
  AnswerIssue;
  FTransport.Answer('POST', cGraphQl, 401, '{"message":"Bad credentials"}');
  mDetails := Details(True, True);
  Assert.AreEqual(2, mDetails.Votes.Count);
  Assert.AreEqual('+1=11 heart=1', DescribeAll(mDetails.Comments[0].Reactions));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubReactionsTests);

end.
