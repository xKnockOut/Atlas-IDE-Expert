unit Atlas.IDE.Tracker.Issues.Hosting.DevelopmentView.Tests;

// Reiter „Entwicklung“ im Fenster „Atlas-Issue“ (#1269): Laden und Meldung,
// Branches mit Stand und „Wechseln“, Commits mit Klick (Diff, erst nach der
// Doppelklickzeit) und Doppelklick (Unit öffnen), Pull Requests mit Zustand
// und Ampel (GitHub) bzw. mit Autor aus der VCS-Anbindung und VCS-Änderungen
// (YouTrack, #2456), Units im Baum nach Projekt und Zeilen für fehlende
// Arbeitskopie bzw. Fehler des Trackers.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.DevelopmentView;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueDevelopmentViewTests = class
  private
    FLanguage: TAtlasLanguage;
    FHost: TForm;
    FView: TAtlasIssueDevelopmentView;
    /// <summary>Zeigt den Tracker-Teil ATracker in FView, ohne Branches und Commits.</summary>
    procedure ShowTracker(const ATracker: TAtlasTrackerDevelopment);
    /// <summary>Steht eine Zeile mit AText in FView?</summary>
    function HasLine(const AText: string): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure LoadingAndNote;
    [Test]
    procedure ShowsBranchesCommitsPullsAndUnits;
    [Test]
    procedure ClickShowsDiffDoubleClickOpens;
    [Test]
    procedure UnitAndPullOpen;
    [Test]
    procedure SwitchOnlyForOtherBranch;
    [Test]
    procedure MissingWorkingCopyAndTrackerError;
    [Test]
    procedure YouTrackChangesInsteadOfPulls;
    /// <summary>Pull Requests aus YouTrack nennen Quelle und Autor statt einer CI-Ampel; Änderungen bleiben.</summary>
    [Test]
    procedure YouTrackPullsWithAuthor;
    /// <summary>Ohne Nummer steht die Kennung da, ohne beides ein Strich, nie „#0“.</summary>
    [Test]
    procedure PullWithoutNumberShowsKey;
    /// <summary>Ein nicht gelieferter Zustand heißt „unbekannt“.</summary>
    [Test]
    procedure UnknownStateIsNamed;
    /// <summary>Zeile ohne Link: Doppelklick meldet nichts, ein Hinweis nennt den Grund.</summary>
    [Test]
    procedure PullWithoutLinkDoesNotOpen;
    /// <summary>Haben alle Zeilen einen Link, fehlt der Hinweis, und der Doppelklick öffnet die gewählte.</summary>
    [Test]
    procedure PullWithLinkOpens;
    /// <summary>GitHub: Spalten Nummer, Betreff, Stand, CI wie bisher, Überschrift ohne Quelle.</summary>
    [Test]
    procedure GitHubPullsUnchanged;
    /// <summary>Unvollständig gelesen: Die Ansicht sagt es und behauptet nicht „kein Pull Request“.</summary>
    [Test]
    procedure FailedPullsAreNamed;
    /// <summary>Unvollständig gelesen, aber einige da: Liste und Hinweis.</summary>
    [Test]
    procedure PartlyFailedPullsShowBoth;
    /// <summary>Ohne Änderungen und Pull Requests: „kein Pull Request“.</summary>
    [Test]
    procedure NothingLinkedIsSaid;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  System.SysUtils,
  System.Classes,
  Vcl.StdCtrls,
  Atlas.IDE.Tracker.Issues.Internals.Development,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Tests.Files,
  Atlas.IDE.Tracker.Issues.Contract.Development,
  Atlas.IDE.Tracker.Issues.Texts;

function Root: string;
begin
  Result := TTestData.ProjectRoot('Kasse');
end;

function Under(const ARelative: string): string;
begin
  Result := Root + PathDelim + StringReplace(ARelative, '/', PathDelim, [rfReplaceAll]);
end;

function SampleBranches: TArray<TAtlasIssueBranch>;
var
  mBranch: TAtlasIssueBranch;
begin
  mBranch := Default(TAtlasIssueBranch);
  mBranch.Name := 'feature/753-atlas-bereiche';
  mBranch.Local := True;
  mBranch.Remote := True;
  mBranch.Current := True;
  mBranch.Base := 'main';
  mBranch.Ahead := 3;
  mBranch.Behind := 1;
  Result := [mBranch];
  mBranch := Default(TAtlasIssueBranch);
  mBranch.Name := 'bugfix/753-nur-entfernt';
  mBranch.Remote := True;
  mBranch.Ahead := -1;
  mBranch.Behind := -1;
  Result := Result + [mBranch];
end;

function SampleCommits: TArray<TAtlasVcsLogEntry>;
var
  mEntry: TAtlasVcsLogEntry;
  mFile: TAtlasVcsLogFile;
begin
  mFile := Default(TAtlasVcsLogFile);
  mFile.Path := Under('app/Main.pas');
  mFile.RepositoryPath := 'app/Main.pas';
  mEntry := Default(TAtlasVcsLogEntry);
  mEntry.Revision := '28358feaf94440dbfe2fcc3aa2cb742e2d972f37';
  mEntry.Summary := '#753 Bereiche';
  mEntry.Author := 'Marco';
  mEntry.Files := [mFile];
  Result := [mEntry];
  mEntry.Revision := '7637c6cf53522335c876c98aef9a32861d4dc147';
  mEntry.Summary := '#753 Anfang';
  Result := Result + [mEntry];
end;

function SampleUnits: TArray<TAtlasIssueUnitGroup>;
var
  mGroup: TAtlasIssueUnitGroup;
  mUnit: TAtlasIssueUnit;
begin
  mGroup := Default(TAtlasIssueUnitGroup);
  mGroup.Project := 'Kasse';
  mGroup.ProjectFile := Under('Kasse.dproj');
  mUnit := Default(TAtlasIssueUnit);
  mUnit.Path := Under('app/Main.pas');
  mUnit.Commits := 2;
  mGroup.Units := [mUnit];
  mUnit.Path := Under('app/Alt.pas');
  mUnit.Deleted := True;
  mGroup.Units := mGroup.Units + [mUnit];
  Result := [mGroup];
  mGroup := Default(TAtlasIssueUnitGroup);
  mUnit := Default(TAtlasIssueUnit);
  mUnit.Path := Under('README.md');
  mGroup.Units := [mUnit];
  Result := Result + [mGroup];
end;

function Sample: TAtlasIssueDevelopment;
var
  mPull: TAtlasTrackerPull;
begin
  Result := TAtlasIssueDevelopment.Empty;
  Result.Key := '#753';
  Result.VcsKind := TAtlasVcsKind.Git;
  Result.VcsOutcome := TAtlasVcsOutcome.Ok;
  Result.Branches := SampleBranches;
  Result.Commits := SampleCommits;
  Result.TrackerLoaded := True;
  mPull := Default(TAtlasTrackerPull);
  mPull.Number := 760;
  mPull.Title := 'Atlas-Bereiche';
  mPull.State := TAtlasTrackerPullState.Merged;
  mPull.Checks := TAtlasTrackerChecks.Success;
  mPull.Page := 'https://github.com/beispiel/kasse/pull/760';
  Result.Tracker.Pulls := [mPull];
  Result.Units := SampleUnits;
end;

/// <summary>Pull Request aus der VCS-Anbindung von YouTrack mit Nummer ANumber und Seite APage.</summary>
function LinkedPull(ANumber: Integer; const APage: string): TAtlasTrackerPull;
begin
  Result := Default(TAtlasTrackerPull);
  Result.Number := ANumber;
  Result.Title := 'Belege drucken';
  Result.Author := 'Anna K.';
  Result.State := TAtlasTrackerPullState.Open;
  Result.Page := APage;
end;

/// <summary>Tracker-Teil von YouTrack mit den Pull Requests APulls.</summary>
function YouTrackPulls(const APulls: TArray<TAtlasTrackerPull>): TAtlasTrackerDevelopment;
begin
  Result := TAtlasTrackerDevelopment.Empty;
  Result.PullSource := 'YouTrack';
  Result.Pulls := APulls;
end;

/// <summary>Eine verknüpfte Änderung aus YouTrack.</summary>
function LinkedChanges: TArray<TAtlasTrackerVcsChange>;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := Default(TAtlasTrackerVcsChange);
  Result[0].Version := '4c1d2e3f4a5b';
  Result[0].Text := 'ATL-123 Tracker angebunden';
end;

{ TAtlasIssueDevelopmentViewTests }

procedure TAtlasIssueDevelopmentViewTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FHost := TForm.CreateNew(nil);
  FView := TAtlasIssueDevelopmentView.Create(FHost);
  FView.Parent := FHost;
end;

procedure TAtlasIssueDevelopmentViewTests.TearDown;
begin
  FView := nil;
  FreeAndNil(FHost);
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIssueDevelopmentViewTests.ShowTracker(const ATracker: TAtlasTrackerDevelopment);
var
  mDevelopment: TAtlasIssueDevelopment;
begin
  mDevelopment := TAtlasIssueDevelopment.Empty;
  mDevelopment.Key := 'ATL-123';
  mDevelopment.VcsOutcome := TAtlasVcsOutcome.NoWorkingCopy;
  mDevelopment.TrackerLoaded := True;
  mDevelopment.Tracker := ATracker;
  FView.ShowDevelopment(mDevelopment, '');
end;

function TAtlasIssueDevelopmentViewTests.HasLine(const AText: string): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to FView.ControlCount - 1 do
  begin
    if (FView.Controls[mIndex] is TLabel) and (TLabel(FView.Controls[mIndex]).Caption = AText) then
    begin
      Result := True;
    end;
  end;
end;

procedure TAtlasIssueDevelopmentViewTests.LoadingAndNote;
var
  mHost: TForm;
  mView: TAtlasIssueDevelopmentView;
begin
  mHost := TForm.CreateNew(nil);
  try
    mView := TAtlasIssueDevelopmentView.Create(mHost);
    mView.Parent := mHost;
    mView.ShowLoading;
    Assert.AreEqual(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevLoading),
      TAtlasIssueDevelopmentProbe.StatusText(mView));
    Assert.IsFalse(mView.HasDevelopment);
    Assert.IsNull(mView.Parts.Commits);
    mView.ShowDevelopment(Sample, '');
    Assert.IsTrue(mView.HasDevelopment);
    Assert.AreEqual('', TAtlasIssueDevelopmentProbe.StatusText(mView));
    mView.ShowNote(TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueDevNoProject));
    Assert.AreEqual(TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueDevNoProject),
      TAtlasIssueDevelopmentProbe.StatusText(mView));
    Assert.IsNull(mView.Parts.Branches, 'alter Inhalt weg');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueDevelopmentViewTests.ShowsBranchesCommitsPullsAndUnits;
var
  mHost: TForm;
  mView: TAtlasIssueDevelopmentView;
  mLines: TArray<string>;
begin
  mHost := TForm.CreateNew(nil);
  try
    mHost.Width := 700;
    mHost.Height := 600;
    mView := TAtlasIssueDevelopmentView.Create(mHost);
    mView.Parent := mHost;
    mView.ShowDevelopment(Sample, '');
    Assert.AreEqual(2, Integer(mView.Parts.Branches.Items.Count));
    Assert.AreEqual('feature/753-atlas-bereiche', mView.Parts.Branches.Items[0].Caption);
    Assert.AreEqual(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevLocalRemote),
      mView.Parts.Branches.Items[0].SubItems[0]);
    Assert.AreEqual(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevCurrent) + ', ' +
      TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevAheadBehind, [3, 1, 'main']),
        mView.Parts.Branches.Items[0].SubItems[1]);
    Assert.AreEqual(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevRemote),
      mView.Parts.Branches.Items[1].SubItems[0]);
    Assert.AreEqual('', mView.Parts.Branches.Items[1].SubItems[1], 'ohne Vergleich kein Stand');
    Assert.AreEqual(2, Integer(mView.Parts.Commits.Items.Count));
    Assert.AreEqual('28358fe', mView.Parts.Commits.Items[0].Caption);
    Assert.AreEqual('#753 Bereiche', mView.Parts.Commits.Items[0].SubItems[0]);
    Assert.AreEqual('Marco', mView.Parts.Commits.Items[0].SubItems[1]);
    Assert.AreEqual(1, Integer(mView.Parts.Pulls.Items.Count));
    Assert.AreEqual('#760', mView.Parts.Pulls.Items[0].Caption);
    Assert.AreEqual(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevPullMerged),
      mView.Parts.Pulls.Items[0].SubItems[1]);
    Assert.AreEqual(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevChecksSuccess),
      mView.Parts.Pulls.Items[0].SubItems[2]);
    Assert.IsNull(mView.Parts.Changes, 'GitHub ohne VCS-Änderungen');
    mLines := TAtlasIssueDevelopmentProbe.UnitLines(mView);
    Assert.AreEqual(5, Integer(Length(mLines)));
    Assert.AreEqual('Kasse (2)', mLines[0]);
    Assert.AreEqual('  ' + 'app' + PathDelim + 'Main.pas', mLines[1], 'relativ zum Projekt');
    Assert.AreEqual('  '
      + TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevDeleted, ['app' + PathDelim + 'Alt.pas']), mLines[2]);
    Assert.AreEqual(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevOtherFiles) + ' (1)', mLines[3]);
    Assert.AreEqual('  ' + Under('README.md'), mLines[4], 'ohne Projekt vollständig');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueDevelopmentViewTests.ClickShowsDiffDoubleClickOpens;
var
  mHost: TForm;
  mView: TAtlasIssueDevelopmentView;
  mEvents: TAtlasIssueDevelopmentEvents;
  mDiff, mOpened: string;
begin
  mEvents := Default(TAtlasIssueDevelopmentEvents);
  mDiff := '';
  mOpened := '';
  mHost := TForm.CreateNew(nil);
  try
    mView := TAtlasIssueDevelopmentView.Create(mHost);
    mView.Parent := mHost;
    mEvents.ShowDiff :=
      procedure(AEntry: TAtlasVcsLogEntry)
      begin
        mDiff := AEntry.Revision;
      end;
    mEvents.OpenCommit :=
      procedure(AEntry: TAtlasVcsLogEntry)
      begin
        mOpened := AEntry.Revision;
      end;
    mView.Events := mEvents;
    mView.ShowDevelopment(Sample, '');
    // Klick: der Diff erst nach der Doppelklickzeit.
    mView.Parts.Commits.Selected := mView.Parts.Commits.Items[1];
    mView.Parts.Commits.OnClick(mView.Parts.Commits);
    Assert.IsTrue(mView.CommitClicks.Waiting);
    Assert.AreEqual('', mDiff);
    mView.CommitClicks.Fire;
    Assert.AreEqual('7637c6cf53522335c876c98aef9a32861d4dc147', mDiff);
    Assert.IsFalse(mView.CommitClicks.Waiting);
    // Doppelklick: öffnen statt Diff.
    mDiff := '';
    mView.Parts.Commits.Selected := mView.Parts.Commits.Items[0];
    mView.Parts.Commits.OnClick(mView.Parts.Commits);
    mView.Parts.Commits.OnDblClick(mView.Parts.Commits);
    Assert.IsFalse(mView.CommitClicks.Waiting, 'Doppelklick hält den Diff an');
    mView.CommitClicks.Fire;
    Assert.AreEqual('', mDiff);
    Assert.AreEqual('28358feaf94440dbfe2fcc3aa2cb742e2d972f37', mOpened);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueDevelopmentViewTests.UnitAndPullOpen;
var
  mHost: TForm;
  mView: TAtlasIssueDevelopmentView;
  mEvents: TAtlasIssueDevelopmentEvents;
  mUnit, mPull: string;
begin
  mEvents := Default(TAtlasIssueDevelopmentEvents);
  mUnit := '';
  mPull := '';
  mHost := TForm.CreateNew(nil);
  try
    mView := TAtlasIssueDevelopmentView.Create(mHost);
    mView.Parent := mHost;
    mEvents.OpenUnit :=
      procedure(AUnit: TAtlasIssueUnit)
      begin
        mUnit := AUnit.Path;
      end;
    mEvents.OpenPull :=
      procedure(APull: TAtlasTrackerPull)
      begin
        mPull := APull.Page;
      end;
    mView.Events := mEvents;
    mView.ShowDevelopment(Sample, '');
    // Units: Gruppen und gelöschte öffnen nichts.
    mView.Parts.Units.Selected := mView.Parts.Units.Items[0];
    mView.Parts.Units.OnClick(mView.Parts.Units);
    Assert.AreEqual('', mUnit);
    mView.Parts.Units.Selected := mView.Parts.Units.Items[2];
    mView.Parts.Units.OnClick(mView.Parts.Units);
    Assert.AreEqual('', mUnit, 'gelöscht');
    mView.Parts.Units.Selected := mView.Parts.Units.Items[1];
    mView.Parts.Units.OnClick(mView.Parts.Units);
    Assert.AreEqual(Under('app/Main.pas'), mUnit);
    mView.Parts.Pulls.Selected := mView.Parts.Pulls.Items[0];
    mView.Parts.Pulls.OnDblClick(mView.Parts.Pulls);
    Assert.AreEqual('https://github.com/beispiel/kasse/pull/760', mPull);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueDevelopmentViewTests.SwitchOnlyForOtherBranch;
var
  mHost: TForm;
  mView: TAtlasIssueDevelopmentView;
  mEvents: TAtlasIssueDevelopmentEvents;
  mSwitched: string;
begin
  mEvents := Default(TAtlasIssueDevelopmentEvents);
  mSwitched := '';
  mHost := TForm.CreateNew(nil);
  try
    mView := TAtlasIssueDevelopmentView.Create(mHost);
    mView.Parent := mHost;
    mEvents.SwitchBranch :=
      procedure(ABranch: TAtlasIssueBranch)
      begin
        mSwitched := ABranch.Name;
      end;
    mView.Events := mEvents;
    mView.ShowDevelopment(Sample, '');
    Assert.IsFalse(mView.Parts.Switch.Enabled, 'ohne Auswahl');
    // Die Auswahl meldet die Liste über OnSelectItem; ohne sichtbares Fenster hier direkt.
    mView.Parts.Branches.Selected := mView.Parts.Branches.Items[0];
    mView.Parts.Branches.OnSelectItem(mView.Parts.Branches, mView.Parts.Branches.Items[0], True);
    Assert.IsFalse(mView.Parts.Switch.Enabled, 'schon aktuell');
    mView.Parts.Branches.Selected := mView.Parts.Branches.Items[1];
    mView.Parts.Branches.OnSelectItem(mView.Parts.Branches, mView.Parts.Branches.Items[1], True);
    Assert.IsTrue(mView.Parts.Switch.Enabled);
    mView.Parts.Switch.Click;
    Assert.AreEqual('bugfix/753-nur-entfernt', mSwitched);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueDevelopmentViewTests.MissingWorkingCopyAndTrackerError;
var
  mHost: TForm;
  mView: TAtlasIssueDevelopmentView;
  mDevelopment: TAtlasIssueDevelopment;
begin
  mHost := TForm.CreateNew(nil);
  try
    mView := TAtlasIssueDevelopmentView.Create(mHost);
    mView.Parent := mHost;
    mDevelopment := Sample;
    mDevelopment.VcsOutcome := TAtlasVcsOutcome.NoWorkingCopy;
    mView.ShowDevelopment(mDevelopment, '');
    Assert.AreEqual(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevNoVcs),
      TAtlasIssueDevelopmentProbe.StatusText(mView));
    Assert.IsNull(mView.Parts.Branches);
    Assert.IsNull(mView.Parts.Commits);
    Assert.IsNull(mView.Parts.Units, 'ohne Arbeitskopie keine Units');
    Assert.IsNotNull(mView.Parts.Pulls, 'der Tracker bleibt');
    mDevelopment.VcsOutcome := TAtlasVcsOutcome.ToolMissing;
    mView.ShowDevelopment(mDevelopment, '');
    Assert.AreEqual(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevToolMissing, ['Git']),
      TAtlasIssueDevelopmentProbe.StatusText(mView));
    mDevelopment.VcsOutcome := TAtlasVcsOutcome.Ok;
    mView.ShowDevelopment(mDevelopment, 'kein Netz',
      TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueDevNoProject));
    Assert.AreEqual(TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueDevNoProject),
      TAtlasIssueDevelopmentProbe.StatusText(mView), 'ohne Projekt');
    Assert.IsNull(mView.Parts.Commits);
    Assert.IsNull(mView.Parts.Pulls, 'Fehler des Trackers statt der Liste');
    // Leere Ergebnisse sagen, was fehlt.
    mDevelopment := TAtlasIssueDevelopment.Empty;
    mDevelopment.Key := '#9';
    mDevelopment.VcsOutcome := TAtlasVcsOutcome.Ok;
    mDevelopment.TrackerLoaded := True;
    mView.ShowDevelopment(mDevelopment, '');
    Assert.IsNull(mView.Parts.Branches);
    Assert.IsNull(mView.Parts.Commits);
    Assert.IsNull(mView.Parts.Pulls);
    Assert.AreEqual(0, Integer(Length(TAtlasIssueDevelopmentProbe.UnitLines(mView))));
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueDevelopmentViewTests.YouTrackChangesInsteadOfPulls;
var
  mHost: TForm;
  mView: TAtlasIssueDevelopmentView;
  mDevelopment: TAtlasIssueDevelopment;
  mChange: TAtlasTrackerVcsChange;
begin
  mHost := TForm.CreateNew(nil);
  try
    mView := TAtlasIssueDevelopmentView.Create(mHost);
    mView.Parent := mHost;
    mDevelopment := Sample;
    mDevelopment.Tracker := TAtlasTrackerDevelopment.Empty;
    mChange := Default(TAtlasTrackerVcsChange);
    mChange.Version := '4c1d2e3f4a5b6c7d8e9f';
    mChange.Text := 'ATL-123 Tracker angebunden';
    mChange.Author := 'Marco B.';
    mDevelopment.Tracker.Changes := [mChange];
    mView.ShowDevelopment(mDevelopment, '');
    Assert.AreEqual(1, Integer(mView.Parts.Changes.Items.Count));
    Assert.AreEqual('4c1d2e3f4a', mView.Parts.Changes.Items[0].Caption, 'gekürzt');
    Assert.AreEqual('ATL-123 Tracker angebunden', mView.Parts.Changes.Items[0].SubItems[0]);
    Assert.IsNull(mView.Parts.Pulls, 'YouTrack ohne Pull Requests');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueDevelopmentViewTests.YouTrackPullsWithAuthor;
var
  mTracker: TAtlasTrackerDevelopment;
begin
  mTracker := YouTrackPulls([LinkedPull(12, 'https://github.com/a/b/pull/12')]);
  mTracker.Changes := LinkedChanges;
  ShowTracker(mTracker);
  Assert.IsTrue(HasLine('PULL REQUESTS (AUS YOUTRACK, 1)'));
  Assert.IsNotNull(FView.Parts.Changes, 'Änderungen bleiben');
  Assert.AreEqual(4, Integer(FView.Parts.Pulls.Columns.Count));
  Assert.AreEqual('Nummer', FView.Parts.Pulls.Columns[0].Caption);
  Assert.AreEqual('Betreff', FView.Parts.Pulls.Columns[1].Caption);
  Assert.AreEqual('Autor', FView.Parts.Pulls.Columns[2].Caption);
  Assert.AreEqual('Stand', FView.Parts.Pulls.Columns[3].Caption);
  Assert.AreEqual('#12', FView.Parts.Pulls.Items[0].Caption);
  Assert.AreEqual(3, Integer(FView.Parts.Pulls.Items[0].SubItems.Count));
  Assert.AreEqual('Belege drucken', FView.Parts.Pulls.Items[0].SubItems[0]);
  Assert.AreEqual('Anna K.', FView.Parts.Pulls.Items[0].SubItems[1]);
  Assert.AreEqual('offen', FView.Parts.Pulls.Items[0].SubItems[2]);
end;

procedure TAtlasIssueDevelopmentViewTests.PullWithoutNumberShowsKey;
var
  mKeyed, mBare: TAtlasTrackerPull;
begin
  mKeyed := LinkedPull(0, '');
  mKeyed.Key := 'PR-12';
  mBare := LinkedPull(0, '');
  ShowTracker(YouTrackPulls([mKeyed, mBare]));
  Assert.AreEqual('PR-12', FView.Parts.Pulls.Items[0].Caption);
  Assert.AreEqual('–', FView.Parts.Pulls.Items[1].Caption);
end;

procedure TAtlasIssueDevelopmentViewTests.UnknownStateIsNamed;
var
  mPull: TAtlasTrackerPull;
begin
  mPull := LinkedPull(12, '');
  mPull.State := TAtlasTrackerPullState.Unknown;
  ShowTracker(YouTrackPulls([mPull]));
  Assert.AreEqual('Zustand unbekannt', FView.Parts.Pulls.Items[0].SubItems[2]);
end;

procedure TAtlasIssueDevelopmentViewTests.PullWithoutLinkDoesNotOpen;
var
  mEvents: TAtlasIssueDevelopmentEvents;
  mOpened: Integer;
begin
  mOpened := 0;
  mEvents := Default(TAtlasIssueDevelopmentEvents);
  mEvents.OpenPull :=
    procedure(APull: TAtlasTrackerPull)
    begin
      Inc(mOpened);
    end;
  FView.Events := mEvents;
  ShowTracker(YouTrackPulls([LinkedPull(12, 'https://github.com/a/b/pull/12'), LinkedPull(13, '')]));
  Assert.IsTrue(HasLine(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevPullNoLink)));
  FView.Parts.Pulls.Selected := FView.Parts.Pulls.Items[1];
  FView.Parts.Pulls.OnDblClick(FView.Parts.Pulls);
  Assert.AreEqual(0, mOpened);
end;

procedure TAtlasIssueDevelopmentViewTests.PullWithLinkOpens;
var
  mEvents: TAtlasIssueDevelopmentEvents;
  mPage: string;
begin
  mPage := '';
  mEvents := Default(TAtlasIssueDevelopmentEvents);
  mEvents.OpenPull :=
    procedure(APull: TAtlasTrackerPull)
    begin
      mPage := APull.Page;
    end;
  FView.Events := mEvents;
  ShowTracker(YouTrackPulls([LinkedPull(12, 'https://github.com/a/b/pull/12'),
    LinkedPull(13, 'https://github.com/a/b/pull/13')]));
  Assert.IsFalse(HasLine(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevPullNoLink)));
  Assert.IsFalse(HasLine(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevPullsFailed)));
  FView.Parts.Pulls.Selected := FView.Parts.Pulls.Items[1];
  FView.Parts.Pulls.OnDblClick(FView.Parts.Pulls);
  Assert.AreEqual('https://github.com/a/b/pull/13', mPage);
end;

procedure TAtlasIssueDevelopmentViewTests.GitHubPullsUnchanged;
begin
  ShowTracker(Sample.Tracker);
  Assert.IsTrue(HasLine('PULL REQUESTS (1)'));
  Assert.AreEqual(4, Integer(FView.Parts.Pulls.Columns.Count));
  Assert.AreEqual('Stand', FView.Parts.Pulls.Columns[2].Caption);
  Assert.AreEqual('CI', FView.Parts.Pulls.Columns[3].Caption);
  Assert.AreEqual('#760', FView.Parts.Pulls.Items[0].Caption);
  Assert.AreEqual('gemergt', FView.Parts.Pulls.Items[0].SubItems[1]);
  Assert.AreEqual('● grün', FView.Parts.Pulls.Items[0].SubItems[2]);
end;

procedure TAtlasIssueDevelopmentViewTests.FailedPullsAreNamed;
var
  mTracker: TAtlasTrackerDevelopment;
begin
  mTracker := TAtlasTrackerDevelopment.Empty;
  mTracker.PullsFailed := True;
  ShowTracker(mTracker);
  Assert.IsTrue(HasLine('PULL REQUESTS (0)'));
  Assert.IsTrue(HasLine(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevPullsFailed)));
  Assert.IsFalse(HasLine('Kein Pull Request zu ATL-123.'));
  // Auch neben verknüpften Änderungen bleibt der Abschnitt nicht still weg.
  mTracker.Changes := LinkedChanges;
  ShowTracker(mTracker);
  Assert.IsNotNull(FView.Parts.Changes);
  Assert.IsTrue(HasLine(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevPullsFailed)));
end;

procedure TAtlasIssueDevelopmentViewTests.PartlyFailedPullsShowBoth;
var
  mTracker: TAtlasTrackerDevelopment;
begin
  mTracker := YouTrackPulls([LinkedPull(12, 'https://github.com/a/b/pull/12')]);
  mTracker.PullsFailed := True;
  ShowTracker(mTracker);
  Assert.AreEqual(1, Integer(FView.Parts.Pulls.Items.Count));
  Assert.IsTrue(HasLine(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevPullsFailed)));
end;

procedure TAtlasIssueDevelopmentViewTests.NothingLinkedIsSaid;
begin
  ShowTracker(TAtlasTrackerDevelopment.Empty);
  Assert.IsTrue(HasLine('PULL REQUESTS (0)'));
  Assert.IsTrue(HasLine('Kein Pull Request zu ATL-123.'));
  Assert.IsFalse(HasLine(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevPullsFailed)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueDevelopmentViewTests);

end.
