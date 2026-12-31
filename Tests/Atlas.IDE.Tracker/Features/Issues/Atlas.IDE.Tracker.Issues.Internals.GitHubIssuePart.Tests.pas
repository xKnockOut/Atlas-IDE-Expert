/// <summary>Tests des Teils von GitHub für Feldleiste (#2434), Verlauf (#2451) sowie Stimmen und Reaktionen (#2457):
/// erreichbar über den Anbieter.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubIssuePart.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Verträge des Anbieters gegen einen Transport mit festen Antworten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubIssuePartTests = class
  strict private
    /// <summary>Transport mit den Antworten des Tests; lebt über FKeep.</summary>
    FTransport: TFakeMethodTransport;
    /// <summary>Hält FTransport.</summary>
    FKeep: IAtlasCiTransport;
    /// <summary>Anbieter der Tests.</summary>
    FProvider: IAtlasTrackerProvider;
    /// <summary>Aufruf über FTransport bei beispiel/atlas.</summary>
    function Call: TAtlasTrackerCall;
  public
    /// <summary>Neuer Anbieter, Transport ohne Antworten.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Anbieter und Transport frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der Anbieter liest und schreibt Felder; die Kennung bleibt gleich.</summary>
    [Test]
    procedure ProviderOffersFields;
    /// <summary>Der Anbieter liefert den Verlauf.</summary>
    [Test]
    procedure ProviderOffersHistory;
    /// <summary>Der Anbieter nennt die Reaktionen, stimmt ab und reagiert auf einen Kommentar.</summary>
    [Test]
    procedure ProviderOffersReactions;
    /// <summary>Der Teil lebt so lange wie der Anbieter: Eine Schnittstelle des Teils hält ihn.</summary>
    [Test]
    procedure PartKeepsProviderAlive;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Contract.Reactions,
  Atlas.IDE.Tracker.Issues.Providers.GitHub;

const
  /// <summary>Adresse des Repositorys der Tests.</summary>
  cRepo = 'https://api.github.com/repos/beispiel/atlas';
  /// <summary>Adresse des Issues der Tests.</summary>
  cIssue = cRepo + '/issues/7';
  /// <summary>Erste Seite der Timeline.</summary>
  cTimeline = cIssue + '/timeline?per_page=100&page=1';
  /// <summary>Zeitgrenze der Aufrufe.</summary>
  cTimeoutMs = 5000;

{ TAtlasGitHubIssuePartTests }

procedure TAtlasGitHubIssuePartTests.Setup;
begin
  FTransport := TFakeMethodTransport.Create;
  FKeep := FTransport;
  FProvider := TAtlasGitHubTracker.Create;
end;

procedure TAtlasGitHubIssuePartTests.TearDown;
begin
  FProvider := nil;
  FTransport := nil;
  FKeep := nil;
end;

function TAtlasGitHubIssuePartTests.Call: TAtlasTrackerCall;
begin
  Result := TAtlasTrackerCall.Create(TAtlasTrackerTarget.Create('github', '', 'beispiel/atlas', ''), FKeep, cTimeoutMs);
end;

procedure TAtlasGitHubIssuePartTests.ProviderOffersFields;
var
  mFields: IAtlasTrackerIssueFields;
  mSheet: TAtlasIssueFieldSheet;
  mValues: TArray<TAtlasIssueFieldValue>;
  mChange: TAtlasIssueFieldChange;
  mKey: string;
begin
  Assert.IsTrue(Supports(FProvider, IAtlasTrackerIssueFields, mFields));
  Assert.IsFalse(Supports(FProvider, IAtlasTrackerFields), 'sonst zeigt der Beenden-Dialog Feldzeilen');
  FTransport.Answer('GET', cIssue, 200, Fixture('GitHub', 'issue-fields.json'));
  FTransport.Answer('GET', cRepo + '/assignees?per_page=100&page=1', 200, '[{"login":"zoe"}]');
  FTransport.Answer('PATCH', cIssue, 200, '{"number":7,"assignees":[{"login":"zoe"}]}');
  Assert.IsTrue(mFields.ReadFields(Call, '#7', mSheet).Succeeded);
  Assert.IsTrue(mFields.ReadChoices(Call, mSheet, mSheet.Fields[0], mValues).Succeeded);
  mChange := Default(TAtlasIssueFieldChange);
  mChange.Field := mSheet.Fields[0];
  mChange.Values := mValues;
  Assert.IsTrue(mFields.WriteField(Call, '#7', mChange, mKey).Succeeded);
  Assert.AreEqual('#7', mKey);
end;

procedure TAtlasGitHubIssuePartTests.ProviderOffersHistory;
var
  mHistory: IAtlasTrackerHistory;
  mPage: TAtlasIssueActivityPage;
begin
  Assert.IsTrue(Supports(FProvider, IAtlasTrackerHistory, mHistory));
  FTransport.Answer('GET', cTimeline, 200,
    '[{"event":"commented","created_at":"2026-10-20T08:00:00Z","user":{"login":"anna"},"body":"Text"}]');
  Assert.IsTrue(mHistory.ReadHistory(Call, '#7', '', mPage).Succeeded);
  Assert.AreEqual(1, Integer(Length(mPage.Items)));
  Assert.AreEqual('anna', mPage.Items[0].Author.Login);
end;

procedure TAtlasGitHubIssuePartTests.ProviderOffersReactions;
var
  mReactions: IAtlasTrackerReactions;
  mComment: TAtlasTrackerComment;
  mReaction: TAtlasTrackerReaction;
begin
  Assert.IsTrue(Supports(FProvider, IAtlasTrackerReactions, mReactions));
  Assert.AreEqual('+1', mReactions.ReactionNames[0]);
  FTransport.Answer('POST', cIssue + '/reactions', 201, '{"id":1}');
  FTransport.Answer('POST', cRepo + '/issues/comments/12/reactions', 201, '{"id":2}');
  Assert.IsTrue(mReactions.Vote(Call, '#7', True).Succeeded);
  mComment := Default(TAtlasTrackerComment);
  mComment.Id := '12';
  mReaction := Default(TAtlasTrackerReaction);
  mReaction.Name := 'heart';
  Assert.IsTrue(mReactions.React(Call, '#7', mComment, mReaction, True).Succeeded);
end;

procedure TAtlasGitHubIssuePartTests.PartKeepsProviderAlive;
var
  mHistory: IAtlasTrackerHistory;
  mPage: TAtlasIssueActivityPage;
begin
  Assert.IsTrue(Supports(FProvider, IAtlasTrackerHistory, mHistory));
  FProvider := nil;
  FTransport.Answer('GET', cTimeline, 200, '[]');
  Assert.IsTrue(mHistory.ReadHistory(Call, '#7', '', mPage).Succeeded);
  Assert.AreEqual(0, Integer(Length(mPage.Items)));
end;

end.
