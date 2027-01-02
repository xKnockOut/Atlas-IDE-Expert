/// <summary>Tests der Sperren mangels Recht im Fenster „Atlas-Issue“
/// (Atlas.IDE.Tracker.Issues.Internals.IssueLocks).</summary>
/// <remarks>Fenster und Rechte sind Ersatz im Speicher; Kontext, Checkliste und Anbieter sind echt. Ohne Transport
/// lehnt jedes Schreiben der Checkliste sofort ab, wie ein Tracker ohne Schreibrecht.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueLocks.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IssueLocks,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext,
  Atlas.IDE.Tracker.Issues.Internals.IssueChecklists,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  /// <summary>Tests von TAtlasIdeIssueLocks.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssueLocksTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FSettings: TAtlasSettingsSource;
    /// <summary>Fehlende Rechte.</summary>
    FRights: TAskedRights;
    /// <summary>Hält FRights.</summary>
    FRightsRef: IAtlasTrackerRights;
    /// <summary>Gezeigtes und gewähltes Issue.</summary>
    FContext: TAtlasIdeIssueContext;
    /// <summary>Checkliste mit gemerkten Ablehnungen.</summary>
    FChecklists: TAtlasIdeIssueChecklists;
    /// <summary>Prüfling.</summary>
    FLocks: TAtlasIdeIssueLocks;
    /// <summary>Inhalt des Fensters.</summary>
    FView: IAtlasIssueView;
    /// <summary>Zeigt AKey bei ATarget wie beim Laden: Checkliste, Sperren, Inhalt.</summary>
    procedure ShowIssue(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>Wie ShowIssue; der Tracker nennt das geöffnete Issue AKey inzwischen AShownKey.</summary>
    procedure ShowMoved(const ATarget: TAtlasTrackerTarget; const AKey, AShownKey: string);
    /// <summary>Kästchen anklicken; True, wenn der Klick bis zum Tracker kam (und dort abgelehnt wurde).</summary>
    function ToggleReachesTracker: Boolean;
    /// <summary>Setzt die fehlenden Rechte und zieht die Sperren nach, wie nach dem Lesen.</summary>
    procedure ReadRights(AMissing: TAtlasTrackerRightSet);
  public
    /// <summary>Offenes Fenster, alle Rechte vorhanden, „Beginnen“ gesperrt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Nimmt Fenster und Einstellungen zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Jede Aktion fragt nach ihrem Recht am gezeigten Issue, mit dem, der es angelegt hat.</summary>
    [Test]
    procedure EachActionAsksForItsRight;
    /// <summary>Eine Unteraufgabe braucht verknüpfen und anlegen, „Verknüpfen“ nur das eine.</summary>
    [Test]
    procedure SubtaskNeedsTheRightToCreate;
    /// <summary>Ein Feld der Feldleiste braucht „Issue bearbeiten“, ein privates sein eigenes Recht.</summary>
    [Test]
    procedure FieldAsksForItsRight;
    /// <summary>GitHub: Labels, Zuständige und Meilenstein brauchen Triage auch am eigenen Issue, das man sonst
    /// bearbeiten darf.</summary>
    [Test]
    procedure GitHubFieldNeedsTriageOnOwnIssues;
    /// <summary>Wer das Issue angelegt hat, ist nur vom gezeigten bekannt; am anderen fragt das Feld ohne ihn.
    /// </summary>
    [Test]
    procedure FieldOfAnotherIssueHasNoAuthor;
    /// <summary>Reagieren auf Kommentare braucht das Recht zu kommentieren; wer das Issue angelegt hat, zählt wie beim
    /// Feld.</summary>
    [Test]
    procedure ReactingNeedsTheRightToComment;
    /// <summary>Ohne Dienst und nach dem Abmelden sperrt kein Recht ein Feld.</summary>
    [Test]
    procedure FieldWithoutRightsIsFree;
    /// <summary>Gelesene Rechte sperren und geben frei, solange das Issue gezeigt wird.</summary>
    [Test]
    procedure UpdateFollowsTheRights;
    /// <summary>Ohne gezeigtes Issue, ohne Dienst und nach dem Abmelden bleibt alles frei.</summary>
    [Test]
    procedure NothingToAskMeansFree;
    /// <summary>Während ein anderes Issue lädt, folgen Kommentar und Anhang schon ihm, der Rest dem gezeigten.
    /// </summary>
    [Test]
    procedure CommentAndAttachFollowTheSelectedIssue;
    /// <summary>Checkliste abgelehnt, dann fehlt das Recht: Es ersetzt die Ablehnung, mit dem Recht ist die Liste
    /// wieder schreibbar.</summary>
    [Test]
    procedure MissingRightReplacesTheDenial;
    /// <summary>Mit vorhandenem Recht bleibt eine Ablehnung (Workflow-Regel) gemerkt, ebenso die anderer Tracker.
    /// </summary>
    [Test]
    procedure DenialStaysWithoutALock;
    /// <summary>Ein Tracker, viele Projekte: Fehlt das Recht in einem, bleibt die Ablehnung im anderen gemerkt; im
    /// selben Projekt ersetzt es auch die eines anderen Issues.</summary>
    [Test]
    procedure MissingRightCountsForItsProjectOnly;
    /// <summary>Verschobenes Issue (alte Kennung geöffnet, neue gezeigt): Das Recht ersetzt auch seine Ablehnung.
    /// </summary>
    [Test]
    procedure MissingRightReplacesTheDenialOfAMovedIssue;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.IssueView.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

{ TAtlasIdeIssueLocksTests }

procedure TAtlasIdeIssueLocksTests.Setup;
var
  mHooks: TAtlasIssueLockHooks;
begin
  FSettings := TAtlasSettings.Source;
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  FRights := TAskedRights.Create([]);
  FRightsRef := FRights;
  FView := TFakeIssueView.Create;
  UseIssueView(FView);
  FContext := TAtlasIdeIssueContext.Create(nil,
    function(const AProvider: string): IAtlasTrackerProvider
    begin
      Result := TAtlasGitHubTracker.Create;
    end, nil, '', TTrackerTestEnvironment.Current);
  FContext.Start;
  FChecklists := TAtlasIdeIssueChecklists.Create(FContext, nil);
  mHooks := Default(TAtlasIssueLockHooks);
  mHooks.Rights := FRightsRef;
  mHooks.StartLock :=
    function(ATarget: TAtlasTrackerTarget; AIssue: TAtlasTrackerIssue): string
    begin
      Result := 'Start ' + AIssue.Key + ' ' + ATarget.Project;
    end;
  mHooks.ReviewLock :=
    function(ATarget: TAtlasTrackerTarget; AIssue: TAtlasTrackerIssue): string
    begin
      Result := 'Review ' + AIssue.Key + ' ' + ATarget.Project;
    end;
  FLocks := TAtlasIdeIssueLocks.Create(FContext, FChecklists, mHooks);
end;

procedure TAtlasIdeIssueLocksTests.TearDown;
begin
  FreeAndNil(FLocks);
  FreeAndNil(FChecklists);
  FreeAndNil(FContext);
  FView := nil;
  FRights := nil;
  FRightsRef := nil;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  TAtlasSettings.Use(FSettings);
  FSettings := Default(TAtlasSettingsSource);
end;

procedure TAtlasIdeIssueLocksTests.ShowIssue(const ATarget: TAtlasTrackerTarget; const AKey: string);
begin
  ShowMoved(ATarget, AKey, AKey);
end;

procedure TAtlasIdeIssueLocksTests.ShowMoved(const ATarget: TAtlasTrackerTarget; const AKey, AShownKey: string);
var
  mDetails: TAtlasTrackerDetails;
  mEntry: TAtlasIssueHistoryEntry;
begin
  mEntry := TAtlasIssueHistoryEntry.Create(ATarget, AKey);
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.Key := AShownKey;
  mDetails.Author := 'anna';
  mDetails.Description := '- [ ] a';
  FContext.Select(mEntry);
  FChecklists.Prepare(FView, mEntry);
  FContext.Shown := mEntry;
  FLocks.Apply(FView, mDetails);
  FView.ShowDetails(mDetails, 0, '', False);
end;

function TAtlasIdeIssueLocksTests.ToggleReachesTracker: Boolean;
begin
  FView.SetFlag(TAtlasIssueFlag.ChecklistReadOnly, False);
  FChecklists.Toggle(0);
  Result := TAtlasIssueFlag.ChecklistReadOnly in FView.Flags;
end;

procedure TAtlasIdeIssueLocksTests.ReadRights(AMissing: TAtlasTrackerRightSet);
begin
  FRights.Denied := AMissing;
  FLocks.Update;
end;

procedure TAtlasIdeIssueLocksTests.EachActionAsksForItsRight;
var
  mLocks: TAtlasIssueLocks;
begin
  FRights.Denied := [Low(TAtlasTrackerRight)..High(TAtlasTrackerRight)];
  ShowIssue(YouTrackTarget, 'ATL-12');
  mLocks := FView.State.Locks;
  Assert.AreEqual('Start ATL-12 ATL', mLocks.Start);
  Assert.AreEqual('Review ATL-12 ATL', mLocks.Review);
  Assert.AreEqual('UpdateIssue ATL-12 anna', mLocks.Edit);
  Assert.AreEqual('Comment ATL-12 anna', mLocks.Comment);
  Assert.AreEqual('Attach ATL-12 anna', mLocks.Attach);
  Assert.AreEqual('LinkIssue ATL-12 anna', mLocks.Links);
  Assert.AreEqual('LinkIssue ATL-12 anna', mLocks.Subtask);
end;

procedure TAtlasIdeIssueLocksTests.SubtaskNeedsTheRightToCreate;
begin
  FRights.Denied := [TAtlasTrackerRight.CreateIssue];
  ShowIssue(YouTrackTarget, 'ATL-12');
  Assert.AreEqual('', FView.State.Locks.Links);
  Assert.AreEqual('CreateIssue ATL-12 anna', FView.State.Locks.Subtask);
end;

/// <summary>Feld der Feldleiste; APrivate: nur für einen Teil der Benutzer sichtbar.</summary>
function FieldOf(APrivate: Boolean): TAtlasIssueField;
begin
  Result := Default(TAtlasIssueField);
  Result.Id := 'prio';
  Result.Restricted := APrivate;
end;

procedure TAtlasIdeIssueLocksTests.FieldAsksForItsRight;
begin
  ShowIssue(YouTrackTarget, 'ATL-12');
  Assert.AreEqual('', FLocks.FieldLock(YouTrackTarget, 'ATL-12', FieldOf(False)), 'alles erlaubt');
  FRights.Denied := [TAtlasTrackerRight.UpdateIssue];
  Assert.AreEqual('UpdateIssue ATL-12 anna', FLocks.FieldLock(YouTrackTarget, 'ATL-12', FieldOf(False)));
  Assert.AreEqual('', FLocks.FieldLock(YouTrackTarget, 'ATL-12', FieldOf(True)));
  FRights.Denied := [TAtlasTrackerRight.UpdatePrivate];
  Assert.AreEqual('', FLocks.FieldLock(YouTrackTarget, 'ATL-12', FieldOf(False)));
  Assert.AreEqual('UpdatePrivate ATL-12 anna', FLocks.FieldLock(YouTrackTarget, 'ATL-12', FieldOf(True)));
end;

procedure TAtlasIdeIssueLocksTests.GitHubFieldNeedsTriageOnOwnIssues;
begin
  ShowIssue(GitHubTarget, '#12');
  Assert.AreEqual('', FLocks.FieldLock(GitHubTarget, '#12', FieldOf(False)), 'alles erlaubt');
  // Wie an einem eigenen Issue ohne Triage: bearbeiten ja, verknüpfen nein.
  FRights.Denied := [TAtlasTrackerRight.LinkIssue];
  Assert.AreEqual('LinkIssue #12 anna', FLocks.FieldLock(GitHubTarget, '#12', FieldOf(False)));
end;

procedure TAtlasIdeIssueLocksTests.FieldOfAnotherIssueHasNoAuthor;
begin
  FRights.Denied := [TAtlasTrackerRight.UpdateIssue, TAtlasTrackerRight.LinkIssue];
  Assert.AreEqual('UpdateIssue ATL-12', FLocks.FieldLock(YouTrackTarget, 'ATL-12', FieldOf(False)),
    'noch kein Issue im Fenster');
  ShowIssue(YouTrackTarget, 'ATL-12');
  Assert.AreEqual('UpdateIssue KASSE-3', FLocks.FieldLock(YouTrackTarget, 'KASSE-3', FieldOf(False)));
  Assert.AreEqual('LinkIssue ATL-12', FLocks.FieldLock(GitHubTarget, 'ATL-12', FieldOf(False)),
    'gleiche Kennung in einem anderen Tracker');
end;

procedure TAtlasIdeIssueLocksTests.ReactingNeedsTheRightToComment;
begin
  FRights.Denied := [TAtlasTrackerRight.UpdateIssue, TAtlasTrackerRight.LinkIssue];
  ShowIssue(YouTrackTarget, 'ATL-12');
  Assert.AreEqual('', FLocks.CommentLock(YouTrackTarget, 'ATL-12'), 'Kommentieren erlaubt');
  FRights.Denied := [TAtlasTrackerRight.Comment];
  Assert.AreEqual('Comment ATL-12 anna', FLocks.CommentLock(YouTrackTarget, 'ATL-12'));
  Assert.AreEqual('Comment KASSE-3', FLocks.CommentLock(YouTrackTarget, 'KASSE-3'), 'nicht gezeigt');
  FLocks.Stop;
  Assert.AreEqual('', FLocks.CommentLock(YouTrackTarget, 'ATL-12'), 'abgemeldet');
end;

procedure TAtlasIdeIssueLocksTests.FieldWithoutRightsIsFree;
var
  mFree: TAtlasIdeIssueLocks;
begin
  FRights.Denied := [TAtlasTrackerRight.UpdateIssue];
  ShowIssue(YouTrackTarget, 'ATL-12');
  mFree := TAtlasIdeIssueLocks.Create(FContext, FChecklists, Default(TAtlasIssueLockHooks));
  try
    Assert.AreEqual('', mFree.FieldLock(YouTrackTarget, 'ATL-12', FieldOf(False)), 'ohne Dienst');
  finally
    mFree.Free;
  end;
  Assert.AreNotEqual('', FLocks.FieldLock(YouTrackTarget, 'ATL-12', FieldOf(False)));
  FLocks.Stop;
  Assert.AreEqual('', FLocks.FieldLock(YouTrackTarget, 'ATL-12', FieldOf(False)), 'abgemeldet');
end;

procedure TAtlasIdeIssueLocksTests.UpdateFollowsTheRights;
begin
  ShowIssue(YouTrackTarget, 'ATL-12');
  Assert.AreEqual('', FView.State.Locks.Comment, 'noch nicht gelesen');
  ReadRights([TAtlasTrackerRight.Comment]);
  Assert.AreEqual('Comment ATL-12 anna', FView.State.Locks.Comment);
  Assert.AreEqual('', FView.State.Locks.Attach);
  ReadRights([]);
  Assert.AreEqual('', FView.State.Locks.Comment, 'wieder frei');
end;

procedure TAtlasIdeIssueLocksTests.NothingToAskMeansFree;
var
  mFree: TAtlasIdeIssueLocks;
begin
  ReadRights([TAtlasTrackerRight.Comment]);
  Assert.AreEqual('', FView.State.Locks.Comment, 'kein Issue im Fenster');
  ShowIssue(YouTrackTarget, 'ATL-12');
  Assert.AreNotEqual('', FView.State.Locks.Comment);
  mFree := TAtlasIdeIssueLocks.Create(FContext, FChecklists, Default(TAtlasIssueLockHooks));
  try
    mFree.Update;
  finally
    mFree.Free;
  end;
  Assert.AreEqual('', FView.State.Locks.Comment, 'ohne Dienst');
  Assert.AreEqual('', FView.State.Locks.Start);
  Assert.AreEqual('', FView.State.Locks.Review);
  FLocks.Update;
  Assert.AreNotEqual('', FView.State.Locks.Comment);
  FLocks.Stop;
  FLocks.Update;
  Assert.AreEqual('', FView.State.Locks.Comment, 'abgemeldet');
end;

procedure TAtlasIdeIssueLocksTests.CommentAndAttachFollowTheSelectedIssue;
begin
  ShowIssue(YouTrackTarget, 'ATL-12');
  FContext.Select(TAtlasIssueHistoryEntry.Create(YouTrackTarget, 'KASSE-3'));
  ReadRights([TAtlasTrackerRight.Comment, TAtlasTrackerRight.Attach, TAtlasTrackerRight.UpdateIssue]);
  Assert.AreEqual('Comment KASSE-3', FView.State.Locks.Comment, 'wer es angelegt hat, ist noch unbekannt');
  Assert.AreEqual('Attach KASSE-3', FView.State.Locks.Attach);
  Assert.AreEqual('UpdateIssue ATL-12 anna', FView.State.Locks.Edit);
  Assert.AreEqual('Start ATL-12 ATL', FView.State.Locks.Start);
  Assert.AreEqual('Review ATL-12 ATL', FView.State.Locks.Review);
end;

procedure TAtlasIdeIssueLocksTests.MissingRightReplacesTheDenial;
begin
  ShowIssue(GitHubTarget, '#12');
  Assert.IsTrue(ToggleReachesTracker, 'mit Recht wird geschrieben');
  ReadRights([TAtlasTrackerRight.UpdateIssue]);
  Assert.IsFalse(TAtlasIssueFlag.ChecklistReadOnly in FView.Flags, 'nur ein Grund: das Recht');
  Assert.IsFalse(ToggleReachesTracker, 'gesperrt');
  ReadRights([]);
  Assert.IsFalse(TAtlasIssueFlag.ChecklistReadOnly in FView.Flags, 'wieder schreibbar');
  ShowIssue(GitHubTarget, '#12');
  Assert.IsFalse(TAtlasIssueFlag.ChecklistReadOnly in FView.Flags, 'auch neu gezeigt');
  Assert.IsTrue(ToggleReachesTracker);
end;

procedure TAtlasIdeIssueLocksTests.DenialStaysWithoutALock;
var
  mOther: TAtlasTrackerTarget;
begin
  ShowIssue(GitHubTarget, '#12');
  Assert.IsTrue(ToggleReachesTracker);
  ReadRights([TAtlasTrackerRight.Comment]);
  Assert.IsTrue(TAtlasIssueFlag.ChecklistReadOnly in FView.Flags, 'das Recht ist da, der Tracker lehnt trotzdem ab');
  // Fehlt das Recht in einem anderen Projekt, sagt das nichts über diese Ablehnung.
  mOther := GitHubTarget;
  mOther.Project := 'beispiel/anderes';
  FRights.Denied := [TAtlasTrackerRight.UpdateIssue];
  ShowIssue(mOther, '#12');
  FRights.Denied := [];
  ShowIssue(GitHubTarget, '#12');
  Assert.IsTrue(TAtlasIssueFlag.ChecklistReadOnly in FView.Flags, 'Ablehnung eines anderen Trackers');
end;

procedure TAtlasIdeIssueLocksTests.MissingRightCountsForItsProjectOnly;
begin
  ShowIssue(YouTrackTarget, 'ATL-12');
  Assert.IsTrue(ToggleReachesTracker);
  FRights.Denied := [TAtlasTrackerRight.UpdateIssue];
  ShowIssue(YouTrackTarget, 'KASSE-3');
  FRights.Denied := [];
  ShowIssue(YouTrackTarget, 'ATL-12');
  Assert.IsTrue(TAtlasIssueFlag.ChecklistReadOnly in FView.Flags, 'KASSE sagt nichts über ATL');
  FRights.Denied := [TAtlasTrackerRight.UpdateIssue];
  ShowIssue(YouTrackTarget, 'ATL-13');
  FRights.Denied := [];
  ShowIssue(YouTrackTarget, 'ATL-12');
  Assert.IsFalse(TAtlasIssueFlag.ChecklistReadOnly in FView.Flags, 'dasselbe Projekt');
end;

procedure TAtlasIdeIssueLocksTests.MissingRightReplacesTheDenialOfAMovedIssue;
begin
  ShowMoved(YouTrackTarget, 'ATL-12', 'KASSE-3');
  Assert.IsTrue(ToggleReachesTracker);
  ReadRights([TAtlasTrackerRight.UpdateIssue]);
  Assert.AreEqual('UpdateIssue KASSE-3 anna', FView.State.Locks.Edit);
  ReadRights([]);
  Assert.IsFalse(TAtlasIssueFlag.ChecklistReadOnly in FView.Flags, 'wieder schreibbar');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssueLocksTests);

end.
