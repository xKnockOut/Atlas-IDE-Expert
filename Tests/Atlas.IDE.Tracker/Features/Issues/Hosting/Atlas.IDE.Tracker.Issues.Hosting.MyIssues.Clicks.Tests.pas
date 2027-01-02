/// <summary>Tests zu Treffern, Klicks und Kontextmenü von „Meine Issues“ ohne Fenster (#4382).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Clicks.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Clicks;

type
  /// <summary>Zeile 0 ist frei, Zeile 1 steht im Prüfzustand; beide in einem Projekt mit Git.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssuesClicksTests = class
  private const
    /// <summary>Grund der Sperren.</summary>
    cReason = 'Kein Recht';
  private
    /// <summary>Stand der Liste.</summary>
    FView: TAtlasIssuesView;
    /// <summary>Regeln, nach denen Zeile 1 „Prüfen …“ bietet.</summary>
    FRules: IAtlasMyIssuesRules;
    /// <summary>Was ein Klick auf AKind in der Zeile ARow auslöst, mit ABrowse bei gehaltener Strg-Taste.</summary>
    function ClickOn(AKind: TAtlasIssuesHitKind; ARow: Integer; ABrowse: Boolean = False): TAtlasIssuesClick;
    /// <summary>Menü der Zeile ARow; die Zugangsdaten sind einzutragen, wenn ALogin.</summary>
    function MenuOf(ARow: Integer; ALogin: Boolean = False): TAtlasIssuesMenuState;
    /// <summary>Prüft, dass ein Klick auf AKind in ARow AExpected auslöst.</summary>
    procedure Check(AExpected: TAtlasIssuesClickKind; AKind: TAtlasIssuesHitKind; ARow: Integer; ABrowse: Boolean;
      const AMessage: string);
  public
    /// <summary>Liste mit zwei Issues.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Felder leeren.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Kennung und Zeile öffnen je nach issues.preview und Strg Vorschau oder Browser.</summary>
    [Test]
    procedure KeyAndRowFollowPreview;
    /// <summary>Treffer außerhalb der Liste und auf nichts lösen nichts aus.</summary>
    [Test]
    procedure NothingOutsideTheList;
    /// <summary>„zuordnen“, Filter und Tag brauchen keine Zeile.</summary>
    [Test]
    procedure LinksNeedNoRow;
    /// <summary>„Beginnen“ geht mit der eingestellten Art, nicht bei Sperre oder laufender Aktion.</summary>
    [Test]
    procedure StartNeedsRight;
    /// <summary>Im Prüfzustand prüft derselbe Knopf und achtet auf das Recht zum Prüfen.</summary>
    [Test]
    procedure ReviewNeedsRight;
    /// <summary>„Weiterarbeiten“ braucht Recht und Ruhe, „Gelesen“ und der Grund nicht.</summary>
    [Test]
    procedure ReopenedActions;
    /// <summary>Der Mauszeiger zeigt einen Klick nur, wo keine Sperre steht.</summary>
    [Test]
    procedure CursorFollowsLocks;
    /// <summary>Ohne Zeile bleiben die Einträge der Liste.</summary>
    [Test]
    procedure MenuWithoutRow;
    /// <summary>Einträge der Zeile: Vorschau, Pull Request, Branch und Prüfen.</summary>
    [Test]
    procedure MenuOfRow;
    /// <summary>Das aktuelle Issue bietet kein „Prüfen …“, dafür „Beenden“.</summary>
    [Test]
    procedure MenuOfActiveIssue;
    /// <summary>Ohne Tracker keine Abfrage, keine Stimmen, kein Zugang.</summary>
    [Test]
    procedure MenuWithoutTracker;
    /// <summary>Stimmen stehen im Menü nur, wenn sie gezeigt werden und nicht bei „Alle zusammen“.</summary>
    [Test]
    procedure MenuVotes;
    /// <summary>Kommt bei offenem Menü eine neue Liste, gelten die Sperren weiter dem Issue.</summary>
    [Test]
    procedure MenuLocksFollowIssue;
    /// <summary>Ein Treffer auf einem Chip findet genau dessen Tag.</summary>
    [Test]
    procedure TagHitFindsItsTag;
    /// <summary>Andere Treffer und inzwischen verschwundene Zeilen oder Tags liefern keinen.</summary>
    [Test]
    procedure VanishedTagIsNotFound;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Regeln, nach denen das Issue #2 im Prüfzustand steht.</summary>
  TReviewRules = class(TInterfacedObject, IAtlasMyIssuesRules)
  public
    /// <inheritdoc/>
    function Reviews(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): Boolean;
    /// <inheritdoc/>
    function Fields(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): TArray<string>;
    /// <inheritdoc/>
    function StartBranch(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): string;
  end;

{ TReviewRules }

function TReviewRules.Reviews(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): Boolean;
begin
  Result := AIssue.Key = '#2';
end;

function TReviewRules.Fields(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): TArray<string>;
begin
  Result := nil;
end;

function TReviewRules.StartBranch(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): string;
begin
  Result := AIssue.Key;
end;

/// <summary>Sperren mit den Gründen AStart, AResume und AReview.</summary>
function LocksOf(const AStart, AResume, AReview: string): TAtlasIssueRowLocks;
begin
  Result.Start := AStart;
  Result.Resume := AResume;
  Result.Review := AReview;
end;

{ TAtlasIssuesClicksTests }

procedure TAtlasIssuesClicksTests.Setup;
begin
  FRules := TReviewRules.Create;
  FView := Default(TAtlasIssuesView);
  SetLength(FView.Items, 2);
  FView.Items[0] := TAtlasTrackerIssue.Empty;
  FView.Items[0].Key := '#1';
  FView.Items[0].Title := 'Erstes';
  FView.Items[1] := TAtlasTrackerIssue.Empty;
  FView.Items[1].Key := '#2';
  FView.Items[1].Title := 'Zweites';
  FView.Items[1].PullRequest.Number := 7;
  FView.VcsKind := TAtlasVcsKind.Git;
  FView.Status := TAtlasIssuesStatus.Waiting;
  FView.Options.Start := TAtlasIssueStart.Remember;
end;

procedure TAtlasIssuesClicksTests.TearDown;
begin
  FRules := nil;
  FView := Default(TAtlasIssuesView);
end;

function TAtlasIssuesClicksTests.ClickOn(AKind: TAtlasIssuesHitKind; ARow: Integer;
  ABrowse: Boolean): TAtlasIssuesClick;
begin
  Result := TAtlasIssuesClick.Decide(FRules, FView, TAtlasIssuesHit.Create(AKind, ARow), ABrowse);
end;

function TAtlasIssuesClicksTests.MenuOf(ARow: Integer; ALogin: Boolean): TAtlasIssuesMenuState;
begin
  Result := TAtlasIssuesMenuState.Create(FView, TAtlasIssuesMenuTarget.Create(FView, ARow), ALogin);
end;

procedure TAtlasIssuesClicksTests.Check(AExpected: TAtlasIssuesClickKind; AKind: TAtlasIssuesHitKind;
  ARow: Integer; ABrowse: Boolean; const AMessage: string);
begin
  Assert.AreEqual(Ord(AExpected), Ord(ClickOn(AKind, ARow, ABrowse).Kind), AMessage);
end;

procedure TAtlasIssuesClicksTests.KeyAndRowFollowPreview;
begin
  Check(TAtlasIssuesClickKind.Browse, TAtlasIssuesHitKind.Key, 0, False, 'Kennung ohne Vorschau');
  Check(TAtlasIssuesClickKind.None, TAtlasIssuesHitKind.Row, 0, False, 'Zeile ohne Vorschau');
  Check(TAtlasIssuesClickKind.None, TAtlasIssuesHitKind.Row, 0, True, 'Zeile mit Strg ohne Vorschau');
  FView.Options.Preview := True;
  Check(TAtlasIssuesClickKind.Preview, TAtlasIssuesHitKind.Key, 0, False, 'Kennung');
  Check(TAtlasIssuesClickKind.Preview, TAtlasIssuesHitKind.Row, 0, False, 'Zeile');
  Check(TAtlasIssuesClickKind.Browse, TAtlasIssuesHitKind.Key, 0, True, 'Kennung mit Strg');
  Check(TAtlasIssuesClickKind.Browse, TAtlasIssuesHitKind.Row, 0, True, 'Zeile mit Strg');
  Check(TAtlasIssuesClickKind.BrowsePullRequest, TAtlasIssuesHitKind.PullRequest, 1, False, 'Pull Request');
end;

procedure TAtlasIssuesClicksTests.NothingOutsideTheList;
begin
  FView.Options.Preview := True;
  Check(TAtlasIssuesClickKind.None, TAtlasIssuesHitKind.None, 0, False, 'nichts getroffen');
  Check(TAtlasIssuesClickKind.None, TAtlasIssuesHitKind.Key, -1, False, 'vor der ersten Zeile');
  Check(TAtlasIssuesClickKind.None, TAtlasIssuesHitKind.Start, 2, False, 'hinter der letzten Zeile');
end;

procedure TAtlasIssuesClicksTests.LinksNeedNoRow;
begin
  Check(TAtlasIssuesClickKind.AssignProject, TAtlasIssuesHitKind.Assign, -1, False, 'zuordnen');
  Check(TAtlasIssuesClickKind.ClearFilter, TAtlasIssuesHitKind.Filter, -1, False, 'alle zeigen');
  Check(TAtlasIssuesClickKind.FilterTag, TAtlasIssuesHitKind.Tag, 0, False, 'Tag');
end;

procedure TAtlasIssuesClicksTests.StartNeedsRight;
begin
  Check(TAtlasIssuesClickKind.Start, TAtlasIssuesHitKind.Start, 0, False, 'frei');
  Assert.AreEqual(Ord(TAtlasIssueStart.Remember), Ord(ClickOn(TAtlasIssuesHitKind.Start, 0).Mode));
  FView.Starting := True;
  Check(TAtlasIssuesClickKind.None, TAtlasIssuesHitKind.Start, 0, False, 'läuft schon');
  FView.Starting := False;
  FView.Locks := TArray<TAtlasIssueRowLocks>.Create(LocksOf(cReason, '', ''), LocksOf('', '', ''));
  Check(TAtlasIssuesClickKind.None, TAtlasIssuesHitKind.Start, 0, False, 'gesperrt');
  FView.Locks[0] := LocksOf('', cReason, cReason);
  Check(TAtlasIssuesClickKind.Start, TAtlasIssuesHitKind.Start, 0, False, 'andere Sperren zählen nicht');
  FRules := nil;
  Check(TAtlasIssuesClickKind.Start, TAtlasIssuesHitKind.Start, 1, False, 'ohne Regeln kein Prüfen');
end;

procedure TAtlasIssuesClicksTests.ReviewNeedsRight;
var
  mClick: TAtlasIssuesClick;
begin
  mClick := ClickOn(TAtlasIssuesHitKind.Start, 1);
  Assert.AreEqual(Ord(TAtlasIssuesClickKind.IssueAction), Ord(mClick.Kind));
  Assert.AreEqual(Ord(TAtlasIssueAction.Review), Ord(mClick.Action));
  FView.Locks := TArray<TAtlasIssueRowLocks>.Create(LocksOf('', '', ''), LocksOf(cReason, '', ''));
  Check(TAtlasIssuesClickKind.IssueAction, TAtlasIssuesHitKind.Start, 1, False, 'Recht zum Beginnen zählt nicht');
  FView.Locks[1] := LocksOf('', '', cReason);
  Check(TAtlasIssuesClickKind.None, TAtlasIssuesHitKind.Start, 1, False, 'gesperrt');
  FView.Locks := nil;
  FView.Starting := True;
  Check(TAtlasIssuesClickKind.None, TAtlasIssuesHitKind.Start, 1, False, 'läuft schon');
end;

procedure TAtlasIssuesClicksTests.ReopenedActions;
begin
  Assert.AreEqual(Ord(TAtlasIssueAction.Continue), Ord(ClickOn(TAtlasIssuesHitKind.Continue, 0).Action));
  Check(TAtlasIssuesClickKind.IssueAction, TAtlasIssuesHitKind.Continue, 0, False, 'frei');
  FView.Locks := TArray<TAtlasIssueRowLocks>.Create(LocksOf('', cReason, ''));
  Check(TAtlasIssuesClickKind.None, TAtlasIssuesHitKind.Continue, 0, False, 'gesperrt');
  FView.Locks := nil;
  FView.Starting := True;
  Check(TAtlasIssuesClickKind.None, TAtlasIssuesHitKind.Continue, 0, False, 'läuft schon');
  Check(TAtlasIssuesClickKind.IssueAction, TAtlasIssuesHitKind.Dismiss, 0, False, 'Gelesen geht immer');
  Assert.AreEqual(Ord(TAtlasIssueAction.Dismiss), Ord(ClickOn(TAtlasIssuesHitKind.Dismiss, 0).Action));
  Check(TAtlasIssuesClickKind.IssueAction, TAtlasIssuesHitKind.Reason, 0, False, 'Grund geht immer');
  Assert.AreEqual(Ord(TAtlasIssueAction.Reason), Ord(ClickOn(TAtlasIssuesHitKind.Reason, 0).Action));
end;

procedure TAtlasIssuesClicksTests.CursorFollowsLocks;

  function Reacts(AKind: TAtlasIssuesHitKind; ARow: Integer): Boolean;
  begin
    Result := TAtlasIssuesClick.Reacts(FRules, FView, TAtlasIssuesHit.Create(AKind, ARow));
  end;

begin
  Assert.IsFalse(Reacts(TAtlasIssuesHitKind.None, -1));
  Assert.IsFalse(Reacts(TAtlasIssuesHitKind.Row, 0), 'ohne Vorschau');
  FView.Options.Preview := True;
  Assert.IsTrue(Reacts(TAtlasIssuesHitKind.Row, 0));
  Assert.IsTrue(Reacts(TAtlasIssuesHitKind.Key, 0));
  Assert.IsTrue(Reacts(TAtlasIssuesHitKind.Start, 0));
  FView.Locks := TArray<TAtlasIssueRowLocks>.Create(LocksOf(cReason, cReason, ''), LocksOf(cReason, '', ''));
  Assert.IsFalse(Reacts(TAtlasIssuesHitKind.Start, 0));
  Assert.IsFalse(Reacts(TAtlasIssuesHitKind.Continue, 0));
  Assert.IsTrue(Reacts(TAtlasIssuesHitKind.Start, 1), 'Prüfen ist frei');
end;

procedure TAtlasIssuesClicksTests.MenuWithoutRow;
var
  mMenu: TAtlasIssuesMenuState;
begin
  FView.Options.Preview := True;
  mMenu := MenuOf(-1);
  Assert.IsFalse(mMenu.Preview or mMenu.Browse or mMenu.BrowsePullRequest or mMenu.StartBranch or
    mMenu.StartRemember or mMenu.Review or mMenu.EndActive);
  Assert.IsTrue(mMenu.Query);
end;

procedure TAtlasIssuesClicksTests.MenuOfRow;
var
  mMenu: TAtlasIssuesMenuState;
begin
  mMenu := MenuOf(0);
  Assert.IsFalse(mMenu.Preview, 'issues.preview aus');
  Assert.IsTrue(mMenu.Browse and mMenu.StartBranch and mMenu.StartRemember and mMenu.Review);
  Assert.IsFalse(mMenu.BrowsePullRequest, 'ohne Pull Request');
  FView.Options.Preview := True;
  mMenu := MenuOf(1);
  Assert.IsTrue(mMenu.Preview);
  Assert.IsTrue(mMenu.BrowsePullRequest);
  FView.VcsKind := TAtlasVcsKind.None;
  mMenu := MenuOf(1);
  Assert.IsFalse(mMenu.StartBranch or mMenu.Review, 'ohne Git und SVN');
  Assert.IsTrue(mMenu.StartRemember, 'merken geht immer');
end;

procedure TAtlasIssuesClicksTests.MenuOfActiveIssue;
begin
  FView.Active.Key := '#1';
  Assert.IsFalse(MenuOf(0).Review);
  Assert.IsTrue(MenuOf(1).Review);
  Assert.IsTrue(MenuOf(-1).EndActive);
end;

procedure TAtlasIssuesClicksTests.MenuWithoutTracker;
var
  mMenu: TAtlasIssuesMenuState;
begin
  FView.OffersVotes := True;
  mMenu := MenuOf(-1, True);
  Assert.IsTrue(mMenu.Query and mMenu.Votes and mMenu.Credentials);
  Assert.IsFalse(MenuOf(-1).Credentials, 'Zugang schon bekannt');
  FView.Status := TAtlasIssuesStatus.NotConfigured;
  mMenu := MenuOf(-1, True);
  Assert.IsFalse(mMenu.Query or mMenu.Votes or mMenu.Credentials);
end;

procedure TAtlasIssuesClicksTests.MenuVotes;
begin
  Assert.IsFalse(MenuOf(-1).Votes, 'Stimmen werden nicht gezeigt');
  FView.OffersVotes := True;
  Assert.IsTrue(MenuOf(-1).Votes);
  FView.Together.Active := True;
  Assert.IsFalse(MenuOf(-1).Votes, 'eigene Zeile „Sortierung“');
end;

procedure TAtlasIssuesClicksTests.MenuLocksFollowIssue;
var
  mTarget: TAtlasIssuesMenuTarget;
  mFirst: TAtlasTrackerIssue;
begin
  mTarget := TAtlasIssuesMenuTarget.Create(FView, 0);
  FView.Locks := TArray<TAtlasIssueRowLocks>.Create(LocksOf('', '', ''), LocksOf(cReason, '', cReason));
  mFirst := FView.Items[0];
  FView.Items[0] := FView.Items[1];
  FView.Items[1] := mFirst;
  Assert.AreEqual(cReason, TAtlasIssuesMenuState.Create(FView, mTarget, False).Locks.Start);
  Assert.AreEqual(cReason, TAtlasIssuesMenuState.Create(FView, mTarget, False).Locks.Review);
  Assert.AreEqual('', MenuOf(0).Locks.Start, 'neues Menü, andere Zeile');
end;

procedure TAtlasIssuesClicksTests.TagHitFindsItsTag;
var
  mTag: TAtlasIssueTag;
begin
  SetLength(FView.Items[1].Tags, 2);
  FView.Items[1].Tags[0].Name := 'ui';
  FView.Items[1].Tags[1].Name := 'server';
  Assert.IsTrue(TAtlasIssuesHit.OfTag(1, 1).TagIn(FView, mTag));
  Assert.AreEqual('server', mTag.Name);
  Assert.IsTrue(TAtlasIssuesHit.OfTag(1, 0).TagIn(FView, mTag));
  Assert.AreEqual('ui', mTag.Name);
  Assert.AreEqual(Ord(TAtlasIssuesClickKind.FilterTag),
    Ord(TAtlasIssuesClick.Decide(FRules, FView, TAtlasIssuesHit.OfTag(1, 0), False).Kind));
end;

procedure TAtlasIssuesClicksTests.VanishedTagIsNotFound;
var
  mTag: TAtlasIssueTag;
begin
  SetLength(FView.Items[1].Tags, 1);
  FView.Items[1].Tags[0].Name := 'ui';
  mTag.Name := 'alt';
  Assert.IsFalse(TAtlasIssuesHit.OfTag(1, 1).TagIn(FView, mTag), 'Tag entfernt');
  Assert.AreEqual('', mTag.Name);
  Assert.IsFalse(TAtlasIssuesHit.OfTag(0, 0).TagIn(FView, mTag), 'Zeile ohne Tags');
  Assert.IsFalse(TAtlasIssuesHit.OfTag(2, 0).TagIn(FView, mTag), 'Liste ist kürzer');
  Assert.IsFalse(TAtlasIssuesHit.OfTag(-1, 0).TagIn(FView, mTag));
  Assert.IsFalse(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Tag, 1).TagIn(FView, mTag), 'ohne Tag');
  Assert.IsFalse(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Key, 1).TagIn(FView, mTag), 'Kennung');
end;

end.
