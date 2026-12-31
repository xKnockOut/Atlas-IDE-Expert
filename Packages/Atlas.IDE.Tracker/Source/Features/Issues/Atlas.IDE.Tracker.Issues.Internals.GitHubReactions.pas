/// <summary>Stimmen und Reaktionen eines GitHub-Issues lesen und schreiben.</summary>
/// <remarks>
/// GitHub-Teil von Stimmen und Reaktionen (#2457), ohne VCL:
/// - Stimmen sind bei GitHub die Reaktion „+1“ am Issue.
/// - Zahlen: "reactions" der REST-Antwort zu Issue und Kommentar (CountsOf, VotesOf).
/// - Eigene Reaktion und Personen nennt REST nicht. Load fragt sie je Laden mit einer GraphQL-Abfrage nach, für
///   dieselben Kommentare, die das Fenster zeigt (die neuesten). Zuordnung über die Adresse des Kommentars
///   (…#issuecomment-&lt;ID&gt;): "databaseId" ist in GraphQL nur 32 Bit groß. Scheitert die Abfrage (Token ohne
///   Recht, älterer Enterprise-Server), bleiben die Zahlen aus REST. Ohne geladene Kommentare fragt sie nur nach dem
///   Issue.
/// - Schreiben: POST …/reactions mit {"content": Name}. Gibt es die eigene Reaktion schon, antwortet GitHub mit 200
///   und ihrer ID; damit löscht DELETE …/reactions/&lt;ID&gt; auch ohne vorher bekannte ID.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubReactions;

interface

uses
  System.Diagnostics,
  System.JSON,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Stimmen und Reaktionen bei GitHub (Ablauf von IAtlasTrackerReactions).</summary>
  TAtlasGitHubReactions = class
  public const
    /// <summary>Reaktion, die am Issue als Stimme zählt.</summary>
    cVote = '+1';
    /// <summary>Höchstens so viele Personen je Reaktion (Tooltip).</summary>
    cMaxPeople = 10;
  public
    /// <summary>Alle Reaktionen von GitHub mit ihren REST-Namen, in der Reihenfolge von GitHub.</summary>
    class function Names: TArray<string>; static;
    /// <summary>Reaktionen aus "reactions" von AOwner (Issue bzw. Kommentar der REST-Antwort), nur mit Anzahl; leer
    /// ohne. Ein unbekannter Name bleibt.</summary>
    class function CountsOf(AOwner: TJSONObject): TArray<TAtlasTrackerReaction>; static;
    /// <summary>Stimmen aus "reactions" des Issues AIssue; Known = False ohne.</summary>
    class function VotesOf(AIssue: TJSONObject): TAtlasTrackerVotes; static;
    /// <summary>GraphQL-Abfrage zu Issue ANumber (Variablen owner, name), mit AComments samt seiner neuesten
    /// Kommentare.</summary>
    class function Query(ANumber: Integer; AComments: Boolean): string; static;
    /// <summary>Antwort AJson auf Query in ADetails übernehmen: Anzahl, eigene Reaktion und Personen von Issue und
    /// Kommentaren; was die Antwort nicht nennt, bleibt. False ohne Issue in der Antwort.</summary>
    class function Complete(const AJson: string; var ADetails: TAtlasTrackerDetails): Boolean; static;
    /// <summary>Query in der restlichen Zeit von ACall (seit AWatch) senden und mit Complete übernehmen; ohne Zeit,
    /// Schreibweg oder Antwort bleibt ADetails.</summary>
    class procedure Load(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch;
      var ADetails: TAtlasTrackerDetails); static;
    /// <summary>Siehe IAtlasTrackerReactions.Vote.</summary>
    class function Vote(const ACall: TAtlasTrackerCall; const AKey: string; AOn: Boolean): TAtlasTrackerWriteResult;
      static;
    /// <summary>Siehe IAtlasTrackerReactions.React. Der Kommentar steht bei GitHub ohne sein Issue; Invalid ohne
    /// lesbare Kommentar-ID.</summary>
    class function React(const ACall: TAtlasTrackerCall; const AComment: TAtlasTrackerComment;
      const AReaction: TAtlasTrackerReaction; AOn: Boolean): TAtlasTrackerWriteResult; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONObject und TJSONArray (H2443)
  System.SysUtils,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi,
  Atlas.IDE.Tracker.Issues.Internals.GitHubGraphQl,
  Atlas.IDE.Tracker.Issues.Internals.GitHubJson;

type
  /// <summary>Name einer Reaktion in REST und GraphQL.</summary>
  TReactionName = record
    /// <summary>Name in REST ("+1").</summary>
    Rest: string;
    /// <summary>Wert von ReactionContent ("THUMBS_UP").</summary>
    GraphQl: string;
  end;

const
  /// <summary>Reaktionen, wie GitHub sie zeigt.</summary>
  cNames: array[0..7] of TReactionName = (
    (Rest: TAtlasGitHubReactions.cVote; GraphQl: 'THUMBS_UP'),
    (Rest: '-1'; GraphQl: 'THUMBS_DOWN'),
    (Rest: 'laugh'; GraphQl: 'LAUGH'),
    (Rest: 'hooray'; GraphQl: 'HOORAY'),
    (Rest: 'confused'; GraphQl: 'CONFUSED'),
    (Rest: 'heart'; GraphQl: 'HEART'),
    (Rest: 'rocket'; GraphQl: 'ROCKET'),
    (Rest: 'eyes'; GraphQl: 'EYES'));
  /// <summary>Objekt mit den Reaktionen und Teil der Adressen.</summary>
  cReactions = 'reactions';
  /// <summary>Summe in "reactions", keine Reaktion.</summary>
  cTotal = 'total_count';
  /// <summary>Reaktionen von Issue und Kommentaren in GraphQL.</summary>
  cGroups = 'reactionGroups';
  /// <summary>Felder einer Gruppe; %d = Personen.</summary>
  cGroupsPart = cGroups + '{content viewerHasReacted reactors(first:%d){totalCount nodes{... on Actor{login}}}}';
  /// <summary>Kommentare; %d = Anzahl, %s = cGroupsPart.</summary>
  cCommentsPart = ' comments(last:%d){nodes{url %s}}';
  /// <summary>Abfrage; %d = Issue, %s = cGroupsPart und mit Kommentaren cCommentsPart.</summary>
  cQuery = 'query($owner:String!,$name:String!){repository(owner:$owner,name:$name){issue(number:%d){%s}}}';
  /// <summary>Vor der ID in der Adresse eines Kommentars.</summary>
  cCommentMark = '#issuecomment-';

/// <summary>REST-Name zum GraphQL-Wert AContent; ein unbekannter klein geschrieben.</summary>
function RestNameOf(const AContent: string): string;
var
  mName: TReactionName;
begin
  Result := LowerCase(TAtlasGitHubJson.Shorten(AContent, TAtlasTrackerTextLimits.cLabel));
  for mName in cNames do
  begin
    if mName.GraphQl = AContent then
    begin
      Result := mName.Rest;
    end;
  end;
end;

/// <summary>Anmeldenamen aus "nodes" von AReactors, ohne gelöschte Konten; höchstens cMaxPeople.</summary>
function PeopleOf(AReactors: TJSONObject): TArray<string>;
var
  mNode: TJSONObject;
  mLogin: string;
begin
  Result := nil;
  for mNode in TJsonRead.Objects(AReactors, 'nodes') do
  begin
    mLogin := TAtlasGitHubJson.LoginOf(mNode);
    if (mLogin <> '') and (Length(Result) < TAtlasGitHubReactions.cMaxPeople) then
    begin
      Result := Result + [mLogin];
    end;
  end;
end;

/// <summary>Reaktionen aus "reactionGroups" von AOwner, nur mit Anzahl, in AReactions; False ohne die Liste.
/// </summary>
function GroupsOf(AOwner: TJSONObject; out AReactions: TArray<TAtlasTrackerReaction>): Boolean;
var
  mGroup, mReactors: TJSONObject;
  mReaction: TAtlasTrackerReaction;
begin
  AReactions := nil;
  Result := TJsonRead.Items(AOwner, cGroups) <> nil;
  for mGroup in TJsonRead.Objects(AOwner, cGroups) do
  begin
    mReactors := TJsonRead.Obj(mGroup, 'reactors');
    mReaction := Default(TAtlasTrackerReaction);
    mReaction.Name := RestNameOf(TJsonRead.Text(mGroup, 'content'));
    mReaction.Count := TAtlasGitHubJson.IntOf(mReactors, 'totalCount');
    mReaction.Own := TJsonRead.Flag(mGroup, 'viewerHasReacted');
    mReaction.People := PeopleOf(mReactors);
    if (mReaction.Name <> '') and (mReaction.Count > 0) then
    begin
      AReactions := AReactions + [mReaction];
    end;
  end;
end;

/// <summary>Bekannte Stimmen aus den Reaktionen AReactions eines Issues.</summary>
function VotesFrom(const AReactions: TArray<TAtlasTrackerReaction>): TAtlasTrackerVotes;
var
  mReaction: TAtlasTrackerReaction;
begin
  Result := Default(TAtlasTrackerVotes);
  Result.Known := True;
  for mReaction in AReactions do
  begin
    if mReaction.Name = TAtlasGitHubReactions.cVote then
    begin
      Result.Count := mReaction.Count;
      Result.Own := mReaction.Own;
    end;
  end;
end;

/// <summary>ID des Kommentars aus seiner Adresse AUrl; '' ohne.</summary>
function CommentIdOf(const AUrl: string): string;
var
  mAt: Integer;
begin
  Result := '';
  mAt := Pos(cCommentMark, AUrl);
  if mAt > 0 then
  begin
    Result := Copy(AUrl, mAt + Length(cCommentMark), MaxInt);
  end;
end;

/// <summary>Reaktionen des Kommentars AComment aus GraphQL an den Kommentar mit derselben ID in AComments.</summary>
procedure CompleteComment(AComment: TJSONObject; var AComments: TArray<TAtlasTrackerComment>);
var
  mId: string;
  mReactions: TArray<TAtlasTrackerReaction>;
  mIndex: Integer;
begin
  mId := CommentIdOf(TJsonRead.Text(AComment, 'url'));
  if (mId = '') or not GroupsOf(AComment, mReactions) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(AComments) do
  begin
    if AComments[mIndex].Id = mId then
    begin
      AComments[mIndex].Reactions := mReactions;
    end;
  end;
end;

/// <summary>Positive Zahl AText (ID); 0 bei anderem Text.</summary>
function IdOfText(const AText: string): Int64;
begin
  if not TryStrToInt64(AText, Result) or (Result < 0) then
  begin
    Result := 0;
  end;
end;

/// <summary>"id" der Antwort AJson auf einen POST; 0 ohne.</summary>
function IdOfAnswer(const AJson: string): Int64;
var
  mRoot: TJSONObject;
begin
  mRoot := TJsonRead.ParseObjectOrEmpty(AJson);
  try
    Result := TJsonRead.Int64Or(mRoot, 'id', 0);
  finally
    mRoot.Free;
  end;
end;

/// <summary>Inhalt eines POST: {"content": AName}.</summary>
function ContentJson(const AName: string): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  mRoot.AddPair('content', AName);
  Result := TJsonBuild.TextAndFree(mRoot);
end;

/// <summary>Reaktion AReaction unter AUrl (…/reactions) setzen bzw. entfernen; ohne bekannte ID nennt sie der POST.
/// </summary>
function SendReaction(const ACall: TAtlasTrackerCall; const AUrl: string; const AReaction: TAtlasTrackerReaction;
  AOn: Boolean): TAtlasTrackerWriteResult;
var
  mSend: IAtlasCiSend;
  mWatch: TStopwatch;
  mResponse: TAtlasCiResponse;
  mId: Int64;
begin
  if (AUrl = '') or not Supports(ACall.Transport, IAtlasCiSend, mSend) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  mWatch := TStopwatch.StartNew;
  mId := IdOfText(AReaction.OwnId);
  if AOn or (mId = 0) then
  begin
    Result := TAtlasGitHubApi.WriteResult(mSend.Send('POST', AUrl, ContentJson(AReaction.Name), ACall.TimeoutMs,
      mResponse), mResponse);
    if AOn or not Result.Succeeded then
    begin
      Exit;
    end;
    mId := IdOfAnswer(mResponse.Text);
    if mId <= 0 then
    begin
      Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, mResponse.Status, ''));
    end;
  end;
  Result := TAtlasGitHubApi.WriteResult(mSend.Send('DELETE', AUrl + '/' + IntToStr(mId), '',
    TAtlasGitHubApi.Remaining(mWatch, ACall.TimeoutMs), mResponse), mResponse);
end;

{ TAtlasGitHubReactions }

class function TAtlasGitHubReactions.Names: TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(cNames));
  for mIndex := 0 to High(cNames) do
  begin
    Result[mIndex] := cNames[mIndex].Rest;
  end;
end;

class function TAtlasGitHubReactions.CountsOf(AOwner: TJSONObject): TArray<TAtlasTrackerReaction>;
var
  mCounts: TJSONObject;
  mPair: TJSONPair;
  mReaction: TAtlasTrackerReaction;
begin
  Result := nil;
  mCounts := TJsonRead.Obj(AOwner, cReactions);
  if mCounts = nil then
  begin
    Exit;
  end;
  for mPair in mCounts do
  begin
    mReaction := Default(TAtlasTrackerReaction);
    mReaction.Name := mPair.JsonString.Value;
    mReaction.Count := TAtlasGitHubJson.IntOf(mCounts, mReaction.Name);
    if (mReaction.Name <> cTotal) and (mReaction.Count > 0) then
    begin
      mReaction.Name := TAtlasGitHubJson.Shorten(mReaction.Name, TAtlasTrackerTextLimits.cLabel);
      Result := Result + [mReaction];
    end;
  end;
end;

class function TAtlasGitHubReactions.VotesOf(AIssue: TJSONObject): TAtlasTrackerVotes;
begin
  Result := VotesFrom(CountsOf(AIssue));
  Result.Known := TJsonRead.Obj(AIssue, cReactions) <> nil;
end;

class function TAtlasGitHubReactions.Query(ANumber: Integer; AComments: Boolean): string;
var
  mGroups: string;
begin
  mGroups := Format(cGroupsPart, [cMaxPeople], TFormatSettings.Invariant);
  if AComments then
  begin
    mGroups := mGroups + Format(cCommentsPart, [TAtlasTrackerDetails.cMaxComments, mGroups],
      TFormatSettings.Invariant);
  end;
  Result := Format(cQuery, [ANumber, mGroups], TFormatSettings.Invariant);
end;

class function TAtlasGitHubReactions.Complete(const AJson: string; var ADetails: TAtlasTrackerDetails): Boolean;
var
  mRoot: TJSONObject;
  mIssue, mComment: TJSONObject;
  mReactions: TArray<TAtlasTrackerReaction>;
begin
  mRoot := TJsonRead.ParseObjectOrEmpty(AJson);
  try
    mIssue := TAtlasGitHubGraphQl.ObjectAt(mRoot, ['data', 'repository', 'issue']);
    Result := mIssue <> nil;
    if GroupsOf(mIssue, mReactions) then
    begin
      ADetails.Votes := VotesFrom(mReactions);
      ADetails.Votes.OwnKnown := True;
    end;
    for mComment in TJsonRead.Objects(TJsonRead.Obj(mIssue, 'comments'), 'nodes') do
    begin
      CompleteComment(mComment, ADetails.Comments);
    end;
  finally
    mRoot.Free;
  end;
end;

class procedure TAtlasGitHubReactions.Load(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch;
  var ADetails: TAtlasTrackerDetails);
var
  mSend: IAtlasCiSend;
  mOwner, mName: string;
  mReply: TAtlasGitHubGraphQlReply;
begin
  if (TAtlasGitHubApi.Remaining(AWatch, ACall.TimeoutMs) <= 0)
    or not Supports(ACall.Transport, IAtlasCiSend, mSend) then
  begin
    Exit;
  end;
  TAtlasGitHubGraphQl.SplitProject(ACall.Target.Project, mOwner, mName);
  if TAtlasGitHubGraphQl.Query(mSend, TAtlasGitHubGraphQl.Url(ACall.Target),
    TAtlasGitHubGraphQl.Body(Query(ADetails.Number, ADetails.CommentsLoaded), ['owner', mOwner, 'name', mName]),
    TAtlasGitHubApi.Remaining(AWatch, ACall.TimeoutMs), mReply) then
  begin
    Complete(mReply.Text, ADetails);
  end;
end;

class function TAtlasGitHubReactions.Vote(const ACall: TAtlasTrackerCall; const AKey: string;
  AOn: Boolean): TAtlasTrackerWriteResult;
var
  mUrl: string;
  mReaction: TAtlasTrackerReaction;
begin
  mUrl := TAtlasGitHubApi.IssueApiUrl(ACall.Target, AKey);
  if mUrl <> '' then
  begin
    mUrl := mUrl + '/' + cReactions;
  end;
  mReaction := Default(TAtlasTrackerReaction);
  mReaction.Name := cVote;
  Result := SendReaction(ACall, mUrl, mReaction, AOn);
end;

class function TAtlasGitHubReactions.React(const ACall: TAtlasTrackerCall; const AComment: TAtlasTrackerComment;
  const AReaction: TAtlasTrackerReaction; AOn: Boolean): TAtlasTrackerWriteResult;
var
  mUrl: string;
begin
  if (IdOfText(AComment.Id) = 0) or (AReaction.Name = '') then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 0, ''));
  end;
  mUrl := TAtlasGitHubApi.Base(ACall.Target);
  if mUrl <> '' then
  begin
    mUrl := Format('%s/repos/%s/issues/comments/%d/%s', [mUrl, TTextUris.PercentEncode(ACall.Target.Project),
      IdOfText(AComment.Id), cReactions]);
  end;
  Result := SendReaction(ACall, mUrl, AReaction, AOn);
end;

end.
