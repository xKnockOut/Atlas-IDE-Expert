/// <summary>Tests zum Lesen der Werte eines GitHub-Repositorys (#3804) gegen einen Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubReads.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Seiten, Fehler mit Status, eigener Login und Zeitgrenze.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubReadsTests = class
  public
    /// <summary>Eine volle Seite zieht die nächste nach; eine kürzere ist die letzte.</summary>
    [Test]
    procedure ReadsFollowingPages;
    /// <summary>Nach cMaxPages vollen Seiten ist Schluss.</summary>
    [Test]
    procedure StopsAfterMaxPages;
    /// <summary>Zuständige mit Login, Meilensteine mit Nummer und Titel.</summary>
    [Test]
    procedure ReadsAssigneesAndMilestones;
    /// <summary>Ein Fehler kommt mit Status und Text zurück; eine unlesbare Liste ist Invalid.</summary>
    [Test]
    procedure ErrorsKeepStatusAndText;
    /// <summary>Ohne Repository wird nichts abgefragt.</summary>
    [Test]
    procedure WithoutRepositoryNotConfigured;
    /// <summary>Eigener Login; eine Antwort ohne ihn ist Invalid.</summary>
    [Test]
    procedure ReadsOwnLogin;
    /// <summary>Ist die Zeit um, geht keine Anfrage mehr hinaus.</summary>
    [Test]
    procedure NoRequestWithoutTime;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Internals.GitHubReads,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  /// <summary>Anfang aller Adressen des Repositorys.</summary>
  cRepo = 'https://api.github.com/repos/beispiel/atlas';
  /// <summary>Einträge einer vollen Seite.</summary>
  cFullPage = 100;

/// <summary>Aufruf beim GitHub-Ziel über ATransport mit ATimeoutMs.</summary>
function CallOf(const ATransport: IAtlasCiTransport; ATimeoutMs: Integer = 5000): TAtlasTrackerCall;
begin
  Result := TAtlasTrackerCall.Create(GitHubTarget, ATransport, ATimeoutMs);
end;

/// <summary>Volle Seite mit Labels, die mit AStart beginnen.</summary>
function FullPage(const AStart: string): string;
var
  mItems: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mItems, cFullPage);
  for mIndex := 0 to High(mItems) do
  begin
    mItems[mIndex] := Format('{"name":"%s%d"}', [AStart, mIndex]);
  end;
  Result := '[' + string.Join(',', mItems) + ']';
end;

{ TAtlasGitHubReadsTests }

procedure TAtlasGitHubReadsTests.ReadsFollowingPages;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mNames: TArray<string>;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('GET', cRepo + '/labels?per_page=100&page=2', 200, '[{"name":"bug"}]');
  mFake.Answer('GET', cRepo + '/labels?per_page=100', 200, FullPage('a'));
  Assert.IsTrue(TAtlasGitHubReads.Labels(CallOf(mTransport), mNames).Succeeded);
  Assert.AreEqual(cFullPage + 1, Integer(Length(mNames)));
  Assert.AreEqual('a0', mNames[0]);
  Assert.AreEqual('bug', mNames[cFullPage]);
  Assert.AreEqual(2, Integer(Length(mFake.Calls)));
end;

procedure TAtlasGitHubReadsTests.StopsAfterMaxPages;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mNames: TArray<string>;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('GET', cRepo + '/labels', 200, FullPage('a'));
  Assert.IsTrue(TAtlasGitHubReads.Labels(CallOf(mTransport), mNames).Succeeded);
  Assert.AreEqual(TAtlasGitHubReads.cMaxPages, Integer(Length(mFake.Calls)));
end;

procedure TAtlasGitHubReadsTests.ReadsAssigneesAndMilestones;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mNames: TArray<string>;
  mMilestones: TArray<TAtlasGitHubMilestone>;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('GET', cRepo + '/assignees', 200, '[{"login":"kim"},{"login":"alex"}]');
  mFake.Answer('GET', cRepo + '/milestones?state=open', 200, '[{"number":7,"title":"v2.6.0"}]');
  Assert.IsTrue(TAtlasGitHubReads.Assignees(CallOf(mTransport), mNames).Succeeded);
  Assert.AreEqual('kim,alex', string.Join(',', mNames));
  Assert.IsTrue(TAtlasGitHubReads.Milestones(CallOf(mTransport), mMilestones).Succeeded);
  Assert.AreEqual(1, Integer(Length(mMilestones)));
  Assert.AreEqual(7, mMilestones[0].Number);
  Assert.AreEqual('v2.6.0', mMilestones[0].Title);
end;

procedure TAtlasGitHubReadsTests.ErrorsKeepStatusAndText;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mNames: TArray<string>;
  mResult: TAtlasTrackerWriteResult;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.AnswerOnce('GET', cRepo + '/labels', 403, '{"message":"API rate limit exceeded"}');
  mFake.Answer('GET', cRepo + '/labels', 200, '{}');
  mResult := TAtlasGitHubReads.Labels(CallOf(mTransport), mNames);
  Assert.AreEqual(403, mResult.Status);
  Assert.AreEqual('API rate limit exceeded', mResult.Message);
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid),
    Ord(TAtlasGitHubReads.Labels(CallOf(mTransport), mNames).Error));
end;

procedure TAtlasGitHubReadsTests.WithoutRepositoryNotConfigured;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCall: TAtlasTrackerCall;
  mNames: TArray<string>;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mCall := CallOf(mTransport);
  mCall.Target.Project := '';
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(TAtlasGitHubReads.Labels(mCall, mNames).Error));
  Assert.AreEqual(0, Integer(Length(mFake.Calls)));
end;

procedure TAtlasGitHubReadsTests.ReadsOwnLogin;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mMe: string;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.AnswerOnce('GET', 'https://api.github.com/user', 200, '{"login":"kim"}');
  mFake.Answer('GET', 'https://api.github.com/user', 200, '{}');
  Assert.IsTrue(TAtlasGitHubReads.Me(CallOf(mTransport), mMe).Succeeded);
  Assert.AreEqual('kim', mMe);
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(TAtlasGitHubReads.Me(CallOf(mTransport), mMe).Error));
end;

procedure TAtlasGitHubReadsTests.NoRequestWithoutTime;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mMe: string;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  Assert.AreEqual(Ord(TAtlasCiFetchError.Timeout), Ord(TAtlasGitHubReads.Me(CallOf(mTransport, 0), mMe).Error));
  Assert.AreEqual(0, Integer(Length(mFake.Calls)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubReadsTests);

end.
