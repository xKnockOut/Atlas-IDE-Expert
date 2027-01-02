/// <summary>Entscheidungen der Branch-Übersicht (#2586): Reihenfolge, Hauptbranch, Filter, Auswahl zum Löschen und
/// Ausführen der Schritte.</summary>
unit Atlas.IDE.VersionControl.BranchOverview.Internals.Plan.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.BranchOverview.Contract;

const
  /// <summary>Branches der Beispieldaten in dieser Reihenfolge.</summary>
  cMain = 0;
  cMerged = 1;
  cSquash = 2;
  cOpen = 3;
  cWorktree = 4;
  cRemoteMain = 5;
  cRemoteMerged = 6;
  cRemoteOpen = 7;

type
  /// <summary>TAtlasBranchOverviewPlan.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBranchOverviewPlanTests = class
  public
    /// <summary>Aktueller Branch, lokale, entfernte; je der neueste zuerst.</summary>
    [Test]
    procedure ArrangesCurrentLocalRemote;
    /// <summary>Hauptbranch aus dem Projekt, sonst geraten, ersatzweise der entfernte.</summary>
    [Test]
    procedure FindsMainBranch;
    /// <summary>Ohne main und master gilt der Standardbranch des Servers, der von origin zuerst (#4304).</summary>
    [Test]
    procedure MainFallsBackToServerDefault;
    /// <summary>Auswahl „Basis“ beginnt mit dem Hauptbranch und nennt jeden einmal.</summary>
    [Test]
    procedure ListsBases;
    /// <summary>Anzeige nach Art und Stand; Basis und Hauptbranch gelten nicht als gemergt.</summary>
    [Test]
    procedure FiltersRows;
    /// <summary>Suche trifft Name, Autor, Kennung und Titel des Issues.</summary>
    [Test]
    procedure SearchesNameAuthorAndIssue;
    /// <summary>Hauptbranch und Basis, lokal und entfernt, auch als aktueller Branch.</summary>
    [Test]
    procedure RolesOfMainAndBase;
    /// <summary>Die Rollen vieler Branches kosten linear viel Zeit, nicht je Branch einen Durchlauf aller.</summary>
    [Test]
    [Category('Benchmark')]
    procedure RolesOfManyBranchesAreFast;
    /// <summary>Zahlen der Statuszeile.</summary>
    [Test]
    procedure CountsStates;
    /// <summary>„Gemergte löschen“ nimmt nur, was mit allen Haken löschbar ist.</summary>
    [Test]
    procedure MergedSkipsLockedBranches;
    /// <summary>„Gemergte löschen“ lässt main, master, develop, trunk und den Standardbranch des Servers stehen, auch
    /// wenn der Hauptbranch anders heißt; einzeln gewählt sind sie löschbar.</summary>
    [Test]
    procedure MergedKeepsLongLivedBranches;
    /// <summary>„Auswahl löschen“ nimmt zu lokalen auch die entfernten gleichen Namens dazu.</summary>
    [Test]
    procedure SelectionAddsRemoteCounterpart;
    /// <summary>Der Auftrag schützt den Hauptbranch ohne Remote bzw. als Name unter dem Ort.</summary>
    [Test]
    procedure RequestProtectsMain;
    /// <summary>Umschalten nicht auf den aktuellen und nicht auf anderswo ausgecheckte Branches.</summary>
    [Test]
    procedure SwitchesOnlyFreeBranches;
    /// <summary>Wiederherstellungsliste mit Kopf; ohne löschbare Branches leer.</summary>
    [Test]
    procedure RestoreTextHasHeader;
    /// <summary>Git: Liste, Reihenfolge, Hauptbranch und Basis ohne Abstände.</summary>
    [Test]
    procedure ReadsGitBranches;
    /// <summary>Die gewählte Basis bleibt, solange es sie gibt; sonst gilt der Hauptbranch.</summary>
    [Test]
    procedure ReadKeepsBaseWhileItExists;
    /// <summary>SVN: Ort der Branches; Branches, die Externals nutzen, bekommen deren Ordner.</summary>
    [Test]
    procedure ReadsSvnBranches;
    /// <summary>Ohne Arbeitskopie oder ohne erkennbaren Ort bleibt die Liste leer und nennt das Ergebnis.</summary>
    [Test]
    procedure ReadWithoutBranchesKeepsOutcome;
    /// <summary>Messen gegen die Basis der Daten; ein Fehler lässt den Stand unbekannt.</summary>
    [Test]
    procedure MeasuresAgainstBase;
    /// <summary>Umschalten auf einen entfernten Branch nimmt den lokalen Namen, SVN den Ort aus den Optionen.</summary>
    [Test]
    procedure SwitchTakesLocalName;
    /// <summary>Fehlt der lokale Branch, entsteht er aus dem gewählten Remote, auch wenn ihn mehrere haben.</summary>
    [Test]
    procedure SwitchCreatesBranchFromChosenRemote;
    /// <summary>Ein Fehler betrifft nur seinen Branch, lokal und auf dem Server.</summary>
    [Test]
    procedure RunContinuesAfterFailure;
    /// <summary>Fehlende Anmeldung beendet den Lauf.</summary>
    [Test]
    procedure RunStopsWithoutLogin;
    /// <summary>SVN: Ein Branch ohne eigene Commits steht nicht unter „Gemergte löschen“, einzeln gewählt schon.
    /// </summary>
    [Test]
    procedure UnusedOnlyWhenSelected;
    /// <summary>Vor dem Löschen wird neu gemessen, entfernte gegen die Basis auf dem Server; erst danach entsteht die
    /// Wiederherstellungsliste, dann wird gelöscht.</summary>
    [Test]
    procedure DeleteMeasuresAgainFirst;
    /// <summary>Hat der Server den Branch nicht mehr, verschwindet nur die lokale Kopie.</summary>
    [Test]
    procedure DeleteDropsStaleCopy;
    /// <summary>Neue Commits, verschwundene und inzwischen ausgecheckte Branches bleiben stehen.</summary>
    [Test]
    procedure DeleteSkipsChangedBranches;
    /// <summary>Nicht mehr gemergt nach dem neuen Messen: Nichts wird gelöscht, keine Liste geschrieben.</summary>
    [Test]
    procedure DeleteSkipsUnmergedBranches;
    /// <summary>Fork: Für einen Branch auf origin genügt, dass er im Hauptbranch auf upstream liegt.</summary>
    [Test]
    procedure DeleteAcceptsBaseOfAnyRemote;
    /// <summary>Hat kein Remote die Basis, bleibt der entfernte Branch stehen: Der lokale Hauptbranch ist nicht auf dem
    /// Server.</summary>
    [Test]
    procedure DeleteNeedsBaseOnServer;
    /// <summary>Lässt sich die Wiederherstellungsliste nicht schreiben, wird nichts gelöscht.</summary>
    [Test]
    procedure DeleteStopsWithoutRestoreList;
    /// <summary>Lehnt git das Löschen des lokalen Branchs ab, wird der auf dem Server nicht gelöscht.</summary>
    [Test]
    procedure DeleteKeepsRemoteOfFailedBranch;
    /// <summary>Ist der neue Stand nicht lesbar, wird nichts gelöscht.</summary>
    [Test]
    procedure DeleteStopsWithoutFreshList;
    /// <summary>SVN: Eine neue Revision hält den Branch.</summary>
    [Test]
    procedure DeleteComparesSvnRevisions;
    /// <summary>SVN: Steht inzwischen ein External der Arbeitskopie auf dem Branch, bleibt er auf dem Server.</summary>
    [Test]
    procedure DeleteKeepsSvnBranchOfExternal;
    /// <summary>SVN: Wurde der Merge zurückgenommen, bleibt der Branch trotz gleicher letzter Revision stehen.
    /// </summary>
    [Test]
    procedure DeleteMeasuresSvnAgain;
  end;

/// <summary>Beispieldaten für Git mit main als aktuellem Branch und Basis, auch für Fenster und Löschdialog.</summary>
function SampleBranches: TAtlasBranchOverviewData;

implementation

uses
  System.Classes,
  System.Diagnostics,
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.VersionControl.Repository.BranchCleanup,
  Atlas.VersionControl.Repository.Providers.Git,
  Atlas.VersionControl.Repository.Providers.Svn,
  Atlas.IDE.VersionControl.BranchOverview.Internals.Plan,
  Atlas.VersionControl.Repository.TestSupport;

/// <summary>Lokaler Branch AName mit Stand AState; der letzte Commit liegt ADays Tage nach dem 1.12.2026.</summary>
function Local(const AName: string; AState: TAtlasVcsBranchMergeState; ADays: Integer): TAtlasVcsBranchStatus;
begin
  Result := Default(TAtlasVcsBranchStatus);
  Result.Name := AName;
  Result.LocalName := AName;
  Result.Tip := cHash1;
  Result.TipDate := EncodeDate(2026, 12, 1) + ADays;
  Result.State := AState;
  Result.PlainDelete := AState = TAtlasVcsBranchMergeState.Contained;
end;

/// <summary>Entfernter Branch origin/AName.</summary>
function Distant(const AName: string; AState: TAtlasVcsBranchMergeState; ADays: Integer): TAtlasVcsBranchStatus;
begin
  Result := Local('origin/' + AName, AState, ADays);
  Result.LocalName := AName;
  Result.Remote := True;
  Result.RemoteName := 'origin';
end;

function SampleBranches: TAtlasBranchOverviewData;
begin
  Result := Default(TAtlasBranchOverviewData);
  Result.Kind := TAtlasVcsKind.Git;
  Result.Root := Root;
  Result.Main := 'main';
  Result.Base := 'main';
  Result.Branches := [Local('main', TAtlasVcsBranchMergeState.Contained, 20),
    Local('feature/kasse-41', TAtlasVcsBranchMergeState.Contained, 18),
    Local('fix/squash', TAtlasVcsBranchMergeState.Equivalent, 17),
    Local('feature/kasse-44', TAtlasVcsBranchMergeState.Unmerged, 16),
    Local('kasse-38', TAtlasVcsBranchMergeState.Contained, 15),
    Distant('main', TAtlasVcsBranchMergeState.Contained, 20),
    Distant('feature/kasse-41', TAtlasVcsBranchMergeState.Contained, 18),
    Distant('release/1.8', TAtlasVcsBranchMergeState.Unknown, 2)];
  Result.Branches[cMain].Current := True;
  Result.Branches[cMerged].Author := 'Mara Lang';
  Result.Branches[cWorktree].Worktree := Under('../w38');
  SetLength(Result.Issues, Length(Result.Branches));
  Result.Issues[cOpen].Key := '#44';
  Result.Issues[cOpen].Title := 'Export als CSV';
end;

/// <summary>Indizes als Text "1,2".</summary>
function Text(const AIndexes: TArray<Integer>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex in AIndexes do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + IntToStr(mIndex);
  end;
end;

/// <summary>Schritte zum Löschen der Branches AIndexes mit allen Haken.</summary>
function StepsFor(const AIndexes: TArray<Integer>): TArray<TAtlasVcsBranchStep>;
var
  mOptions: TAtlasBranchDeleteOptions;
begin
  mOptions := Default(TAtlasBranchDeleteOptions);
  mOptions.IncludeRemote := True;
  mOptions.Force := True;
  Result := TAtlasVcsBranchCleanup.DeleteSteps(TAtlasBranchOverviewPlan.Request(SampleBranches, AIndexes, mOptions));
end;

{ TAtlasBranchOverviewPlanTests }

procedure TAtlasBranchOverviewPlanTests.ArrangesCurrentLocalRemote;
var
  mBranches: TArray<TAtlasVcsBranchStatus>;
begin
  mBranches := [Distant('b', TAtlasVcsBranchMergeState.Unknown, 9), Local('alt', TAtlasVcsBranchMergeState.Unknown, 1),
    Local('zwei', TAtlasVcsBranchMergeState.Unknown, 5), Local('eins', TAtlasVcsBranchMergeState.Unknown, 5),
    Local('main', TAtlasVcsBranchMergeState.Unknown, 0), Distant('a', TAtlasVcsBranchMergeState.Unknown, 10)];
  mBranches[4].Current := True;
  mBranches := TAtlasBranchOverviewPlan.Arranged(mBranches);
  Assert.AreEqual(6, Integer(Length(mBranches)));
  Assert.AreEqual('main', mBranches[0].Name, 'aktueller zuerst');
  Assert.AreEqual('eins', mBranches[1].Name, 'gleiche Zeit: nach Name');
  Assert.AreEqual('zwei', mBranches[2].Name);
  Assert.AreEqual('alt', mBranches[3].Name);
  Assert.AreEqual('origin/a', mBranches[4].Name, 'entfernte zuletzt');
  Assert.AreEqual('origin/b', mBranches[5].Name);
end;

procedure TAtlasBranchOverviewPlanTests.FindsMainBranch;
var
  mBranches: TArray<TAtlasVcsBranchStatus>;
begin
  mBranches := SampleBranches.Branches;
  Assert.AreEqual('main', TAtlasBranchOverviewPlan.MainOf(TAtlasVcsKind.Git, '', mBranches), 'geraten');
  Assert.AreEqual('kasse-38', TAtlasBranchOverviewPlan.MainOf(TAtlasVcsKind.Git, 'kasse-38', mBranches));
  Assert.AreEqual('origin/release/1.8', TAtlasBranchOverviewPlan.MainOf(TAtlasVcsKind.Git, 'release/1.8', mBranches),
    'nur auf dem Server');
  Assert.AreEqual('', TAtlasBranchOverviewPlan.MainOf(TAtlasVcsKind.Git, 'weg', mBranches));
  Assert.AreEqual('master', TAtlasBranchOverviewPlan.MainOf(TAtlasVcsKind.Git, '',
    [Local('master', TAtlasVcsBranchMergeState.Unknown, 1)]));
  Assert.AreEqual('trunk', TAtlasBranchOverviewPlan.MainOf(TAtlasVcsKind.Svn, '', nil));
  Assert.AreEqual('^/Kasse/dev', TAtlasBranchOverviewPlan.MainOf(TAtlasVcsKind.Svn, '^/Kasse/dev', nil));
end;

procedure TAtlasBranchOverviewPlanTests.MainFallsBackToServerDefault;
var
  mBranches: TArray<TAtlasVcsBranchStatus>;
begin
  mBranches := TAtlasVcsBranchCleanup.ParseGitRefs(
    string.Join(#0, ['refs/remotes/fork/neu', 'a1', '0', '', ' ', 'Eva', '', '']) + #10 +
    string.Join(#0, ['refs/remotes/fork/HEAD', 'a1', '0', '', ' ', 'Eva', '', 'refs/remotes/fork/neu']) + #10 +
    string.Join(#0, ['refs/remotes/origin/HEAD', 'a1', '0', '', ' ', 'Eva', '', 'refs/remotes/origin/develop']) + #10 +
    string.Join(#0, ['refs/remotes/origin/develop', 'a1', '0', '', ' ', 'Eva', '', '']) + #10 +
    string.Join(#0, ['refs/remotes/origin/x', 'a1', '0', '', ' ', 'Eva', '', '']) + #10);
  Assert.AreEqual('origin/develop', TAtlasBranchOverviewPlan.MainOf(TAtlasVcsKind.Git, '', mBranches),
    'nur auf dem Server');
  Assert.AreEqual('', TAtlasBranchOverviewPlan.MainOf(TAtlasVcsKind.Git, 'weg', mBranches),
    'eingestellter Name geht vor');
  mBranches := mBranches + TAtlasVcsBranchCleanup.ParseGitRefs(
    string.Join(#0, ['refs/heads/develop', 'a1', '0', '', '*', 'Eva', '', '']) + #10);
  mBranches[High(mBranches)].ServerDefault := True;
  Assert.AreEqual('develop', TAtlasBranchOverviewPlan.MainOf(TAtlasVcsKind.Git, '', mBranches));
end;

procedure TAtlasBranchOverviewPlanTests.ListsBases;
var
  mData: TAtlasBranchOverviewData;
begin
  mData := SampleBranches;
  mData.Main := 'kasse-38';
  Assert.AreEqual('kasse-38|main|feature/kasse-41|fix/squash|feature/kasse-44|origin/main|origin/feature/kasse-41|' +
    'origin/release/1.8', string.Join('|', TAtlasBranchOverviewPlan.Bases(mData)));
  mData := Default(TAtlasBranchOverviewData);
  mData.Kind := TAtlasVcsKind.Svn;
  mData.SvnFolder := 'Kasse/branches';
  mData.Main := 'trunk';
  mData.Branches := [Local('release-2', TAtlasVcsBranchMergeState.Unknown, 1)];
  Assert.AreEqual('trunk|^/Kasse/branches/release-2', string.Join('|', TAtlasBranchOverviewPlan.Bases(mData)));
end;

procedure TAtlasBranchOverviewPlanTests.FiltersRows;
begin
  Assert.AreEqual('0,1,2,3,4,5,6,7', Text(TAtlasBranchOverviewPlan.Shown(SampleBranches, TAtlasBranchFilter.All, '')));
  Assert.AreEqual('0,1,2,3,4', Text(TAtlasBranchOverviewPlan.Shown(SampleBranches, TAtlasBranchFilter.Local, '')));
  Assert.AreEqual('5,6,7', Text(TAtlasBranchOverviewPlan.Shown(SampleBranches, TAtlasBranchFilter.Remote, '')));
  Assert.AreEqual('1,2,4,6', Text(TAtlasBranchOverviewPlan.Shown(SampleBranches, TAtlasBranchFilter.Merged, '')),
    'ohne main und origin/main');
end;

procedure TAtlasBranchOverviewPlanTests.SearchesNameAuthorAndIssue;
begin
  Assert.AreEqual('1,3,6', Text(TAtlasBranchOverviewPlan.Shown(SampleBranches, TAtlasBranchFilter.All, ' FEATURE ')));
  Assert.AreEqual('1', Text(TAtlasBranchOverviewPlan.Shown(SampleBranches, TAtlasBranchFilter.All, 'mara')), 'Autor');
  Assert.AreEqual('3', Text(TAtlasBranchOverviewPlan.Shown(SampleBranches, TAtlasBranchFilter.All, '#44')), 'Kennung');
  Assert.AreEqual('3', Text(TAtlasBranchOverviewPlan.Shown(SampleBranches, TAtlasBranchFilter.All, 'csv')), 'Titel');
  Assert.AreEqual('1', Text(TAtlasBranchOverviewPlan.Shown(SampleBranches, TAtlasBranchFilter.Local, '41')));
end;

procedure TAtlasBranchOverviewPlanTests.RolesOfMainAndBase;
var
  mData: TAtlasBranchOverviewData;
  mRoles: TArray<TAtlasBranchRole>;
begin
  mData := SampleBranches;
  mData.Base := 'origin/release/1.8';
  mRoles := TAtlasBranchOverviewPlan.Roles(mData);
  Assert.AreEqual(8, Integer(Length(mRoles)));
  Assert.IsTrue(mRoles[cMain] = TAtlasBranchRole.Main);
  Assert.IsTrue(mRoles[cRemoteMain] = TAtlasBranchRole.Main);
  Assert.IsTrue(mRoles[cRemoteOpen] = TAtlasBranchRole.Base);
  Assert.IsTrue(mRoles[cMerged] = TAtlasBranchRole.Branch);
  mData := Default(TAtlasBranchOverviewData);
  mData.Kind := TAtlasVcsKind.Svn;
  mData.SvnFolder := 'Kasse/branches';
  mData.Main := 'trunk';
  mData.Base := '^/Kasse/branches/release-2';
  mData.Branches := [Local('release-2', TAtlasVcsBranchMergeState.Contained, 1),
    Local('KASSE-41', TAtlasVcsBranchMergeState.Contained, 1)];
  mRoles := TAtlasBranchOverviewPlan.Roles(mData);
  Assert.IsTrue(mRoles[0] = TAtlasBranchRole.Base);
  Assert.IsTrue(mRoles[1] = TAtlasBranchRole.Branch);
  mData.Branches := nil;
  Assert.AreEqual(0, Integer(Length(TAtlasBranchOverviewPlan.Roles(mData))));
end;

procedure TAtlasBranchOverviewPlanTests.RolesOfManyBranchesAreFast;
const
  cCount = 20000;
  cLimitMs = 2000;
var
  mData: TAtlasBranchOverviewData;
  mRoles: TArray<TAtlasBranchRole>;
  mIndex: Integer;
  mWatch: TStopwatch;
begin
  mData := SampleBranches;
  SetLength(mData.Branches, cCount);
  for mIndex := Length(SampleBranches.Branches) to High(mData.Branches) do
  begin
    mData.Branches[mIndex] := Distant('feature/' + IntToStr(mIndex), TAtlasVcsBranchMergeState.Contained, 1);
  end;
  mWatch := TStopwatch.StartNew;
  mRoles := TAtlasBranchOverviewPlan.Roles(mData);
  mWatch.Stop;
  Assert.AreEqual(cCount, Integer(Length(mRoles)));
  Assert.IsTrue(mWatch.ElapsedMilliseconds < cLimitMs, IntToStr(mWatch.ElapsedMilliseconds) + ' ms');
end;

procedure TAtlasBranchOverviewPlanTests.CountsStates;
var
  mCounts: TAtlasBranchCounts;
begin
  mCounts := TAtlasBranchOverviewPlan.Counts(SampleBranches);
  Assert.AreEqual(8, mCounts.Total);
  Assert.AreEqual(3, mCounts.Merged, 'ohne main und origin/main');
  Assert.AreEqual(1, mCounts.Equivalent);
  Assert.AreEqual(1, mCounts.Unknown);
end;

procedure TAtlasBranchOverviewPlanTests.MergedSkipsLockedBranches;
var
  mData: TAtlasBranchOverviewData;
  mChoice: TAtlasBranchDeleteChoice;
begin
  mData := SampleBranches;
  Assert.AreEqual('1,2,6', Text(TAtlasBranchOverviewPlan.Merged(mData)), 'ohne Worktree und Hauptbranch');
  mChoice := TAtlasBranchOverviewPlan.Choice(mData, TAtlasBranchOverviewPlan.Merged(mData));
  Assert.AreEqual(1, mChoice.Remote);
  Assert.AreEqual(1, mChoice.Forced);
  mData.Branches[cMerged].PlainDelete := False;
  Assert.AreEqual(2, TAtlasBranchOverviewPlan.Choice(mData, [cMerged, cSquash, cRemoteMerged]).Forced,
    'nicht im aktuellen Branch');
  Assert.IsTrue(TAtlasBranchOverviewPlan.Block(mData, cWorktree) = TAtlasVcsCleanupBlock.Worktree);
  Assert.IsTrue(TAtlasBranchOverviewPlan.Block(mData, cRemoteMain) = TAtlasVcsCleanupBlock.Main);
  Assert.IsTrue(TAtlasBranchOverviewPlan.Block(mData, cRemoteOpen) = TAtlasVcsCleanupBlock.Unknown);
  Assert.IsTrue(TAtlasBranchOverviewPlan.Block(mData, -1) = TAtlasVcsCleanupBlock.Unknown, 'außerhalb');
end;

procedure TAtlasBranchOverviewPlanTests.MergedKeepsLongLivedBranches;
var
  mData: TAtlasBranchOverviewData;
begin
  mData := Default(TAtlasBranchOverviewData);
  mData.Kind := TAtlasVcsKind.Git;
  mData.Main := 'dev';
  mData.Base := 'dev';
  mData.Branches := [Local('dev', TAtlasVcsBranchMergeState.Contained, 9),
    Local('main', TAtlasVcsBranchMergeState.Contained, 8), Local('Master', TAtlasVcsBranchMergeState.Equivalent, 7),
    Local('develop', TAtlasVcsBranchMergeState.Contained, 6),
    Local('release/2', TAtlasVcsBranchMergeState.Contained, 5),
    Distant('main', TAtlasVcsBranchMergeState.Contained, 8), Distant('trunk', TAtlasVcsBranchMergeState.Contained, 4),
    Distant('release/2', TAtlasVcsBranchMergeState.Contained, 5)];
  Assert.AreEqual('4,7', Text(TAtlasBranchOverviewPlan.Merged(mData)));
  Assert.AreEqual('1,5', Text(TAtlasBranchOverviewPlan.Selected(mData, [1])), 'einzeln gewählt');
  mData.Branches[4].ServerDefault := True;
  mData.Branches[7].ServerDefault := True;
  Assert.AreEqual('', Text(TAtlasBranchOverviewPlan.Merged(mData)), 'Standardbranch des Servers');
  mData.Main := 'main';
  mData.Base := 'main';
  mData.Branches := [Local('main', TAtlasVcsBranchMergeState.Contained, 8),
    Local('develop', TAtlasVcsBranchMergeState.Contained, 6)];
  Assert.AreEqual('', Text(TAtlasBranchOverviewPlan.Merged(mData)), 'main als Hauptbranch, develop bleibt');
end;

procedure TAtlasBranchOverviewPlanTests.SelectionAddsRemoteCounterpart;
begin
  Assert.AreEqual('1,6', Text(TAtlasBranchOverviewPlan.Selected(SampleBranches, [cMerged])));
  Assert.AreEqual('6', Text(TAtlasBranchOverviewPlan.Selected(SampleBranches, [cRemoteMerged])), 'nur der entfernte');
  Assert.AreEqual('1,6', Text(TAtlasBranchOverviewPlan.Selected(SampleBranches, [cMerged, cRemoteMerged])),
    'keiner doppelt');
  Assert.AreEqual('2', Text(TAtlasBranchOverviewPlan.Selected(SampleBranches, [cMain, cSquash, cOpen, cWorktree])),
    'gesperrte entfallen');
end;

procedure TAtlasBranchOverviewPlanTests.RequestProtectsMain;
var
  mData: TAtlasBranchOverviewData;
  mOptions: TAtlasBranchDeleteOptions;
  mRequest: TAtlasVcsCleanupRequest;
begin
  mOptions := Default(TAtlasBranchDeleteOptions);
  mOptions.Message := 'Branch {name}';
  mData := SampleBranches;
  mData.Main := 'origin/main';
  mData.Base := 'origin/release/1.8';
  mRequest := TAtlasBranchOverviewPlan.Request(mData, [cMerged], mOptions);
  Assert.AreEqual('main', mRequest.Main, 'auch der lokale main ist geschützt');
  Assert.AreEqual('origin/release/1.8', mRequest.Base);
  Assert.AreEqual(1, Integer(Length(mRequest.Branches)));
  Assert.AreEqual('feature/kasse-41', mRequest.Branches[0].Name);
  Assert.IsFalse(mRequest.IncludeRemote);
  mData.Kind := TAtlasVcsKind.Svn;
  mData.Main := 'branches/release-2';
  mData.SvnFolder := 'Kasse/branches';
  mRequest := TAtlasBranchOverviewPlan.Request(mData, nil, mOptions);
  Assert.AreEqual('release-2', mRequest.Main);
  Assert.AreEqual('Kasse/branches', mRequest.SvnFolder);
  Assert.AreEqual('Branch {name}', mRequest.Message);
end;

procedure TAtlasBranchOverviewPlanTests.SwitchesOnlyFreeBranches;
var
  mData: TAtlasBranchOverviewData;
begin
  Assert.IsTrue(TAtlasBranchOverviewPlan.CanSwitch(SampleBranches, cOpen));
  Assert.IsTrue(TAtlasBranchOverviewPlan.CanSwitch(SampleBranches, cRemoteOpen));
  Assert.IsFalse(TAtlasBranchOverviewPlan.CanSwitch(SampleBranches, cMain), 'aktueller');
  Assert.IsFalse(TAtlasBranchOverviewPlan.CanSwitch(SampleBranches, cWorktree), 'anderer Ordner');
  Assert.IsFalse(TAtlasBranchOverviewPlan.CanSwitch(SampleBranches, -1));
  mData := SampleBranches;
  TAtlasVcsBranchCleanup.ApplyHeld(mData.Branches);
  Assert.IsFalse(TAtlasBranchOverviewPlan.CanSwitch(mData, cRemoteMain), 'entfernter zum aktuellen');
  Assert.IsTrue(TAtlasBranchOverviewPlan.CanSwitch(mData, cRemoteMerged));
end;

procedure TAtlasBranchOverviewPlanTests.RestoreTextHasHeader;
var
  mOptions: TAtlasBranchDeleteOptions;
  mWhen: TDateTime;
begin
  mOptions := Default(TAtlasBranchDeleteOptions);
  mWhen := EncodeDate(2026, 12, 22) + EncodeTime(7, 5, 0, 0);
  Assert.AreEqual('# 2026-12-22 07:05 ' + Root + #13#10'feature/kasse-41'#9 + cHash1 +
    #9'git branch feature/kasse-41 ' + cHash1 + #13#10#13#10, TAtlasBranchOverviewPlan.RestoreText(
    TAtlasBranchOverviewPlan.Request(SampleBranches, [cMerged, cRemoteMerged], mOptions), Root, mWhen));
  Assert.AreEqual('', TAtlasBranchOverviewPlan.RestoreText(
    TAtlasBranchOverviewPlan.Request(SampleBranches, [cOpen], mOptions), Root, mWhen));
end;

/// <summary>Git-Anbieter mit main, kasse-44 (aktuell) und origin/main.</summary>
function GitOf(ARunner: TFakeRunner): IAtlasVersionControl;
begin
  ARunner.Answer('for-each-ref', 'refs/heads/main'#0 + cHash1 + #0'1761600000'#0#0' '#0'Mara'#0#10 +
    'refs/heads/kasse-44'#0 + cHash2 + #0'1761500000'#0#0'*'#0'Jonas'#0#10 +
    'refs/remotes/origin/main'#0 + cHash1 + #0'1761600000'#0#0' '#0'Mara'#0#10);
  ARunner.Answer('for-each-ref refs/heads', 'refs/heads/main'#10'refs/heads/kasse-44'#10);
  ARunner.Answer('worktree', '');
  Result := TAtlasGitVersionControl.Create(Root, ARunner, 'git.exe', 5000);
end;

procedure TAtlasBranchOverviewPlanTests.ReadsGitBranches;
var
  mData: TAtlasBranchOverviewData;
begin
  mData := TAtlasBranchOverviewPlan.Read(GitOf(TFakeRunner.Create), TAtlasVcsSvnBranchOptions.Default, '', '');
  Assert.IsTrue(mData.Outcome = TAtlasVcsOutcome.Ok);
  Assert.IsTrue(mData.Kind = TAtlasVcsKind.Git);
  Assert.AreEqual(Root, mData.Root);
  Assert.AreEqual(3, Integer(Length(mData.Branches)));
  Assert.AreEqual('kasse-44', mData.Branches[0].Name, 'aktueller zuerst');
  Assert.AreEqual('origin/main', mData.Branches[2].Name);
  Assert.AreEqual('main', mData.Main);
  Assert.AreEqual('main', mData.Base);
  Assert.AreEqual('', mData.SvnFolder);
  Assert.IsTrue(mData.Branches[1].State = TAtlasVcsBranchMergeState.Unknown, 'noch nicht gemessen');
end;

procedure TAtlasBranchOverviewPlanTests.ReadKeepsBaseWhileItExists;
var
  mData: TAtlasBranchOverviewData;
begin
  mData := TAtlasBranchOverviewPlan.Read(GitOf(TFakeRunner.Create), TAtlasVcsSvnBranchOptions.Default, '',
    'origin/main');
  Assert.AreEqual('origin/main', mData.Base);
  mData := TAtlasBranchOverviewPlan.Read(GitOf(TFakeRunner.Create), TAtlasVcsSvnBranchOptions.Default, '',
    'release/1.8');
  Assert.AreEqual('main', mData.Base, 'gelöschte Basis');
  mData := TAtlasBranchOverviewPlan.Read(GitOf(TFakeRunner.Create), TAtlasVcsSvnBranchOptions.Default, 'kasse-44', '');
  Assert.AreEqual('kasse-44', mData.Main, 'Hauptbranch des Projekts');
end;

/// <summary>SVN-Anbieter auf Kasse/trunk mit zwei Branches und einem External auf Kasse/branches/release-2.</summary>
function SvnOf(ARunner: TFakeRunner): IAtlasVersionControl;
begin
  ARunner.Answer('list', '<?xml version="1.0"?><lists><list path="x">' +
    '<entry kind="dir"><name>ATL-12</name><commit revision="57"><author>marco</author>' +
    '<date>2026-12-01T10:00:00.000000Z</date></commit></entry>' +
    '<entry kind="dir"><name>release-2</name><commit revision="60"><author>mara</author>' +
    '<date>2026-12-02T10:00:00.000000Z</date></commit></entry></list></lists>');
  ARunner.Answer('info', '<?xml version="1.0"?><info><entry kind="dir" path="." revision="60">' +
    '<url>https://svn/repo/Kasse/trunk</url><relative-url>^/Kasse/trunk</relative-url>' +
    '<repository><root>https://svn/repo</root></repository></entry></info>');
  ARunner.Answer('info .', '^/Kasse/trunk'#10);
  Result := TAtlasSvnVersionControl.Create(Root, ARunner, 'svn.exe', 5000, '');
end;

procedure TAtlasBranchOverviewPlanTests.ReadsSvnBranches;
var
  mData: TAtlasBranchOverviewData;
begin
  mData := TAtlasBranchOverviewPlan.Read(SvnOf(TFakeRunner.Create), TAtlasVcsSvnBranchOptions.Default, '', '');
  Assert.IsTrue(mData.Outcome = TAtlasVcsOutcome.Ok);
  Assert.AreEqual('Kasse/branches', mData.SvnFolder);
  Assert.AreEqual('trunk', mData.Main);
  Assert.AreEqual('release-2', mData.Branches[0].Name, 'der neueste zuerst');
  Assert.AreEqual('ATL-12', mData.Branches[1].Name);
  mData := TAtlasBranchOverviewPlan.Read(SvnOf(TFakeRunner.Create), TAtlasVcsSvnBranchOptions.Default, '',
    '^/Kasse/branches/release-2');
  Assert.AreEqual('^/Kasse/branches/release-2', mData.Base);
end;

procedure TAtlasBranchOverviewPlanTests.ReadWithoutBranchesKeepsOutcome;
var
  mData: TAtlasBranchOverviewData;
  mRunner: TFakeRunner;
  mOptions: TAtlasVcsSvnBranchOptions;
begin
  mData := TAtlasBranchOverviewPlan.Read(nil, TAtlasVcsSvnBranchOptions.Default, '', '');
  Assert.IsTrue(mData.Outcome = TAtlasVcsOutcome.NoWorkingCopy);
  Assert.IsTrue(mData.Kind = TAtlasVcsKind.None);
  mOptions := TAtlasVcsSvnBranchOptions.Default;
  mOptions.Location := '^/{name}';
  mData := TAtlasBranchOverviewPlan.Read(SvnOf(TFakeRunner.Create), mOptions, '', '');
  Assert.IsTrue(mData.Outcome = TAtlasVcsOutcome.Failed, 'kein eigener Ordner');
  Assert.AreEqual('', mData.SvnFolder);
  mRunner := TFakeRunner.Create;
  mRunner.Fail('list', TAtlasVcsOutcome.LoginNeeded);
  mData := TAtlasBranchOverviewPlan.Read(SvnOf(mRunner), TAtlasVcsSvnBranchOptions.Default, '', '');
  Assert.IsTrue(mData.Outcome = TAtlasVcsOutcome.LoginNeeded);
  Assert.AreEqual(0, Integer(Length(mData.Branches)));
end;

procedure TAtlasBranchOverviewPlanTests.MeasuresAgainstBase;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mData: TAtlasBranchOverviewData;
  mBranch: TAtlasVcsBranchStatus;
begin
  mRunner := TFakeRunner.Create;
  mRunner.Answer('rev-list', '41'#9'0'#10);
  mVcs := GitOf(mRunner);
  mData := SampleBranches;
  mData.Base := 'release/1.8';
  mBranch := TAtlasBranchOverviewPlan.Measure(mVcs, TAtlasVcsSvnBranchOptions.Default, mData, cOpen);
  Assert.IsTrue(mBranch.State = TAtlasVcsBranchMergeState.Contained);
  Assert.AreEqual(41, mBranch.Behind);
  Assert.IsTrue(mRunner.Calls[0].Contains(' release/1.8...refs/heads/feature/kasse-44 '), mRunner.Calls[0]);
  mData.Base := 'main';
  TAtlasBranchOverviewPlan.Measure(mVcs, TAtlasVcsSvnBranchOptions.Default, mData, cOpen);
  Assert.IsTrue(mRunner.Calls[1].Contains(' refs/heads/main...refs/heads/feature/kasse-44 '),
    'voller Ref, sonst gewinnt ein gleichnamiger Tag: ' + mRunner.Calls[1]);
  mBranch := TAtlasBranchOverviewPlan.Measure(nil, TAtlasVcsSvnBranchOptions.Default, mData, cOpen);
  Assert.IsTrue(mBranch.State = TAtlasVcsBranchMergeState.Unknown, 'ohne Arbeitskopie');
  Assert.AreEqual('feature/kasse-44', mBranch.Name);
end;

procedure TAtlasBranchOverviewPlanTests.SwitchTakesLocalName;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mBranch: TAtlasVcsBranchStatus;
begin
  mRunner := TFakeRunner.Create;
  mRunner.Answer('checkout', '');
  mVcs := GitOf(mRunner);
  mRunner.Answer('for-each-ref refs/heads/release/1.8', 'refs/heads/release/1.8'#10);
  Assert.IsTrue(TAtlasBranchOverviewPlan.Switch(mVcs, TAtlasVcsSvnBranchOptions.Default,
    Distant('release/1.8', TAtlasVcsBranchMergeState.Unknown, 1)) = TAtlasVcsOutcome.Ok);
  Assert.IsTrue(mRunner.Calls[High(mRunner.Calls)].Contains('release/1.8'), 'Name');
  Assert.IsFalse(mRunner.Calls[High(mRunner.Calls)].Contains('origin/release/1.8'), 'ohne Remote');
  mRunner := TFakeRunner.Create;
  mRunner.Answer('switch', '');
  mVcs := SvnOf(mRunner);
  mBranch := Default(TAtlasVcsBranchStatus);
  mBranch.Name := 'release-2';
  mBranch.LocalName := 'release-2';
  Assert.IsTrue(TAtlasBranchOverviewPlan.Switch(mVcs, TAtlasVcsSvnBranchOptions.Default, mBranch) =
    TAtlasVcsOutcome.Ok);
  Assert.IsTrue(mRunner.Calls[High(mRunner.Calls)].Contains('^/Kasse/branches/release-2'), 'Ort');
  Assert.IsTrue(TAtlasBranchOverviewPlan.Switch(nil, TAtlasVcsSvnBranchOptions.Default, mBranch) =
    TAtlasVcsOutcome.NoWorkingCopy);
end;

procedure TAtlasBranchOverviewPlanTests.SwitchCreatesBranchFromChosenRemote;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mBranch: TAtlasVcsBranchStatus;
begin
  mRunner := TFakeRunner.Create;
  mRunner.Answer('checkout', '');
  mVcs := GitOf(mRunner);
  mRunner.Answer('for-each-ref refs/heads/feature/y', '');
  mBranch := Distant('feature/y', TAtlasVcsBranchMergeState.Unmerged, 1);
  mBranch.RemoteName := 'upstream';
  mBranch.Name := 'upstream/feature/y';
  Assert.IsTrue(TAtlasBranchOverviewPlan.Switch(mVcs, TAtlasVcsSvnBranchOptions.Default, mBranch) =
    TAtlasVcsOutcome.Ok);
  Assert.IsTrue(mRunner.Calls[High(mRunner.Calls)].EndsWith(
    'checkout --quiet --track -b feature/y refs/remotes/upstream/feature/y --'), mRunner.Calls[High(mRunner.Calls)]);
  Assert.AreEqual(Int64(TAtlasVcsBranchStep.cLongTimeoutMs), Int64(mRunner.Timeouts[High(mRunner.Timeouts)]),
    'so lange wie beim lokalen Branch');
  mRunner.Fail('for-each-ref refs/heads/feature/y', TAtlasVcsOutcome.TimedOut);
  Assert.IsTrue(TAtlasBranchOverviewPlan.Switch(mVcs, TAtlasVcsSvnBranchOptions.Default, mBranch) =
    TAtlasVcsOutcome.TimedOut);
end;

procedure TAtlasBranchOverviewPlanTests.RunContinuesAfterFailure;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVcsBranching;
  mRun: TAtlasBranchDeleteRun;
begin
  mRunner := TFakeRunner.Create;
  mRunner.Fail('branch feature/kasse-41', TAtlasVcsOutcome.Failed);
  mRunner.Answer('branch', '');
  mRunner.Answer('push', '');
  mVcs := TAtlasGitVersionControl.Create(Root, mRunner, 'git.exe', 5000);
  mRun := TAtlasBranchOverviewPlan.Run(mVcs, StepsFor([cMerged, cSquash, cRemoteMerged]));
  Assert.AreEqual(1, mRun.Deleted, 'fix/squash');
  Assert.AreEqual(1, Integer(Length(mRun.Failed)));
  Assert.AreEqual('branch -d feature/kasse-41', string.Join(' ', mRun.Failed[0].Arguments));
  Assert.IsTrue(mRun.Reason = TAtlasVcsOutcome.Failed);
  Assert.AreEqual(1, mRun.Skipped, 'origin/feature/kasse-41 bleibt mit dem lokalen stehen');
  mRun := TAtlasBranchOverviewPlan.Run(nil, StepsFor([cMerged]));
  Assert.IsTrue(mRun.Reason = TAtlasVcsOutcome.NoWorkingCopy);
  Assert.AreEqual(1, mRun.Skipped);
end;

procedure TAtlasBranchOverviewPlanTests.RunStopsWithoutLogin;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVcsBranching;
  mRun: TAtlasBranchDeleteRun;
begin
  mRunner := TFakeRunner.Create;
  mRunner.Fail('push', TAtlasVcsOutcome.TimedOut);
  mRunner.Answer('branch', '');
  mVcs := TAtlasGitVersionControl.Create(Root, mRunner, 'git.exe', 5000);
  mRun := TAtlasBranchOverviewPlan.Run(mVcs, StepsFor([cRemoteMerged, cMerged, cSquash]));
  Assert.AreEqual(0, mRun.Deleted);
  Assert.AreEqual(1, Integer(Length(mRun.Failed)));
  Assert.IsTrue(mRun.Reason = TAtlasVcsOutcome.TimedOut);
  Assert.AreEqual(2, mRun.Skipped);
end;

procedure TAtlasBranchOverviewPlanTests.UnusedOnlyWhenSelected;
var
  mData: TAtlasBranchOverviewData;
begin
  mData := SampleBranches;
  mData.Branches[cMerged].State := TAtlasVcsBranchMergeState.Unused;
  Assert.AreEqual('2,6', Text(TAtlasBranchOverviewPlan.Merged(mData)));
  Assert.AreEqual(2, TAtlasBranchOverviewPlan.Counts(mData).Merged);
  Assert.AreEqual('1,6', Text(TAtlasBranchOverviewPlan.Selected(mData, [cMerged])));
end;

/// <summary>Zeile von git for-each-ref; AHead ist '*' für den ausgecheckten Branch, sonst ' '.</summary>
function RefLine(const ARef, AHash, AHead: string): string;
begin
  Result := ARef + #0 + AHash + #0'1761500000'#0#0 + AHead + #0'Mara'#0#10;
end;

/// <summary>Git mit main (aktuell) und kasse-41, beide auch auf origin; ADistance ist „zurück TAB voraus“.</summary>
function CleanableGit(ARunner: TFakeRunner; const ADistance: string): IAtlasVersionControl;
begin
  ARunner.Answer('for-each-ref', RefLine('refs/heads/main', cHash1, '*') + RefLine('refs/heads/kasse-41', cHash1, ' ') +
    RefLine('refs/remotes/origin/main', cHash1, ' ') + RefLine('refs/remotes/origin/kasse-41', cHash1, ' '));
  ARunner.Answer('for-each-ref refs/heads', 'refs/heads/main'#10'refs/heads/kasse-41'#10);
  ARunner.Answer('worktree', '');
  ARunner.Answer('rev-list', ADistance + #10);
  ARunner.Answer('merge-tree', cHash2 + #10);
  ARunner.Answer('rev-parse', cHash1 + #10);
  ARunner.Answer('branch', '');
  ARunner.Answer('push', '');
  ARunner.Answer('ls-remote', cHash1 + #9'refs/heads/main'#10 + cHash1 + #9'refs/heads/kasse-41'#10);
  Result := TAtlasGitVersionControl.Create(Root, ARunner, 'git.exe', 5000);
end;

/// <summary>Auftrag für Git mit main als Basis und allen Haken, wie ihn die Vorschau bestätigt.</summary>
function CleanupOf(const ABranches: TArray<TAtlasVcsBranchStatus>): TAtlasVcsCleanupRequest;
begin
  Result := Default(TAtlasVcsCleanupRequest);
  Result.Kind := TAtlasVcsKind.Git;
  Result.Main := 'main';
  Result.Base := 'main';
  Result.BaseLocal := 'main';
  Result.IncludeRemote := True;
  Result.ConfirmEquivalent := True;
  Result.Branches := ABranches;
end;

/// <summary>Stellen in ACalls, an denen APart vorkommt, als „1,2“.</summary>
function CallsWith(const ACalls: TArray<string>; const APart: string): string;
var
  mIndex: Integer;
  mFound: TArray<Integer>;
begin
  mFound := nil;
  for mIndex := 0 to High(ACalls) do
  begin
    if ACalls[mIndex].Contains(APart) then
    begin
      mFound := mFound + [mIndex];
    end;
  end;
  Result := Text(mFound);
end;

/// <summary>Speichern, das AResult meldet und in ASaved die Namen der gesicherten Branches festhält.</summary>
function Saver(ASaved: TStrings; AResult: Boolean): TAtlasBranchRestoreSave;
begin
  Result :=
    function(const ARequest: TAtlasVcsCleanupRequest): Boolean
    var
      mBranch: TAtlasVcsBranchStatus;
    begin
      for mBranch in ARequest.Branches do
      begin
        ASaved.Add(mBranch.Name);
      end;
      Result := AResult;
    end;
end;

procedure TAtlasBranchOverviewPlanTests.DeleteMeasuresAgainFirst;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mRun: TAtlasBranchDeleteRun;
  mSaved: TStringList;
begin
  mRunner := TFakeRunner.Create;
  mVcs := CleanableGit(mRunner, '3'#9'0');
  mSaved := TStringList.Create;
  try
    mRun := TAtlasBranchOverviewPlan.Delete(mVcs, TAtlasVcsSvnBranchOptions.Default,
      CleanupOf([Local('kasse-41', TAtlasVcsBranchMergeState.Contained, 1),
      Distant('kasse-41', TAtlasVcsBranchMergeState.Contained, 1)]), Saver(mSaved, True));
    Assert.AreEqual('kasse-41,origin/kasse-41', mSaved.CommaText);
  finally
    mSaved.Free;
  end;
  Assert.AreEqual(2, mRun.Deleted);
  Assert.AreEqual(0, Integer(Length(mRun.Changed)));
  Assert.IsFalse(mRun.SaveFailed);
  Assert.AreEqual('3', CallsWith(mRunner.Calls, ' refs/heads/main...refs/heads/kasse-41 '));
  Assert.AreEqual('4', CallsWith(mRunner.Calls, ' refs/remotes/origin/main...refs/remotes/origin/kasse-41 '),
    'der lokale main kann weiter sein als der Server');
  Assert.AreEqual('5', CallsWith(mRunner.Calls, 'ls-remote --heads origin'));
  Assert.AreEqual('6', CallsWith(mRunner.Calls, 'branch -d kasse-41'));
  Assert.AreEqual('7', CallsWith(mRunner.Calls, 'push '));
end;

procedure TAtlasBranchOverviewPlanTests.DeleteDropsStaleCopy;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mRun: TAtlasBranchDeleteRun;
  mSaved: TStringList;
begin
  mRunner := TFakeRunner.Create;
  mVcs := CleanableGit(mRunner, '3'#9'0');
  mRunner.Answer('ls-remote', cHash1 + #9'refs/heads/main'#10);
  mSaved := TStringList.Create;
  try
    mRun := TAtlasBranchOverviewPlan.Delete(mVcs, TAtlasVcsSvnBranchOptions.Default,
      CleanupOf([Distant('kasse-41', TAtlasVcsBranchMergeState.Contained, 1)]), Saver(mSaved, True));
  finally
    mSaved.Free;
  end;
  Assert.AreEqual(1, mRun.Deleted);
  Assert.IsTrue(mRunner.Calls[High(mRunner.Calls)].EndsWith('branch -d -r origin/kasse-41'));
  Assert.AreEqual('', CallsWith(mRunner.Calls, 'push '), 'der Server hat ihn nicht mehr');
end;

procedure TAtlasBranchOverviewPlanTests.DeleteSkipsChangedBranches;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mRun: TAtlasBranchDeleteRun;
  mMoved, mCurrent: TAtlasVcsBranchStatus;
  mSaved: TStringList;
begin
  mRunner := TFakeRunner.Create;
  mVcs := CleanableGit(mRunner, '3'#9'0');
  // Seit der Vorschau: ein Commit auf kasse-41, „weg“ gelöscht, „hier“ ausgecheckt.
  mRunner.Answers[0] := mRunner.Answers[0] + RefLine('refs/heads/hier', cHash1, '*');
  mMoved := Local('kasse-41', TAtlasVcsBranchMergeState.Contained, 1);
  mMoved.Tip := cHash2;
  mCurrent := Local('hier', TAtlasVcsBranchMergeState.Contained, 1);
  mSaved := TStringList.Create;
  try
    mRun := TAtlasBranchOverviewPlan.Delete(mVcs, TAtlasVcsSvnBranchOptions.Default, CleanupOf([mMoved, mCurrent,
      Local('weg', TAtlasVcsBranchMergeState.Contained, 1),
      Distant('kasse-41', TAtlasVcsBranchMergeState.Contained, 1)]), Saver(mSaved, True));
    Assert.AreEqual('origin/kasse-41', mSaved.CommaText, 'nur was gelöscht wird');
  finally
    mSaved.Free;
  end;
  Assert.AreEqual('kasse-41 hier weg', string.Join(' ', mRun.Changed));
  Assert.AreEqual(1, mRun.Deleted);
  Assert.AreEqual('', CallsWith(mRunner.Calls, 'branch -'));
end;

procedure TAtlasBranchOverviewPlanTests.DeleteSkipsUnmergedBranches;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mRun: TAtlasBranchDeleteRun;
  mSaved: TStringList;
begin
  mRunner := TFakeRunner.Create;
  mVcs := CleanableGit(mRunner, '3'#9'2');
  mSaved := TStringList.Create;
  try
    mRun := TAtlasBranchOverviewPlan.Delete(mVcs, TAtlasVcsSvnBranchOptions.Default,
      CleanupOf([Distant('kasse-41', TAtlasVcsBranchMergeState.Contained, 1)]), Saver(mSaved, False));
    Assert.AreEqual(0, mSaved.Count);
  finally
    mSaved.Free;
  end;
  Assert.IsFalse(mRun.SaveFailed, 'ohne Branches keine Liste');
  Assert.AreEqual('origin/kasse-41', string.Join(' ', mRun.Changed));
  Assert.AreEqual(0, mRun.Deleted);
  Assert.AreEqual('', CallsWith(mRunner.Calls, 'push '));
end;

procedure TAtlasBranchOverviewPlanTests.DeleteAcceptsBaseOfAnyRemote;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mRun: TAtlasBranchDeleteRun;
  mSaved: TStringList;
begin
  mRunner := TFakeRunner.Create;
  mVcs := CleanableGit(mRunner, '3'#9'2');
  mRunner.Answers[0] := RefLine('refs/remotes/upstream/main', cHash2, ' ') + mRunner.Answers[0];
  mRunner.Answer('rev-list refs/remotes/upstream/main...refs/remotes/origin/kasse-41', '4'#9'0'#10);
  mSaved := TStringList.Create;
  try
    mRun := TAtlasBranchOverviewPlan.Delete(mVcs, TAtlasVcsSvnBranchOptions.Default,
      CleanupOf([Distant('kasse-41', TAtlasVcsBranchMergeState.Contained, 1)]), Saver(mSaved, True));
    Assert.AreEqual('origin/kasse-41', mSaved.CommaText);
  finally
    mSaved.Free;
  end;
  Assert.AreEqual(1, mRun.Deleted);
  Assert.AreEqual('3', CallsWith(mRunner.Calls, 'refs/remotes/origin/main...'), 'zuerst dasselbe Remote');
end;

procedure TAtlasBranchOverviewPlanTests.DeleteNeedsBaseOnServer;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mRun: TAtlasBranchDeleteRun;
  mSaved: TStringList;
begin
  mRunner := TFakeRunner.Create;
  mVcs := CleanableGit(mRunner, '3'#9'0');
  mRunner.Answers[0] := RefLine('refs/heads/main', cHash1, '*') + RefLine('refs/remotes/origin/kasse-41', cHash1, ' ');
  mSaved := TStringList.Create;
  try
    mRun := TAtlasBranchOverviewPlan.Delete(mVcs, TAtlasVcsSvnBranchOptions.Default,
      CleanupOf([Distant('kasse-41', TAtlasVcsBranchMergeState.Contained, 1)]), Saver(mSaved, True));
    Assert.AreEqual(0, mSaved.Count);
  finally
    mSaved.Free;
  end;
  Assert.AreEqual('origin/kasse-41', string.Join(' ', mRun.Changed));
  Assert.AreEqual('', CallsWith(mRunner.Calls, 'push '));
end;

procedure TAtlasBranchOverviewPlanTests.DeleteStopsWithoutRestoreList;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mRun: TAtlasBranchDeleteRun;
  mSaved: TStringList;
begin
  mRunner := TFakeRunner.Create;
  mVcs := CleanableGit(mRunner, '3'#9'0');
  mSaved := TStringList.Create;
  try
    mRun := TAtlasBranchOverviewPlan.Delete(mVcs, TAtlasVcsSvnBranchOptions.Default,
      CleanupOf([Local('kasse-41', TAtlasVcsBranchMergeState.Contained, 1)]), Saver(mSaved, False));
    Assert.AreEqual('kasse-41', mSaved.CommaText);
  finally
    mSaved.Free;
  end;
  Assert.IsTrue(mRun.SaveFailed);
  Assert.AreEqual(0, mRun.Deleted);
  Assert.AreEqual('', CallsWith(mRunner.Calls, 'branch -'));
end;

procedure TAtlasBranchOverviewPlanTests.DeleteKeepsRemoteOfFailedBranch;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mRun: TAtlasBranchDeleteRun;
  mSaved: TStringList;
begin
  mRunner := TFakeRunner.Create;
  mVcs := CleanableGit(mRunner, '3'#9'0');
  mRunner.Fail('branch', TAtlasVcsOutcome.Failed);
  mSaved := TStringList.Create;
  try
    mRun := TAtlasBranchOverviewPlan.Delete(mVcs, TAtlasVcsSvnBranchOptions.Default,
      CleanupOf([Local('kasse-41', TAtlasVcsBranchMergeState.Contained, 1),
      Distant('kasse-41', TAtlasVcsBranchMergeState.Contained, 1)]), Saver(mSaved, True));
  finally
    mSaved.Free;
  end;
  Assert.AreEqual(0, mRun.Deleted);
  Assert.AreEqual(1, Integer(Length(mRun.Failed)));
  Assert.AreEqual(1, mRun.Skipped);
  Assert.AreEqual('', CallsWith(mRunner.Calls, 'push '));
end;

procedure TAtlasBranchOverviewPlanTests.DeleteStopsWithoutFreshList;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mRun: TAtlasBranchDeleteRun;
  mRequest: TAtlasVcsCleanupRequest;
  mSaved: TStringList;
begin
  mRunner := TFakeRunner.Create;
  mVcs := CleanableGit(mRunner, '3'#9'0');
  mRunner.Fail('for-each-ref', TAtlasVcsOutcome.TimedOut);
  mRequest := CleanupOf([Local('kasse-41', TAtlasVcsBranchMergeState.Contained, 1)]);
  mSaved := TStringList.Create;
  try
    mRun := TAtlasBranchOverviewPlan.Delete(mVcs, TAtlasVcsSvnBranchOptions.Default, mRequest, Saver(mSaved, True));
    Assert.IsTrue(mRun.Reason = TAtlasVcsOutcome.TimedOut);
    Assert.AreEqual(1, Integer(Length(mRun.Failed)));
    Assert.AreEqual('', CallsWith(mRunner.Calls, 'branch -'));
    mRun := TAtlasBranchOverviewPlan.Delete(nil, TAtlasVcsSvnBranchOptions.Default, mRequest, Saver(mSaved, True));
    Assert.IsTrue(mRun.Reason = TAtlasVcsOutcome.NoWorkingCopy);
    Assert.AreEqual(0, mSaved.Count);
  finally
    mSaved.Free;
  end;
end;

/// <summary>Auftrag für SVN mit ATL-12 (r57) und release-2, beide als gemergt gezeigt; ATip ist die gezeigte Revision
/// von release-2.</summary>
function SvnCleanup(const ATip: string): TAtlasVcsCleanupRequest;
begin
  Result := CleanupOf([Local('ATL-12', TAtlasVcsBranchMergeState.Contained, 1),
    Local('release-2', TAtlasVcsBranchMergeState.Contained, 2)]);
  Result.Kind := TAtlasVcsKind.Svn;
  Result.Main := 'trunk';
  Result.Base := 'trunk';
  Result.BaseLocal := '';
  Result.SvnFolder := 'Kasse/branches';
  // SVN-Branches liegen auf dem Server.
  Result.Branches[0].Remote := True;
  Result.Branches[1].Remote := True;
  Result.Branches[0].Tip := '57';
  Result.Branches[1].Tip := ATip;
end;

/// <summary>SVN mit zwei Branches aus je zwei Revisionen; AMissing sind die Revisionen, die trunk davon fehlen.
/// </summary>
function CleanableSvn(ARunner: TFakeRunner; const AMissing: string): IAtlasVersionControl;
begin
  ARunner.Answer('delete', '');
  ARunner.Answer('mergeinfo', '');
  ARunner.Answer('mergeinfo ^/Kasse/trunk@', AMissing);
  ARunner.Answer('log', 'r57 | marco | 2026-12-01'#10'---'#10'r55 | marco | 2026-11-30'#10);
  Result := SvnOf(ARunner);
end;

procedure TAtlasBranchOverviewPlanTests.DeleteMeasuresSvnAgain;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mRun: TAtlasBranchDeleteRun;
  mSaved: TStringList;
begin
  mRunner := TFakeRunner.Create;
  mVcs := CleanableSvn(mRunner, 'r55'#10);
  mSaved := TStringList.Create;
  try
    mRun := TAtlasBranchOverviewPlan.Delete(mVcs, TAtlasVcsSvnBranchOptions.Default, SvnCleanup('60'),
      Saver(mSaved, True));
    Assert.AreEqual(0, mSaved.Count);
  finally
    mSaved.Free;
  end;
  Assert.AreEqual('ATL-12 release-2', string.Join(' ', mRun.Changed));
  Assert.AreEqual('', CallsWith(mRunner.Calls, 'delete '));
end;

procedure TAtlasBranchOverviewPlanTests.DeleteComparesSvnRevisions;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mRun: TAtlasBranchDeleteRun;
  mRequest: TAtlasVcsCleanupRequest;
  mSaved: TStringList;
begin
  mRunner := TFakeRunner.Create;
  mVcs := CleanableSvn(mRunner, '');
  mRequest := SvnCleanup('58');
  mSaved := TStringList.Create;
  try
    mRun := TAtlasBranchOverviewPlan.Delete(mVcs, TAtlasVcsSvnBranchOptions.Default, mRequest, Saver(mSaved, True));
    Assert.AreEqual('ATL-12', mSaved.CommaText);
  finally
    mSaved.Free;
  end;
  Assert.AreEqual('release-2', string.Join(' ', mRun.Changed), 'r60 statt r58');
  Assert.AreEqual(1, mRun.Deleted);
  Assert.IsTrue(mRunner.Calls[High(mRunner.Calls)].Contains('^/Kasse/branches/ATL-12'));
end;

type
  /// <summary>Beantwortet svn info nach seinen Schaltern: Kopf der Arbeitskopie als XML und Wurzel des Repositorys;
  /// TFakeRunner kennt je Ziel nur eine Antwort. Alles andere geht an den inneren Läufer.</summary>
  TSvnInfoRunner = class(TInterfacedObject, IAtlasVcsRunner)
  private
    FInner: IAtlasVcsRunner;
  public
    /// <summary>Läufer vor AInner.</summary>
    constructor Create(const AInner: IAtlasVcsRunner);
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

constructor TSvnInfoRunner.Create(const AInner: IAtlasVcsRunner);
begin
  inherited Create;
  FInner := AInner;
end;

function TSvnInfoRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
var
  mCall: string;
begin
  Result := FInner.Run(AExecutable, AArguments, AWorkingDir, ATimeoutMs);
  mCall := string.Join(' ', AArguments);
  if mCall.StartsWith('info --xml .') then
  begin
    Result.Output := TEncoding.UTF8.GetBytes('<?xml version="1.0"?><info><entry kind="dir" path="." revision="60">' +
      '<url>https://svn/repo/Kasse/trunk</url><relative-url>^/Kasse/trunk</relative-url>' +
      '<repository><root>https://svn/repo</root></repository></entry></info>');
  end
  else if mCall.StartsWith('info --show-item repos-root-url') then
  begin
    Result.Output := TEncoding.UTF8.GetBytes('https://svn/repo'#10);
  end;
end;

procedure TAtlasBranchOverviewPlanTests.DeleteKeepsSvnBranchOfExternal;
var
  mRunner: TFakeRunner;
  mInner: IAtlasVcsRunner;
  mVcs: IAtlasVersionControl;
  mRun: TAtlasBranchDeleteRun;
  mSaved: TStringList;
begin
  mRunner := TFakeRunner.Create;
  mInner := mRunner;
  CleanableSvn(mRunner, '');
  mVcs := TAtlasSvnVersionControl.Create(Root, TSvnInfoRunner.Create(mInner) as IAtlasVcsRunner, 'svn.exe', 5000, '');
  mRunner.Answer('propget', '<?xml version="1.0"?><properties><target path="' + Root +
    '"><property name="svn:externals">^/Kasse/branches/release-2 Libs'#10'</property></target></properties>');
  mSaved := TStringList.Create;
  try
    mRun := TAtlasBranchOverviewPlan.Delete(mVcs, TAtlasVcsSvnBranchOptions.Default, SvnCleanup('60'),
      Saver(mSaved, True));
    Assert.AreEqual('ATL-12', mSaved.CommaText);
  finally
    mSaved.Free;
  end;
  Assert.AreEqual('release-2', string.Join(' ', mRun.Changed));
  Assert.AreEqual(1, mRun.Deleted);
  Assert.IsFalse(CallsWith(mRunner.Calls, 'delete ').Contains('release-2'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchOverviewPlanTests);

end.
