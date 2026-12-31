/// <summary>Tests für Erwähnungen aus YouTrack (#2461): Adresse, Antwort, Zusammenführen und die ganze Abfrage.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackMentions.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Adresse und Antwort von /api/activities.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackMentionsTests = class
  public
    /// <summary>Adresse mit Anmeldename, dem Stand der Erwähnungen und der Seite, älteste zuerst.</summary>
    [Test]
    procedure UrlAsksForLogin;
    /// <summary>Ohne Anmeldename, Server oder „mentioned“ im Umfang keine Adresse.</summary>
    [Test]
    procedure UrlOnlyWhenWanted;
    /// <summary>Neuer Kommentar mit Erwähnung in einem fremden Issue.</summary>
    [Test]
    procedure NewComment;
    /// <summary>Gesprungen wird an die Entstehung des Kommentars; nennt der Server sie nicht, an die Zeit der Änderung.
    /// </summary>
    [Test]
    procedure NewCommentAnchor;
    /// <summary>Bearbeiteter Kommentar zählt nur, wenn die Erwähnung neu ist, und springt zum Kommentar.</summary>
    [Test]
    procedure EditedComment;
    /// <summary>Beschreibung eines neuen und eines geänderten Issues.</summary>
    [Test]
    procedure Descriptions;
    /// <summary>Texte ohne Erwähnung, alte Aktivitäten und unlesbare Einträge fallen weg.</summary>
    [Test]
    procedure SkipsEverythingElse;
    /// <summary>Antwort ohne Liste ist ein Fehler.</summary>
    [Test]
    procedure NoListIsError;
    /// <summary>Vollständig gelesen steigt der Stand der Erwähnungen bis zur jüngsten Aktivität, auch zu einer ohne
    /// Erwähnung, und nie zurück.</summary>
    [Test]
    procedure FinishKeepsStand;
    /// <summary>Vor dem Ende aufgehört: Der Stand bleibt vor der letzten gelesenen Millisekunde, zu der noch etwas
    /// kommen kann; deren Erwähnungen kommen mit der nächsten Abfrage.</summary>
    [Test]
    procedure CutStopsBeforeLastInstant;
    /// <summary>Dieselbe Erwähnung aus beiden Abfragen zählt einmal.</summary>
    [Test]
    procedure MergeDropsDoubles;
    /// <summary>Nennt eine der Abfragen die Entstehung nicht, genügt ein kleiner Abstand bei gleichem Urheber und Text.
    /// </summary>
    [Test]
    procedure MergeAllowsSlack;
  end;

  /// <summary>Änderungen und Erwähnungen in einer Abfrage.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackMentionPollTests = class
  public
    /// <summary>Erwähnungen in fremden Issues kommen zu den Änderungen dazu.</summary>
    [Test]
    procedure AddsMentions;
    /// <summary>Aktivität und Kommentar tragen verschiedene Zeiten: Der Kommentar im eigenen Issue zählt trotzdem
    /// einmal.
    /// </summary>
    [Test]
    procedure SameCommentWithOtherStampOnce;
    /// <summary>Ohne „mentioned“ im Umfang fragt Atlas nicht danach und merkt nichts an.</summary>
    [Test]
    procedure NoRequestWithoutPart;
    /// <summary>Scheitern die Erwähnungen, bleiben die Änderungen.</summary>
    [Test]
    procedure FailedMentionsKeepChanges;
    /// <summary>Beide Abfragen haben ihren eigenen Stand: Keine hebt den der anderen, und was bei den Erwähnungen
    /// scheiterte, fragt die nächste Abfrage noch einmal.</summary>
    [Test]
    procedure MentionsHaveOwnStand;
    /// <summary>Eine volle Seite: Atlas liest weiter, bis eine nicht mehr voll ist.</summary>
    [Test]
    procedure ReadsAllPages;
    /// <summary>Höchstens 1000 Aktivitäten je Abfrage; der Stand steigt nur so weit, wie gelesen wurde.</summary>
    [Test]
    procedure StopsAtLimit;
    /// <summary>Scheitert eine spätere Seite, gilt, was gelesen ist.</summary>
    [Test]
    procedure LaterPageFails;
    /// <summary>Nur „mentioned“: eine Anfrage; scheitert sie, scheitert die Abfrage.</summary>
    [Test]
    procedure OnlyMentions;
    /// <summary>Ohne Anmeldename fragt Atlas nicht nach Erwähnungen, merkt es an und behält ihren Stand: Die nächste
    /// Abfrage mit ihm holt sie nach. Die übrigen Änderungen gelten, auch wenn keine verlangt sind.</summary>
    [Test]
    procedure MissingLoginKeepsStand;
    /// <summary>Leerer Umfang fragt nichts.</summary>
    [Test]
    procedure EmptyScopeAsksNothing;
    /// <summary>Unlesbare Antwort und abgelaufene Zeit sind Fehler; ohne Zeit fragt Atlas nicht mehr.</summary>
    [Test]
    procedure InvalidAndTimeout;
    /// <summary>Einzelheiten liest Atlas je Abfrage nur zu den ersten 20 geänderten Issues.</summary>
    [Test]
    procedure ActivitiesAreLimited;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackMentions,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  cTimeoutMs = 5000;
  cActivities = 'https://beispiel.youtrack.cloud/api/activities?';
  cIssues = 'https://beispiel.youtrack.cloud/api/issues?';
  cIssueActivities = 'https://beispiel.youtrack.cloud/api/issues/ATL-1/activities';
  /// 01.01.2026 00:10:00 UTC
  cTenPast = '1767226200000';
  cEditedComment = '[{"timestamp":' + cTenPast + ',"category":{"id":"CommentTextCategory"},' +
    '"author":{"login":"anna","fullName":"Anna Muster"},"removed":"%s","added":"%s",' +
    '"target":{"created":1767225600000,"issue":{"idReadable":"WEB-7","summary":"Fremd"}}}]';

/// <summary>Stand der Beispiele: 31.12.2025 12:00 UTC.</summary>
function Since: TDateTime;
begin
  Result := EncodeDateTime(2025, 12, 31, 12, 0, 0, 0);
end;

/// <summary>Abfrage für „marco“ im Umfang AScope.</summary>
function Poll(AScope: TAtlasTrackerNotifyScope): TAtlasTrackerPoll;
begin
  Result := TAtlasTrackerPoll.Create(Since, 'marco', AScope);
end;

/// <summary>Änderungen im Umfang APoll über ATransport in höchstens ATimeoutMs.</summary>
function Read(ATransport: TFakeTransport; var APoll: TAtlasTrackerPoll; out AChanges: TArray<TAtlasTrackerChange>;
  out AError: TAtlasCiFetchError; ATimeoutMs: Integer): Boolean;
var
  mProvider: IAtlasTrackerProvider;
  mTransport: IAtlasCiTransport;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  mTransport := ATransport;
  Result := mProvider.Changes(YouTrackTarget, mTransport, ATimeoutMs, APoll, AChanges, AError);
end;

/// <summary>Erwähnungen aus der einen Seite AJson; False, wenn sie keine Liste ist.</summary>
function Parse(const AJson: string; const APoll: TAtlasTrackerPoll; out AChanges: TArray<TAtlasTrackerChange>):
  Boolean;
var
  mPages: TAtlasYouTrackMentionPages;
begin
  mPages := Default(TAtlasYouTrackMentionPages);
  Result := mPages.Add(AJson, YouTrackTarget.Server, APoll);
  AChanges := mPages.Changes;
end;

/// <summary>Neuer Kommentar AText von anna in AKey um AMs.</summary>
function CommentJson(const AKey, AText, AMs: string): string;
begin
  Result := '{"timestamp":' + AMs + ',"category":{"id":"CommentsCategory"},"author":{"login":"anna",' +
    '"fullName":"Anna Muster"},"added":[{"text":"' + AText + '","created":' + AMs + '}],"removed":[],' +
    '"target":{"idReadable":"' + AKey + '","summary":"Fremdes Issue"}}';
end;

/// <summary>Zeit der Aktivität AIndex (ab 0) aus Page: je eine Sekunde nach der vorigen, ab 01.01.2026.</summary>
function PageTime(AIndex: Integer): TDateTime;
begin
  Result := IncSecond(EncodeDateTime(2026, 1, 1, 0, 0, 0, 0), AIndex);
end;

/// <summary>Seite mit ACount Aktivitäten ab der Nummer AFirst, je eine Erwähnung in WEB-(Nummer).</summary>
function Page(AFirst, ACount: Integer): string;
var
  mItems: TArray<string>;
  mIndex: Integer;
begin
  mItems := nil;
  SetLength(mItems, ACount);
  for mIndex := 0 to High(mItems) do
  begin
    mItems[mIndex] := CommentJson('WEB-' + IntToStr(AFirst + mIndex), '@marco',
      IntToStr(DateTimeToUnix(PageTime(AFirst + mIndex))) + '000');
  end;
  Result := '[' + string.Join(',', mItems) + ']';
end;

{ TAtlasYouTrackMentionsTests }

procedure TAtlasYouTrackMentionsTests.UrlAsksForLogin;
var
  mUrl: string;
  mPoll: TAtlasTrackerPoll;
begin
  mPoll := Poll([TAtlasTrackerNotifyPart.Mentioned]);
  // Zählt nur für die übrigen Änderungen.
  mPoll.Since := IncDay(Since, 1);
  mUrl := TAtlasYouTrackMentions.Url(YouTrackTarget, mPoll, 0);
  Assert.IsTrue(mUrl.StartsWith(cActivities + 'categories=CommentsCategory,CommentTextCategory,DescriptionCategory,'
    + 'IssueCreatedCategory&issueQuery=' + TTextUris.PercentEncode('mentions: marco') + '&start=1767182400001'),
    mUrl);
  Assert.IsTrue(mUrl.Contains('&reverse=false&$skip=0&$top=200&fields='), mUrl);
  mUrl := TAtlasYouTrackMentions.Url(YouTrackTarget, mPoll, 400);
  Assert.IsTrue(mUrl.Contains('&start=1767182400001&reverse=false&$skip=400&$top=200&fields='), mUrl);
end;

procedure TAtlasYouTrackMentionsTests.UrlOnlyWhenWanted;
var
  mPoll: TAtlasTrackerPoll;
begin
  mPoll := Poll([TAtlasTrackerNotifyPart.Assigned, TAtlasTrackerNotifyPart.Starred]);
  Assert.AreEqual('', TAtlasYouTrackMentions.Url(YouTrackTarget, mPoll, 0), 'nicht im Umfang');
  mPoll := Poll([TAtlasTrackerNotifyPart.Mentioned]);
  Assert.AreEqual('', TAtlasYouTrackMentions.Url(TAtlasTrackerTarget.Create('youtrack', '', '', ''), mPoll, 0));
  // „me“ versteht nur ein englischer Server: ohne Anmeldename keine Abfrage.
  mPoll.Me := ' ';
  Assert.AreEqual('', TAtlasYouTrackMentions.Url(YouTrackTarget, mPoll, 0), 'ohne Anmeldename');
end;

procedure TAtlasYouTrackMentionsTests.NewComment;
var
  mChanges: TArray<TAtlasTrackerChange>;
begin
  Assert.IsTrue(Parse('[' + CommentJson('WEB-7', '@Marco kannst du?', cTenPast) + ']',
    Poll([TAtlasTrackerNotifyPart.Mentioned]), mChanges));
  Assert.AreEqual(Integer(1), Integer(Length(mChanges)));
  Assert.AreEqual('WEB-7', mChanges[0].Key);
  Assert.AreEqual('Fremdes Issue', mChanges[0].Title);
  Assert.AreEqual<TAtlasTrackerChangeKind>(TAtlasTrackerChangeKind.Comment, mChanges[0].Kind);
  Assert.AreEqual('anna', mChanges[0].Author);
  Assert.AreEqual('Anna Muster', mChanges[0].Who);
  Assert.AreEqual('@Marco kannst du?', mChanges[0].Text);
  Assert.IsTrue(mChanges[0].Mention);
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 10, 0, 0), mChanges[0].Time, 1 / MSecsPerDay);
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 10, 0, 0), mChanges[0].Anchor, 1 / MSecsPerDay);
end;

procedure TAtlasYouTrackMentionsTests.NewCommentAnchor;
const
  cJson = '[{"timestamp":' + cTenPast + ',"category":{"id":"CommentsCategory"},"added":[{"text":"@marco"%s}],' +
    '"target":{"idReadable":"WEB-7"}}]';
var
  mChanges: TArray<TAtlasTrackerChange>;
begin
  Assert.IsTrue(Parse(Format(cJson, [',"created":1767226140000']),
    Poll([TAtlasTrackerNotifyPart.Mentioned]), mChanges));
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 9, 0, 0), mChanges[0].Anchor, 1 / MSecsPerDay);
  Assert.IsTrue(Parse(Format(cJson, ['']), Poll([TAtlasTrackerNotifyPart.Mentioned]),
    mChanges));
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 10, 0, 0), mChanges[0].Anchor, 1 / MSecsPerDay);
end;

procedure TAtlasYouTrackMentionsTests.EditedComment;
var
  mChanges: TArray<TAtlasTrackerChange>;
  mPoll: TAtlasTrackerPoll;
begin
  mPoll := Poll([TAtlasTrackerNotifyPart.Mentioned]);
  Assert.IsTrue(Parse(Format(cEditedComment, ['kannst du?', '@marco kannst du?']), mPoll,
    mChanges));
  Assert.AreEqual(Integer(1), Integer(Length(mChanges)));
  Assert.AreEqual('WEB-7', mChanges[0].Key);
  Assert.AreEqual('Fremd', mChanges[0].Title);
  Assert.AreEqual<TAtlasTrackerChangeKind>(TAtlasTrackerChangeKind.Comment, mChanges[0].Kind);
  Assert.AreEqual('@marco kannst du?', mChanges[0].Text);
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 0, 0, 0), mChanges[0].Anchor, 1 / MSecsPerDay,
    'Kommentar entstand vor der Änderung');
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 10, 0, 0), mChanges[0].Time, 1 / MSecsPerDay);
  Assert.IsTrue(Parse(Format(cEditedComment, ['@marco kanst du?', '@marco kannst du?']),
    mPoll, mChanges));
  Assert.AreEqual(Integer(0), Integer(Length(mChanges)), 'war schon erwähnt');
end;

procedure TAtlasYouTrackMentionsTests.Descriptions;
const
  cJson = '[{"timestamp":' + cTenPast + ',"category":{"id":"IssueCreatedCategory"},"author":{"login":"anna"},' +
    '"added":[],"target":{"idReadable":"WEB-8","summary":"Neu","description":"Für @marco"}},' +
    '{"timestamp":' + cTenPast + ',"category":{"id":"DescriptionCategory"},"author":{"login":"anna"},' +
    '"removed":null,"added":"Bitte @marco fragen","target":{"idReadable":"WEB-9","summary":"Alt",' +
    '"description":"später wieder anders"}}]';
var
  mChanges: TArray<TAtlasTrackerChange>;
begin
  Assert.IsTrue(Parse(cJson, Poll([TAtlasTrackerNotifyPart.Mentioned]), mChanges));
  Assert.AreEqual(Integer(2), Integer(Length(mChanges)));
  Assert.AreEqual('WEB-8', mChanges[0].Key);
  Assert.AreEqual<TAtlasTrackerChangeKind>(TAtlasTrackerChangeKind.Description, mChanges[0].Kind);
  Assert.AreEqual('Für @marco', mChanges[0].Text);
  Assert.IsTrue(mChanges[0].Mention);
  Assert.AreEqual(0.0, Double(mChanges[0].Anchor), 0.0, 'die Beschreibung steht oben');
  Assert.AreEqual('WEB-9', mChanges[1].Key);
  Assert.AreEqual('Bitte @marco fragen', mChanges[1].Text);
end;

procedure TAtlasYouTrackMentionsTests.SkipsEverythingElse;
var
  mChanges: TArray<TAtlasTrackerChange>;
begin
  Assert.IsTrue(Parse('[null,{},{"category":{"id":"SprintCategory"}},' +
    CommentJson('WEB-7', 'ohne Namen', cTenPast) + ',' +
    CommentJson('WEB-7', 'im Code: `@marco`', cTenPast) + ',' +
    CommentJson('WEB-7', '@marco, alt', '1767182400000') + ',' +
    CommentJson('../x', '@marco, ungültige Kennung', cTenPast) + ']',
    Poll([TAtlasTrackerNotifyPart.Mentioned]), mChanges));
  Assert.AreEqual(Integer(0), Integer(Length(mChanges)));
end;

procedure TAtlasYouTrackMentionsTests.NoListIsError;
var
  mChanges: TArray<TAtlasTrackerChange>;
begin
  Assert.IsFalse(Parse('{"error":"x"}', Poll([TAtlasTrackerNotifyPart.Mentioned]), mChanges));
  Assert.IsFalse(Parse('<html>', Poll([TAtlasTrackerNotifyPart.Mentioned]), mChanges));
end;

procedure TAtlasYouTrackMentionsTests.FinishKeepsStand;
var
  mPages: TAtlasYouTrackMentionPages;
  mPoll: TAtlasTrackerPoll;
begin
  mPoll := Poll([TAtlasTrackerNotifyPart.Mentioned]);
  mPages := Default(TAtlasYouTrackMentionPages);
  Assert.IsTrue(mPages.Add('[' + CommentJson('WEB-7', '@marco', '1767225600000') + ',' +
    CommentJson('WEB-7', 'ohne Namen', cTenPast) + ']', YouTrackTarget.Server, mPoll));
  Assert.AreEqual(2, mPages.Count);
  Assert.AreEqual(1, Integer(Length(mPages.Changes)));
  mPages.Finish(mPoll, False);
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 10, 0, 0), mPoll.MentionLatest, 1E-9);
  Assert.AreEqual(0, mPoll.MentionCut, 'alles gelesen');
  mPages := Default(TAtlasYouTrackMentionPages);
  mPages.Finish(mPoll, False);
  Assert.AreEqual(Double(Since), Double(mPoll.MentionLatest), 1E-9, 'nichts Neues');
  Assert.IsTrue(mPages.Add('[' + CommentJson('WEB-7', '@marco', '1767182300000') + ']', YouTrackTarget.Server, mPoll));
  mPages.Finish(mPoll, False);
  Assert.AreEqual(Double(Since), Double(mPoll.MentionLatest), 1E-9, 'nie zurück');
end;

procedure TAtlasYouTrackMentionsTests.CutStopsBeforeLastInstant;
var
  mPages: TAtlasYouTrackMentionPages;
  mPoll: TAtlasTrackerPoll;
begin
  mPoll := Poll([TAtlasTrackerNotifyPart.Mentioned]);
  mPages := Default(TAtlasYouTrackMentionPages);
  Assert.IsTrue(mPages.Add('[' + CommentJson('WEB-1', '@marco', '1767225600000') + ',' +
    CommentJson('WEB-2', '@marco', cTenPast) + ',' +
    CommentJson('WEB-3', '@marco', cTenPast) + ']', YouTrackTarget.Server, mPoll));
  mPages.Finish(mPoll, True);
  Assert.AreEqual(3, mPoll.MentionCut);
  Assert.AreEqual(1, Integer(Length(mPages.Changes)), 'WEB-2 und WEB-3 kommen noch einmal');
  Assert.AreEqual('WEB-1', mPages.Changes[0].Key);
  mPoll.MentionSince := mPoll.MentionLatest;
  Assert.IsTrue(TAtlasYouTrackMentions.Url(YouTrackTarget, mPoll, 0).Contains('&start=' + cTenPast + '&'));
  // Alles zur selben Millisekunde: Ohne Fortschritt käme immer wieder dasselbe.
  mPages := Default(TAtlasYouTrackMentionPages);
  Assert.IsTrue(mPages.Add('[' + CommentJson('WEB-2', '@marco', cTenPast) + ',' +
    CommentJson('WEB-3', '@marco', cTenPast) + ']', YouTrackTarget.Server, mPoll));
  mPages.Finish(mPoll, True);
  Assert.AreEqual(2, Integer(Length(mPages.Changes)));
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 10, 0, 0), mPoll.MentionLatest, 1E-9);
end;

procedure TAtlasYouTrackMentionsTests.MergeDropsDoubles;
var
  mFirst, mOther, mDouble: TAtlasTrackerChange;
  mAll: TArray<TAtlasTrackerChange>;
begin
  mFirst := TAtlasTrackerChange.Create('ATL-1', TAtlasTrackerChangeKind.Comment, 'anna', Since);
  mFirst.Anchor := Since;
  mFirst.Mention := True;
  mDouble := mFirst;
  mDouble.Key := 'atl-1';
  mOther := mFirst;
  mOther.Anchor := IncMinute(Since, 1);
  mAll := TAtlasYouTrackMentions.Merge(TArray<TAtlasTrackerChange>.Create(mFirst),
    TArray<TAtlasTrackerChange>.Create(mDouble, mOther));
  Assert.AreEqual(Integer(2), Integer(Length(mAll)));
  Assert.AreEqual(Double(mOther.Anchor), Double(mAll[1].Anchor), 1 / MSecsPerDay);
  // Derselbe Zeitpunkt in einem anderen Issue ist etwas anderes.
  mDouble.Key := 'ATL-2';
  mAll := TAtlasYouTrackMentions.Merge(TArray<TAtlasTrackerChange>.Create(mFirst),
    TArray<TAtlasTrackerChange>.Create(mDouble));
  Assert.AreEqual(Integer(2), Integer(Length(mAll)));
  // Die Beschreibung verdrängt keinen Kommentar, auch wenn dessen Entstehung fehlt.
  mFirst.Kind := TAtlasTrackerChangeKind.Description;
  mDouble.Key := 'ATL-1';
  mAll := TAtlasYouTrackMentions.Merge(TArray<TAtlasTrackerChange>.Create(mFirst),
    TArray<TAtlasTrackerChange>.Create(mDouble));
  Assert.AreEqual(Integer(2), Integer(Length(mAll)));
  mFirst.Kind := TAtlasTrackerChangeKind.Comment;
  // Eine Änderung ohne Erwähnung verdrängt keine.
  mFirst.Mention := False;
  mDouble.Key := 'ATL-1';
  mAll := TAtlasYouTrackMentions.Merge(TArray<TAtlasTrackerChange>.Create(mFirst),
    TArray<TAtlasTrackerChange>.Create(mDouble));
  Assert.AreEqual(Integer(2), Integer(Length(mAll)));
end;

procedure TAtlasYouTrackMentionsTests.MergeAllowsSlack;
const
  cSlackMs = 2000;

  /// <summary>Zahl der Änderungen, wenn AOther zu AKnown kommt.</summary>
  function Count(const AKnown, AOther: TAtlasTrackerChange): Integer;
  begin
    Result := Length(TAtlasYouTrackMentions.Merge(TArray<TAtlasTrackerChange>.Create(AKnown),
      TArray<TAtlasTrackerChange>.Create(AOther)));
  end;

var
  mFirst, mSecond: TAtlasTrackerChange;
begin
  mFirst := TAtlasTrackerChange.Create('ATL-1', TAtlasTrackerChangeKind.Comment, 'anna', Since);
  mFirst.Anchor := Since;
  mFirst.Mention := True;
  mFirst.Text := '@marco sieh mal';
  mSecond := mFirst;
  mSecond.Anchor := IncMilliSecond(Since, cSlackMs - 1);
  Assert.AreEqual(1, Count(mFirst, mSecond));
  Assert.AreEqual(1, Count(mSecond, mFirst), 'gleich, welche zuerst');
  mSecond.Anchor := IncMilliSecond(Since, cSlackMs + 1);
  Assert.AreEqual(2, Count(mFirst, mSecond), 'zu weit auseinander');
  mSecond.Anchor := IncMilliSecond(Since, 12);
  mSecond.Text := '@marco noch etwas';
  Assert.AreEqual(2, Count(mFirst, mSecond), 'zwei Kommentare kurz nacheinander');
  mSecond.Text := mFirst.Text;
  mSecond.Author := 'ben';
  Assert.AreEqual(2, Count(mFirst, mSecond), 'anderer Urheber');
  mSecond.Anchor := mFirst.Anchor;
  mSecond.Text := 'bearbeitet, @marco';
  Assert.AreEqual(1, Count(mFirst, mSecond), 'derselbe Zeitpunkt ist derselbe Kommentar');
end;

{ TAtlasYouTrackMentionPollTests }

procedure TAtlasYouTrackMentionPollTests.SameCommentWithOtherStampOnce;
const
  cStamped = '{"timestamp":1767225840012,"category":{"id":"CommentsCategory"},"author":{"login":"anna"},' +
    '"added":[{"text":"@marco sieh mal"%s}],"target":{"idReadable":"ATL-1"}}';
  cCreated = ',"created":1767225840000';
var
  mTransport: TFakeTransport;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mTransport.Answer(cIssues, 200, Fixture('YouTrack', 'changed-issues.json'));
  mTransport.Answer(cIssueActivities, 200, '[' + Format(cStamped, [cCreated]) + ']');
  mTransport.Answer(cActivities, 200, '[' + Format(cStamped, [cCreated]) + ']');
  mPoll := Poll([TAtlasTrackerNotifyPart.Assigned, TAtlasTrackerNotifyPart.Mentioned]);
  Assert.IsTrue(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs));
  Assert.AreEqual(Integer(1), Integer(Length(mChanges)));
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 4, 0, 0), mChanges[0].Anchor, 1E-9, 'Entstehung des Kommentars');
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 4, 0, 12), mChanges[0].Time, 1E-9);
  // Ohne Entstehung in der ersten Abfrage.
  mTransport := TFakeTransport.Create;
  mTransport.Answer(cIssues, 200, Fixture('YouTrack', 'changed-issues.json'));
  mTransport.Answer(cIssueActivities, 200, '[' + Format(cStamped, ['']) + ']');
  mTransport.Answer(cActivities, 200, '[' + Format(cStamped, [cCreated]) + ']');
  mPoll := Poll([TAtlasTrackerNotifyPart.Assigned, TAtlasTrackerNotifyPart.Mentioned]);
  Assert.IsTrue(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs));
  Assert.AreEqual(Integer(1), Integer(Length(mChanges)));
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 4, 0, 12), mChanges[0].Anchor, 1E-9, 'ersatzweise die Aktivität');
end;

procedure TAtlasYouTrackMentionPollTests.AddsMentions;
var
  mTransport: TFakeTransport;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mTransport.Answer(cIssues, 200, Fixture('YouTrack', 'changed-issues.json'));
  mTransport.Answer(cIssueActivities, 200, '[' + CommentJson('ATL-1', '@marco sieh mal', '1767225840000') + ']');
  mTransport.Answer(cActivities, 200, '[' + CommentJson('WEB-7', '@marco und hier', cTenPast) + ',' +
    CommentJson('ATL-1', '@marco sieh mal', '1767225840000') + ']');
  mPoll := Poll([TAtlasTrackerNotifyPart.Assigned, TAtlasTrackerNotifyPart.Mentioned]);
  Assert.IsTrue(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs));
  Assert.AreEqual(Integer(2), Integer(Length(mChanges)), 'die Erwähnung im eigenen Issue zählt einmal');
  Assert.AreEqual('ATL-1', mChanges[0].Key);
  Assert.IsTrue(mChanges[0].Mention, 'auch im eigenen Issue');
  Assert.AreEqual('WEB-7', mChanges[1].Key);
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 4, 0, 0), mPoll.Latest, 1 / MSecsPerDay,
    'die Erwähnung in WEB-7 hebt ihn nicht');
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 10, 0, 0), mPoll.MentionLatest, 1 / MSecsPerDay);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mPoll.MentionError);
end;

procedure TAtlasYouTrackMentionPollTests.NoRequestWithoutPart;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cIssues, 200, Fixture('YouTrack', 'changed-issues.json'));
  mTransport.Answer(cIssueActivities, 200, '[' + CommentJson('ATL-1', '@marco sieh mal', '1767225840000') + ']');
  mPoll := Poll([TAtlasTrackerNotifyPart.Assigned]);
  Assert.IsTrue(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs));
  Assert.AreEqual(Integer(2), Integer(Length(mTransport.Calls)));
  Assert.IsFalse(mChanges[0].Mention, 'nur ein Kommentar');
  Assert.AreEqual(Double(0), Double(mPoll.MentionLatest), 'kein eigener Stand');
  mTransportRef := nil;
end;

procedure TAtlasYouTrackMentionPollTests.FailedMentionsKeepChanges;
var
  mTransport: TFakeTransport;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mTransport.Answer(cIssues, 200, Fixture('YouTrack', 'changed-issues.json'));
  mTransport.Answer(cIssueActivities, 200, Fixture('YouTrack', 'activities.json'));
  mTransport.Answer(cActivities, 403, '');
  mPoll := Poll([TAtlasTrackerNotifyPart.Assigned, TAtlasTrackerNotifyPart.Mentioned]);
  Assert.IsTrue(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs));
  Assert.AreEqual(Integer(3), Integer(Length(mChanges)));
  Assert.AreEqual(Integer(0), mPoll.FailedStatus);
  Assert.AreNotEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mPoll.MentionError, 'fürs Protokoll');
end;

procedure TAtlasYouTrackMentionPollTests.MentionsHaveOwnStand;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cIssues, 200, Fixture('YouTrack', 'changed-issues.json'));
  mTransport.Answer(cIssueActivities, 200, '[]');
  mTransport.Answer(cActivities, 503, '');
  mPoll := Poll([TAtlasTrackerNotifyPart.Assigned, TAtlasTrackerNotifyPart.Mentioned]);
  Assert.IsTrue(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs));
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 4, 0, 0), mPoll.Latest, 1E-9);
  Assert.AreEqual(Double(Since), Double(mPoll.MentionLatest), 1E-9, 'nichts gelesen');
  // Die Erwähnung liegt vor dem allgemeinen Stand, aber nach dem eigenen.
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cIssues, 200, '[]');
  mTransport.Answer(cActivities, 200, '[' + CommentJson('WEB-7', '@marco', '1767225660000') + ']');
  mPoll.Since := mPoll.Latest;
  mPoll.Latest := 0;
  Assert.IsTrue(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs));
  Assert.IsTrue(mTransport.Calls[1].Contains('&start=1767182400001&'), mTransport.Calls[1]);
  Assert.AreEqual(1, Integer(Length(mChanges)));
  Assert.AreEqual('WEB-7', mChanges[0].Key);
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 1, 0, 0), mPoll.MentionLatest, 1E-9);
  Assert.AreEqual(Double(0), Double(mPoll.Latest), 'keine geänderten Issues');
  mTransportRef := nil;
end;

procedure TAtlasYouTrackMentionPollTests.ReadsAllPages;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mPoll := Poll([TAtlasTrackerNotifyPart.Mentioned]);
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(TAtlasYouTrackMentions.Url(YouTrackTarget, mPoll, 0), 200, Page(0, 200));
  mTransport.Answer(TAtlasYouTrackMentions.Url(YouTrackTarget, mPoll, 200), 200, Page(200, 1));
  Assert.IsTrue(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs));
  Assert.AreEqual(2, Integer(Length(mTransport.Calls)));
  Assert.AreEqual(201, Integer(Length(mChanges)));
  Assert.AreEqual('WEB-0', mChanges[0].Key);
  Assert.AreEqual('WEB-200', mChanges[200].Key);
  Assert.AreEqual(Double(PageTime(200)), Double(mPoll.MentionLatest), 1E-9);
  Assert.AreEqual(0, mPoll.MentionCut);
  mTransportRef := nil;
end;

procedure TAtlasYouTrackMentionPollTests.StopsAtLimit;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
  mPage: Integer;
begin
  mPoll := Poll([TAtlasTrackerNotifyPart.Mentioned]);
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  for mPage := 0 to 9 do
  begin
    mTransport.Answer(TAtlasYouTrackMentions.Url(YouTrackTarget, mPoll, mPage * 200), 200, Page(mPage * 200, 200));
  end;
  Assert.IsTrue(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs));
  Assert.AreEqual(5, Integer(Length(mTransport.Calls)));
  Assert.AreEqual(1000, mPoll.MentionCut, 'fürs Protokoll');
  Assert.AreEqual(999, Integer(Length(mChanges)));
  Assert.IsTrue(mPoll.MentionLatest < PageTime(999), 'die 1000. kommt noch einmal');
  Assert.IsTrue(mPoll.MentionLatest > PageTime(998));
  mTransportRef := nil;
end;

procedure TAtlasYouTrackMentionPollTests.LaterPageFails;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mPoll := Poll([TAtlasTrackerNotifyPart.Mentioned]);
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(TAtlasYouTrackMentions.Url(YouTrackTarget, mPoll, 0), 200, Page(0, 200));
  mTransport.Answer(cActivities, 503, '');
  Assert.IsTrue(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs));
  Assert.AreEqual(2, Integer(Length(mTransport.Calls)));
  Assert.AreEqual(199, Integer(Length(mChanges)));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mPoll.MentionError, 'der Rest kommt noch');
  Assert.AreEqual(0, mPoll.MentionStatus);
  Assert.AreEqual(200, mPoll.MentionCut);
  Assert.IsTrue(mPoll.MentionLatest < PageTime(199));
  mTransportRef := nil;
end;

procedure TAtlasYouTrackMentionPollTests.OnlyMentions;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cActivities, 200, '[' + CommentJson('WEB-7', '@marco und hier', cTenPast) + ']');
  mPoll := Poll([TAtlasTrackerNotifyPart.Mentioned]);
  Assert.IsTrue(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs));
  Assert.AreEqual(Integer(1), Integer(Length(mTransport.Calls)), 'keine Abfrage der geänderten Issues');
  Assert.AreEqual(Integer(1), Integer(Length(mChanges)));
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cActivities, 503, '');
  Assert.IsFalse(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Server, mError);
  Assert.AreEqual(Integer(503), mPoll.FailedStatus);
  mTransportRef := nil;
end;

procedure TAtlasYouTrackMentionPollTests.MissingLoginKeepsStand;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cIssues, 200, '[]');
  mPoll := Poll([TAtlasTrackerNotifyPart.Assigned, TAtlasTrackerNotifyPart.Mentioned]);
  mPoll.Me := '';
  mPoll.MentionSince := IncDay(Since, -1);
  Assert.IsTrue(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs));
  Assert.AreEqual(Integer(1), Integer(Length(mTransport.Calls)));
  Assert.AreEqual(Double(IncDay(Since, -1)), Double(mPoll.MentionLatest), 1E-9);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mPoll.MentionError);
  mPoll := Poll([TAtlasTrackerNotifyPart.Mentioned]);
  mPoll.Me := '';
  Assert.IsTrue(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs), 'nur Erwähnungen');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual(Double(Since), Double(mPoll.MentionLatest), 1E-9);
  Assert.AreEqual(Integer(1), Integer(Length(mTransport.Calls)), 'keine Anfrage');
  mTransportRef := nil;
end;

procedure TAtlasYouTrackMentionPollTests.EmptyScopeAsksNothing;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mPoll := Poll([]);
  Assert.IsTrue(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs));
  Assert.AreEqual(Integer(0), Integer(Length(mChanges)));
  Assert.AreEqual(Integer(0), Integer(Length(mTransport.Calls)));
  mTransportRef := nil;
end;

procedure TAtlasYouTrackMentionPollTests.InvalidAndTimeout;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cActivities, 200, '{"error":"kein Feld"}');
  mPoll := Poll([TAtlasTrackerNotifyPart.Mentioned]);
  Assert.IsFalse(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  Assert.IsFalse(Read(mTransport, mPoll, mChanges, mError, 0));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Timeout, mError);
  Assert.AreEqual(Integer(0), Integer(Length(mTransport.Calls)));
  mTransportRef := nil;
end;

procedure TAtlasYouTrackMentionPollTests.ActivitiesAreLimited;
const
  cChanged = 21;
  cIssue = '{"idReadable":"ATL-%d","summary":"Titel","updated":%s}';
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
  mIssues: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mIssues, cChanged);
  for mIndex := 0 to High(mIssues) do
  begin
    mIssues[mIndex] := Format(cIssue, [mIndex + 1, cTenPast]);
  end;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cIssues, 200, '[' + string.Join(',', mIssues) + ']');
  mPoll := Poll([TAtlasTrackerNotifyPart.Assigned]);
  Assert.IsTrue(Read(mTransport, mPoll, mChanges, mError, cTimeoutMs));
  Assert.AreEqual(Integer(cChanged), Integer(Length(mTransport.Calls)), 'eine Liste und 20 Issues');
  mTransportRef := nil;
end;

end.
