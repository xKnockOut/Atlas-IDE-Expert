/// <summary>Tests für Stimmen und Reaktionen bei YouTrack (#2457): Lesen, Zusammenfassen und Schreiben.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackReactions.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Stimmen des Issues, Reaktionen der Kommentare und die Anfragen beim Schreiben.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackReactionsTests = class
  public
    /// <summary>Gefragt werden Stimmen, Urheber und Reaktionen; in der Liste nur die Zahl.</summary>
    [Test]
    procedure RequestedFields;
    /// <summary>Zahl, eigene Stimme und eigenes Issue; ohne Zahl unbekannt.</summary>
    [Test]
    procedure VotesOfIssue;
    /// <summary>Eigene Stimme nur an einem Duplikat; auch hier abgestimmt oder ohne Personen gilt sie als eigene.
    /// </summary>
    [Test]
    procedure VoteOnDuplicate;
    /// <summary>Sicher ist die eigene Stimme mit „voters“, das eigene Issue mit dem Anmeldenamen.</summary>
    [Test]
    procedure VotesTellWhatIsKnown;
    /// <summary>Die Liste trägt die Zahl der Stimmen.</summary>
    [Test]
    procedure VotesInList;
    /// <summary>Je Name eine Reaktion in der Reihenfolge des Trackers, auch unbekannte Namen.</summary>
    [Test]
    procedure ReactionsAreGrouped;
    /// <summary>Eigene Reaktion mit ihrer ID; ohne Anmeldename keine.</summary>
    [Test]
    procedure OwnReaction;
    /// <summary>Namen der Personen sind begrenzt, die Zahl nicht.</summary>
    [Test]
    procedure PeopleAreLimited;
    /// <summary>Laden mit Kommentaren fragt einmal nach dem Anmeldenamen, ohne Kommentare nicht.</summary>
    [Test]
    procedure DetailsAskForLogin;
    /// <summary>Ohne Kommentare fragt das Laden nach dem Anmeldenamen, wenn der Aufrufer Eigenes wissen will.</summary>
    [Test]
    procedure DetailsAskForLoginWithoutComments;
    /// <summary>Scheitert die Frage nach dem Anmeldenamen, bleibt alles außer dem Eigenen.</summary>
    [Test]
    procedure DetailsWithoutLogin;
    /// <summary>Abstimmen und Zurücknehmen als Befehl in der Sprache des Servers; ohne bekannte zuerst auf Englisch.
    /// </summary>
    [Test]
    procedure VoteIsCommand;
    /// <summary>Lehnt YouTrack den Befehl als ungültig ab, folgt einmal der in der anderen Sprache.</summary>
    [Test]
    procedure VoteTriesOtherLanguage;
    /// <summary>Andere Ablehnungen und ein Netzfehler gelten sofort, ohne zweiten Versuch.</summary>
    [Test]
    procedure VoteStopsAtOtherRejections;
    /// <summary>Reagieren per POST, Entfernen per DELETE mit der eigenen ID.</summary>
    [Test]
    procedure ReactPostsAndDeletes;
    /// <summary>Ablehnungen tragen Status und Meldung von YouTrack.</summary>
    [Test]
    procedure RejectionsCarryMessage;
    /// <summary>Ungültige Kennungen, fehlender Name und unbekannte eigene Reaktion senden nichts.</summary>
    [Test]
    procedure InvalidInputSendsNothing;
    /// <summary>Auswahl: häufige zuerst, jeder Name einmal.</summary>
    [Test]
    procedure NamesForChoice;
    /// <summary>Der Anbieter bietet die Fähigkeit an, auch von einer anderen aus.</summary>
    [Test]
    procedure ProviderOffersReactions;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Reactions,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackParse,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackReactions,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Attach;

type
  /// <summary>YouTrack, das nur einen Befehl kennt und jeden anderen mit 400 ablehnt.</summary>
  TCommandTransport = class(TNoReadTransport, IAtlasCiSend)
  strict private
    /// <summary>Der bekannte Befehl.</summary>
    FKnown: string;
  public
    /// <summary>Gesendete Inhalte.</summary>
    Bodies: TArray<string>;
    /// <summary>Server, der nur AKnown kennt.</summary>
    constructor Create(const AKnown: string);
    /// <summary>Gibt die Aufzeichnung frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer; out AResponse: TAtlasCiResponse): Boolean;
  end;

const
  /// <summary>Server von YouTrackTarget.</summary>
  cServer = 'https://beispiel.youtrack.cloud';
  /// <summary>Issue der Tests.</summary>
  cIssue = cServer + '/api/issues/ATL-7';
  /// <summary>Reaktionen des ersten Kommentars.</summary>
  cReactions = cIssue + '/comments/4-17/reactions';
  /// <summary>Befehle.</summary>
  cCommands = cServer + '/api/commands';
  /// <summary>Frage nach dem Anmeldenamen.</summary>
  cMe = cServer + '/api/users/me';
  /// <summary>Zeitgrenze der Aufrufe.</summary>
  cTimeoutMs = 5000;

/// <summary>Aufruf über ATransport beim Projekt ATL.</summary>
function CallOf(const ATransport: IAtlasCiTransport): TAtlasTrackerCall;
begin
  Result := TAtlasTrackerCall.Create(YouTrackTarget, ATransport, cTimeoutMs);
end;

/// <summary>Beispiel-Issue mit drei Kommentaren, gelesen für den Benutzer AMe.</summary>
function Sample(const AMe: string): TAtlasTrackerDetails;
begin
  Assert.IsTrue(TAtlasYouTrackParse.ParseDetails(Fixture('YouTrack', 'issue-reactions.json'), AMe, YouTrackTarget,
    True, Result));
end;

/// <summary>Issue aus AParts (Eigenschaften mit Komma davor), gelesen für den Benutzer marco.</summary>
function VotesWith(const AParts: string): TAtlasTrackerVotes;
var
  mDetails: TAtlasTrackerDetails;
begin
  Assert.IsTrue(TAtlasYouTrackParse.ParseDetails('{"idReadable":"ATL-7"' + AParts + '}', 'marco', YouTrackTarget,
    False, mDetails));
  Result := mDetails.Votes;
end;

/// <summary>Stimmen als „bekannt Zahl eigene meins“.</summary>
function VotesText(const AVotes: TAtlasTrackerVotes): string;
begin
  Result := Format('%s %d %s %s', [BoolToStr(AVotes.Known, True), AVotes.Count, BoolToStr(AVotes.Own, True),
    BoolToStr(AVotes.Mine, True)]);
end;

/// <summary>Reaktionen als „Name Zahl (Personen) ID der eigenen“, mit „|“.</summary>
function ReactionsText(const AReactions: TArray<TAtlasTrackerReaction>): string;
var
  mReaction: TAtlasTrackerReaction;
begin
  Result := '';
  for mReaction in AReactions do
  begin
    Result := Result + Format('%s %d (%s)', [mReaction.Name, mReaction.Count, string.Join(', ', mReaction.People)]);
    if mReaction.Own then
    begin
      Result := Result + ' ' + mReaction.OwnId;
    end;
    Result := Result + '|';
  end;
end;

/// <summary>Fähigkeit des Anbieters.</summary>
function Reactions: IAtlasTrackerReactions;
var
  mProvider: IAtlasTrackerProvider;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerReactions, Result), 'IAtlasTrackerReactions');
end;

/// <summary>Kommentar mit der ID AId.</summary>
function CommentOf(const AId: string): TAtlasTrackerComment;
begin
  Result := Default(TAtlasTrackerComment);
  Result.Id := AId;
end;

/// <summary>Reaktion AName, die eigene mit der ID AOwnId.</summary>
function ReactionOf(const AName, AOwnId: string): TAtlasTrackerReaction;
begin
  Result := Default(TAtlasTrackerReaction);
  Result.Name := AName;
  Result.Own := AOwnId <> '';
  Result.OwnId := AOwnId;
end;

/// <summary>Inhalt des Befehls ACommand für ATL-7.</summary>
function CommandBody(const ACommand: string): string;
begin
  // Umlaute stehen im JSON als \u00XX; die Form selbst prüft VoteIsCommand wörtlich.
  Result := TAtlasYouTrackBodies.CommandJson('ATL-7', ACommand, '');
end;

/// <summary>Stimmt am Server der Sprache ALanguage ab, der nur den Befehl AKnown kennt; ASent sind die gesendeten
/// Inhalte, durch „|“ getrennt.</summary>
function VotedAt(const ALanguage, AKnown: string; AOn: Boolean; out ASent: string): TAtlasTrackerWriteResult;
var
  mTransport: TCommandTransport;
  mKeep: IAtlasCiTransport;
  mCall: TAtlasTrackerCall;
begin
  mTransport := TCommandTransport.Create(AKnown);
  mKeep := mTransport;
  mCall := CallOf(mKeep);
  mCall.Target.Language := ALanguage;
  Result := Reactions.Vote(mCall, 'ATL-7', AOn);
  ASent := string.Join('|', mTransport.Bodies);
end;

{ TCommandTransport }

constructor TCommandTransport.Create(const AKnown: string);
begin
  inherited Create;
  FKnown := AKnown;
end;

destructor TCommandTransport.Destroy;
begin
  Bodies := nil;
  inherited Destroy;
end;

function TCommandTransport.Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer;
  out AResponse: TAtlasCiResponse): Boolean;
begin
  AResponse := TAtlasCiResponse.Failed(TAtlasCiFetchError.None);
  AResponse.Status := TAtlasHttpStatus.cOk;
  if ABody <> CommandBody(FKnown) then
  begin
    AResponse.Status := TAtlasHttpStatus.cBadRequest;
    AResponse.Text := '{"error":"bad_request","error_description":"Versuch ' + IntToStr(Length(Bodies) + 1) + '"}';
  end;
  Bodies := Bodies + [ABody];
  Result := True;
end;

{ TAtlasYouTrackReactionsTests }

procedure TAtlasYouTrackReactionsTests.RequestedFields;
var
  mUrl: string;
begin
  mUrl := TAtlasYouTrackApi.DetailsUrl(YouTrackTarget, 'ATL-7', True);
  Assert.IsTrue(mUrl.Contains(TTextUris.PercentEncode(
    ',votes,voters(hasVote,original(login),duplicate(user(login))),reporter(login)')), mUrl);
  Assert.IsTrue(mUrl.Contains(TTextUris.PercentEncode('comments(id,')), mUrl);
  Assert.IsTrue(mUrl.Contains(TTextUris.PercentEncode('reactions(id,reaction,author(login,fullName))')), mUrl);
  Assert.IsFalse(TAtlasYouTrackApi.DetailsUrl(YouTrackTarget, 'ATL-7', False).Contains('reactions'));
  mUrl := TAtlasYouTrackApi.IssuesUrl(YouTrackTarget, 20);
  Assert.IsTrue(mUrl.Contains(TTextUris.PercentEncode(',votes')), mUrl);
  Assert.IsFalse(mUrl.Contains('voters'), 'die Liste braucht nur die Zahl');
end;

procedure TAtlasYouTrackReactionsTests.VotesOfIssue;
begin
  Assert.AreEqual('True 7 True True', VotesText(Sample('marco').Votes), 'eigenes Issue ohne Groß-/Kleinschreibung');
  Assert.AreEqual('True 7 True False', VotesText(Sample('anna').Votes));
  Assert.AreEqual('True 7 True False', VotesText(Sample('').Votes), 'ohne Anmeldenamen nicht „meins“');
  Assert.AreEqual(7, Sample('').Issue.Votes);
  Assert.AreEqual('True 0 False False', VotesText(VotesWith(',"votes":0,"voters":{"hasVote":false}')));
  Assert.AreEqual('True 2 False False', VotesText(VotesWith(',"votes":2,"voters":null,"reporter":null')));
  Assert.AreEqual('False 0 False False', VotesText(VotesWith('')), 'nicht geliefert');
  Assert.AreEqual('False 0 False False', VotesText(VotesWith(',"votes":null')));
  Assert.AreEqual('True 0 False False', VotesText(VotesWith(',"votes":-3')), 'nie negativ');
end;

procedure TAtlasYouTrackReactionsTests.VoteOnDuplicate;
const
  cVoters = ',"votes":3,"voters":{"hasVote":%s,"original":[%s],"duplicate":[{"user":{"login":"%s"}}]}';
begin
  Assert.IsTrue(VotesWith(Format(cVoters, ['true', '{"login":"anna"}', 'Marco'])).OnDuplicate);
  Assert.IsTrue(VotesWith(Format(cVoters, ['true', '{"login":"anna"}', 'Marco'])).Own, 'YouTrack zählt sie mit');
  Assert.IsFalse(VotesWith(Format(cVoters, ['true', '{"login":"marco"}', 'marco'])).OnDuplicate, 'auch hier');
  Assert.IsFalse(VotesWith(Format(cVoters, ['true', '{"login":"anna"}', 'ben'])).OnDuplicate, 'nicht genannt');
  Assert.IsFalse(VotesWith(Format(cVoters, ['false', '', 'marco'])).OnDuplicate, 'nicht abgestimmt');
  Assert.IsFalse(VotesWith(',"votes":3,"voters":{"hasVote":true}').OnDuplicate, 'ohne Recht auf die Personen');
end;

procedure TAtlasYouTrackReactionsTests.VotesTellWhatIsKnown;
begin
  Assert.IsTrue(VotesWith(',"votes":3,"voters":{"hasVote":false}').OwnKnown);
  Assert.IsFalse(VotesWith(',"votes":3,"voters":null').OwnKnown);
  Assert.IsFalse(VotesWith(',"votes":3,"voters":{}').OwnKnown);
  Assert.IsTrue(Sample('marco').Votes.MineKnown);
  Assert.IsFalse(Sample('').Votes.MineKnown);
end;

procedure TAtlasYouTrackReactionsTests.VotesInList;
var
  mIssues: TArray<TAtlasTrackerIssue>;
begin
  Assert.IsTrue(TAtlasYouTrackParse.ParseIssues('[{"idReadable":"ATL-7","votes":3},{"idReadable":"ATL-8"},' +
    '{"idReadable":"ATL-9","votes":-1}]', cServer, 20, mIssues));
  Assert.AreEqual('3 0 0', Format('%d %d %d', [mIssues[0].Votes, mIssues[1].Votes, mIssues[2].Votes]));
end;

procedure TAtlasYouTrackReactionsTests.ReactionsAreGrouped;
var
  mDetails: TAtlasTrackerDetails;
begin
  mDetails := Sample('');
  Assert.AreEqual(3, Integer(Length(mDetails.Comments)));
  Assert.AreEqual('4-17 4-18 4-19', mDetails.Comments[0].Id + ' ' + mDetails.Comments[1].Id + ' ' +
    mDetails.Comments[2].Id);
  Assert.AreEqual('thumbs-up 3 (Ben Kurz, Marco B.)|red-heart 1 (Anna Berger)|party-blob 1 (carl)|',
    ReactionsText(mDetails.Comments[0].Reactions));
  Assert.AreEqual(0, Integer(Length(mDetails.Comments[1].Reactions)));
  Assert.AreEqual(0, Integer(Length(mDetails.Comments[2].Reactions)), 'ohne „reactions“');
end;

procedure TAtlasYouTrackReactionsTests.OwnReaction;
begin
  Assert.AreEqual('thumbs-up 3 (Ben Kurz, Marco B.) 251-3|red-heart 1 (Anna Berger)|party-blob 1 (carl)|',
    ReactionsText(Sample('MARCO').Comments[0].Reactions));
  Assert.AreEqual('thumbs-up 3 (Ben Kurz, Marco B.)|red-heart 1 (Anna Berger) 251-2|party-blob 1 (carl)|',
    ReactionsText(Sample('anna').Comments[0].Reactions));
  Assert.AreEqual('Anna Berger', Sample('anna').Comments[0].Reactions[1].OwnName, 'Name wie in People');
  Assert.AreEqual('', Sample('anna').Comments[0].Reactions[0].OwnName);
end;

procedure TAtlasYouTrackReactionsTests.PeopleAreLimited;
const
  cAll = TAtlasYouTrackReactions.cMaxPeople + 3;
var
  mJson: string;
  mIndex: Integer;
  mDetails: TAtlasTrackerDetails;
begin
  mJson := '';
  for mIndex := 1 to cAll do
  begin
    mJson := mJson + Format(',{"id":"251-%0:d","reaction":"joy","author":{"login":"b%0:d"}}', [mIndex]);
  end;
  Assert.IsTrue(TAtlasYouTrackParse.ParseDetails('{"idReadable":"ATL-7","comments":[{"id":"4-1","reactions":[' +
    mJson.Substring(1) + ']}]}', 'b' + IntToStr(cAll), YouTrackTarget, True, mDetails));
  Assert.AreEqual(cAll, mDetails.Comments[0].Reactions[0].Count);
  Assert.AreEqual(TAtlasYouTrackReactions.cMaxPeople, Integer(Length(mDetails.Comments[0].Reactions[0].People)));
  Assert.AreEqual('251-' + IntToStr(cAll), mDetails.Comments[0].Reactions[0].OwnId, 'auch jenseits der Grenze');
end;

procedure TAtlasYouTrackReactionsTests.DetailsAskForLogin;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mDetails: TAtlasTrackerDetails;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('GET', cIssue, 200, Fixture('YouTrack', 'issue-reactions.json'));
  mTransport.Answer('GET', cMe, 200, Fixture('YouTrack', 'users-me.json'));
  Assert.IsTrue(mProvider.Details(CallOf(mKeep).WithOwn(True), 'ATL-7', True, mDetails, mError));
  Assert.AreEqual(2, Integer(Length(mTransport.Calls)));
  Assert.AreEqual('GET ' + cMe + '?fields=login', mTransport.Calls[1]);
  Assert.AreEqual('True 7 True True', VotesText(mDetails.Votes));
  Assert.AreEqual('251-3', mDetails.Comments[0].Reactions[0].OwnId);
  Assert.IsTrue(mProvider.Details(CallOf(mKeep), 'ATL-7', False, mDetails, mError));
  Assert.AreEqual(3, Integer(Length(mTransport.Calls)), 'ohne Kommentare keine Zusatzabfrage');
  Assert.AreEqual('True 7 True False', VotesText(mDetails.Votes));
  Assert.IsTrue(mProvider.Details(CallOf(mKeep), 'ATL-7', True, mDetails, mError));
  Assert.AreEqual(4, Integer(Length(mTransport.Calls)), 'mit Kommentaren nur, wer danach fragt');
end;

procedure TAtlasYouTrackReactionsTests.DetailsAskForLoginWithoutComments;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mDetails: TAtlasTrackerDetails;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('GET', cIssue, 200, Fixture('YouTrack', 'issue-reactions.json'));
  mTransport.Answer('GET', cMe, 200, Fixture('YouTrack', 'users-me.json'));
  Assert.IsTrue(mProvider.Details(CallOf(mKeep).WithOwn(True), 'ATL-7', False, mDetails, mError));
  Assert.AreEqual(2, Integer(Length(mTransport.Calls)));
  Assert.AreEqual('True 7 True True', VotesText(mDetails.Votes), 'eigenes Issue');
end;

procedure TAtlasYouTrackReactionsTests.DetailsWithoutLogin;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mDetails: TAtlasTrackerDetails;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('GET', cIssue, 200, Fixture('YouTrack', 'issue-reactions.json'));
  mTransport.Answer('GET', cMe, 401, Fixture('YouTrack', 'users-me-401.json'));
  Assert.IsTrue(mProvider.Details(CallOf(mKeep).WithOwn(True), 'ATL-7', True, mDetails, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual('True 7 True False', VotesText(mDetails.Votes));
  Assert.IsFalse(mDetails.Comments[0].Reactions[0].Own);
  Assert.AreEqual(3, mDetails.Comments[0].Reactions[0].Count);
end;

procedure TAtlasYouTrackReactionsTests.VoteIsCommand;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mSent: string;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('POST', cCommands, 200, '{"$type":"CommandList"}');
  Assert.IsTrue(Reactions.Vote(CallOf(mKeep), ' ATL-7 ', True).Succeeded);
  Assert.IsTrue(Reactions.Vote(CallOf(mKeep), 'ATL-7', False).Succeeded);
  Assert.AreEqual('POST ' + cCommands + '|POST ' + cCommands, string.Join('|', mTransport.Calls));
  Assert.AreEqual('{"query":"vote","issues":[{"idReadable":"ATL-7"}]}|' +
    '{"query":"unvote","issues":[{"idReadable":"ATL-7"}]}', string.Join('|', mTransport.Bodies));
  Assert.IsTrue(VotedAt('en', 'vote', True, mSent).Succeeded);
  Assert.AreEqual(CommandBody('vote'), mSent, 'englisch');
  Assert.IsTrue(VotedAt('de_DE', 'Stimme abgeben', True, mSent).Succeeded);
  Assert.AreEqual(CommandBody('Stimme abgeben'), mSent, 'deutsch');
  Assert.IsTrue(VotedAt('de', 'Stimme zurücknehmen', False, mSent).Succeeded);
  Assert.AreEqual(CommandBody('Stimme zurücknehmen'), mSent, 'zurück auf Deutsch');
end;

procedure TAtlasYouTrackReactionsTests.VoteTriesOtherLanguage;
var
  mSent: string;
  mResult: TAtlasTrackerWriteResult;
begin
  Assert.IsTrue(VotedAt('', 'Stimme abgeben', True, mSent).Succeeded, 'Sprache unbekannt');
  Assert.AreEqual(CommandBody('vote') + '|' + CommandBody('Stimme abgeben'), mSent);
  Assert.IsTrue(VotedAt('de', 'unvote', False, mSent).Succeeded, 'Sprache inzwischen umgestellt');
  Assert.AreEqual(CommandBody('Stimme zurücknehmen') + '|' + CommandBody('unvote'), mSent);
  mResult := VotedAt('de', 'nichts davon', True, mSent);
  Assert.AreEqual(CommandBody('Stimme abgeben') + '|' + CommandBody('vote'), mSent, 'jede Sprache einmal');
  Assert.AreEqual('400 Versuch 1', Format('%d %s', [mResult.Status, mResult.Message]), 'der Grund der ersten');
end;

procedure TAtlasYouTrackReactionsTests.VoteStopsAtOtherRejections;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('POST', cCommands, 403, '{"error":"Forbidden","error_description":"Kein Recht"}');
  Assert.AreEqual(403, Reactions.Vote(CallOf(mKeep), 'ATL-7', True).Status);
  Assert.AreEqual(1, Integer(Length(mTransport.Calls)));
end;

procedure TAtlasYouTrackReactionsTests.ReactPostsAndDeletes;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('POST', cReactions, 200, '{"id":"251-9","$type":"Reaction"}');
  mTransport.Answer('DELETE', cReactions, 200, '');
  Assert.IsTrue(Reactions.React(CallOf(mKeep), ' ATL-7 ', CommentOf('4-17'), ReactionOf('thumbs-up', ''),
    True).Succeeded);
  Assert.IsTrue(Reactions.React(CallOf(mKeep), 'ATL-7', CommentOf('4-17'), ReactionOf('thumbs-up', '251-3'),
    False).Succeeded);
  Assert.AreEqual('POST ' + cReactions + '?fields=id|DELETE ' + cReactions + '/251-3',
    string.Join('|', mTransport.Calls));
  Assert.AreEqual('{"reaction":"thumbs-up"}|', string.Join('|', mTransport.Bodies));
end;

procedure TAtlasYouTrackReactionsTests.RejectionsCarryMessage;
var
  mTransport: TFakeMethodTransport;
  mKeep: IAtlasCiTransport;
  mResult: TAtlasTrackerWriteResult;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('POST', cCommands, 400, '{"error":"bad_request","error_description":"Eigenes Issue"}');
  mTransport.Answer('POST', cReactions, 403, '{"error":"Forbidden","error_description":"Kein Recht"}');
  mTransport.Answer('DELETE', cReactions, 404, '{"error":"Not Found","error_description":"Schon entfernt"}');
  mResult := Reactions.Vote(CallOf(mKeep), 'ATL-7', True);
  Assert.AreEqual('400 Eigenes Issue', Format('%d %s', [mResult.Status, mResult.Message]));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mResult.Error);
  mResult := Reactions.React(CallOf(mKeep), 'ATL-7', CommentOf('4-17'), ReactionOf('joy', ''), True);
  Assert.AreEqual('403 Kein Recht', Format('%d %s', [mResult.Status, mResult.Message]));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mResult.Error);
  mResult := Reactions.React(CallOf(mKeep), 'ATL-7', CommentOf('4-17'), ReactionOf('joy', '251-3'), False);
  Assert.AreEqual('404 Schon entfernt', Format('%d %s', [mResult.Status, mResult.Message]));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, mResult.Error);
end;

procedure TAtlasYouTrackReactionsTests.InvalidInputSendsNothing;
var
  mTransport: TFakeMethodTransport;
  mKeep, mReadOnly: IAtlasCiTransport;
  mReactions: IAtlasTrackerReactions;
begin
  mTransport := TFakeMethodTransport.Create;
  mKeep := mTransport;
  mReactions := Reactions;
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured,
    mReactions.Vote(CallOf(mKeep), '../x', True).Error);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured,
    mReactions.React(CallOf(mKeep), '../x', CommentOf('4-17'), ReactionOf('joy', ''), True).Error);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured,
    mReactions.React(CallOf(mKeep), 'ATL-7', CommentOf(''), ReactionOf('joy', ''), True).Error, 'Kommentar ohne ID');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured,
    mReactions.React(CallOf(mKeep), 'ATL-7', CommentOf('..'), ReactionOf('joy', ''), True).Error);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured,
    mReactions.React(CallOf(mKeep), 'ATL-7', CommentOf('4-17'), ReactionOf(' ', ''), True).Error, 'ohne Namen');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound,
    mReactions.React(CallOf(mKeep), 'ATL-7', CommentOf('4-17'), ReactionOf('joy', ''), False).Error,
    'eigene Reaktion unbekannt');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound,
    mReactions.React(CallOf(mKeep), 'ATL-7', CommentOf('4-17'), ReactionOf('joy', '../1'), False).Error);
  Assert.AreEqual(0, Integer(Length(mTransport.Calls)));
  mReadOnly := TNotFoundTransport.Create;
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured,
    mReactions.React(CallOf(mReadOnly), 'ATL-7', CommentOf('4-17'), ReactionOf('joy', '251-3'), False).Error,
    'Transport nur zum Lesen');
end;

procedure TAtlasYouTrackReactionsTests.NamesForChoice;
var
  mNames: TArray<string>;
begin
  mNames := Reactions.ReactionNames;
  Assert.AreEqual('thumbs-up,thumbs-down,red-heart,clapping,congratulations,joy,surprised,tears,rocket,eyes,question,' +
    '100,ok,thanks,plus-one,minus-one,yes,no,glad', string.Join(',', mNames));
end;

procedure TAtlasYouTrackReactionsTests.ProviderOffersReactions;
var
  mReactions: IAtlasTrackerReactions;
  mAttach: IAtlasTrackerAttach;
begin
  mReactions := Reactions;
  Assert.IsTrue(Supports(mReactions, IAtlasTrackerAttach, mAttach));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackReactionsTests);

end.
