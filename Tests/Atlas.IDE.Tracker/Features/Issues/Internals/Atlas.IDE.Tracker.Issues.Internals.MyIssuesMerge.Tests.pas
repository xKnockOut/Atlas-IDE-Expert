unit Atlas.IDE.Tracker.Issues.Internals.MyIssuesMerge.Tests;

// Tests von „Alle zusammen“ (#2645) ohne IDE und ohne Netz: Ansichten mehrerer Verbindungen (gefälscht, wie sie
// die Anbieter liefern) werden zu einer Liste mit Quelle, gemeinsamer Sortierung, Filtern, ohne Dubletten; eine
// fehlgeschlagene Verbindung wird Hinweis, die übrigen bleiben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasMyIssuesMergeTests = class
  public
    [Test]
    procedure MergesSourcesWithMark;
    [Test]
    procedure SortsByUpdatedAcrossSources;
    [Test]
    procedure SortsByStateOpenFirst;
    [Test]
    procedure SortsBySourceKeepsQueryOrder;
    /// <summary>Nach Stimmen (#2457): die meisten zuerst über alle Quellen, bei Gleichstand zuletzt geändert.
    /// </summary>
    [Test]
    procedure SortsByVotesThenUpdated;
    [Test]
    procedure DropsDuplicatesOfSameTrackerProject;
    [Test]
    procedure FailedSourceBecomesNotice;
    [Test]
    procedure StaleAndQueryingSources;
    [Test]
    procedure FilterOpenOnly;
    [Test]
    procedure FilterMineOnly;
    [Test]
    procedure FilterMineOnlyByLogin;
    [Test]
    procedure FilterLabel;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.MyIssuesMerge;

/// <summary>Issue AKey im Zustand AState, geändert vor ADays Tagen (0 = unbekannt).</summary>
function Made(const AKey, AState: string; ADays: Integer): TAtlasTrackerIssue;
begin
  Result := TAtlasTrackerIssue.Empty;
  Result.Key := AKey;
  Result.State := AState;
  Result.Title := 'Titel ' + AKey;
  if ADays > 0 then
  begin
    Result.Updated := EncodeDateTime(2026, 12, 1, 12, 0, 0, 0) - ADays;
  end;
end;

/// <summary>Offenes Issue AKey mit AVotes Stimmen, geändert vor ADays Tagen (0 = unbekannt).</summary>
function Voted(const AKey: string; AVotes, ADays: Integer): TAtlasTrackerIssue;
begin
  Result := Made(AKey, 'open', ADays);
  Result.Votes := AVotes;
end;

/// <summary>Quelle wie von einem Anbieter geliefert (bereit, ohne Netz).</summary>
function Source(const AName, AProvider, ATracker: string;
  const AIssues: array of TAtlasTrackerIssue): TAtlasMergeSource;
var
  mIssue: TAtlasTrackerIssue;
begin
  Result := Default(TAtlasMergeSource);
  Result.Name := AName;
  Result.Provider := AProvider;
  Result.Tracker := ATracker;
  Result.Project := AName + '.dproj';
  Result.View.Status := TAtlasIssuesStatus.Ready;
  for mIssue in AIssues do
  begin
    Result.View.Items := Result.View.Items + [mIssue];
  end;
end;

/// <summary>Kennungen der Zeilen, mit „|“ getrennt.</summary>
function Keys(const AList: TAtlasMergedList): string;
var
  mRow: TAtlasMergedRow;
begin
  Result := '';
  for mRow in AList.Rows do
  begin
    if Result <> '' then
    begin
      Result := Result + '|';
    end;
    Result := Result + AList.Mark(mRow) + ':' + mRow.Issue.Key;
  end;
end;

/// <summary>Quellen ASources zusammengeführt in der Folge AOrder mit dem Filter AFilter.</summary>
function Filtered(const ASources: array of TAtlasMergeSource; AOrder: TAtlasMergeOrder;
  const AFilter: TAtlasMergeFilter): TAtlasMergedList;
var
  mSources: TArray<TAtlasMergeSource>;
  mSource: TAtlasMergeSource;
begin
  mSources := nil;
  for mSource in ASources do
  begin
    mSources := mSources + [mSource];
  end;
  Result := TAtlasMyIssuesMerge.Merge(mSources, AOrder, AFilter);
end;

function Merged(const ASources: array of TAtlasMergeSource; AOrder: TAtlasMergeOrder): TAtlasMergedList;
begin
  Result := Filtered(ASources, AOrder, TAtlasMergeFilter.None);
end;

procedure TAtlasMyIssuesMergeTests.MergesSourcesWithMark;
var
  mCode, mTrack: TAtlasMergeSource;
  mList: TAtlasMergedList;
begin
  mCode := Source('Code', 'github', 'beispiel/code', [Made('#812', 'open', 0)]);
  mTrack := Source('YouTrack', 'youtrack', 'ATL', [Made('ATL-41', 'In Progress', 0)]);
  mTrack.Short := 'YT';
  mList := Merged([mCode, mTrack], TAtlasMergeOrder.Source);
  Assert.AreEqual(2, Integer(Length(mList.Rows)));
  Assert.AreEqual('Code:#812|YT:ATL-41', Keys(mList), 'Kürzel vor dem Namen');
  Assert.AreEqual(1, mList.Rows[1].Source);
  Assert.AreEqual('YouTrack.dproj', mList.ProjectOf(mList.Rows[1]), 'Beginnen und Vorschau im Projekt der Zeile');
  Assert.AreEqual(0, Integer(Length(mList.Notices)));
  Assert.IsFalse(mList.Querying);
  Assert.AreEqual(0, Integer(Length(Merged([], TAtlasMergeOrder.Updated).Rows)));
end;

procedure TAtlasMyIssuesMergeTests.SortsByUpdatedAcrossSources;
var
  mList: TAtlasMergedList;
begin
  mList := Merged([Source('A', 'github', 'o/a', [Made('#1', 'open', 5), Made('#2', 'open', 0), Made('#3', 'open', 1)]),
    Source('B', 'youtrack', 'B', [Made('B-1', 'Open', 0), Made('B-2', 'Open', 3), Made('B-3', 'Open', 1)])],
    TAtlasMergeOrder.Updated);
  Assert.AreEqual('A:#3|B:B-3|B:B-2|A:#1|A:#2|B:B-1', Keys(mList),
    'neueste zuerst; gleich alt nach Quelle; unbekannt zuletzt in Abfragefolge');
end;

procedure TAtlasMyIssuesMergeTests.SortsByStateOpenFirst;
var
  mList: TAtlasMergedList;
begin
  mList := Merged([Source('A', 'github', 'o/a', [Made('#1', 'closed', 1), Made('#2', 'open', 4)]),
    Source('B', 'youtrack', 'B', [Made('B-1', 'Fixed', 2), Made('B-2', 'In Progress', 3), Made('B-3', 'Open', 1)])],
    TAtlasMergeOrder.State);
  Assert.AreEqual('B:B-2|B:B-3|A:#2|A:#1|B:B-1', Keys(mList),
    'offen vor erledigt, dann nach Zustand, im selben Zustand die neueste zuerst');
end;

procedure TAtlasMyIssuesMergeTests.SortsBySourceKeepsQueryOrder;
var
  mList: TAtlasMergedList;
begin
  mList := Merged([Source('A', 'github', 'o/a', [Made('#9', 'open', 9), Made('#1', 'open', 1)]),
    Source('B', 'github', 'o/b', [Made('#5', 'open', 5)])], TAtlasMergeOrder.Source);
  Assert.AreEqual('A:#9|A:#1|B:#5', Keys(mList));
end;

procedure TAtlasMyIssuesMergeTests.SortsByVotesThenUpdated;
var
  mList: TAtlasMergedList;
begin
  mList := Merged([Source('A', 'github', 'o/a', [Voted('#1', 0, 1), Voted('#2', 3, 9), Voted('#3', 3, 0)]),
    Source('B', 'youtrack', 'B', [Voted('B-1', 12, 0), Voted('B-2', 3, 2), Voted('B-3', 0, 1)])],
    TAtlasMergeOrder.Votes);
  Assert.AreEqual('B:B-1|B:B-2|A:#2|A:#3|A:#1|B:B-3', Keys(mList),
    'meiste Stimmen zuerst; gleich viele nach Änderung, unbekannt danach; gleich alt nach Quelle');
end;

procedure TAtlasMyIssuesMergeTests.DropsDuplicatesOfSameTrackerProject;
var
  mList: TAtlasMergedList;
begin
  // Zwei Verbindungen auf dasselbe Repository (etwa mit anderem Token) und eines auf ein anderes.
  mList := Merged([Source('Code', 'github', 'Beispiel/Code', [Made('#7', 'open', 2), Made('#7', 'open', 2)]),
    Source('Zweit', 'github', 'beispiel/code', [Made('#7', 'open', 2), Made('#8', 'open', 1)]),
    Source('Doku', 'github', 'beispiel/doku', [Made('#7', 'open', 2)])], TAtlasMergeOrder.Source);
  Assert.AreEqual('Code:#7|Zweit:#8|Doku:#7', Keys(mList), 'erste Quelle gewinnt; gleiche Nummer anderswo bleibt');
end;

procedure TAtlasMyIssuesMergeTests.FailedSourceBecomesNotice;
var
  mDown: TAtlasMergeSource;
  mList: TAtlasMergedList;
begin
  mDown := Source('Entscheidungen', 'github', 'beispiel/entscheidungen', [Made('#18', 'open', 1)]);
  mDown.View.Status := TAtlasIssuesStatus.Failed;
  mDown.View.Error := TAtlasCiFetchError.Network;
  mList := Merged([Source('Code', 'github', 'beispiel/code', [Made('#812', 'open', 1)]), mDown,
    Source('YouTrack', 'youtrack', 'ATL', [Made('ATL-41', 'Open', 2)])], TAtlasMergeOrder.Updated);
  Assert.AreEqual('Code:#812|YouTrack:ATL-41', Keys(mList), 'die übrigen Verbindungen bleiben');
  Assert.AreEqual(1, Integer(Length(mList.Notices)));
  Assert.AreEqual(1, mList.Notices[0].Source);
  Assert.AreEqual<TAtlasIssuesStatus>(TAtlasIssuesStatus.Failed, mList.Notices[0].Status);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Network, mList.Notices[0].Error);
  mDown.View.Status := TAtlasIssuesStatus.NotConfigured;
  mList := Merged([mDown], TAtlasMergeOrder.Updated);
  Assert.AreEqual(0, Integer(Length(mList.Rows)), 'ohne Tracker keine Zeilen');
  Assert.AreEqual(1, Integer(Length(mList.Notices)));
end;

procedure TAtlasMyIssuesMergeTests.StaleAndQueryingSources;
var
  mStale, mWaiting: TAtlasMergeSource;
  mList: TAtlasMergedList;
begin
  mStale := Source('Code', 'github', 'beispiel/code', [Made('#1', 'open', 1)]);
  mStale.View.Status := TAtlasIssuesStatus.Stale;
  mStale.View.Error := TAtlasCiFetchError.Timeout;
  mWaiting := Source('YouTrack', 'youtrack', 'ATL', []);
  mWaiting.View.Status := TAtlasIssuesStatus.Waiting;
  mWaiting.View.Querying := True;
  mList := Merged([mStale, mWaiting], TAtlasMergeOrder.Updated);
  Assert.AreEqual('Code:#1', Keys(mList), 'älterer Stand bleibt sichtbar');
  Assert.AreEqual(2, Integer(Length(mList.Notices)));
  Assert.AreEqual<TAtlasIssuesStatus>(TAtlasIssuesStatus.Stale, mList.Notices[0].Status);
  Assert.AreEqual<TAtlasIssuesStatus>(TAtlasIssuesStatus.Waiting, mList.Notices[1].Status);
  Assert.IsTrue(mList.Querying, 'eine Verbindung fragt noch');
end;

procedure TAtlasMyIssuesMergeTests.FilterOpenOnly;
var
  mFilter: TAtlasMergeFilter;
  mList: TAtlasMergedList;
begin
  mFilter := TAtlasMergeFilter.None;
  mFilter.OpenOnly := True;
  mList := Filtered([Source('A', 'github', 'o/a', [Made('#1', 'closed', 1), Made('#2', 'open', 2)]),
    Source('B', 'youtrack', 'B', [Made('B-1', 'Fixed', 1), Made('B-2', 'Open', 3), Made('B-3', '', 4)])],
    TAtlasMergeOrder.Updated, mFilter);
  Assert.AreEqual('A:#2|B:B-2|B:B-3', Keys(mList), 'erledigt entfällt; ohne Zustand gilt als offen');
end;

procedure TAtlasMyIssuesMergeTests.FilterMineOnly;
var
  mFilter: TAtlasMergeFilter;
  mMine, mOther: TAtlasTrackerIssue;
  mCode, mTrack: TAtlasMergeSource;
begin
  mFilter := TAtlasMergeFilter.None;
  mFilter.MineOnly := True;
  mMine := Made('#1', 'open', 1);
  mMine.Assignee := 'anderer, Beispiel';
  mOther := Made('#2', 'open', 2);
  mOther.Assignee := 'anderer';
  mMine.AssigneeLogin := mMine.Assignee;
  mOther.AssigneeLogin := mOther.Assignee;
  mCode := Source('Code', 'github', 'o/a', [mMine, mOther]);
  mCode.Me := 'beispiel';
  // Ohne bekannten Namen lässt der Filter alles stehen.
  mTrack := Source('YouTrack', 'youtrack', 'ATL', [Made('ATL-1', 'Open', 3)]);
  Assert.AreEqual('Code:#1|YouTrack:ATL-1',
    Keys(Filtered([mCode, mTrack], TAtlasMergeOrder.Updated, mFilter)));
end;

procedure TAtlasMyIssuesMergeTests.FilterMineOnlyByLogin;
var
  mFilter: TAtlasMergeFilter;
  mMine, mOther, mOld, mNobody: TAtlasTrackerIssue;
  mTrack: TAtlasMergeSource;
begin
  mFilter := TAtlasMergeFilter.None;
  mFilter.MineOnly := True;
  // YouTrack zeigt den vollen Namen, bekannt ist der Anmeldename.
  mMine := Made('ATL-1', 'Open', 1);
  mMine.Assignee := 'Erika Beispiel';
  mMine.AssigneeLogin := 'Beispiel';
  mOther := Made('ATL-2', 'Open', 2);
  mOther.Assignee := 'Max Beispiel';
  mOther.AssigneeLogin := 'max';
  mOld := Made('ATL-3', 'Open', 3);
  mOld.Assignee := 'Erika Beispiel';
  mNobody := Made('ATL-4', 'Open', 4);
  mTrack := Source('YouTrack', 'youtrack', 'ATL', [mMine, mOther, mOld, mNobody]);
  mTrack.Me := 'beispiel';
  Assert.AreEqual('YouTrack:ATL-1|YouTrack:ATL-3',
    Keys(Filtered([mTrack], TAtlasMergeOrder.Updated, mFilter)),
    'ein älterer Zwischenspeicher ohne Anmeldenamen bleibt stehen, ohne Zuständigen nicht');
end;

procedure TAtlasMyIssuesMergeTests.FilterLabel;
var
  mFilter: TAtlasMergeFilter;
  mBug, mPlain: TAtlasTrackerIssue;
begin
  mBug := Made('#1', 'open', 1);
  mBug.Labels := TArray<string>.Create('plugin', 'Bug');
  mPlain := Made('#2', 'open', 2);
  mFilter := TAtlasMergeFilter.None;
  mFilter.LabelName := ' bug ';
  Assert.AreEqual('A:#1', Keys(Filtered([Source('A', 'github', 'o/a', [mBug, mPlain])],
    TAtlasMergeOrder.Updated, mFilter)));
  // Tags (#3803): YouTrack hat keine Labels, bei GitHub enden sie nach cMaxLabels.
  mPlain.Tags := TArray<TAtlasIssueTag>.Create(TAtlasIssueTag.Create('6-1', 'Star', '', ''),
    TAtlasIssueTag.Create('6-5', 'BUG', '', ''));
  Assert.AreEqual('A:#1|A:#2', Keys(Filtered([Source('A', 'github', 'o/a', [mBug, mPlain])],
    TAtlasMergeOrder.Updated, mFilter)));
  mFilter.LabelName := 'Sta';
  Assert.AreEqual('', Keys(Filtered([Source('A', 'github', 'o/a', [mBug, mPlain])], TAtlasMergeOrder.Updated,
    mFilter)), 'nur der ganze Name');
end;

end.
