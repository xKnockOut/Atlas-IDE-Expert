/// <summary>Tests des Verlaufs eines Issues bei GitHub (#2451) aus der Timeline gegen einen Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubHistory.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.Tests.TrackerPages;

type
  /// <summary>Ereignisse, Reihenfolge, Seiten und Fehler.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubHistoryTests = class
  strict private
    /// <summary>Transport mit den Seiten des Tests; lebt über FKeep.</summary>
    FPages: TTrackerPages;
    /// <summary>Hält FPages.</summary>
    FKeep: IAtlasCiTransport;
    /// <summary>Zuletzt gelesene Seite des Verlaufs.</summary>
    FPage: TAtlasIssueActivityPage;
    /// <summary>Verlauf von #7 ab ACursor nach FPage.</summary>
    function Read(const ACursor: string = ''): TAtlasTrackerWriteResult;
  public
    /// <summary>Neuer Transport ohne Antworten.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Transport und Verlauf frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Jede bekannte Art mit Wert, neueste zuerst; Unbekanntes und Ereignisse ohne Wert entfallen.</summary>
    [Test]
    procedure ReadsEveryKindNewestFirst;
    /// <summary>Zeitpunkt in UTC.</summary>
    [Test]
    procedure TimeIsUtc;
    /// <summary>Zugewiesen hat, wen "assigner" nennt, nicht der Zugewiesene.</summary>
    [Test]
    procedure AssignerWinsOverActor;
    /// <summary>Gelöschtes Konto: Anmeldename leer.</summary>
    [Test]
    procedure MissingActorIsUnknown;
    /// <summary>Ein langer Kommentar ist gekürzt und einzeilig.</summary>
    [Test]
    procedure LongCommentIsShortened;
    /// <summary>Nach einer vollen Seite folgt die nächste; die neuesten stehen auf der letzten.</summary>
    [Test]
    procedure ReadsUntilShortPage;
    /// <summary>Nach zehn vollen Seiten ist Schluss: abgeschnitten.</summary>
    [Test]
    procedure TenFullPagesAreTruncated;
    /// <summary>Endet die zehnte Seite kurz, fehlt nichts.</summary>
    [Test]
    procedure ShortTenthPageIsComplete;
    /// <summary>Fehler auf einer späteren Seite: kein halber Verlauf, denn es fehlten die neuesten Einträge.</summary>
    [Test]
    procedure ErrorOnLaterPageFails;
    /// <summary>Ohne gültige Kennung geht keine Anfrage hinaus.</summary>
    [Test]
    procedure WithoutNumberIsNotConfigured;
    /// <summary>Alles steht auf der ersten Seite; ab einem Cursor kommt nichts mehr.</summary>
    [Test]
    procedure CursorIsAlwaysAtEnd;
    /// <summary>Der Anbieter bietet den Verlauf an.</summary>
    [Test]
    procedure ProviderOffersHistory;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Core.Tracker.TestSupport,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Internals.GitHubHistory;

const
  /// <summary>Timeline von #7 ohne Seite.</summary>
  cTimeline = 'https://api.github.com/repos/beispiel/atlas/issues/7/timeline?per_page=100&page=';
  /// <summary>Kommentar mit der Nummer „%d“ als Text.</summary>
  cComment = '{"event":"commented","created_at":"2026-10-20T08:00:00Z","user":{"login":"anna"},"body":"%d"}';
  /// <summary>Namen der Arten in Describe.</summary>
  cKinds: array[TAtlasIssueActivityKind] of string = ('Field', 'Label', 'Assignee', 'Milestone', 'Closed',
    'Reopened', 'Link', 'Mention', 'Attachment', 'Sprint', 'Summary', 'Description', 'Comment');

/// <summary>Eintrag als „Art Anmeldename -entfernt +neu“.</summary>
function Describe(const AItem: TAtlasIssueActivity): string;
begin
  Result := cKinds[AItem.Kind] + ' ' + AItem.Author.Login;
  if Length(AItem.Removed) > 0 then
  begin
    Result := Result + ' -' + string.Join(',', AItem.Removed);
  end;
  if Length(AItem.Added) > 0 then
  begin
    Result := Result + ' +' + string.Join(',', AItem.Added);
  end;
end;

{ TAtlasGitHubHistoryTests }

procedure TAtlasGitHubHistoryTests.Setup;
begin
  FPages := TTrackerPages.Create;
  FKeep := FPages;
  FPage := Default(TAtlasIssueActivityPage);
end;

procedure TAtlasGitHubHistoryTests.TearDown;
begin
  FPages := nil;
  FKeep := nil;
  FPage := Default(TAtlasIssueActivityPage);
end;

function TAtlasGitHubHistoryTests.Read(const ACursor: string): TAtlasTrackerWriteResult;
begin
  Result := TAtlasGitHubHistory.Read(TTrackerPages.CallOf(FKeep, 'github', '', 'beispiel/atlas'), '#7', ACursor,
    FPage);
end;

procedure TAtlasGitHubHistoryTests.ReadsEveryKindNewestFirst;
const
  cExpected: array[0..12] of string = ('Closed anna', 'Comment ben +Erste Zeile zweite Zeile', 'Reopened ',
    'Closed anna +not_planned', 'Mention ben +andere/repo#5 Fremd', 'Mention ben +#12 Layout umsetzen',
    'Summary anna -Status +Statusfeld', 'Milestone anna -v1.2.0', 'Milestone anna +v1.2.0', 'Assignee anna -ben',
    'Assignee anna +ben', 'Label anna -frage', 'Label anna +bug');
var
  mIndex: Integer;
begin
  FPages.Answer(cTimeline + '1', Fixture('GitHub', 'issue-history.json'));
  Assert.IsTrue(Read.Succeeded);
  Assert.AreEqual(Integer(Length(cExpected)), Integer(Length(FPage.Items)));
  for mIndex := 0 to High(cExpected) do
  begin
    Assert.AreEqual(cExpected[mIndex], Describe(FPage.Items[mIndex]));
  end;
  Assert.AreEqual('', FPage.Cursor);
  Assert.IsFalse(FPage.Truncated);
end;

procedure TAtlasGitHubHistoryTests.TimeIsUtc;
begin
  FPages.Answer(cTimeline + '1', '[' + cComment + ']');
  Assert.IsTrue(Read.Succeeded);
  Assert.AreEqual(1, Integer(Length(FPage.Items)));
  Assert.IsTrue(SameDateTime(EncodeDateTime(2026, 10, 20, 8, 0, 0, 0), FPage.Items[0].Time));
end;

procedure TAtlasGitHubHistoryTests.AssignerWinsOverActor;
begin
  FPages.Answer(cTimeline + '1', '[{"event":"assigned","actor":{"login":"ben"},"assigner":{"login":"anna"},' +
    '"assignee":{"login":"ben"}},{"event":"assigned","actor":{"login":"carl"},"assignee":{"login":"ben"}}]');
  Assert.IsTrue(Read.Succeeded);
  Assert.AreEqual('Assignee carl +ben', Describe(FPage.Items[0]));
  Assert.AreEqual('Assignee anna +ben', Describe(FPage.Items[1]));
end;

procedure TAtlasGitHubHistoryTests.MissingActorIsUnknown;
begin
  FPages.Answer(cTimeline + '1', '[{"event":"reopened","actor":null}]');
  Assert.IsTrue(Read.Succeeded);
  Assert.AreEqual('', FPage.Items[0].Author.Login);
end;

procedure TAtlasGitHubHistoryTests.LongCommentIsShortened;
var
  mText: string;
begin
  FPages.Answer(cTimeline + '1', '[' + cComment.Replace('%d', 'a\nb' + StringOfChar(Char('x'), 5000)) + ']');
  Assert.IsTrue(Read.Succeeded);
  mText := FPage.Items[0].Added[0];
  Assert.AreEqual(TAtlasTrackerTextLimits.cBody, Integer(Length(mText)));
  Assert.IsTrue(mText.StartsWith('a bx'), Copy(mText, 1, 10));
  Assert.IsTrue(mText.EndsWith('…'));
end;

procedure TAtlasGitHubHistoryTests.ReadsUntilShortPage;
begin
  FPages.Answer(cTimeline + '1', TTrackerPages.Items(cComment, 1, 100));
  FPages.Answer(cTimeline + '2', TTrackerPages.Items(cComment, 101, 2));
  Assert.IsTrue(Read.Succeeded);
  Assert.AreEqual(102, Integer(Length(FPage.Items)));
  Assert.AreEqual('Comment anna +102', Describe(FPage.Items[0]));
  Assert.AreEqual('Comment anna +1', Describe(FPage.Items[101]));
  Assert.AreEqual(cTimeline + '1 | ' + cTimeline + '2', FPages.Calls);
  Assert.IsFalse(FPage.Truncated);
end;

procedure TAtlasGitHubHistoryTests.TenFullPagesAreTruncated;
var
  mPage: Integer;
begin
  for mPage := 1 to TAtlasGitHubHistory.cMaxPages + 1 do
  begin
    FPages.Answer(cTimeline + IntToStr(mPage), TTrackerPages.Items(cComment, 1, 100));
  end;
  Assert.IsTrue(Read.Succeeded);
  Assert.AreEqual(1000, Integer(Length(FPage.Items)));
  Assert.IsTrue(FPage.Truncated);
  Assert.IsTrue(FPages.Calls.EndsWith('page=10'), FPages.Calls);
end;

procedure TAtlasGitHubHistoryTests.ShortTenthPageIsComplete;
var
  mPage: Integer;
begin
  for mPage := 1 to TAtlasGitHubHistory.cMaxPages - 1 do
  begin
    FPages.Answer(cTimeline + IntToStr(mPage), TTrackerPages.Items(cComment, 1, 100));
  end;
  FPages.Answer(cTimeline + IntToStr(TAtlasGitHubHistory.cMaxPages), TTrackerPages.Items(cComment, 1, 99));
  Assert.IsTrue(Read.Succeeded);
  Assert.IsFalse(FPage.Truncated);
end;

procedure TAtlasGitHubHistoryTests.ErrorOnLaterPageFails;
var
  mResult: TAtlasTrackerWriteResult;
begin
  FPages.Answer(cTimeline + '1', TTrackerPages.Items(cComment, 1, 100));
  FPages.Answer(cTimeline + '2', '{"message":"API rate limit exceeded"}');
  FPages.Reject(cTimeline + '2', 403);
  mResult := Read;
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mResult.Error);
  Assert.AreEqual(403, mResult.Status);
  Assert.AreEqual('API rate limit exceeded', mResult.Message);
  Assert.AreEqual(0, Integer(Length(FPage.Items)));
end;

procedure TAtlasGitHubHistoryTests.WithoutNumberIsNotConfigured;
begin
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, TAtlasGitHubHistory.Read(
    TTrackerPages.CallOf(FKeep, 'github', '', 'beispiel/atlas'), 'ATL-7', '', FPage).Error);
  Assert.AreEqual('', FPages.Calls);
end;

procedure TAtlasGitHubHistoryTests.CursorIsAlwaysAtEnd;
begin
  Assert.IsTrue(Read('2').Succeeded);
  Assert.AreEqual(0, Integer(Length(FPage.Items)));
  Assert.AreEqual('', FPage.Cursor);
  Assert.AreEqual('', FPages.Calls);
end;

procedure TAtlasGitHubHistoryTests.ProviderOffersHistory;
var
  mProvider: IAtlasTrackerProvider;
  mHistory: IAtlasTrackerHistory;
begin
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerHistory, mHistory));
  FPages.Answer(cTimeline + '1', '[' + cComment + ']');
  Assert.IsTrue(mHistory.ReadHistory(TTrackerPages.CallOf(FKeep, 'github', '', 'beispiel/atlas'), '#7', '',
    FPage).Succeeded);
  Assert.AreEqual(1, Integer(Length(FPage.Items)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubHistoryTests);

end.
