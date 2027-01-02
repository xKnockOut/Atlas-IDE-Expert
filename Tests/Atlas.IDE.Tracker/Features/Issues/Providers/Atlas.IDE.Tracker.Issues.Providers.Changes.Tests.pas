unit Atlas.IDE.Tracker.Issues.Providers.Changes.Tests;

// Änderungen an Issues seit einem Zeitpunkt (Benachrichtigungen): YouTrack-Aktivitäten und GitHub-Benachrichtigungen
// aus Beispieldateien, Bereich und Adressen, Abruf über einen Transport mit festen Antworten und Fehler.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerChangesTests = class
  public
    [Test]
    procedure YouTrackScopeAndUrls;
    [Test]
    procedure YouTrackChangedIssues;
    /// <summary>Abnahme: Kommentar, Zuweisung an mich und Zustand; andere Felder, alte und leere Einträge nicht.
    /// </summary>
    [Test]
    procedure YouTrackActivities;
    [Test]
    procedure YouTrackChangesOverTransport;
    /// <summary>YouTrack liest Suchbegriffe in seiner Systemsprache: Lehnt der Server die englische Abfrage ab
    /// (400), gilt die deutsche, und die gelungene Sprache kommt beim nächsten Mal zuerst.</summary>
    [Test]
    procedure YouTrackChangesInServerLanguage;
    /// <summary>Der Server stempelt eine Aktivität später als ihr Issue: Der Stand folgt ihr, sonst käme sie mit der
    /// nächsten Abfrage noch einmal.</summary>
    [Test]
    procedure YouTrackLaterActivityMovesStand;
    /// <summary>Mehr geänderte Issues, als Einzelheiten bekommen: Die übrigen melden sich ohne (#4534).</summary>
    [Test]
    procedure YouTrackManyIssuesAllReported;
    /// <summary>Wie YouTrackManyIssuesAllReported für GitHub.</summary>
    [Test]
    procedure GitHubManyThreadsAllReported;
    [Test]
    procedure GitHubNotificationsOnlyIssues;
    [Test]
    procedure GitHubScope;
    [Test]
    procedure GitHubCommentsAndEvents;
    [Test]
    procedure GitHubChangesOverTransport;
    [Test]
    procedure ChangesErrors;
    /// <summary>Selbst geänderte Felder (#2434) sind keine Meldung wert (#1271): Zustand und Zuständig tragen den
    /// eigenen Anmeldenamen und fallen weg, andere Felder meldet Atlas nie; fremde Änderungen bleiben.</summary>
    [Test]
    procedure OwnFieldChangesAreNoNotice;
    /// <summary>#4629: Nennt GitHub den Zuweisenden getrennt vom Handelnden, ist er der Urheber (wie im
    /// Verlauf).</summary>
    [Test]
    procedure AssignerIsTheAuthor;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi,
  Atlas.IDE.Tracker.Issues.Internals.GitHubParse,
  Atlas.IDE.Tracker.Issues.Internals.Notify,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackParse,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  cAssignedOrCreated = [TAtlasTrackerNotifyPart.Assigned, TAtlasTrackerNotifyPart.Created];
  cWatched = [TAtlasTrackerNotifyPart.Assigned, TAtlasTrackerNotifyPart.Created, TAtlasTrackerNotifyPart.Starred];

{ TAtlasTrackerChangesTests }

/// <summary>Stand der Beispiele: 31.12.2025 12:00 UTC.</summary>
function Since: TDateTime;
begin
  Result := EncodeDateTime(2025, 12, 31, 12, 0, 0, 0);
end;

function GitHubThread(const ARepository: string; ANumber: Integer): TAtlasGitHubThread;
begin
  Result := Default(TAtlasGitHubThread);
  Result.Repository := ARepository;
  Result.Number := ANumber;
  Result.Title := 'Absturz beim Speichern';
  Result.Reason := 'assign';
end;

{ TAtlasTrackerChangesTests }

procedure TAtlasTrackerChangesTests.YouTrackScopeAndUrls;
var
  mUrl: string;
begin
  // Ohne Anmeldename „me“ bzw. „meine“.
  Assert.AreEqual('for: me', TAtlasYouTrackApi.ScopeQuery([TAtlasTrackerNotifyPart.Assigned], '', ''));
  Assert.AreEqual('(for: me OR reporter: me)',
    TAtlasYouTrackApi.ScopeQuery(cAssignedOrCreated, 'en', ''));
  Assert.AreEqual('(for: me OR reporter: me OR has: star)',
    TAtlasYouTrackApi.ScopeQuery(cWatched, '', ''));
  Assert.AreEqual('assignee: meine', TAtlasYouTrackApi.ScopeQuery([TAtlasTrackerNotifyPart.Assigned], 'de', ''));
  Assert.AreEqual('(assignee: meine OR reporter: meine)',
    TAtlasYouTrackApi.ScopeQuery(cAssignedOrCreated, 'de-DE', ''));
  Assert.AreEqual('(assignee: meine OR reporter: meine OR has: star)',
    TAtlasYouTrackApi.ScopeQuery(cWatched, 'de', ''));
  // Mit Anmeldename hängt nur der Attributname an der Sprache.
  Assert.AreEqual('(for: marco OR reporter: marco)',
    TAtlasYouTrackApi.ScopeQuery(cAssignedOrCreated, 'en', 'marco'));
  Assert.AreEqual('(assignee: marco OR reporter: marco OR has: star)',
    TAtlasYouTrackApi.ScopeQuery(cWatched, 'de', 'marco'));
  // Nur beobachtete; Erwähnungen findet eine eigene Abfrage.
  Assert.AreEqual('has: star', TAtlasYouTrackApi.ScopeQuery([TAtlasTrackerNotifyPart.Starred], 'de', 'marco'));
  Assert.AreEqual('(for: marco OR has: star)', TAtlasYouTrackApi.ScopeQuery([TAtlasTrackerNotifyPart.Assigned,
    TAtlasTrackerNotifyPart.Starred, TAtlasTrackerNotifyPart.Mentioned], 'en', 'marco'));
  Assert.AreEqual('', TAtlasYouTrackApi.ScopeQuery([TAtlasTrackerNotifyPart.Mentioned], 'en', 'marco'));
  Assert.AreEqual('m.baer_1-x', TAtlasYouTrackApi.UserValue(' m.baer_1-x ', 'de'));
  Assert.AreEqual('{marco@beispiel.de}', TAtlasYouTrackApi.UserValue('marco@beispiel.de', 'en'));
  Assert.AreEqual('{Marco Bär}', TAtlasYouTrackApi.UserValue('Marco Bär', 'en'));
  Assert.AreEqual('meine', TAtlasYouTrackApi.UserValue(' ', 'de'));
  Assert.AreEqual('(assignee: marco OR reporter: marco) AND Aktualisiert: 2025-12-30 .. *',
    TAtlasYouTrackApi.ChangedIssuesQuery(Since, cAssignedOrCreated, 'de', 'marco'));
  mUrl := TAtlasYouTrackApi.ChangedIssuesUrl(YouTrackTarget, Since, cAssignedOrCreated, '',
    'marco');
  Assert.IsTrue(mUrl.StartsWith('https://beispiel.youtrack.cloud/api/issues?query='), mUrl);
  // Einen Tag früher (Zeitzone des Servers); ohne Projekt: alle Projekte der Verbindung.
  Assert.IsTrue(Pos(TTextUris.PercentEncode('(for: marco OR reporter: marco) AND updated: 2025-12-30 .. *'),
    mUrl) > 0, mUrl);
  mUrl := TAtlasYouTrackApi.ChangedIssuesUrl(YouTrackTarget, Since, [TAtlasTrackerNotifyPart.Assigned], 'de', '');
  Assert.IsTrue(Pos(TTextUris.PercentEncode('assignee: meine AND Aktualisiert: 2025-12-30 .. *'), mUrl) > 0, mUrl);
  Assert.AreEqual('', TAtlasYouTrackApi.ChangedIssuesUrl(TAtlasTrackerTarget.Create('youtrack', '', '', ''),
    Since, [TAtlasTrackerNotifyPart.Assigned], '', 'marco'));
  Assert.AreEqual('en,de', string.Join(',', TAtlasYouTrackApi.QueryLanguages('')));
  Assert.AreEqual('de,en', string.Join(',', TAtlasYouTrackApi.QueryLanguages('de')));
  Assert.AreEqual('en,de', string.Join(',', TAtlasYouTrackApi.QueryLanguages('en')));
  mUrl := TAtlasYouTrackApi.ActivitiesUrl(YouTrackTarget, 'ATL-1', Since);
  Assert.IsTrue(mUrl.StartsWith('https://beispiel.youtrack.cloud/api/issues/ATL-1/activities?categories='), mUrl);
  Assert.IsTrue(Pos('&start=1767182400001&', mUrl) > 0, 'Millisekunden nach dem Stand: ' + mUrl);
  Assert.IsTrue(Pos(TTextUris.PercentEncode('text,presentation,created)'), mUrl) > 0,
    'Entstehung des Kommentars: ' + mUrl);
  Assert.AreEqual('', TAtlasYouTrackApi.ActivitiesUrl(YouTrackTarget, 'ATL 1/../x', Since), 'ungültige Kennung');
end;

procedure TAtlasTrackerChangesTests.YouTrackChangedIssues;
var
  mIssues: TArray<TAtlasTrackerChange>;
begin
  Assert.IsTrue(TAtlasYouTrackParse.ParseChangedIssues(Fixture('YouTrack', 'changed-issues.json'), Since,
    mIssues));
  Assert.AreEqual(Integer(1), Integer(Length(mIssues)), 'nur nach dem Stand und mit gültiger Kennung');
  Assert.AreEqual('ATL-1', mIssues[0].Key);
  Assert.AreEqual('Absturz beim Speichern', mIssues[0].Title);
  Assert.AreEqual<TAtlasTrackerChangeKind>(TAtlasTrackerChangeKind.Other, mIssues[0].Kind);
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 4, 0, 0), mIssues[0].Time, 1 / MSecsPerDay);
  Assert.IsFalse(TAtlasYouTrackParse.ParseChangedIssues('{"error":"x"}', Since, mIssues));
end;

/// <summary>Aktivitäten AJson an ATL-1 („Titel“) seit Since für den Benutzer AMe.</summary>
function ParseSample(const AJson, AMe: string; out AChanges: TArray<TAtlasTrackerChange>): Boolean;
var
  mIssue: TAtlasTrackerChange;
begin
  mIssue := TAtlasTrackerChange.Create('ATL-1', TAtlasTrackerChangeKind.Other, '', 0);
  mIssue.Title := 'Titel';
  Result := TAtlasYouTrackParse.ParseActivities(AJson, YouTrackTarget.Server, mIssue,
    TAtlasTrackerPoll.Create(Since, AMe, cAssignedOrCreated), AChanges);
end;

procedure TAtlasTrackerChangesTests.YouTrackActivities;
var
  mChanges: TArray<TAtlasTrackerChange>;
begin
  Assert.IsTrue(ParseSample(Fixture('YouTrack', 'activities.json'), 'marco', mChanges));
  Assert.AreEqual(Integer(3), Integer(Length(mChanges)));
  Assert.AreEqual<TAtlasTrackerChangeKind>(TAtlasTrackerChangeKind.Comment, mChanges[0].Kind);
  Assert.AreEqual('anna', mChanges[0].Author);
  Assert.AreEqual('Anna Muster', mChanges[0].Who);
  Assert.AreEqual('ATL-1', mChanges[0].Key);
  Assert.AreEqual('Titel', mChanges[0].Title);
  Assert.AreEqual<TAtlasTrackerChangeKind>(TAtlasTrackerChangeKind.Assigned, mChanges[1].Kind);
  Assert.AreEqual('Marco B.', mChanges[1].Value);
  Assert.IsTrue(mChanges[1].ToMe, 'an den angemeldeten Benutzer');
  Assert.AreEqual<TAtlasTrackerChangeKind>(TAtlasTrackerChangeKind.State, mChanges[2].Kind);
  Assert.AreEqual('Fertig', mChanges[2].Value);
  // #2127: Zustand davor und Text des Kommentars.
  Assert.AreEqual('Zur Prüfung', mChanges[2].Previous);
  Assert.AreEqual('Bitte prüfen', mChanges[0].Text);
  // Ohne bekannten Benutzer: keine Zuweisung „an mich“.
  Assert.IsTrue(ParseSample(Fixture('YouTrack', 'activities.json'), '', mChanges));
  Assert.IsFalse(mChanges[1].ToMe);
  Assert.IsFalse(ParseSample('kein JSON', '', mChanges));
end;

procedure TAtlasTrackerChangesTests.YouTrackChangesOverTransport;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://beispiel.youtrack.cloud/api/issues?', 200, Fixture('YouTrack', 'changed-issues.json'));
  mTransport.Answer('https://beispiel.youtrack.cloud/api/issues/ATL-1/activities', 200,
    Fixture('YouTrack', 'activities.json'));
  mPoll := TAtlasTrackerPoll.Create(Since, 'marco', [TAtlasTrackerNotifyPart.Assigned]);
  Assert.IsTrue(mProvider.Changes(YouTrackTarget, mTransportRef, 5000, mPoll, mChanges, mError));
  Assert.AreEqual(Integer(3), Integer(Length(mChanges)));
  Assert.AreEqual('Absturz beim Speichern', mChanges[0].Title, 'Titel aus der Liste');
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 4, 0, 0), mPoll.Latest, 1 / MSecsPerDay, 'neuester Stand');
  Assert.AreEqual(Integer(2), Integer(Length(mTransport.Calls)));
  Assert.IsTrue(Pos(TTextUris.PercentEncode('for: marco AND updated:'), mTransport.Calls[0]) > 0, 'Umfang Assigned');
  // Aktivitäten nicht lesbar: das Issue meldet sich ohne Einzelheiten.
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://beispiel.youtrack.cloud/api/issues?', 200, Fixture('YouTrack', 'changed-issues.json'));
  mPoll := TAtlasTrackerPoll.Create(Since, 'marco', [TAtlasTrackerNotifyPart.Assigned]);
  Assert.IsTrue(mProvider.Changes(YouTrackTarget, mTransportRef, 5000, mPoll, mChanges, mError));
  Assert.AreEqual(Integer(1), Integer(Length(mChanges)));
  Assert.AreEqual<TAtlasTrackerChangeKind>(TAtlasTrackerChangeKind.Other, mChanges[0].Kind);
end;

procedure TAtlasTrackerChangesTests.YouTrackLaterActivityMovesStand;
const
  // 01.01.2026 00:05 UTC, eine Minute nach dem Issue.
  cActivity = '[{"id":"1-1","timestamp":1767225900000,"author":{"login":"anna"},"category":{"id":"CommentsCategory"},' +
    '"added":[{"id":"4-1","text":"Nachtrag"}],"removed":[]}]';
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://beispiel.youtrack.cloud/api/issues?', 200, Fixture('YouTrack', 'changed-issues.json'));
  mTransport.Answer('https://beispiel.youtrack.cloud/api/issues/ATL-1/activities', 200, cActivity);
  mPoll := TAtlasTrackerPoll.Create(Since, 'marco', [TAtlasTrackerNotifyPart.Assigned]);
  Assert.IsTrue(mProvider.Changes(YouTrackTarget, mTransportRef, 5000, mPoll, mChanges, mError));
  Assert.AreEqual(Integer(1), Integer(Length(mChanges)));
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 5, 0, 0), mPoll.Latest, 1 / MSecsPerDay);
end;

procedure TAtlasTrackerChangesTests.YouTrackChangesInServerLanguage;
const
  cIssues = 'https://beispiel.youtrack.cloud/api/issues?query=';
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cIssues + TTextUris.PercentEncode('for: marco'), 400,
    '{"error":"bad_request","error_description":"Unbekannter Suchbegriff: for"}');
  mTransport.Answer(cIssues + TTextUris.PercentEncode('assignee: marco'), 200, Fixture('YouTrack', 'changed-issues.json'));
  mPoll := TAtlasTrackerPoll.Create(Since, 'marco', [TAtlasTrackerNotifyPart.Assigned]);
  Assert.IsTrue(mProvider.Changes(YouTrackTarget, mTransportRef, 5000, mPoll, mChanges, mError));
  Assert.AreEqual('de', mPoll.Language, 'gelungene Sprache');
  Assert.AreEqual(Integer(0), mPoll.FailedStatus, 'Erfolg ohne Fehlerstatus');
  Assert.AreEqual('', mPoll.FailedMessage);
  Assert.AreEqual(Integer(1), Integer(Length(mChanges)));
  Assert.IsTrue(Pos(TTextUris.PercentEncode('for: marco'), mTransport.Calls[0]) > 0, 'zuerst Englisch');
  Assert.IsTrue(Pos(TTextUris.PercentEncode('assignee: marco'), mTransport.Calls[1]) > 0, 'dann Deutsch');
  // Nächste Abfrage: gleich auf Deutsch, ohne die abgelehnte.
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cIssues + TTextUris.PercentEncode('assignee: marco'), 200, Fixture('YouTrack', 'changed-issues.json'));
  Assert.IsTrue(mProvider.Changes(YouTrackTarget, mTransportRef, 5000, mPoll, mChanges, mError));
  Assert.IsTrue(Pos(TTextUris.PercentEncode('assignee: marco'), mTransport.Calls[0]) > 0, mTransport.Calls[0]);
  // Beide abgelehnt: Fehler mit Status und Meldung des Servers.
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cIssues, 400, '{"error":"bad_request","error_description":"Abfrage ungültig"}');
  mPoll := TAtlasTrackerPoll.Create(Since, 'marco', [TAtlasTrackerNotifyPart.Assigned]);
  Assert.IsFalse(mProvider.Changes(YouTrackTarget, mTransportRef, 5000, mPoll, mChanges, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  Assert.AreEqual(Integer(400), mPoll.FailedStatus);
  Assert.AreEqual('Abfrage ungültig', mPoll.FailedMessage);
  Assert.AreEqual('assignee: LOGIN AND Aktualisiert: 2025-12-30 .. *', mPoll.FailedQuery, 'zuletzt versucht, ohne Anmeldename');
  Assert.AreEqual(Integer(2), Integer(Length(mTransport.Calls)), 'jede Sprache einmal');
  Assert.AreEqual('', mPoll.Language, 'keine gelungene Sprache');
  // Andere Fehler als 400 versuchen keine zweite Sprache.
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cIssues, 503, '');
  Assert.IsFalse(mProvider.Changes(YouTrackTarget, mTransportRef, 5000, mPoll, mChanges, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Server, mError);
  Assert.AreEqual(Integer(503), mPoll.FailedStatus);
  Assert.AreEqual(Integer(1), Integer(Length(mTransport.Calls)));
end;

const
  /// <summary>Mehr als die 20 Issues, deren Einzelheiten eine Abfrage liest.</summary>
  cManyIssues = 25;

/// <summary>Wie viele der Kennungen APrefix1 bis APrefix25 in AChanges vorkommen.</summary>
function KeyCount(const AChanges: TArray<TAtlasTrackerChange>; const APrefix: string): Integer;
var
  mNumber: Integer;
  mChange: TAtlasTrackerChange;
begin
  Result := 0;
  for mNumber := 1 to cManyIssues do
  begin
    for mChange in AChanges do
    begin
      if mChange.Key = APrefix + IntToStr(mNumber) then
      begin
        Inc(Result);
        Break;
      end;
    end;
  end;
end;

procedure TAtlasTrackerChangesTests.YouTrackManyIssuesAllReported;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
  mItems: string;
  mNumber: Integer;
begin
  mItems := '';
  for mNumber := 1 to cManyIssues do
  begin
    // Eine Minute auseinander, ab 01.01.2026 00:00 UTC.
    mItems := mItems + Format(',{"idReadable":"ATL-%d","summary":"Titel","updated":%d}',
      [mNumber, Int64(1767225600000) + Int64(mNumber) * 60000]);
  end;
  mProvider := TAtlasYouTrackTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://beispiel.youtrack.cloud/api/issues?', 200, '[' + Copy(mItems, 2) + ']');
  mTransport.Answer('https://beispiel.youtrack.cloud/api/issues/', 200, '[{"id":"1-1","timestamp":1767225600000,' +
    '"author":{"login":"anna"},"category":{"id":"CommentsCategory"},"added":[{"id":"4-1","text":"x"}],"removed":[]}]');
  mPoll := TAtlasTrackerPoll.Create(Since, 'marco', [TAtlasTrackerNotifyPart.Assigned]);
  Assert.IsTrue(mProvider.Changes(YouTrackTarget, mTransportRef, 5000, mPoll, mChanges, mError));
  Assert.AreEqual(cManyIssues, KeyCount(mChanges, 'ATL-'), 'kein Issue geht verloren');
  Assert.AreEqual<TAtlasTrackerChangeKind>(TAtlasTrackerChangeKind.Comment, mChanges[0].Kind);
  Assert.AreEqual<TAtlasTrackerChangeKind>(TAtlasTrackerChangeKind.Other, mChanges[High(mChanges)].Kind);
  Assert.AreEqual(Integer(21), Integer(Length(mTransport.Calls)), 'Liste und 20 Issues mit Einzelheiten');
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 25, 0, 0), mPoll.Latest, 1 / MSecsPerDay);
end;

procedure TAtlasTrackerChangesTests.GitHubManyThreadsAllReported;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
  mItems: string;
  mNumber: Integer;
begin
  mItems := '';
  for mNumber := 1 to cManyIssues do
  begin
    mItems := mItems + Format(',{"reason":"assign","updated_at":"2026-01-01T00:%.2d:00Z","subject":{"title":"Titel",' +
      '"type":"Issue","url":"https://api.github.com/repos/beispiel/atlas/issues/%d"}}', [mNumber, mNumber]);
  end;
  // Außerhalb des Umfangs: nicht melden.
  mItems := mItems + ',{"reason":"subscribed","updated_at":"2026-01-01T00:30:00Z","subject":{"title":"Titel",' +
    '"type":"Issue","url":"https://api.github.com/repos/beispiel/atlas/issues/99"}}';
  mProvider := TAtlasGitHubTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://api.github.com/notifications', 200, '[' + Copy(mItems, 2) + ']');
  mPoll := TAtlasTrackerPoll.Create(Since, 'marco', cAssignedOrCreated);
  Assert.IsTrue(mProvider.Changes(GitHubTarget, mTransportRef, 5000, mPoll, mChanges, mError));
  Assert.AreEqual(cManyIssues, KeyCount(mChanges, '#'), 'kein Issue geht verloren');
  Assert.AreEqual(cManyIssues, Integer(Length(mChanges)));
  Assert.AreEqual(Integer(41), Integer(Length(mTransport.Calls)), 'Liste und 20 Issues mit je zwei Abfragen');
end;

procedure TAtlasTrackerChangesTests.GitHubNotificationsOnlyIssues;
var
  mThreads: TArray<TAtlasGitHubThread>;
begin
  Assert.AreEqual('https://api.github.com/notifications?since=' + TTextUris.PercentEncode('2025-12-31T12:00:00Z') +
    '&per_page=50', TAtlasGitHubApi.NotificationsUrl(GitHubTarget, Since));
  Assert.IsTrue(TAtlasGitHubParse.ParseNotifications(Fixture('GitHub', 'notifications.json'), Since, mThreads));
  Assert.AreEqual(Integer(2), Integer(Length(mThreads)), 'ohne Pull Request und ohne alte');
  Assert.AreEqual('beispiel/atlas', mThreads[0].Repository);
  Assert.AreEqual(12, mThreads[0].Number);
  Assert.AreEqual('assign', mThreads[0].Reason);
  Assert.AreEqual('Absturz beim Speichern', mThreads[0].Title);
  Assert.AreEqual('beispiel/andere', mThreads[1].Repository, 'alle Repositories des Servers');
  Assert.AreEqual(7, mThreads[1].Number);
  Assert.AreEqual('subscribed', mThreads[1].Reason);
  Assert.IsFalse(TAtlasGitHubParse.ParseNotifications('{}', Since, mThreads));
end;

procedure TAtlasTrackerChangesTests.GitHubScope;
begin
  Assert.IsTrue(TAtlasGitHubParse.InScope('assign', [TAtlasTrackerNotifyPart.Assigned]));
  Assert.IsFalse(TAtlasGitHubParse.InScope('author', [TAtlasTrackerNotifyPart.Assigned]));
  Assert.IsTrue(TAtlasGitHubParse.InScope('author', cAssignedOrCreated));
  Assert.IsFalse(TAtlasGitHubParse.InScope('subscribed', cAssignedOrCreated));
  Assert.IsTrue(TAtlasGitHubParse.InScope('subscribed', cWatched));
  Assert.IsTrue(TAtlasGitHubParse.InScope('mention', cWatched));
  Assert.IsTrue(TAtlasGitHubParse.InScope('mention', cAssignedOrCreated), 'der Grund bleibt, das Issue entscheidet');
  Assert.IsTrue(TAtlasGitHubParse.InScope('mention', [TAtlasTrackerNotifyPart.Mentioned]));
  Assert.IsFalse(TAtlasGitHubParse.InScope('assign', [TAtlasTrackerNotifyPart.Mentioned]));
  Assert.IsTrue(TAtlasGitHubParse.InScope('subscribed', [TAtlasTrackerNotifyPart.Starred]));
  Assert.IsFalse(TAtlasGitHubParse.InScope('mention', []));
end;

procedure TAtlasTrackerChangesTests.GitHubCommentsAndEvents;
var
  mChanges: TArray<TAtlasTrackerChange>;
begin
  Assert.IsTrue(TAtlasGitHubParse.ParseCommentChanges(Fixture('GitHub', 'issue-comments-since.json'),
    GitHubThread('beispiel/atlas', 12), TAtlasTrackerPoll.Create(Since, 'marco', cAssignedOrCreated), mChanges));
  Assert.AreEqual(Integer(2), Integer(Length(mChanges)), 'nur nach dem Stand angelegte');
  Assert.AreEqual('#12', mChanges[0].Key);
  Assert.AreEqual('beispiel/atlas', mChanges[0].Project);
  Assert.AreEqual('anna', mChanges[0].Author);
  Assert.AreEqual<TAtlasTrackerChangeKind>(TAtlasTrackerChangeKind.Comment, mChanges[0].Kind);
  Assert.AreEqual('marco', mChanges[1].Author);
  Assert.AreNotEqual('', mChanges[0].Text, '#2127: Text des Kommentars');
  Assert.IsTrue(TAtlasGitHubParse.ParseEventChanges(Fixture('GitHub', 'issue-events.json'),
    GitHubThread('beispiel/atlas', 12), 'Marco', Since, mChanges));
  Assert.AreEqual(Integer(2), Integer(Length(mChanges)), 'labeled und alte Ereignisse nicht');
  Assert.AreEqual<TAtlasTrackerChangeKind>(TAtlasTrackerChangeKind.Assigned, mChanges[0].Kind);
  Assert.AreEqual('marco', mChanges[0].Value);
  Assert.IsTrue(mChanges[0].ToMe, 'Anmeldename ohne Groß-/Kleinschreibung');
  Assert.AreEqual('ben', mChanges[0].Author);
  Assert.AreEqual<TAtlasTrackerChangeKind>(TAtlasTrackerChangeKind.State, mChanges[1].Kind);
  Assert.AreEqual('closed', mChanges[1].Value);
  Assert.AreEqual('open', mChanges[1].Previous, '#2127: Zustand davor');
  Assert.IsFalse(TAtlasGitHubParse.ParseEventChanges('nichts', GitHubThread('beispiel/atlas', 12), '', Since,
    mChanges));
end;

procedure TAtlasTrackerChangesTests.GitHubChangesOverTransport;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitHubTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://api.github.com/notifications', 200, Fixture('GitHub', 'notifications.json'));
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues/12/comments', 200,
    Fixture('GitHub', 'issue-comments-since.json'));
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues/12/events', 200,
    Fixture('GitHub', 'issue-events.json'));
  mPoll := TAtlasTrackerPoll.Create(Since, 'marco', cWatched);
  Assert.IsTrue(mProvider.Changes(GitHubTarget, mTransportRef, 5000, mPoll, mChanges, mError));
  // #12: zwei Kommentare, Zuweisung, geschlossen; #7 (beobachtet, ohne Einzelheiten): allgemeine Änderung.
  Assert.AreEqual(Integer(5), Integer(Length(mChanges)));
  Assert.AreEqual<TAtlasTrackerChangeKind>(TAtlasTrackerChangeKind.Other, mChanges[4].Kind);
  Assert.AreEqual('#7', mChanges[4].Key);
  Assert.AreEqual('beispiel/andere', mChanges[4].Project);
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 2, 0, 0), mPoll.Latest, 1 / MSecsPerDay);
  // Umfang „zugewiesen oder erstellt“: #7 entfällt, der Stand rückt trotzdem vor.
  mPoll := TAtlasTrackerPoll.Create(Since, 'marco', cAssignedOrCreated);
  Assert.IsTrue(mProvider.Changes(GitHubTarget, mTransportRef, 5000, mPoll, mChanges, mError));
  Assert.AreEqual(Integer(4), Integer(Length(mChanges)));
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 2, 0, 0), mPoll.Latest, 1 / MSecsPerDay);
end;

procedure TAtlasTrackerChangesTests.ChangesErrors;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mPoll: TAtlasTrackerPoll;
  mChanges: TArray<TAtlasTrackerChange>;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitHubTracker.Create;
  mPoll := TAtlasTrackerPoll.Create(Since, '', cWatched);
  Assert.IsFalse(mProvider.Changes(GitHubTarget, nil, 5000, mPoll, mChanges, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError, 'ohne Token');
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://api.github.com/notifications', 401, '{}');
  Assert.IsFalse(mProvider.Changes(GitHubTarget, mTransportRef, 5000, mPoll, mChanges, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mError);
  Assert.AreEqual(Integer(401), mPoll.FailedStatus);
  mTransport.FailWith(TAtlasCiFetchError.Timeout);
  Assert.IsFalse(mProvider.Changes(GitHubTarget, mTransportRef, 5000, mPoll, mChanges, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Timeout, mError);
  Assert.AreEqual(Integer(0), mPoll.FailedStatus, 'ohne Antwort');
  mProvider := TAtlasYouTrackTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://beispiel.youtrack.cloud/api/issues?', 200, '<html>Anmeldung</html>');
  Assert.IsFalse(mProvider.Changes(YouTrackTarget, mTransportRef, 5000, mPoll, mChanges, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError, 'Anmeldeseite statt JSON');
  Assert.AreEqual(Integer(200), mPoll.FailedStatus, 'Antwort kam, aber kein JSON');
  Assert.AreEqual<TDateTime>(Since, mPoll.Since, 'Stand unverändert');
end;

procedure TAtlasTrackerChangesTests.OwnFieldChangesAreNoNotice;
const
  cYouTrack = '{"timestamp":1767225600000,"author":{"login":"marco"},"category":{"id":"CustomFieldCategory"},' +
    '"field":{"name":"%s"},"added":[{"name":"X","login":"ben"}],"removed":[]}';
  cGitHub = '{"event":"%s","created_at":"2026-01-01T00:00:00Z","actor":{"login":"marco"},' +
    '"assignee":{"login":"ben"},"label":{"name":"X"},"milestone":{"title":"X"}}';
  // Dieselbe Änderung von jemand anderem.
  cForeign = '"login":"anna"';
var
  mJson, mName: string;
  mChanges: TArray<TAtlasTrackerChange>;
begin
  mJson := '';
  for mName in ['State', 'Assignee', 'Priority', 'Type', 'Fix versions'] do
  begin
    mJson := mJson + ',' + Format(cYouTrack, [mName]);
  end;
  mJson := '[' + mJson.Substring(1) + ']';
  Assert.IsTrue(ParseSample(mJson, 'marco', mChanges));
  Assert.AreEqual(Integer(2), Integer(Length(mChanges)), 'nur Zustand und Zuständig');
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasTrackerNotify.Foreign(mChanges, 'Marco'))));
  mJson := mJson.Replace('"login":"marco"', cForeign);
  Assert.IsTrue(ParseSample(mJson, 'marco', mChanges));
  Assert.AreEqual(Integer(2), Integer(Length(TAtlasTrackerNotify.Foreign(mChanges, 'Marco'))), 'fremd');

  mJson := '';
  for mName in ['closed', 'assigned', 'labeled', 'unlabeled', 'milestoned', 'renamed'] do
  begin
    mJson := mJson + ',' + Format(cGitHub, [mName]);
  end;
  mJson := '[' + mJson.Substring(1) + ']';
  Assert.IsTrue(TAtlasGitHubParse.ParseEventChanges(mJson, GitHubThread('beispiel/atlas', 12), 'marco', Since,
    mChanges));
  Assert.AreEqual(Integer(2), Integer(Length(mChanges)), 'nur Zustand und Zuständig');
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasTrackerNotify.Foreign(mChanges, 'Marco'))));
  mJson := mJson.Replace('"login":"marco"', cForeign);
  Assert.IsTrue(TAtlasGitHubParse.ParseEventChanges(mJson, GitHubThread('beispiel/atlas', 12), 'marco', Since,
    mChanges));
  Assert.AreEqual(Integer(2), Integer(Length(TAtlasTrackerNotify.Foreign(mChanges, 'Marco'))), 'fremd');
end;

procedure TAtlasTrackerChangesTests.AssignerIsTheAuthor;
var
  mJson: string;
  mThread: TAtlasGitHubThread;
  mChanges: TArray<TAtlasTrackerChange>;
begin
  mThread := GitHubThread('beispiel/atlas', 12);
  mThread.Server := 'https://github.com';
  mJson := '[{"event": "assigned", "created_at": "2026-01-01T00:00:10Z", "actor": {"login": "marco"}, ' +
    '"assigner": {"login": "ben", "avatar_url": "https://avatars.githubusercontent.com/u/7"}, ' +
    '"assignee": {"login": "marco"}}, {"event": "closed", "created_at": "2026-01-01T00:00:20Z", ' +
    '"actor": {"login": "marco"}, "assigner": {"login": "ben"}}]';
  Assert.IsTrue(TAtlasGitHubParse.ParseEventChanges(mJson, mThread, 'marco', Since, mChanges));
  Assert.AreEqual(Integer(2), Integer(Length(mChanges)));
  Assert.AreEqual('ben', mChanges[0].Author);
  Assert.AreEqual('https://avatars.githubusercontent.com/u/7', mChanges[0].AuthorAvatar);
  Assert.IsTrue(mChanges[0].ToMe);
  Assert.AreEqual('marco', mChanges[1].Author, 'nur bei Zuweisungen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerChangesTests);

end.
