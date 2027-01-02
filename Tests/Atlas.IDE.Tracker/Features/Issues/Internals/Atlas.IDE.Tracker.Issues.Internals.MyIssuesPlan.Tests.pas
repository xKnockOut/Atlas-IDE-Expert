unit Atlas.IDE.Tracker.Issues.Internals.MyIssuesPlan.Tests;

// Tests von „Meine Issues“ ohne IDE (#1967): „Alle Tracker-Projekte“ mit Gruppen und gemeinsamen Abfragen, „Alle
// zusammen“ (#2645) mit Quelle je Zeile, was nur für ein Projekt gilt, und was eine Aktion an einer Zeile auslöst.
// Sperren je Zeile (#2437): das Recht im Tracker-Projekt der Zeile, einmal je Projekt gefragt. Titel (#1271): Name nach
// der Wahl der Klappliste, Punkt über alle gezeigten Projekte.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasMyIssuesPlanTests = class
  public
    [Test]
    procedure CommonQueriesByName;
    [Test]
    procedure AllViewGroupsAndKeepsQuery;
    /// <summary>Gezählte Trefferzahlen (#2440) aller Projekte werden addiert.</summary>
    [Test]
    procedure AllViewAddsCountsUp;
    /// <summary>Nennt eine Abfrage selbst ihr Projekt, zählt jedes Tracker-Projekt dieselben Issues: keine Summe.
    /// </summary>
    [Test]
    procedure OwnProjectIsNotAddedUp;
    /// <summary>Gespeicherte Suchen (#2439) sind über ihre Kennung gemeinsam, nicht über den Namen.</summary>
    [Test]
    procedure CommonSavedQueriesById;
    [Test]
    procedure AllViewWithoutGroups;
    [Test]
    procedure TogetherViewMergesRowsWithOrigin;
    [Test]
    procedure TogetherViewNamesFailedSourcesBelow;
    [Test]
    procedure TogetherViewAppliesOrderAndFilter;
    /// <summary>#3803: Zur Wahl stehen auch Tags, aber nur, wenn die Zeilen sie zeigen (issues.tags).</summary>
    [Test]
    procedure TogetherViewOffersShownTags;
    /// <summary>#3803: Der Tracker einer Zeile kommt aus ihrer Quelle bzw. Gruppe, sonst aus der Ansicht.</summary>
    [Test]
    procedure TargetOfRowFindsTracker;
    [Test]
    procedure TogetherViewRowFactsPerSource;
    [Test]
    procedure TogetherViewWithoutSources;
    [Test]
    procedure MarksNameConnectionOrProject;
    [Test]
    procedure ProjectOfRowFindsSource;
    [Test]
    procedure ProjectOfRowAfterNewList;
    [Test]
    procedure TakeWaitingSkipsUnusable;
    /// <summary>„Beginnen“ in der Vorschau: nur das Projekt mit demselben Tracker, nie das zufällig gewählte.
    /// </summary>
    [Test]
    procedure ProjectOfTrackerFindsOwner;
    /// <summary>Verbindung ohne eigenes Tracker-Projekt (ganzes YouTrack): Sie nimmt jedes Issue des Servers, das
    /// kein genaueres Projekt hat. GitHub ohne Repository gilt für keines, denn „#12“ gibt es in jedem.</summary>
    [Test]
    procedure ProjectOfTrackerTakesWholeServer;
    [Test]
    procedure ProjectBoundState;
    [Test]
    procedure RowActionSteps;
    /// <summary>issues.reactions aus (#2457): Die Zeilen verlieren ihre Stimmen, der gemerkte Stand behält sie.
    /// </summary>
    [Test]
    procedure WithoutVotesKeepsState;
    /// <summary>„Meine Issues“ eines Projekts nach Stimmen (#2457): meiste zuerst, dann zuletzt geändert; der gemerkte
    /// Stand behält die Folge der Abfrage, die übrigen Sortierungen auch.</summary>
    [Test]
    procedure OneProjectSortsByVotes;
    /// <summary>Die Sortierung gilt auch für die Zeilen des Filters der Sprint- oder Versionen-Kachel (#4343); der
    /// Filter eines anderen Projekts ändert nichts.</summary>
    [Test]
    procedure TileFilterIsSortedToo;
    /// <summary>issues.reactions aus (#2457): Die gewählte Sortierung „Stimmen“ gilt als „zuletzt geändert“, die
    /// übrigen
    /// bleiben.</summary>
    [Test]
    procedure OrderWithoutVotesIsUpdated;
    /// <summary>„Alle zusammen“: Jede Zeile folgt dem Recht in ihrem Projekt, auch bei gleicher Kennung.</summary>
    [Test]
    procedure RowLocksFollowSourceOfRow;
    /// <summary>„Alle Tracker-Projekte“: Es gilt das Projekt der Gruppe, jedes wird nur einmal gefragt.</summary>
    [Test]
    procedure RowLocksFollowGroupOnce;
    /// <summary>Ein Projekt: „nur eigene“ sperrt fremde Zeilen, eigene und die ohne bekannten Melder bleiben frei.
    /// </summary>
    [Test]
    procedure RowLocksOfSingleProject;
    /// <summary>Bei GitHub reicht das eigene Issue nicht: Zuständige und Labels übergeht es ohne die Rolle Triage.
    /// </summary>
    [Test]
    procedure RowLocksOfOwnGitHubIssue;
    /// <summary>Führt „Beginnen“ den Tracker nicht nach, ist nur „Prüfen“ gesperrt.</summary>
    [Test]
    procedure LocalStartStaysFree;
    /// <summary>„Prüfen …“ braucht kein Recht am Issue, wenn der Zustand im GitHub-Projekt steht; „Beginnen“ mit
    /// Zuweisung schon.</summary>
    [Test]
    procedure ReviewInProjectStaysFree;
    /// <summary>Kommt das Recht dazu, ist beim nächsten Lesen der Ansicht alles frei; ebenso ohne Dienst.</summary>
    [Test]
    procedure RowLocksEndWithRight;
    /// <summary>„Weiterarbeiten“ wechselt nur auf den gemerkten Branch und braucht kein Recht; ohne Branch ist es
    /// „Beginnen“.</summary>
    [Test]
    procedure ResumeOnBranchStaysFree;
    /// <summary>Zeilen ohne eigene Angabe sind frei.</summary>
    [Test]
    procedure RowsWithoutLockAreFree;
    /// <summary>Eine Zeile nach Kennung; fehlt sie, bleibt die Kennung.</summary>
    [Test]
    procedure ItemOfListByKey;
    /// <summary>„gleich beginnen“: im Projekt des Trackers, sonst im Projekt des Dialogs, wenn das Issue nur in ein
    /// anderes Tracker-Projekt desselben Servers ging; bei GitHub nie in der Arbeitskopie eines anderen Repositorys.
    /// </summary>
    [Test]
    procedure StartProjectFallsBackToDialog;
    /// <summary>Name im Titel: automatisch das Projekt, sonst die gewählte Zeile bzw. „Alle …“.</summary>
    [Test]
    procedure ChosenNameFollowsPicker;
    /// <summary>Punkt im Titel: ein Projekt mit neuen Änderungen reicht, gleich an welcher Stelle.</summary>
    [Test]
    procedure AnyUnseenAsksEveryProject;
    /// <summary>„Alle …“: Ist nur im zweiten Tracker-Projekt etwas neu, hat der Titel der Kachel denselben Punkt wie
    /// die Ansicht.</summary>
    [Test]
    procedure TitleOfAllMatchesView;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Internals.MyIssuesPlan,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

/// <summary>Vollständige Auskunft zu AProjects; bearbeiten und verknüpfen darf anna in AGranted, mit AOwn eigene Issues
/// auch sonst bearbeiten.
/// </summary>
function EditRights(const AProjects, AGranted: TArray<string>; AOwn: Boolean): IAtlasTrackerRights;
var
  mRights: TAtlasTrackerRights;
begin
  mRights := TAtlasTrackerRights.Unknown;
  mRights.Reported := [TAtlasTrackerRight.CreateIssue, TAtlasTrackerRight.UpdateIssue, TAtlasTrackerRight.LinkIssue];
  mRights.Projects := AProjects;
  mRights.Grants[TAtlasTrackerRight.CreateIssue].Everywhere := True;
  mRights.Grants[TAtlasTrackerRight.UpdateIssue].Projects := AGranted;
  mRights.Grants[TAtlasTrackerRight.LinkIssue].Projects := AGranted;
  mRights.Me := 'anna';
  if AOwn then
  begin
    mRights.OnOwnIssues := [TAtlasTrackerRight.UpdateIssue];
  end;
  Result := TFixedRights.Create(mRights);
end;

/// <summary>Tracker eines Projekts „o/code.dproj“ → Repository „o/code“; AStart: „Beginnen“ führt ihn nach.</summary>
function RepositoryOf(const AProject: string; AStart: Boolean): TAtlasIssuesRowTracker;
begin
  Result.Target := TAtlasTrackerTarget.Create('github', 'https://github.com', ChangeFileExt(AProject, ''), '');
  Result.StartNeedsRight := AStart;
  Result.ReviewNeedsRight := True;
end;

/// <summary>Zugriff für RowLocks, wenn „Beginnen“ überall den Tracker nachführt.</summary>
function Trackers: TAtlasIssuesRowTrackerOf;
begin
  Result :=
    function(const AProject: string): TAtlasIssuesRowTracker
    begin
      Result := RepositoryOf(AProject, True);
    end;
end;

function Query(const AName: string): TAtlasTrackerQuery;
begin
  Result := TAtlasTrackerQuery.Create(AName, '', '', '');
end;

function Issue(const AKey: string): TAtlasTrackerIssue;
begin
  Result := TAtlasTrackerIssue.Empty;
  Result.Key := AKey;
end;

function Group(const ACaption: string; const AKeys: TArray<string>; const AQueries: TArray<TAtlasTrackerQuery>;
  AQuerying: Boolean): TAtlasIssuesGroupView;
var
  mKey: string;
begin
  Result := Default(TAtlasIssuesGroupView);
  Result.Caption := ACaption;
  Result.Project := ACaption + '.dproj';
  Result.View.Status := TAtlasIssuesStatus.Ready;
  Result.View.Querying := AQuerying;
  Result.View.Queries := AQueries;
  for mKey in AKeys do
  begin
    Result.View.Items := Result.View.Items + [Issue(mKey)];
  end;
end;

/// <summary>Quelle „Verbindung · Projekt“ mit den offenen Issues AKeys; der Ordner heißt wie das Projekt.</summary>
function Origin(const AConnection, AProject: string; const AKeys: TArray<string>): TAtlasIssuesTogetherSource;
var
  mKey: string;
  mIssue: TAtlasTrackerIssue;
begin
  Result := Default(TAtlasIssuesTogetherSource);
  Result.Choice.Connection := AConnection;
  Result.Choice.Project := AProject;
  Result.Choice.Match := AProject + '.dproj';
  Result.Target := TAtlasTrackerTarget.Create('github', 'https://github.com', AProject, '');
  Result.View.Status := TAtlasIssuesStatus.Ready;
  Result.View.Queries := TArray<TAtlasTrackerQuery>.Create(Query('Meine'));
  for mKey in AKeys do
  begin
    mIssue := Issue(mKey);
    mIssue.Title := AProject + ' ' + mKey;
    mIssue.State := 'open';
    Result.View.Items := Result.View.Items + [mIssue];
  end;
end;

/// <summary>„Alle zusammen“ aus ASources in der Folge der Quellen und ohne Filter.</summary>
function Together(const ASources: TArray<TAtlasIssuesTogetherSource>): TAtlasIssuesView;
begin
  Result := TAtlasMyIssuesPlan.TogetherView(Default(TAtlasIssuesView), ASources, TAtlasMergeOrder.Source,
    TAtlasMergeFilter.None);
end;

procedure TAtlasMyIssuesPlanTests.CommonQueriesByName;
var
  mCommon: TArray<TAtlasTrackerQuery>;
begin
  mCommon := TAtlasMyIssuesPlan.CommonQueries(TArray<TAtlasTrackerQuery>.Create(Query('Meine'), Query('Offen'),
    Query('Sprint')), TArray<TAtlasTrackerQuery>.Create(Query('offen'), Query('Meine')));
  Assert.AreEqual(2, Integer(Length(mCommon)));
  Assert.AreEqual('Meine', mCommon[0].Name);
  Assert.AreEqual('Offen', mCommon[1].Name, 'Name aus der ersten Liste');
  Assert.AreEqual(0, Integer(Length(TAtlasMyIssuesPlan.CommonQueries(nil, mCommon))));
  mCommon := nil;
end;

procedure TAtlasMyIssuesPlanTests.AllViewGroupsAndKeepsQuery;
var
  mBase, mView: TAtlasIssuesView;
  mGroups: TArray<TAtlasIssuesGroupView>;
begin
  mBase := Default(TAtlasIssuesView);
  mBase.Queries := TArray<TAtlasTrackerQuery>.Create(Query('Meine'), Query('Offen'), Query('Sprint'));
  mBase.QueryIndex := 1;
  mBase.QueryCounts := TArray<Integer>.Create(1, 2, 3);
  mBase.Filter := 'Sprint 12';
  mBase.Items := TArray<TAtlasTrackerIssue>.Create(Issue('X-1'));
  mGroups := TArray<TAtlasIssuesGroupView>.Create(
    Group('A', TArray<string>.Create('A-1', 'A-2', 'A-3'), TArray<TAtlasTrackerQuery>.Create(Query('Offen'),
    Query('Meine')), False),
    Group('B', TArray<string>.Create('B-1'), TArray<TAtlasTrackerQuery>.Create(Query('Offen')), True));
  mView := TAtlasMyIssuesPlan.AllView(mBase, mGroups, 2);
  Assert.AreEqual(Integer(Ord(TAtlasIssuesStatus.Ready)), Integer(Ord(mView.Status)));
  Assert.AreEqual('', mView.Filter, 'ohne Filter der Sprint-Kachel');
  Assert.IsTrue(mView.Querying, 'eine Gruppe fragt noch');
  Assert.AreEqual(2, Integer(Length(mView.Groups)));
  Assert.AreEqual(3, Integer(Length(mView.Items)), 'höchstens zwei je Gruppe');
  Assert.AreEqual('A-1', mView.Items[0].Key);
  Assert.AreEqual('B-1', mView.Items[2].Key);
  Assert.AreEqual(1, Integer(Length(mView.Queries)), 'nur gemeinsame Abfragen');
  Assert.AreEqual('Offen', mView.Queries[0].Name);
  Assert.AreEqual(0, mView.QueryIndex, 'gewählte Abfrage nach Namen');
  Assert.AreEqual(0, Integer(Length(mView.QueryCounts)));
  mGroups := TArray<TAtlasIssuesGroupView>.Create(Group('C', nil, TArray<TAtlasTrackerQuery>.Create(Query('Meine')),
    False));
  Assert.AreEqual(-1, TAtlasMyIssuesPlan.AllView(mBase, mGroups, 2).QueryIndex, 'gewählte kennt nicht jeder');
  mGroups := nil;
end;

procedure TAtlasMyIssuesPlanTests.AllViewAddsCountsUp;
var
  mBase, mView: TAtlasIssuesView;
  mGroups: TArray<TAtlasIssuesGroupView>;
begin
  mBase := Default(TAtlasIssuesView);
  mBase.Queries := TArray<TAtlasTrackerQuery>.Create(Query('Meine'), Query('Offen'));
  mBase.QueryIndex := 0;
  mGroups := TArray<TAtlasIssuesGroupView>.Create(
    Group('A', nil, TArray<TAtlasTrackerQuery>.Create(Query('Offen'), Query('Meine')), False),
    Group('B', nil, TArray<TAtlasTrackerQuery>.Create(Query('Meine'), Query('Offen')), False));
  mGroups[0].View.QueryCounts := TArray<Integer>.Create(12, 3);
  mGroups[0].View.QueryCountsExact := True;
  mGroups[1].View.QueryCounts := TArray<Integer>.Create(4, -1);
  mGroups[1].View.QueryCountsExact := True;
  mView := TAtlasMyIssuesPlan.AllView(mBase, mGroups, 2);
  Assert.IsTrue(mView.QueryCountsExact);
  Assert.AreEqual(7, mView.QueryCounts[0], '„Meine“ in beiden Projekten');
  Assert.AreEqual(-1, mView.QueryCounts[1], 'einem Projekt fehlt die Zahl');
  // Nicht gezählt, sondern aus Listen mit höchstens zehn Zeilen: keine Summe.
  mGroups[1].View.QueryCountsExact := False;
  mView := TAtlasMyIssuesPlan.AllView(mBase, mGroups, 2);
  Assert.IsFalse(mView.QueryCountsExact);
  Assert.AreEqual(0, Integer(Length(mView.QueryCounts)));
  mGroups := nil;
end;

procedure TAtlasMyIssuesPlanTests.OwnProjectIsNotAddedUp;
var
  mBase, mView: TAtlasIssuesView;
  mGroups: TArray<TAtlasIssuesGroupView>;
begin
  mBase := Default(TAtlasIssuesView);
  mBase.Queries := TArray<TAtlasTrackerQuery>.Create(TAtlasTrackerQuery.Create('Eins', 'project: ATL #Unresolved',
    '', ''), TAtlasTrackerQuery.Create('Zwei', 'repo:beispiel/shop is:open', '', ''), Query('Offen'));
  mGroups := TArray<TAtlasIssuesGroupView>.Create(Group('A', nil, mBase.Queries, False),
    Group('B', nil, mBase.Queries, False));
  mGroups[0].View.QueryCounts := TArray<Integer>.Create(29, 5, 3);
  mGroups[0].View.QueryCountsExact := True;
  mGroups[1].View.QueryCounts := TArray<Integer>.Create(29, 5, 4);
  mGroups[1].View.QueryCountsExact := True;
  mView := TAtlasMyIssuesPlan.AllView(mBase, mGroups, 2);
  Assert.AreEqual(-1, mView.QueryCounts[0]);
  Assert.AreEqual(-1, mView.QueryCounts[1]);
  Assert.AreEqual(7, mView.QueryCounts[2]);
  SetLength(mGroups, 1);
  mView := TAtlasMyIssuesPlan.AllView(mBase, mGroups, 1);
  Assert.AreEqual(29, mView.QueryCounts[0], 'nur ein Projekt: nichts zu addieren');
  mGroups := nil;
end;

procedure TAtlasMyIssuesPlanTests.CommonSavedQueriesById;
var
  mCommon: TArray<TAtlasTrackerQuery>;
  mSaved: TAtlasTrackerQuery;
begin
  mSaved := TAtlasTrackerQuery.FromSaved(TAtlasSavedQuery.Create('7-1', 'Offen', 'q', 'marie', True), YouTrackTarget);
  mCommon := TAtlasMyIssuesPlan.CommonQueries(TArray<TAtlasTrackerQuery>.Create(Query('Offen'), mSaved),
    TArray<TAtlasTrackerQuery>.Create(mSaved));
  Assert.AreEqual(1, Integer(Length(mCommon)), 'gleicher Name reicht nicht');
  Assert.AreEqual('7-1', mCommon[0].SavedId);
  mCommon := nil;
end;

procedure TAtlasMyIssuesPlanTests.AllViewWithoutGroups;
var
  mBase, mView: TAtlasIssuesView;
begin
  mBase := Default(TAtlasIssuesView);
  mBase.Status := TAtlasIssuesStatus.Ready;
  mBase.Querying := True;
  mBase.QueryIndex := 5;
  mView := TAtlasMyIssuesPlan.AllView(mBase, nil, 10);
  Assert.AreEqual(Integer(Ord(TAtlasIssuesStatus.NotConfigured)), Integer(Ord(mView.Status)));
  Assert.IsFalse(mView.Querying);
  Assert.AreEqual(-1, mView.QueryIndex);
end;

procedure TAtlasMyIssuesPlanTests.TogetherViewMergesRowsWithOrigin;
var
  mBase, mView: TAtlasIssuesView;
  mOrigin: TAtlasIssuesOrigin;
begin
  mBase := Default(TAtlasIssuesView);
  mBase.Filter := 'Sprint 12';
  mBase.QueryText := 'is:open';
  mBase.Queries := TArray<TAtlasTrackerQuery>.Create(Query('Offen'), Query('Meine'));
  mBase.QueryIndex := 1;
  mView := TAtlasMyIssuesPlan.TogetherView(mBase, TArray<TAtlasIssuesTogetherSource>.Create(
    Origin('Code', 'o/code', TArray<string>.Create('#1', '#2')), Origin('Texte', 'o/doku',
    TArray<string>.Create('#1'))), TAtlasMergeOrder.Source, TAtlasMergeFilter.None);
  Assert.IsTrue(mView.Together.Active);
  Assert.AreEqual(Integer(Ord(TAtlasIssuesStatus.Ready)), Integer(Ord(mView.Status)));
  Assert.AreEqual(3, Integer(Length(mView.Items)), '„#1“ gibt es in zwei Projekten');
  Assert.AreEqual(0, Integer(Length(mView.Groups)));
  Assert.AreEqual('', mView.Filter, 'ohne Filter der Sprint-Kachel');
  Assert.AreEqual('', mView.QueryText, 'die Abfrage eines Projekts gilt nicht für alle');
  Assert.AreEqual('Meine', mView.Queries[mView.QueryIndex].Name, 'gemeinsame Abfrage bleibt gewählt');
  Assert.IsTrue(mView.Together.OriginOf(2, mOrigin));
  Assert.AreEqual('Texte', mOrigin.Mark);
  Assert.AreEqual('o/doku.dproj', mOrigin.Project);
  Assert.IsFalse(mView.Together.OriginOf(3, mOrigin), 'keine vierte Zeile');
  Assert.IsFalse(mBase.Together.OriginOf(0, mOrigin), 'nur bei „Alle zusammen“');
end;

procedure TAtlasMyIssuesPlanTests.TogetherViewNamesFailedSourcesBelow;
var
  mFailed: TAtlasIssuesTogetherSource;
  mView: TAtlasIssuesView;
begin
  mFailed := Origin('Firma', 'KASSE', nil);
  mFailed.View.Status := TAtlasIssuesStatus.Failed;
  mFailed.View.Error := TAtlasCiFetchError.Network;
  mView := Together(TArray<TAtlasIssuesTogetherSource>.Create(mFailed, Origin('Code', 'o/code',
    TArray<string>.Create('#1', '#2'))));
  Assert.AreEqual(2, Integer(Length(mView.Items)), 'die übrigen bleiben');
  Assert.AreEqual(1, Integer(Length(mView.Groups)));
  Assert.AreEqual(2, mView.Groups[0].First, 'unter der Liste');
  Assert.AreEqual(-1, mView.Groups[0].Total, 'Hinweis ohne Anzahl');
  Assert.AreEqual(mFailed.Choice.Caption, mView.Groups[0].Caption);
  Assert.AreEqual(Integer(Ord(TAtlasCiFetchError.Network)), Integer(Ord(mView.Groups[0].Error)));
  Assert.AreEqual(Integer(Ord(TAtlasIssuesStatus.Failed)), Integer(Ord(mView.Groups[0].Status)));
end;

procedure TAtlasMyIssuesPlanTests.TogetherViewAppliesOrderAndFilter;
var
  mCode, mTexts: TAtlasIssuesTogetherSource;
  mFilter: TAtlasMergeFilter;
  mView: TAtlasIssuesView;
begin
  mCode := Origin('Code', 'o/code', TArray<string>.Create('#1', '#2'));
  mCode.Me := 'jana';
  mCode.View.Items[0].Updated := 10;
  mCode.View.Items[0].Labels := TArray<string>.Create('ui', 'Bug');
  mCode.View.Items[1].State := 'closed';
  mTexts := Origin('Texte', 'o/doku', TArray<string>.Create('#7'));
  mTexts.View.Items[0].Updated := 20;
  mTexts.View.Items[0].Labels := TArray<string>.Create('bug');
  mFilter := TAtlasMergeFilter.None;
  mFilter.OpenOnly := True;
  mView := TAtlasMyIssuesPlan.TogetherView(Default(TAtlasIssuesView),
    TArray<TAtlasIssuesTogetherSource>.Create(mCode, mTexts), TAtlasMergeOrder.Updated, mFilter);
  Assert.AreEqual(2, Integer(Length(mView.Items)), 'nur offene');
  Assert.AreEqual('#7', mView.Items[0].Key, 'zuletzt geändert zuerst');
  Assert.AreEqual('Bug,ui', string.Join(',', mView.Together.Labels), 'sortiert, ohne Dubletten');
  Assert.IsTrue(mView.Together.KnowsMe, 'eine Quelle kennt den Namen');
  Assert.IsTrue(mView.Together.Filter.OpenOnly);
  Assert.AreEqual(Integer(Ord(TAtlasMergeOrder.Updated)), Integer(Ord(mView.Together.Order)));
  Assert.IsFalse(Together(TArray<TAtlasIssuesTogetherSource>.Create(mTexts)).Together.KnowsMe);
end;

procedure TAtlasMyIssuesPlanTests.TogetherViewOffersShownTags;
var
  mCode, mTeam: TAtlasIssuesTogetherSource;
begin
  mCode := Origin('Code', 'o/code', TArray<string>.Create('#1'));
  mCode.View.Items[0].Labels := TArray<string>.Create('ui');
  mCode.View.Items[0].Tags := TArray<TAtlasIssueTag>.Create(TAtlasIssueTag.Create('UI', 'UI', '', ''),
    TAtlasIssueTag.Create('api', 'api', '', ''));
  mTeam := Origin('Team', 'ATL', TArray<string>.Create('ATL-1'));
  mTeam.View.Items[0].Tags := TArray<TAtlasIssueTag>.Create(TAtlasIssueTag.Create('6-5', 'Star', '', ''));
  Assert.AreEqual('ui', string.Join(',', Together(TArray<TAtlasIssuesTogetherSource>.Create(mCode,
    mTeam)).Together.Labels), 'issues.tags aus');
  mCode.View.Options.Tags := True;
  mTeam.View.Options.Tags := True;
  Assert.AreEqual('api,Star,ui', string.Join(',', Together(TArray<TAtlasIssuesTogetherSource>.Create(mCode,
    mTeam)).Together.Labels), 'sortiert, ohne Dubletten');
end;

procedure TAtlasMyIssuesPlanTests.TargetOfRowFindsTracker;
var
  mFirst, mSecond, mEmpty: TAtlasIssuesGroupView;
  mBase, mView: TAtlasIssuesView;
begin
  mView := Together(TArray<TAtlasIssuesTogetherSource>.Create(Origin('Code', 'o/code', TArray<string>.Create('#1')),
    Origin('Texte', 'o/doku', TArray<string>.Create('#1'))));
  Assert.AreEqual('o/code', mView.TargetOf(0).Project);
  Assert.AreEqual('o/doku', mView.TargetOf(1).Project);
  mFirst := Group('A', TArray<string>.Create('A-1', 'A-2'), nil, False);
  mFirst.View.Target := YouTrackTarget;
  mEmpty := Group('B', nil, nil, False);
  mSecond := Group('C', TArray<string>.Create('#7'), nil, False);
  mSecond.View.Target := GitHubTarget;
  mBase := Default(TAtlasIssuesView);
  mBase.Target := TAtlasTrackerTarget.Create('github', '', 'o/gezeigt', '');
  Assert.AreEqual('o/gezeigt', mBase.TargetOf(0).Project, 'ein Projekt');
  mView := TAtlasMyIssuesPlan.AllView(mBase, TArray<TAtlasIssuesGroupView>.Create(mFirst, mEmpty, mSecond), 5);
  Assert.AreEqual('ATL', mView.TargetOf(1).Project);
  Assert.AreEqual(GitHubTarget.Project, mView.TargetOf(2).Project, 'nach einer leeren Gruppe');
end;

procedure TAtlasMyIssuesPlanTests.TogetherViewRowFactsPerSource;
var
  mCode, mTexts: TAtlasIssuesTogetherSource;
  mView, mRow: TAtlasIssuesView;
  mReopen: TAtlasTrackerReopen;
begin
  mCode := Origin('Code', 'o/code', TArray<string>.Create('#1'));
  mCode.View.Active.Key := '#1';
  mCode.View.VcsKind := TAtlasVcsKind.Git;
  mTexts := Origin('Texte', 'o/doku', TArray<string>.Create('#1'));
  mTexts.View.Unseen := TArray<string>.Create('#1');
  mTexts.View.ReviewStates := TArray<string>.Create('Review');
  mReopen := Default(TAtlasTrackerReopen);
  mReopen.Key := '#1';
  mTexts.View.Reopened := TArray<TAtlasTrackerReopen>.Create(mReopen);
  mView := Together(TArray<TAtlasIssuesTogetherSource>.Create(mCode, mTexts));
  Assert.AreEqual(1, Integer(Length(mView.Unseen)), 'Punkt im Titel');
  mRow := mView.ForRow(0);
  Assert.AreEqual('#1', mRow.Active.Key, 'aktuell nur in „Code“');
  Assert.IsFalse(mRow.IsUnseen('#1'), 'der Punkt gehört zu „Texte“');
  Assert.IsFalse(mRow.ReopenOf('#1', mReopen));
  Assert.IsTrue(mRow.VcsKind = TAtlasVcsKind.Git);
  mRow := mView.ForRow(1);
  Assert.AreEqual('', mRow.Active.Key);
  Assert.IsTrue(mRow.IsUnseen('#1'));
  Assert.IsTrue(mRow.ReopenOf('#1', mReopen));
  Assert.AreEqual('Review', mRow.ReviewStates[0]);
  Assert.IsTrue(mRow.VcsKind = TAtlasVcsKind.None);
  Assert.AreEqual('o/doku.dproj', mRow.Project);
end;

procedure TAtlasMyIssuesPlanTests.TogetherViewWithoutSources;
var
  mView: TAtlasIssuesView;
begin
  mView := Together(nil);
  Assert.IsTrue(mView.Together.Active);
  Assert.AreEqual(Integer(Ord(TAtlasIssuesStatus.NotConfigured)), Integer(Ord(mView.Status)));
  Assert.AreEqual(0, Integer(Length(mView.Items)));
end;

procedure TAtlasMyIssuesPlanTests.MarksNameConnectionOrProject;
var
  mView: TAtlasIssuesView;
begin
  // Mehrere Projekte einer Verbindung: das Projekt unterscheidet, bei GitHub ohne den Besitzer.
  mView := Together(TArray<TAtlasIssuesTogetherSource>.Create(Origin('GitHub', 'o/code', nil),
    Origin('github', 'o/doku', nil), Origin('Firma', 'KASSE', nil), Origin('GitHub', '', nil)));
  Assert.AreEqual('code', mView.Together.Origins[0].Mark);
  Assert.AreEqual('doku', mView.Together.Origins[1].Mark);
  Assert.AreEqual('Firma', mView.Together.Origins[2].Mark);
  Assert.AreEqual('GitHub', mView.Together.Origins[3].Mark, 'ohne Tracker-Projekt');
  Assert.AreEqual('Firma · KASSE', mView.Together.Origins[2].Caption);
end;

procedure TAtlasMyIssuesPlanTests.ProjectOfRowFindsSource;
var
  mCode, mTexts: TAtlasIssuesTogetherSource;
  mView: TAtlasIssuesView;
begin
  mCode := Origin('Code', 'o/code', TArray<string>.Create('#1'));
  mTexts := Origin('Texte', 'o/doku', TArray<string>.Create('#1'));
  // Gleiche Kennung und gleicher Titel: die letzte Änderung unterscheidet.
  mCode.View.Items[0].Title := 'Roadmap';
  mTexts.View.Items[0].Title := 'Roadmap';
  mTexts.View.Items[0].Updated := 5;
  mView := Together(TArray<TAtlasIssuesTogetherSource>.Create(mCode, mTexts));
  Assert.AreEqual('o/code.dproj', TAtlasMyIssuesPlan.ProjectOfRow(mView, mView.Items[0]));
  Assert.AreEqual('o/doku.dproj', TAtlasMyIssuesPlan.ProjectOfRow(mView, mView.Items[1]));
  Assert.AreEqual('', TAtlasMyIssuesPlan.ProjectOfRow(mView, Issue('#9')), 'nicht in der Liste');
  mView := TAtlasMyIssuesPlan.AllView(Default(TAtlasIssuesView), TArray<TAtlasIssuesGroupView>.Create(
    Group('A', TArray<string>.Create('A-1'), nil, False), Group('B', TArray<string>.Create('B-1'), nil, False)), 5);
  Assert.AreEqual('B.dproj', TAtlasMyIssuesPlan.ProjectOfRow(mView, mView.Items[1]), '„Alle Tracker-Projekte“');
end;

procedure TAtlasMyIssuesPlanTests.ProjectOfRowAfterNewList;
var
  mCode, mTexts: TAtlasIssuesTogetherSource;
  mView: TAtlasIssuesView;
  mClicked: TAtlasTrackerIssue;
begin
  mCode := Origin('Code', 'o/code', TArray<string>.Create('#1', '#2'));
  mTexts := Origin('Texte', 'o/doku', TArray<string>.Create('#2'));
  mCode.View.Items[1].Title := 'Roadmap';
  mTexts.View.Items[0].Title := 'Roadmap';
  mTexts.View.Items[0].Updated := 5;
  mView := Together(TArray<TAtlasIssuesTogetherSource>.Create(mCode, mTexts));
  // Zwischen Klick und Ausführung kam eine neuere Liste: Die letzte Änderung passt nicht mehr.
  mClicked := mCode.View.Items[0];
  mClicked.Updated := 7;
  Assert.AreEqual('o/code.dproj', TAtlasMyIssuesPlan.ProjectOfRow(mView, mClicked), 'Kennung und Titel eindeutig');
  mClicked := mCode.View.Items[1];
  mClicked.Updated := 7;
  Assert.AreEqual('', TAtlasMyIssuesPlan.ProjectOfRow(mView, mClicked), 'zwei Projekte kommen in Frage');
end;

procedure TAtlasMyIssuesPlanTests.TakeWaitingSkipsUnusable;
var
  mWaiting: TArray<string>;
  mProject: string;
  mUsable: TFunc<string, Boolean>;
begin
  mUsable :=
    function(AProject: string): Boolean
    begin
      Result := not AProject.StartsWith('ohne');
    end;
  mWaiting := TArray<string>.Create('ohne1', 'A', 'ohne2', 'ohne3', 'B', 'ohne4');
  Assert.IsTrue(TAtlasMyIssuesPlan.TakeWaiting(mWaiting, mUsable, mProject));
  Assert.AreEqual('A', mProject);
  Assert.IsTrue(TAtlasMyIssuesPlan.TakeWaiting(mWaiting, mUsable, mProject));
  Assert.AreEqual('B', mProject);
  Assert.IsFalse(TAtlasMyIssuesPlan.TakeWaiting(mWaiting, mUsable, mProject));
  Assert.AreEqual('', mProject);
  Assert.AreEqual(0, Integer(Length(mWaiting)));
end;

procedure TAtlasMyIssuesPlanTests.ProjectOfTrackerFindsOwner;
const
  cServer = 'https://github.com';
var
  mProjects: TArray<string>;
  mTargets: TArray<TAtlasTrackerTarget>;
begin
  mProjects := TArray<string>.Create('A.dproj', 'B.dproj', 'C.dproj');
  mTargets := TArray<TAtlasTrackerTarget>.Create(TAtlasTrackerTarget.Create('github', cServer, 'o/code', 'is:open'),
    TAtlasTrackerTarget.Create('github', cServer, 'o/doku', ''),
    TAtlasTrackerTarget.Create('youtrack', 'https://tracker.example', 'KASSE', ''));
  Assert.AreEqual('A.dproj', TAtlasMyIssuesPlan.ProjectOfTracker(mProjects, mTargets,
    TAtlasTrackerTarget.Create('github', cServer, 'o/code', '')), 'die Abfrage zählt nicht');
  Assert.AreEqual('B.dproj', TAtlasMyIssuesPlan.ProjectOfTracker(mProjects, mTargets,
    TAtlasTrackerTarget.Create('github', cServer, 'O/Doku', '')));
  Assert.AreEqual('', TAtlasMyIssuesPlan.ProjectOfTracker(mProjects, mTargets,
    TAtlasTrackerTarget.Create('github', cServer, 'o/fremd', '')), 'fremdes Repository');
  Assert.AreEqual('', TAtlasMyIssuesPlan.ProjectOfTracker(mProjects, mTargets,
    TAtlasTrackerTarget.Create('youtrack', 'https://andere.example', 'KASSE', '')), 'anderer Server');
  Assert.AreEqual('', TAtlasMyIssuesPlan.ProjectOfTracker(mProjects, TArray<TAtlasTrackerTarget>.Create(
    Default(TAtlasTrackerTarget)), Default(TAtlasTrackerTarget)), 'ohne Tracker');
end;

procedure TAtlasMyIssuesPlanTests.ProjectOfTrackerTakesWholeServer;
const
  cServer = 'https://tracker.example';
var
  mProjects: TArray<string>;
  mTargets: TArray<TAtlasTrackerTarget>;
begin
  mProjects := TArray<string>.Create('A.dproj', 'B.dproj');
  mTargets := TArray<TAtlasTrackerTarget>.Create(TAtlasTrackerTarget.Create('youtrack', cServer, '', ''),
    TAtlasTrackerTarget.Create('youtrack', cServer, 'KASSE', ''));
  Assert.AreEqual('B.dproj', TAtlasMyIssuesPlan.ProjectOfTracker(mProjects, mTargets,
    TAtlasTrackerTarget.Create('youtrack', cServer, 'KASSE', '')), 'das genaue geht vor');
  Assert.AreEqual('A.dproj', TAtlasMyIssuesPlan.ProjectOfTracker(mProjects, mTargets,
    TAtlasTrackerTarget.Create('youtrack', cServer, 'LAGER', '')));
  Assert.AreEqual('', TAtlasMyIssuesPlan.ProjectOfTracker(mProjects, mTargets,
    TAtlasTrackerTarget.Create('youtrack', 'https://andere.example', 'LAGER', '')), 'anderer Server');
  mTargets[0] := TAtlasTrackerTarget.Create('github', 'https://github.com', '', '');
  Assert.AreEqual('', TAtlasMyIssuesPlan.ProjectOfTracker(mProjects, mTargets,
    TAtlasTrackerTarget.Create('github', 'https://github.com', 'o/code', '')), 'GitHub: #12 gilt je Repository');
end;

procedure TAtlasMyIssuesPlanTests.ProjectBoundState;
begin
  Assert.IsTrue(TAtlasMyIssuesPlan.SameProject('C:\A.dproj', 'c:\a.dproj'));
  Assert.IsFalse(TAtlasMyIssuesPlan.SameProject('', ''), 'keine laufende Abfrage');
  Assert.IsFalse(TAtlasMyIssuesPlan.SameProject('C:\A.dproj', 'C:\B.dproj'));
  Assert.IsTrue(TAtlasMyIssuesPlan.FilterApplies('Sprint 12', 'C:\A.dproj', 'C:\A.dproj'));
  Assert.IsFalse(TAtlasMyIssuesPlan.FilterApplies('', 'C:\A.dproj', 'C:\A.dproj'), 'kein Filter');
  Assert.IsFalse(TAtlasMyIssuesPlan.FilterApplies('Sprint 12', 'C:\A.dproj', 'C:\B.dproj'), 'anderes Projekt');
end;

procedure TAtlasMyIssuesPlanTests.RowActionSteps;
begin
  Assert.AreEqual(Integer(Ord(TAtlasIssueRowStep.Review)),
    Integer(Ord(TAtlasMyIssuesPlan.StepOf(TAtlasIssueRowAction.Review, False))));
  Assert.AreEqual(Integer(Ord(TAtlasIssueRowStep.Star)),
    Integer(Ord(TAtlasMyIssuesPlan.StepOf(TAtlasIssueRowAction.Star, False))), 'auch ohne Marke');
  Assert.AreEqual(Integer(Ord(TAtlasIssueRowStep.Resume)),
    Integer(Ord(TAtlasMyIssuesPlan.StepOf(TAtlasIssueRowAction.Continue, False))), 'auch ohne Marke');
  Assert.AreEqual(Integer(Ord(TAtlasIssueRowStep.Dismiss)),
    Integer(Ord(TAtlasMyIssuesPlan.StepOf(TAtlasIssueRowAction.Dismiss, True))));
  Assert.AreEqual(Integer(Ord(TAtlasIssueRowStep.Reason)),
    Integer(Ord(TAtlasMyIssuesPlan.StepOf(TAtlasIssueRowAction.Reason, True))));
  Assert.AreEqual(Integer(Ord(TAtlasIssueRowStep.Skip)),
    Integer(Ord(TAtlasMyIssuesPlan.StepOf(TAtlasIssueRowAction.Dismiss, False))));
  Assert.AreEqual(Integer(Ord(TAtlasIssueRowStep.Skip)),
    Integer(Ord(TAtlasMyIssuesPlan.StepOf(TAtlasIssueRowAction.Reason, False))));
end;

procedure TAtlasMyIssuesPlanTests.WithoutVotesKeepsState;
var
  mState, mView: TAtlasIssuesView;
begin
  mState := Default(TAtlasIssuesView);
  mState.ProjectName := 'Kasse';
  mState.Items := TArray<TAtlasTrackerIssue>.Create(Issue('A-1'), Issue('A-2'));
  mState.Items[0].Votes := 7;
  mView := TAtlasMyIssuesPlan.WithoutVotes(mState);
  Assert.AreEqual(2, Integer(Length(mView.Items)));
  Assert.AreEqual(0, mView.Items[0].Votes);
  Assert.AreEqual('A-1', mView.Items[0].Key);
  Assert.AreEqual('Kasse', mView.ProjectName);
  Assert.AreEqual(7, mState.Items[0].Votes, 'eigene Kopie der Zeilen');
end;

/// <summary>Kennungen der Zeilen von AView, mit Komma getrennt.</summary>
function KeysOf(const AView: TAtlasIssuesView): string;
var
  mIssue: TAtlasTrackerIssue;
begin
  Result := '';
  for mIssue in AView.Items do
  begin
    Result := Result + ',' + mIssue.Key;
  end;
  Result := Result.Substring(1);
end;

procedure TAtlasMyIssuesPlanTests.OneProjectSortsByVotes;
var
  mState, mView: TAtlasIssuesView;
  mFilter: TAtlasMergeFilter;
begin
  mState := Default(TAtlasIssuesView);
  mState.ProjectName := 'Kasse';
  mState.Items := TArray<TAtlasTrackerIssue>.Create(Issue('A-1'), Issue('A-2'), Issue('A-3'), Issue('A-4'));
  mState.Items[1].Votes := 3;
  mState.Items[1].Updated := 1;
  mState.Items[2].Votes := 12;
  mState.Items[3].Votes := 3;
  mState.Items[3].Updated := 2;
  mFilter := TAtlasMergeFilter.None;
  mFilter.LabelName := 'bug';
  mView := TAtlasMyIssuesPlan.InOrder(mState, TAtlasMergeOrder.Votes, mFilter);
  Assert.AreEqual('A-3,A-4,A-2,A-1', KeysOf(mView));
  Assert.AreEqual(Integer(Ord(TAtlasMergeOrder.Votes)), Integer(Ord(mView.Together.Order)), 'Haken im Menü');
  Assert.AreEqual('bug', mView.Together.Filter.LabelName, 'geht beim Umschalten zurück an „Alle zusammen“');
  Assert.IsFalse(mView.Together.Active);
  Assert.AreEqual('Kasse', mView.ProjectName);
  Assert.AreEqual('A-1,A-2,A-3,A-4', KeysOf(mState), 'eigene Kopie der Zeilen');
  mView := TAtlasMyIssuesPlan.InOrder(mState, TAtlasMergeOrder.State, mFilter);
  Assert.AreEqual('A-1,A-2,A-3,A-4', KeysOf(mView), 'sonst die Folge der Abfrage');
end;

procedure TAtlasMyIssuesPlanTests.TileFilterIsSortedToo;
var
  mState, mView: TAtlasIssuesView;
  mTile: TAtlasIssuesFilter;
begin
  mState := Default(TAtlasIssuesView);
  mState.Project := 'C:\Kasse\Kasse.dproj';
  mState.Items := TArray<TAtlasTrackerIssue>.Create(Issue('A-9'));
  mTile.Caption := 'Sprint 7';
  mTile.Project := 'c:\kasse\kasse.dproj';
  mTile.Issues := TArray<TAtlasTrackerIssue>.Create(Issue('A-1'), Issue('A-2'), Issue('A-3'));
  mTile.Issues[0].Votes := 1;
  mTile.Issues[1].Votes := 5;
  mTile.Issues[2].Votes := 3;
  mView := TAtlasMyIssuesPlan.SingleView(mState, mTile, TAtlasMergeOrder.Votes, TAtlasMergeFilter.None);
  Assert.AreEqual('A-2,A-3,A-1', KeysOf(mView));
  Assert.AreEqual('Sprint 7', mView.Filter);
  Assert.AreEqual(1, mTile.Issues[0].Votes, 'eigene Kopie der Zeilen');
  mView := TAtlasMyIssuesPlan.SingleView(mState, mTile, TAtlasMergeOrder.Updated, TAtlasMergeFilter.None);
  Assert.AreEqual('A-1,A-2,A-3', KeysOf(mView));
  mTile.Project := 'C:\Lager\Lager.dproj';
  mView := TAtlasMyIssuesPlan.SingleView(mState, mTile, TAtlasMergeOrder.Votes, TAtlasMergeFilter.None);
  Assert.AreEqual('A-9', KeysOf(mView));
  Assert.AreEqual('', mView.Filter);
end;

/// <summary>Zur gewählten Sortierung AOrder gilt AExpected; AReactions: issues.reactions.</summary>
procedure CheckOrder(AOrder: TAtlasMergeOrder; AReactions: Boolean; AExpected: TAtlasMergeOrder);
begin
  Assert.AreEqual(Integer(Ord(AExpected)), Integer(Ord(TAtlasMyIssuesPlan.OrderOf(AOrder, AReactions))));
end;

procedure TAtlasMyIssuesPlanTests.OrderWithoutVotesIsUpdated;
begin
  CheckOrder(TAtlasMergeOrder.Votes, False, TAtlasMergeOrder.Updated);
  CheckOrder(TAtlasMergeOrder.Votes, True, TAtlasMergeOrder.Votes);
  CheckOrder(TAtlasMergeOrder.Source, False, TAtlasMergeOrder.Source);
  CheckOrder(TAtlasMergeOrder.State, True, TAtlasMergeOrder.State);
end;

procedure TAtlasMyIssuesPlanTests.RowLocksFollowSourceOfRow;
var
  mCode, mTexts: TAtlasIssuesTogetherSource;
  mRights: IAtlasTrackerRights;
  mView: TAtlasIssuesView;
begin
  mCode := Origin('Code', 'o/code', TArray<string>.Create('#1', '#2'));
  mTexts := Origin('Texte', 'o/doku', TArray<string>.Create('#1'));
  // Die Zeile der zweiten Quelle steht zwischen denen der ersten.
  mCode.View.Items[0].Updated := 30;
  mTexts.View.Items[0].Updated := 20;
  mCode.View.Items[1].Updated := 10;
  mView := TAtlasMyIssuesPlan.TogetherView(Default(TAtlasIssuesView),
    TArray<TAtlasIssuesTogetherSource>.Create(mCode, mTexts), TAtlasMergeOrder.Updated, TAtlasMergeFilter.None);
  mRights := EditRights(TArray<string>.Create('o/code', 'o/doku'), TArray<string>.Create('o/code'), False);
  mView.Locks := TAtlasMyIssuesPlan.RowLocks(mView, mRights, Trackers());
  Assert.AreEqual(3, Integer(Length(mView.Locks)));
  Assert.AreEqual('', mView.LocksOf(0).Start, '#1 in o/code');
  Assert.Contains(mView.LocksOf(1).Start, 'o/doku', '#1 in o/doku');
  Assert.AreEqual(mView.LocksOf(1).Start, mView.LocksOf(1).Review);
  Assert.AreEqual('', mView.LocksOf(2).Start, '#2 in o/code');
  Assert.AreEqual(mView.LocksOf(1).Start, mView.ForRow(1).LocksOf(1).Start, 'auch in der Ansicht der Zeile');
  // Ohne Quelle ist das Projekt der Zeile unbekannt: frei statt nach dem gezeigten Projekt.
  mView.Project := 'o/doku';
  mView.Together.Rows := Copy(mView.Together.Rows, 0, 1);
  mView.Locks := TAtlasMyIssuesPlan.RowLocks(mView, mRights, Trackers());
  Assert.AreEqual('', mView.LocksOf(1).Start, 'ohne Quelle');
end;

procedure TAtlasMyIssuesPlanTests.RowLocksFollowGroupOnce;
var
  mAsked: TArray<string>;
  mTrackers: TAtlasIssuesRowTrackerOf;
  mRights: IAtlasTrackerRights;
  mView: TAtlasIssuesView;
begin
  mView := TAtlasMyIssuesPlan.AllView(Default(TAtlasIssuesView), TArray<TAtlasIssuesGroupView>.Create(
    Group('A', TArray<string>.Create('#1', '#2'), nil, False), Group('Leer', nil, nil, False),
    Group('B', TArray<string>.Create('#1', '#2'), nil, False)), 5);
  mRights := EditRights(TArray<string>.Create('A', 'B'), TArray<string>.Create('A'), False);
  mAsked := nil;
  mTrackers :=
    function(const AProject: string): TAtlasIssuesRowTracker
    begin
      mAsked := mAsked + [AProject];
      Result := RepositoryOf(AProject, True);
    end;
  mView.Locks := TAtlasMyIssuesPlan.RowLocks(mView, mRights, mTrackers);
  Assert.AreEqual('', mView.LocksOf(0).Start + mView.LocksOf(1).Start, 'Gruppe A');
  Assert.AreNotEqual('', mView.LocksOf(2).Start, 'Gruppe B');
  Assert.AreNotEqual('', mView.LocksOf(3).Start, 'Gruppe B, zweite Zeile');
  Assert.AreEqual('A.dproj,B.dproj', string.Join(',', mAsked), 'einmal je Projekt');
  mTrackers := nil;
  mAsked := nil;
end;

procedure TAtlasMyIssuesPlanTests.RowLocksOfOwnGitHubIssue;
var
  mView: TAtlasIssuesView;
begin
  mView := Default(TAtlasIssuesView);
  mView.Project := 'o/code.dproj';
  mView.Items := TArray<TAtlasTrackerIssue>.Create(Issue('#1'));
  mView.Items[0].Author := 'anna';
  mView.Locks := TAtlasMyIssuesPlan.RowLocks(mView, EditRights(TArray<string>.Create('o/code'), nil, True),
    Trackers());
  Assert.AreNotEqual('', mView.LocksOf(0).Start);
  Assert.AreEqual(mView.LocksOf(0).Start, mView.LocksOf(0).Review);
end;

procedure TAtlasMyIssuesPlanTests.RowLocksOfSingleProject;
var
  mTrackers: TAtlasIssuesRowTrackerOf;
  mRights: IAtlasTrackerRights;
  mView: TAtlasIssuesView;
begin
  mView := Default(TAtlasIssuesView);
  mView.Project := 'o/code.dproj';
  mView.Items := TArray<TAtlasTrackerIssue>.Create(Issue('ATL-1'), Issue('ATL-2'), Issue('ATL-3'));
  mView.Items[0].Author := 'Anna';
  mView.Items[1].Author := 'bert';
  mTrackers :=
    function(const AProject: string): TAtlasIssuesRowTracker
    begin
      Result := RepositoryOf(AProject, True);
      Result.Target.Provider := TAtlasTrackerTarget.cYouTrack;
    end;
  mRights := EditRights(TArray<string>.Create('ATL'), nil, True);
  mView.Locks := TAtlasMyIssuesPlan.RowLocks(mView, mRights, mTrackers);
  Assert.AreEqual('', mView.LocksOf(0).Start, 'eigenes Issue');
  Assert.AreNotEqual('', mView.LocksOf(1).Start, 'fremdes Issue');
  Assert.AreEqual('', mView.LocksOf(2).Start, 'Melder unbekannt');
  mView.Project := '';
  mView.Locks := TAtlasMyIssuesPlan.RowLocks(mView, mRights, mTrackers);
  Assert.AreEqual('', mView.LocksOf(1).Start, 'ohne Projekt keine Aussage');
  mTrackers := nil;
end;

procedure TAtlasMyIssuesPlanTests.LocalStartStaysFree;
var
  mTrackers: TAtlasIssuesRowTrackerOf;
  mRights: IAtlasTrackerRights;
  mView: TAtlasIssuesView;
begin
  mView := Default(TAtlasIssuesView);
  mView.Project := 'o/code.dproj';
  mView.Items := TArray<TAtlasTrackerIssue>.Create(Issue('#1'));
  mRights := EditRights(TArray<string>.Create('o/code'), nil, False);
  mTrackers :=
    function(const AProject: string): TAtlasIssuesRowTracker
    begin
      Result := RepositoryOf(AProject, False);
    end;
  mView.Locks := TAtlasMyIssuesPlan.RowLocks(mView, mRights, mTrackers);
  Assert.AreEqual('', mView.LocksOf(0).Start);
  Assert.AreNotEqual('', mView.LocksOf(0).Review);
  mTrackers := nil;
end;

procedure TAtlasMyIssuesPlanTests.ReviewInProjectStaysFree;
var
  mTrackers: TAtlasIssuesRowTrackerOf;
  mRights: IAtlasTrackerRights;
  mView: TAtlasIssuesView;
begin
  mView := Default(TAtlasIssuesView);
  mView.Project := 'o/code.dproj';
  mView.Items := TArray<TAtlasTrackerIssue>.Create(Issue('#1'));
  mRights := EditRights(TArray<string>.Create('o/code'), nil, False);
  mTrackers :=
    function(const AProject: string): TAtlasIssuesRowTracker
    begin
      Result := RepositoryOf(AProject, True);
      Result.ReviewNeedsRight := False;
    end;
  mView.Locks := TAtlasMyIssuesPlan.RowLocks(mView, mRights, mTrackers);
  Assert.AreNotEqual('', mView.LocksOf(0).Start);
  Assert.AreEqual('', mView.LocksOf(0).Review);
  mTrackers := nil;
end;

procedure TAtlasMyIssuesPlanTests.RowLocksEndWithRight;
var
  mRights: IAtlasTrackerRights;
  mView: TAtlasIssuesView;
begin
  mView := Default(TAtlasIssuesView);
  mView.Project := 'o/code.dproj';
  mView.Items := TArray<TAtlasTrackerIssue>.Create(Issue('#1'));
  mRights := EditRights(TArray<string>.Create('o/code'), nil, False);
  mView.Locks := TAtlasMyIssuesPlan.RowLocks(mView, mRights, Trackers());
  Assert.AreNotEqual('', mView.LocksOf(0).Start);
  mRights := EditRights(TArray<string>.Create('o/code'), TArray<string>.Create('o/code'), False);
  mView.Locks := TAtlasMyIssuesPlan.RowLocks(mView, mRights, Trackers());
  Assert.AreEqual('', mView.LocksOf(0).Start);
  Assert.AreEqual('', mView.LocksOf(0).Review);
  Assert.AreEqual(0, Integer(Length(TAtlasMyIssuesPlan.RowLocks(mView, nil, Trackers()))), 'ohne Dienst');
end;

procedure TAtlasMyIssuesPlanTests.ResumeOnBranchStaysFree;
var
  mView: TAtlasIssuesView;
begin
  mView := Default(TAtlasIssuesView);
  mView.Project := 'o/code.dproj';
  mView.Items := TArray<TAtlasTrackerIssue>.Create(Issue('#1'), Issue('#2'), Issue('#3'));
  SetLength(mView.Reopened, 2);
  mView.Reopened[0].Key := '#1';
  mView.Reopened[0].Branch := 'feature/1';
  mView.Reopened[1].Key := '#2';
  mView.Locks := TAtlasMyIssuesPlan.RowLocks(mView, EditRights(TArray<string>.Create('o/code'), nil, False),
    Trackers());
  Assert.AreNotEqual('', mView.LocksOf(0).Start);
  Assert.AreEqual('', mView.LocksOf(0).Resume, 'Branch gemerkt');
  Assert.AreEqual(mView.LocksOf(1).Start, mView.LocksOf(1).Resume, 'ohne Branch');
  Assert.AreEqual(mView.LocksOf(2).Start, mView.LocksOf(2).Resume, 'nicht wieder geöffnet');
  Assert.AreNotEqual('', mView.LocksOf(2).Resume);
end;

procedure TAtlasMyIssuesPlanTests.RowsWithoutLockAreFree;
var
  mView: TAtlasIssuesView;
begin
  mView := Default(TAtlasIssuesView);
  Assert.AreEqual('', mView.LocksOf(0).Start);
  SetLength(mView.Locks, 1);
  mView.Locks[0].Start := 'Kein Recht';
  Assert.AreEqual('Kein Recht', mView.LocksOf(0).Start);
  Assert.AreEqual('', mView.LocksOf(-1).Start);
  Assert.AreEqual('', mView.LocksOf(1).Start);
end;

procedure TAtlasMyIssuesPlanTests.ItemOfListByKey;
var
  mItems: TArray<TAtlasTrackerIssue>;
begin
  mItems := TArray<TAtlasTrackerIssue>.Create(Issue('ATL-1'), Issue('ATL-2'));
  mItems[1].State := 'Offen';
  mItems[1].Author := 'bert';
  Assert.AreEqual('Offen', TAtlasMyIssuesPlan.ItemOf(mItems, 'atl-2').State);
  Assert.AreEqual('bert', TAtlasMyIssuesPlan.ItemOf(mItems, 'atl-2').Author);
  Assert.AreEqual('atl-2', TAtlasMyIssuesPlan.ItemOf(mItems, 'atl-2').Key, 'Kennung wie gefragt');
  Assert.AreEqual('ATL-9', TAtlasMyIssuesPlan.ItemOf(mItems, 'ATL-9').Key, 'nicht in der Liste');
  Assert.AreEqual('', TAtlasMyIssuesPlan.ItemOf(mItems, 'ATL-9').State);
end;

procedure TAtlasMyIssuesPlanTests.StartProjectFallsBackToDialog;
const
  cGitHub = 'https://github.com';
  cYouTrack = 'https://tracker.example';
var
  mProjects: TArray<string>;
  mTargets: TArray<TAtlasTrackerTarget>;
  mTarget: TAtlasTrackerTarget;
begin
  mProjects := TArray<string>.Create('A.dproj', 'B.dproj', 'C.dproj');
  mTargets := TArray<TAtlasTrackerTarget>.Create(TAtlasTrackerTarget.Create('github', cGitHub, 'o/code', ''),
    TAtlasTrackerTarget.Create('youtrack', cYouTrack, 'BON', ''),
    TAtlasTrackerTarget.Create('youtrack', cYouTrack, 'KASSE', ''));
  mTarget := TAtlasTrackerTarget.Create('youtrack', cYouTrack, 'KASSE', '');
  Assert.AreEqual('C.dproj', TAtlasMyIssuesPlan.StartProject(mProjects, mTargets, mTarget, 'B.dproj'),
    'das Projekt des Trackers geht vor');
  mTargets[1].Project := 'KASSE';
  Assert.AreEqual('C.dproj', TAtlasMyIssuesPlan.StartProject(mProjects, mTargets, mTarget, 'c.dproj'),
    'zwei mit diesem Tracker: das des Dialogs');
  Assert.AreEqual('B.dproj', TAtlasMyIssuesPlan.StartProject(mProjects, mTargets, mTarget, ''), 'ohne Dialog');
  mTargets[1].Project := 'BON';
  mTarget.Project := 'WEB';
  Assert.AreEqual('B.dproj', TAtlasMyIssuesPlan.StartProject(mProjects, mTargets, mTarget, 'b.dproj'), 'Dialog');
  Assert.AreEqual('', TAtlasMyIssuesPlan.StartProject(mProjects, mTargets, mTarget, ''), 'Link im Code');
  Assert.AreEqual('', TAtlasMyIssuesPlan.StartProject(mProjects, mTargets, mTarget, 'A.dproj'), 'anderer Server');
  Assert.AreEqual('', TAtlasMyIssuesPlan.StartProject(mProjects, mTargets, mTarget, 'D.dproj'), 'nicht gezeigt');
  Assert.AreEqual('', TAtlasMyIssuesPlan.StartProject(mProjects, mTargets,
    TAtlasTrackerTarget.Create('github', cGitHub, 'o/doku', ''), 'A.dproj'), 'GitHub: anderes Repository');
end;

procedure TAtlasMyIssuesPlanTests.ChosenNameFollowsPicker;
var
  mChoices: TArray<TAtlasTrackerChoice>;
  mSaved: TAtlasLanguage;
begin
  SetLength(mChoices, 2);
  mChoices[0] := Origin('Code', 'o/code', nil).Choice;
  mChoices[0].Key := 'o/code@Code';
  mChoices[1] := Origin('Firma', '', nil).Choice;
  mChoices[1].Key := '@Firma';
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Kasse', TAtlasMyIssuesPlan.ChosenName(mChoices, '', 'Kasse'), 'automatisch');
    Assert.AreEqual('Code · o/code', TAtlasMyIssuesPlan.ChosenName(mChoices, 'o/code@Code', 'Kasse'), 'Zeile');
    Assert.AreEqual('Firma', TAtlasMyIssuesPlan.ChosenName(mChoices, '@Firma', 'Kasse'), 'ganzer Server');
    Assert.AreEqual('Kasse', TAtlasMyIssuesPlan.ChosenName(mChoices, 'o/weg@Code', 'Kasse'), 'Zeile gibt es nicht');
    Assert.AreEqual('Alle Tracker-Projekte', TAtlasMyIssuesPlan.ChosenName(mChoices, '*', 'Kasse'));
    Assert.AreEqual('Alle zusammen', TAtlasMyIssuesPlan.ChosenName(mChoices, '+', 'Kasse'));
    Assert.AreEqual('', TAtlasMyIssuesPlan.ChosenName(nil, '', ''), 'kein Projekt');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasMyIssuesPlanTests.AnyUnseenAsksEveryProject;
var
  mUnseenOf: TAtlasIssuesUnseenOf;
begin
  mUnseenOf :=
    function(const AProject: string): TArray<string>
    begin
      Result := nil;
      if AProject = 'B.dproj' then
      begin
        Result := TArray<string>.Create('#12');
      end;
    end;
  Assert.IsTrue(TAtlasMyIssuesPlan.AnyUnseen(TArray<string>.Create('A.dproj', 'B.dproj', 'C.dproj'), mUnseenOf));
  Assert.IsTrue(TAtlasMyIssuesPlan.AnyUnseen(TArray<string>.Create('A.dproj', 'B.dproj'), mUnseenOf), 'letztes');
  Assert.IsFalse(TAtlasMyIssuesPlan.AnyUnseen(TArray<string>.Create('A.dproj', 'C.dproj'), mUnseenOf));
  Assert.IsFalse(TAtlasMyIssuesPlan.AnyUnseen(nil, mUnseenOf), 'kein Projekt');
end;

procedure TAtlasMyIssuesPlanTests.TitleOfAllMatchesView;
var
  mFirst, mSecond: TAtlasIssuesTogetherSource;
  mGroups: TArray<TAtlasIssuesGroupView>;
  mTitle: string;
begin
  mFirst := Origin('Code', 'o/code', TArray<string>.Create('#1'));
  mSecond := Origin('Texte', 'o/doku', TArray<string>.Create('#1'));
  mSecond.View.Unseen := TArray<string>.Create('#1');
  mTitle := TAtlasMyIssuesPlan.Title(nil, '', 'Alle', TArray<string>.Create(mFirst.Choice.Match, mSecond.Choice.Match),
    function(const AProject: string): TArray<string>
    begin
      Result := nil;
      if AProject = 'o/doku.dproj' then
      begin
        Result := TArray<string>.Create('#1');
      end;
    end);
  Assert.AreEqual(TAtlasMyIssuesMessages.TitleText('Alle', True), mTitle, 'mit Punkt');
  Assert.AreEqual(TAtlasMyIssuesMessages.TitleText('Alle', Length(Together(TArray<TAtlasIssuesTogetherSource>.Create(
    mFirst, mSecond)).Unseen) > 0), mTitle, '„Alle zusammen“');
  mGroups := TArray<TAtlasIssuesGroupView>.Create(Group('A', nil, nil, False), Group('B', nil, nil, False));
  mGroups[0].View := mFirst.View;
  mGroups[1].View := mSecond.View;
  Assert.AreEqual(TAtlasMyIssuesMessages.TitleText('Alle', Length(TAtlasMyIssuesPlan.AllView(
    Default(TAtlasIssuesView), mGroups, 10).Unseen) > 0), mTitle, '„Alle Tracker-Projekte“');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMyIssuesPlanTests);

end.
