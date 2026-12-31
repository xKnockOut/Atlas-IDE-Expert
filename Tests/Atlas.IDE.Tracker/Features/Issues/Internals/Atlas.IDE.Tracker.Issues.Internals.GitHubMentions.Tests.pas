/// <summary>Tests für Erwähnungen aus GitHub (#2461).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubMentions.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Benachrichtigungen mit dem Grund „mention“.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubMentionsTests = class
  private
    /// <summary>Änderungen an #7 mit Issue AIssue und Kommentaren AComments (cUnreadable = nicht lesbar) für „marco“ im
    /// Umfang AScope.</summary>
    function Read(const AIssue, AComments: string; AScope: TAtlasTrackerNotifyScope): TArray<TAtlasTrackerChange>;
    /// <summary>Wie Read für den Anmeldenamen ALogin; „geändert“ steht als „?“, sonst der Text jeder
    /// Änderung.</summary>
    function Texts(const ALogin, AIssue, AComments: string; AScope: TAtlasTrackerNotifyScope): string;
    /// <summary>Änderungen an #7 für ALogin; APoll nennt danach den Stand.</summary>
    function ReadAs(const ALogin, AIssue, AComments: string; AScope: TAtlasTrackerNotifyScope;
      out APoll: TAtlasTrackerPoll): TArray<TAtlasTrackerChange>;
  public
    /// <summary>Fremdes Issue: nur der Kommentar, der mich erwähnt.</summary>
    [Test]
    procedure OnlyMentionsFromForeignIssue;
    /// <summary>Der Grund „mention“ bleibt für immer: ohne neue Erwähnung keine Meldung.</summary>
    [Test]
    procedure NothingWithoutNewMention;
    /// <summary>Mir zugewiesen bzw. von mir erstellt: alle Änderungen wie sonst.</summary>
    [Test]
    procedure OwnIssueKeepsEverything;
    /// <summary>Mit „starred“ im Umfang zählen alle Änderungen.</summary>
    [Test]
    procedure StarredKeepsEverything;
    /// <summary>Neues Issue, das mich in der Beschreibung erwähnt.</summary>
    [Test]
    procedure NewIssueMentionsInBody;
    /// <summary>Ist das Issue nicht lesbar, bleiben die Kommentare mit Erwähnung.</summary>
    [Test]
    procedure UnreadableIssueKeepsMentions;
    /// <summary>Kommentare nicht lesbar: „geändert“ statt nichts, wenn eine Erwähnung darin stehen kann.</summary>
    [Test]
    procedure UnreadableCommentsReportChange;
    /// <summary>Issue nicht lesbar und keine Erwähnung gefunden: „geändert“, denn vielleicht gehört es mir.</summary>
    [Test]
    procedure UnreadableIssueReportsChange;
    /// <summary>Ohne Anmeldename ist keine Erwähnung zu erkennen: „geändert“ und der Grund fürs Protokoll.</summary>
    [Test]
    procedure UnknownLoginReportsChange;
    /// <summary>Ohne „mentioned“ im Umfang ist eine Erwähnung nur ein Kommentar.</summary>
    [Test]
    procedure NoMentionWithoutPart;
    /// <summary>Neues Issue ohne Erwähnung in der Beschreibung ist keine Erwähnung.</summary>
    [Test]
    procedure NewIssueWithoutMention;
    /// <summary>Ohne meinen Anmeldenamen gehört kein Issue mir, auch keines ohne Ersteller.</summary>
    [Test]
    procedure UnknownLoginOwnsNothing;
    /// <summary>Das Issue ist nur beim Grund „mention“ nötig.</summary>
    [Test]
    procedure NeedsIssueOnlyForMention;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.GitHubMentions,
  Atlas.IDE.Tracker.Issues.Internals.GitHubParse,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  cNotifications = '[{"reason":"mention","updated_at":"2026-01-01T00:05:00Z","subject":{"title":"Fremd",' +
    '"type":"Issue","url":"https://api.github.com/repos/beispiel/atlas/issues/7"},' +
    '"repository":{"full_name":"beispiel/atlas"}}]';
  cForeign = '{"user":{"login":"anna"},"assignees":[{"login":"ben"}],"created_at":"2025-06-01T00:00:00Z",' +
    '"body":"Alt, für @marco"}';
  cComment = '{"user":{"login":"anna"},"created_at":"2026-01-01T00:0%d:00Z","body":"%s"}';
  /// <summary>Statt Kommentaren: Die Abfrage scheitert mit 502.</summary>
  cUnreadable = '502';

{ TAtlasGitHubMentionsTests }

function TAtlasGitHubMentionsTests.Read(const AIssue, AComments: string;
  AScope: TAtlasTrackerNotifyScope): TArray<TAtlasTrackerChange>;
var
  mPoll: TAtlasTrackerPoll;
begin
  Result := ReadAs('marco', AIssue, AComments, AScope, mPoll);
end;

function TAtlasGitHubMentionsTests.Texts(const ALogin, AIssue, AComments: string;
  AScope: TAtlasTrackerNotifyScope): string;
var
  mPoll: TAtlasTrackerPoll;
  mChange: TAtlasTrackerChange;
  mTexts: TArray<string>;
begin
  mTexts := nil;
  for mChange in ReadAs(ALogin, AIssue, AComments, AScope, mPoll) do
  begin
    if mChange.Kind = TAtlasTrackerChangeKind.Other then
    begin
      Assert.AreEqual('#7', mChange.Key);
      Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 5, 0, 0), mChange.Time, 1 / MSecsPerDay);
      mTexts := mTexts + TArray<string>.Create('?');
    end
    else
    begin
      mTexts := mTexts + TArray<string>.Create(mChange.Text);
    end;
  end;
  Result := string.Join('|', mTexts);
end;

function TAtlasGitHubMentionsTests.ReadAs(const ALogin, AIssue, AComments: string; AScope: TAtlasTrackerNotifyScope;
  out APoll: TAtlasTrackerPoll): TArray<TAtlasTrackerChange>;
const
  cIssue = 'https://api.github.com/repos/beispiel/atlas/issues/7';
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitHubTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://api.github.com/notifications', 200, cNotifications);
  if AComments = cUnreadable then
  begin
    mTransport.Answer(cIssue + '/comments', 502, '');
  end;
  mTransport.Answer(cIssue + '/comments', 200, '[' + AComments + ']');
  mTransport.Answer(cIssue + '/events', 200, '[]');
  if AIssue <> '' then
  begin
    mTransport.Answer(cIssue, 200, AIssue);
  end;
  APoll := TAtlasTrackerPoll.Create(EncodeDateTime(2025, 12, 31, 12, 0, 0, 0), ALogin, AScope);
  Assert.IsTrue(mProvider.Changes(GitHubTarget, mTransportRef, 5000, APoll, Result, mError));
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 5, 0, 0), APoll.Latest, 1 / MSecsPerDay, 'nächster Stand');
end;

procedure TAtlasGitHubMentionsTests.OnlyMentionsFromForeignIssue;
var
  mChanges: TArray<TAtlasTrackerChange>;
begin
  mChanges := Read(cForeign, Format(cComment, [1, 'ohne Namen']) + ',' + Format(cComment, [2, 'Hallo @Marco!']),
    [TAtlasTrackerNotifyPart.Assigned, TAtlasTrackerNotifyPart.Created, TAtlasTrackerNotifyPart.Mentioned]);
  Assert.AreEqual(Integer(1), Integer(Length(mChanges)));
  Assert.AreEqual('#7', mChanges[0].Key);
  Assert.AreEqual('Fremd', mChanges[0].Title);
  Assert.AreEqual('Hallo @Marco!', mChanges[0].Text);
  Assert.IsTrue(mChanges[0].Mention);
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 2, 0, 0), mChanges[0].Anchor, 1 / MSecsPerDay);
end;

procedure TAtlasGitHubMentionsTests.NothingWithoutNewMention;
begin
  Assert.AreEqual(Integer(0), Integer(Length(Read(cForeign, Format(cComment, [1, 'im Code: `@marco`']),
    [TAtlasTrackerNotifyPart.Assigned, TAtlasTrackerNotifyPart.Mentioned]))));
  Assert.AreEqual(Integer(0), Integer(Length(Read(cForeign, '', [TAtlasTrackerNotifyPart.Mentioned]))),
    'auch keine allgemeine Änderung');
end;

procedure TAtlasGitHubMentionsTests.OwnIssueKeepsEverything;
const
  cAssigned = '{"user":{"login":"anna"},"assignees":[{"login":"ben"},{"login":"Marco"}],' +
    '"created_at":"2025-06-01T00:00:00Z","body":""}';
  cFirst = '{"user":{"login":"anna"},"assignees":[{"login":"Marco"},{"login":"ben"}],' +
    '"created_at":"2025-06-01T00:00:00Z","body":""}';
  cCreated = '{"user":{"login":"Marco"},"assignees":[],"created_at":"2025-06-01T00:00:00Z","body":""}';
var
  mComment: string;
begin
  mComment := Format(cComment, [1, 'ohne Namen']);
  Assert.AreEqual(Integer(1), Integer(Length(Read(cAssigned, mComment, [TAtlasTrackerNotifyPart.Assigned]))));
  Assert.AreEqual(Integer(1), Integer(Length(Read(cFirst, mComment, [TAtlasTrackerNotifyPart.Assigned]))));
  Assert.AreEqual(Integer(1), Integer(Length(Read(cCreated, mComment, [TAtlasTrackerNotifyPart.Created]))));
  Assert.AreEqual(Integer(0), Integer(Length(Read(cAssigned, mComment, [TAtlasTrackerNotifyPart.Created]))));
  Assert.AreEqual(Integer(0), Integer(Length(Read(cCreated, mComment, [TAtlasTrackerNotifyPart.Assigned]))));
  // Ohne Einzelheit wie sonst eine allgemeine Änderung.
  Assert.AreEqual(Integer(1), Integer(Length(Read(cAssigned, '', [TAtlasTrackerNotifyPart.Assigned]))));
end;

procedure TAtlasGitHubMentionsTests.StarredKeepsEverything;
begin
  Assert.AreEqual(Integer(2), Integer(Length(Read(cForeign, Format(cComment, [1, 'ohne Namen']) + ',' +
    Format(cComment, [2, '@marco']), [TAtlasTrackerNotifyPart.Starred]))));
end;

procedure TAtlasGitHubMentionsTests.NewIssueMentionsInBody;
const
  cNew = '{"user":{"login":"anna"},"assignees":[],"created_at":"2026-01-01T00:03:00Z","body":"Bitte @marco"}';
  cOwn = '{"user":{"login":"anna"},"assignees":[{"login":"marco"}],"created_at":"2026-01-01T00:03:00Z",' +
    '"body":"Bitte @marco"}';
var
  mChanges: TArray<TAtlasTrackerChange>;
begin
  mChanges := Read(cNew, '', [TAtlasTrackerNotifyPart.Mentioned]);
  Assert.AreEqual(Integer(1), Integer(Length(mChanges)));
  Assert.AreEqual<TAtlasTrackerChangeKind>(TAtlasTrackerChangeKind.Description, mChanges[0].Kind);
  Assert.AreEqual('anna', mChanges[0].Author);
  Assert.AreEqual('Bitte @marco', mChanges[0].Text);
  Assert.IsTrue(mChanges[0].Mention);
  Assert.AreEqual(EncodeDateTime(2026, 1, 1, 0, 3, 0, 0), mChanges[0].Time, 1 / MSecsPerDay);
  Assert.AreEqual(0.0, Double(mChanges[0].Anchor), 0.0, 'die Beschreibung steht oben');
  // Mein Issue: die Erwähnung statt der allgemeinen Änderung.
  mChanges := Read(cOwn, '', [TAtlasTrackerNotifyPart.Assigned, TAtlasTrackerNotifyPart.Mentioned]);
  Assert.AreEqual(Integer(1), Integer(Length(mChanges)));
  Assert.IsTrue(mChanges[0].Mention);
end;

procedure TAtlasGitHubMentionsTests.UnreadableIssueKeepsMentions;
var
  mChanges: TArray<TAtlasTrackerChange>;
begin
  mChanges := Read('', Format(cComment, [1, 'ohne Namen']) + ',' + Format(cComment, [2, '@marco']),
    [TAtlasTrackerNotifyPart.Assigned, TAtlasTrackerNotifyPart.Mentioned]);
  Assert.AreEqual(Integer(1), Integer(Length(mChanges)));
  Assert.AreEqual('@marco', mChanges[0].Text);
end;

procedure TAtlasGitHubMentionsTests.UnreadableCommentsReportChange;
const
  cMine = '{"user":{"login":"anna"},"assignees":[{"login":"marco"}],"created_at":"2025-06-01T00:00:00Z","body":""}';
  cNew = '{"user":{"login":"anna"},"assignees":[],"created_at":"2026-01-01T00:03:00Z","body":"Bitte @marco"}';
begin
  Assert.AreEqual('?', Texts('marco', cForeign, cUnreadable, [TAtlasTrackerNotifyPart.Mentioned]));
  Assert.AreEqual('?', Texts('marco', cMine, cUnreadable, [TAtlasTrackerNotifyPart.Assigned,
    TAtlasTrackerNotifyPart.Mentioned]), 'mein Issue: einmal');
  Assert.AreEqual('Bitte @marco', Texts('marco', cNew, cUnreadable, [TAtlasTrackerNotifyPart.Mentioned]),
    'die Erwähnung nennt schon den Grund');
  Assert.AreEqual('', Texts('marco', cForeign, cUnreadable, [TAtlasTrackerNotifyPart.Assigned]),
    'fremdes Issue, Erwähnungen nicht gefragt');
end;

procedure TAtlasGitHubMentionsTests.UnreadableIssueReportsChange;
begin
  Assert.AreEqual('?', Texts('marco', '', Format(cComment, [1, 'ohne Namen']), [TAtlasTrackerNotifyPart.Assigned,
    TAtlasTrackerNotifyPart.Mentioned]));
  Assert.AreEqual('?', Texts('marco', '', '', [TAtlasTrackerNotifyPart.Mentioned]), 'keine Kommentare');
  Assert.AreEqual('?', Texts('marco', '<html>', '', [TAtlasTrackerNotifyPart.Assigned]), 'Anmeldeseite statt Issue');
  Assert.AreEqual('?', Texts('marco', '', cUnreadable, [TAtlasTrackerNotifyPart.Assigned,
    TAtlasTrackerNotifyPart.Mentioned]), 'beides nicht lesbar');
end;

procedure TAtlasGitHubMentionsTests.UnknownLoginReportsChange;
var
  mPoll: TAtlasTrackerPoll;
begin
  Assert.AreEqual('?', Texts('', cForeign, Format(cComment, [2, '@marco']), [TAtlasTrackerNotifyPart.Mentioned]));
  ReadAs('', cForeign, '', [TAtlasTrackerNotifyPart.Mentioned], mPoll);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mPoll.MentionError, 'fürs Protokoll');
  Assert.AreEqual('', Texts('', cForeign, '', [TAtlasTrackerNotifyPart.Assigned]), 'Erwähnungen nicht gefragt');
  ReadAs('', cForeign, '', [TAtlasTrackerNotifyPart.Assigned], mPoll);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mPoll.MentionError);
  ReadAs('marco', cForeign, '', [TAtlasTrackerNotifyPart.Mentioned], mPoll);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mPoll.MentionError);
end;

procedure TAtlasGitHubMentionsTests.NoMentionWithoutPart;
var
  mChanges: TArray<TAtlasTrackerChange>;
begin
  mChanges := Read(cForeign, Format(cComment, [2, '@marco']), [TAtlasTrackerNotifyPart.Starred]);
  Assert.AreEqual(Integer(1), Integer(Length(mChanges)));
  Assert.IsFalse(mChanges[0].Mention);
end;

procedure TAtlasGitHubMentionsTests.NewIssueWithoutMention;
const
  cNew = '{"user":{"login":"anna"},"assignees":[],"created_at":"2026-01-01T00:03:00Z","body":"Bitte @ben"}';
begin
  Assert.AreEqual(Integer(0), Integer(Length(Read(cNew, '', [TAtlasTrackerNotifyPart.Mentioned]))));
end;

procedure TAtlasGitHubMentionsTests.UnknownLoginOwnsNothing;
var
  mPoll: TAtlasTrackerPoll;
  mChange: TAtlasTrackerChange;
begin
  mPoll := TAtlasTrackerPoll.Create(EncodeDateTime(2025, 12, 31, 12, 0, 0, 0), '',
    [TAtlasTrackerNotifyPart.Assigned, TAtlasTrackerNotifyPart.Created]);
  mChange := Default(TAtlasTrackerChange);
  mChange.Key := '#7';
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasGitHubMentions.Select('{"assignees":[{}]}',
    Default(TAtlasGitHubThread), mPoll, TArray<TAtlasTrackerChange>.Create(mChange), True))));
end;

procedure TAtlasGitHubMentionsTests.NeedsIssueOnlyForMention;
var
  mThread: TAtlasGitHubThread;
begin
  mThread := Default(TAtlasGitHubThread);
  mThread.Reason := 'mention';
  Assert.IsTrue(TAtlasGitHubMentions.NeedsIssue(mThread));
  mThread.Reason := 'assign';
  Assert.IsFalse(TAtlasGitHubMentions.NeedsIssue(mThread));
end;

end.
