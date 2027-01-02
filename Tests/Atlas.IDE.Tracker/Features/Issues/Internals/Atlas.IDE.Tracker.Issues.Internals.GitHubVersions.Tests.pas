/// <summary>Tests der Meilensteine aus GitHub: lesen, blockierte zählen, offene Issues und Schließen, gegen einen
/// Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubVersions.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Internals.VersionsAccess,
  Atlas.Tests.TrackerPages;

type
  /// <summary>Tests von TAtlasGitHubVersions.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubVersionsTests = class
  private
    FPages: TTrackerPages;
    FTransport: IAtlasCiTransport;
    /// <summary>Ein Meilenstein mit AOpen offenen und AClosed erledigten Issues; ADue als JSON-Wert.</summary>
    class function MilestoneJson(ANumber: Integer; const ATitle, ADue: string; AOpen, AClosed: Integer): string;
      static;
    /// <summary>Seite APage der offenen Issues des Meilensteins AMilestone.</summary>
    class function IssuesUrl(AMilestone, APage: Integer): string; static;
    /// <summary>Ein Meilenstein mit Nummer und Titel.</summary>
    class function Milestone(const ANumber, ATitle: string): TAtlasTrackerVersion; static;
    /// <summary>Zahlen als „offen/erledigt/blockiert“.</summary>
    class function CountsOf(const AVersion: TAtlasTrackerVersion): string; static;
    /// <summary>Aufruf beim Repository AProject.</summary>
    function CallOf(const AProject: string): TAtlasTrackerCall;
    /// <summary>Lädt die Meilensteine aus AMilestones (JSON ohne Klammern).</summary>
    function Load(const AMilestones: string; out ASnapshot: TAtlasTrackerVersionSnapshot;
      out AError: TAtlasCiFetchError): Boolean;
  public
    /// <summary>Transport ohne Antworten.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Transport freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Tag, Zahlen, Seite und Reihenfolge der Meilensteine; ohne offene Issues keine weitere Anfrage.
    /// </summary>
    [Test]
    procedure ReadsMilestones;
    /// <summary>Blockiert zählt Issues mit offenen Blockern, ohne Pull Requests.</summary>
    [Test]
    procedure CountsBlockedIssues;
    /// <summary>Ältere Server ohne die Zusammenfassung: unbekannt, nicht 0.</summary>
    [Test]
    procedure WithoutSummaryBlockedIsUnknown;
    /// <summary>Nach drei vollen Seiten steht „mindestens“.</summary>
    [Test]
    procedure ManyIssuesGiveAtLeast;
    /// <summary>Scheitert das Lesen der Issues, bleiben offen und erledigt; weitere Meilensteine fragt niemand.
    /// </summary>
    [Test]
    procedure IssueErrorKeepsOpenAndDone;
    /// <summary>Verborgenes oder unbekanntes Repository: Unauthorized; ohne Repository NotConfigured; ungültige
    /// Antwort Invalid.</summary>
    [Test]
    procedure LoadErrors;
    /// <summary>Offene Issues ohne Pull Requests, höchstens so viele wie verlangt.</summary>
    [Test]
    procedure OpenIssuesWithoutPulls;
    /// <summary>Suchtext mit Titel; Anführungszeichen im Titel beenden die Angabe nicht.</summary>
    [Test]
    procedure OpenQueryQuotesTitle;
    /// <summary>Verschieben nennt die Nummer des neuen Meilensteins.</summary>
    [Test]
    procedure MoveNamesMilestone;
    /// <summary>Schließen: ein PATCH; eine Ablehnung kommt mit Status und Text zurück, ohne Schreibweg geht nichts
    /// hinaus.</summary>
    [Test]
    procedure MarkReleasedCloses;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.GitHubVersions,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  /// <summary>Repository der Tests in der API.</summary>
  cRepository = 'https://api.github.com/repos/beispiel/atlas';
  /// <summary>Liste der offenen Meilensteine.</summary>
  cMilestones = cRepository + '/milestones?state=open&sort=due_on&per_page=100';
  /// <summary>Offenes Issue, das von keinem anderen abhängt.</summary>
  cFree = '{"number":%d,"title":"frei","issue_dependencies_summary":{"blocked_by":0,"total_blocked_by":2}}';

{ TAtlasGitHubVersionsTests }

procedure TAtlasGitHubVersionsTests.SetUp;
begin
  FPages := TTrackerPages.Create;
  FTransport := FPages;
end;

procedure TAtlasGitHubVersionsTests.TearDown;
begin
  FPages := nil;
  FTransport := nil;
end;

class function TAtlasGitHubVersionsTests.MilestoneJson(ANumber: Integer; const ATitle, ADue: string; AOpen,
  AClosed: Integer): string;
begin
  Result := Format('{"number":%d,"title":"%s","due_on":%s,"open_issues":%d,"closed_issues":%d,' +
    '"html_url":"https://github.com/beispiel/atlas/milestone/%d"}', [ANumber, ATitle, ADue, AOpen, AClosed, ANumber]);
end;

class function TAtlasGitHubVersionsTests.IssuesUrl(AMilestone, APage: Integer): string;
begin
  Result := cRepository + Format('/issues?milestone=%d&state=open&per_page=100&page=%d', [AMilestone, APage]);
end;

class function TAtlasGitHubVersionsTests.Milestone(const ANumber, ATitle: string): TAtlasTrackerVersion;
begin
  Result := Default(TAtlasTrackerVersion);
  Result.Id := ANumber;
  Result.Name := ATitle;
end;

class function TAtlasGitHubVersionsTests.CountsOf(const AVersion: TAtlasTrackerVersion): string;
begin
  Result := Format('%d/%d/%d', [AVersion.Counts.Open, AVersion.Counts.Done, AVersion.Counts.Blocked]);
end;

function TAtlasGitHubVersionsTests.CallOf(const AProject: string): TAtlasTrackerCall;
begin
  Result := TTrackerPages.CallOf(FTransport, 'github', '', AProject);
end;

function TAtlasGitHubVersionsTests.Load(const AMilestones: string; out ASnapshot: TAtlasTrackerVersionSnapshot;
  out AError: TAtlasCiFetchError): Boolean;
var
  mAccess: IAtlasTrackerVersions;
  mRequest: TAtlasTrackerVersionRequest;
begin
  FPages.Answer(cMilestones, '[' + AMilestones + ']');
  mRequest := Default(TAtlasTrackerVersionRequest);
  mRequest.Call := CallOf('beispiel/atlas');
  mAccess := TAtlasGitHubVersions.Create;
  Result := mAccess.Load(mRequest, ASnapshot, AError);
end;

procedure TAtlasGitHubVersionsTests.ReadsMilestones;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
begin
  Assert.IsTrue(Load(MilestoneJson(5, 'v2.3.0', 'null', 0, 7) + ',' +
    MilestoneJson(3, 'v2.2.0', '"2026-11-20T08:00:00Z"', 0, 4), mSnapshot, mError));
  Assert.AreEqual(Ord(TAtlasTrackerVersionKind.Milestone), Ord(mSnapshot.Kind));
  Assert.AreEqual(2, Integer(Length(mSnapshot.Versions)));
  Assert.AreEqual('3 v2.2.0 0/4/0', mSnapshot.Versions[0].Id + ' ' + mSnapshot.Versions[0].Name + ' ' +
    CountsOf(mSnapshot.Versions[0]));
  Assert.AreEqual(Double(EncodeDate(2026, 11, 20)), Double(mSnapshot.Versions[0].ReleaseDate), 0, 'Tag in UTC');
  Assert.AreEqual('https://github.com/beispiel/atlas/milestone/3', mSnapshot.Versions[0].Page);
  Assert.AreEqual(3, mSnapshot.Versions[0].Ordinal);
  Assert.AreEqual(Double(0), Double(mSnapshot.Versions[1].ReleaseDate), 0);
  Assert.AreEqual(Ord(TAtlasCiFetchError.None), Ord(mSnapshot.CountsError));
  Assert.AreEqual(cMilestones, FPages.Calls);
end;

procedure TAtlasGitHubVersionsTests.CountsBlockedIssues;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
begin
  FPages.Answer(IssuesUrl(3, 1), '[' + cFree.Replace('%d', '10') +
    ',{"number":11,"issue_dependencies_summary":{"blocked_by":2,"total_blocked_by":2}},' +
    '{"number":12,"pull_request":{},"issue_dependencies_summary":{"blocked_by":1}},{"number":13,"pull_request":{}}]');
  Assert.IsTrue(Load(MilestoneJson(3, 'v2.2.0', 'null', 4, 1), mSnapshot, mError));
  Assert.AreEqual('4/1/1', CountsOf(mSnapshot.Versions[0]));
  Assert.IsFalse(mSnapshot.Versions[0].Counts.BlockedAtLeast);
  Assert.AreEqual(cMilestones + ' | ' + IssuesUrl(3, 1), FPages.Calls);
end;

procedure TAtlasGitHubVersionsTests.WithoutSummaryBlockedIsUnknown;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
begin
  FPages.Answer(IssuesUrl(3, 1), '[' + cFree.Replace('%d', '10') + ',{"number":11}]');
  Assert.IsTrue(Load(MilestoneJson(3, 'v2.2.0', 'null', 2, 1), mSnapshot, mError));
  Assert.AreEqual('2/1/-1', CountsOf(mSnapshot.Versions[0]));
  Assert.AreEqual(Ord(TAtlasCiFetchError.None), Ord(mSnapshot.CountsError));
end;

procedure TAtlasGitHubVersionsTests.ManyIssuesGiveAtLeast;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
begin
  FPages.Answer(IssuesUrl(3, 1), TTrackerPages.Items(cFree, 1, 100));
  FPages.Answer(IssuesUrl(3, 2), TTrackerPages.Items(cFree.Replace('"blocked_by":0', '"blocked_by":1'), 101, 100));
  FPages.Answer(IssuesUrl(3, 3), TTrackerPages.Items(cFree, 201, 100));
  Assert.IsTrue(Load(MilestoneJson(3, 'v2.2.0', 'null', 410, 0), mSnapshot, mError));
  Assert.AreEqual('410/0/100', CountsOf(mSnapshot.Versions[0]));
  Assert.IsTrue(mSnapshot.Versions[0].Counts.BlockedAtLeast);
  Assert.AreEqual(string.Join(' | ', TArray<string>.Create(cMilestones, IssuesUrl(3, 1), IssuesUrl(3, 2),
    IssuesUrl(3, 3))), FPages.Calls);
end;

procedure TAtlasGitHubVersionsTests.IssueErrorKeepsOpenAndDone;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
begin
  FPages.Reject(IssuesUrl(3, 1), 403);
  Assert.IsTrue(Load(MilestoneJson(3, 'v2.2.0', 'null', 2, 1) + ',' + MilestoneJson(5, 'v2.3.0', 'null', 6, 0) + ',' +
    MilestoneJson(7, 'v2.4.0', 'null', 0, 0), mSnapshot, mError));
  Assert.AreEqual('2/1/-1 6/0/-1 0/0/0', CountsOf(mSnapshot.Versions[0]) + ' ' + CountsOf(mSnapshot.Versions[1]) +
    ' ' + CountsOf(mSnapshot.Versions[2]));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(mSnapshot.CountsError));
  Assert.AreEqual(cMilestones + ' | ' + IssuesUrl(3, 1), FPages.Calls);
end;

procedure TAtlasGitHubVersionsTests.LoadErrors;
var
  mAccess: IAtlasTrackerVersions;
  mRequest: TAtlasTrackerVersionRequest;
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mError: TAtlasCiFetchError;
begin
  mAccess := TAtlasGitHubVersions.Create;
  mRequest := Default(TAtlasTrackerVersionRequest);
  mRequest.Call := CallOf('beispiel/atlas');
  Assert.IsFalse(mAccess.Load(mRequest, mSnapshot, mError), '404');
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(mError));
  FPages.Answer(cMilestones, '{"message":"x"}');
  Assert.IsFalse(mAccess.Load(mRequest, mSnapshot, mError), 'keine Liste');
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(mError));
  mRequest.Call := CallOf('');
  Assert.IsFalse(mAccess.Load(mRequest, mSnapshot, mError), 'ohne Repository');
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mError));
end;

procedure TAtlasGitHubVersionsTests.OpenIssuesWithoutPulls;
var
  mAccess: IAtlasTrackerVersions;
  mIssues: TArray<TAtlasTrackerIssue>;
  mError: TAtlasCiFetchError;
begin
  mAccess := TAtlasGitHubVersions.Create;
  FPages.Answer(IssuesUrl(3, 1), '[{"number":10,"title":"Eins"},{"number":11,"title":"PR","pull_request":{}},' +
    '{"number":12,"title":"Zwei"},{"number":13,"title":"Drei"}]');
  Assert.IsTrue(mAccess.OpenIssues(CallOf('beispiel/atlas'), Default(TAtlasTrackerVersionField),
    Milestone('3', 'v2.2.0'), 2, mIssues, mError));
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Assert.AreEqual('#10 Eins #12 Zwei', mIssues[0].Key + ' ' + mIssues[0].Title + ' ' + mIssues[1].Key + ' ' +
    mIssues[1].Title);
  Assert.AreEqual(12, mIssues[1].Number);
  Assert.IsFalse(mAccess.OpenIssues(CallOf('beispiel/atlas'), Default(TAtlasTrackerVersionField),
    Milestone('*', 'v2.2.0'), 2, mIssues, mError), 'keine Nummer');
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mError));
end;

procedure TAtlasGitHubVersionsTests.OpenQueryQuotesTitle;
var
  mAccess: IAtlasTrackerVersions;
begin
  mAccess := TAtlasGitHubVersions.Create;
  Assert.AreEqual('is:open milestone:"Version 2.2 is:closed"', mAccess.OpenQuery(Default(TAtlasTrackerVersionField),
    Milestone('3', 'Version 2.2 is:closed')));
  // Ohne die Anführungszeichen gesucht, fände GitHub nichts.
  Assert.AreEqual('', mAccess.OpenQuery(Default(TAtlasTrackerVersionField), Milestone('3', '2.3 "Herbst"')));
end;

procedure TAtlasGitHubVersionsTests.MoveNamesMilestone;
var
  mAccess: IAtlasTrackerVersions;
  mMove: TAtlasTrackerVersionMove;
begin
  mAccess := TAtlasGitHubVersions.Create;
  mMove := mAccess.MoveOf(Default(TAtlasTrackerVersionField), Milestone('3', 'v2.2.0'), Milestone('5', 'v2.3.0'),
    TArray<string>.Create('#10', '#12'));
  Assert.AreEqual('milestone:"v2.3.0"', mMove.Command);
  Assert.AreEqual('#10,#12', string.Join(',', mMove.Keys));
end;

procedure TAtlasGitHubVersionsTests.MarkReleasedCloses;
var
  mFake: TFakeMethodTransport;
  mCall: TAtlasTrackerCall;
  mTransport: IAtlasCiTransport;
  mAccess: IAtlasTrackerVersions;
  mResult: TAtlasTrackerWriteResult;
begin
  mAccess := TAtlasGitHubVersions.Create;
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mCall := TTrackerPages.CallOf(mTransport, 'github', '', 'beispiel/atlas');
  mFake.Answer('PATCH', cRepository + '/milestones/3', 200, '{"state":"closed"}');
  mFake.Answer('PATCH', cRepository + '/milestones/4', 403, '{"message":"Must have push access"}');
  Assert.IsTrue(mAccess.MarkReleased(mCall, Default(TAtlasTrackerVersionField), Milestone('3', 'v2.2.0')).Succeeded);
  Assert.AreEqual('PATCH ' + cRepository + '/milestones/3', string.Join(',', mFake.Calls));
  Assert.AreEqual('{"state":"closed"}', string.Join(',', mFake.Bodies));
  mResult := mAccess.MarkReleased(mCall, Default(TAtlasTrackerVersionField), Milestone('4', 'v2.3.0'));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(mResult.Error));
  Assert.AreEqual('Must have push access', mResult.Message);
  Assert.AreEqual(403, mResult.Status);
  mResult := mAccess.MarkReleased(CallOf('beispiel/atlas'), Default(TAtlasTrackerVersionField),
    Milestone('3', 'v2.2.0'));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mResult.Error), 'nur Lesen möglich');
  mResult := mAccess.MarkReleased(mCall, Default(TAtlasTrackerVersionField), Milestone('../1', 'x'));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mResult.Error), 'keine Nummer');
  Assert.AreEqual(2, Integer(Length(mFake.Calls)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubVersionsTests);

end.
