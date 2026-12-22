unit Atlas.IDE.Tracker.Issues.Views.Tests;

// Tests der Fenster-Auswahl des Trackers (#3140): Ohne angemeldete Fenster liefert TAtlasTrackerViews stille
// Fassungen, die nichts anzeigen und überall „Nein“ bzw. Abbruch antworten; mit Use kommt, was die Shell setzt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerViewsTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutWindowsNothingIsOpen;
    [Test]
    procedure SilentPromptsAnswerNo;
    [Test]
    procedure SilentHostIsInert;
    [Test]
    procedure SilentTimeAndWorkflowCancel;
    [Test]
    procedure SilentLinksCancel;
    [Test]
    procedure SilentAttachAndReviewDoNothing;
    /// <summary>Ohne Fenster keine Prüfung beim Beenden (#2053): Es geht weiter wie bisher.</summary>
    [Test]
    procedure SilentFinishHasNoDialog;
    [Test]
    procedure SilentNewIssueIsNotConfigured;
    [Test]
    procedure SilentNewIssueEditorWritesNothing;
    [Test]
    procedure SilentIssueWindowHasNoContent;
    [Test]
    procedure SilentNoticeIsNotMinimized;
    [Test]
    procedure UsedNoticeIsReturnedUntilCleared;
    [Test]
    procedure RegisteredIsEmptyWithoutRegistry;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck,
  Atlas.IDE.Tracker.Issues.Contract.Host,
  Atlas.IDE.Tracker.Issues.Contract.Links,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Contract.Notice,
  Atlas.IDE.Tracker.Issues.Contract.Prompts,
  Atlas.IDE.Tracker.Issues.Contract.Review,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Views;

type
  /// <summary>Zählt, was an die Einblendung geht.</summary>
  TCountingNotice = class(TInterfacedObject, IAtlasNoticeView)
  public
    Shown: Integer;
    procedure ShowNotice(const ATitle, AText, AAction: string; const AOnAction: TProc);
    procedure CloseNotice;
    function Minimized: Boolean;
  end;

{ TCountingNotice }

procedure TCountingNotice.ShowNotice(const ATitle, AText, AAction: string; const AOnAction: TProc);
begin
  Inc(Shown);
end;

procedure TCountingNotice.CloseNotice;
begin
  Shown := 0;
end;

function TCountingNotice.Minimized: Boolean;
begin
  Result := True;
end;

{ TAtlasTrackerViewsTests }

procedure TAtlasTrackerViewsTests.TearDown;
begin
  TAtlasTrackerViews.Use(Default(TAtlasTrackerWindows));
end;

procedure TAtlasTrackerViewsTests.WithoutWindowsNothingIsOpen;
begin
  Assert.IsNull(TAtlasTrackerViews.Board);
  Assert.IsNull(TAtlasTrackerViews.BoardView);
  Assert.IsNull(TAtlasTrackerViews.Flow);
  Assert.IsNull(TAtlasTrackerViews.FlowView);
  Assert.IsNull(TAtlasTrackerViews.IssueView);
  Assert.IsFalse(Assigned(TAtlasTrackerViews.Services.Registry));
end;

procedure TAtlasTrackerViewsTests.SilentPromptsAnswerNo;
var
  mPrompts: IAtlasTrackerPrompts;
  mValue, mUser, mToken: string;
begin
  mPrompts := TAtlasTrackerViews.Prompts;
  Assert.IsNotNull(mPrompts);
  mValue := 'alt';
  mUser := 'u';
  mToken := 't';
  Assert.IsFalse(mPrompts.Confirm('Sicher?'));
  mPrompts.Inform('Hinweis');
  mPrompts.Warn('Warnung');
  Assert.IsFalse(mPrompts.AskText('Titel', 'Frage', mValue));
  Assert.AreEqual('alt', mValue, 'ohne Dialog bleibt der Wert');
  Assert.IsFalse(mPrompts.AskCiLogin('ci', True, mUser, mToken));
  Assert.IsFalse(mPrompts.AskToken('Titel', 'Token', mToken));
  Assert.IsFalse(mPrompts.CopyText('Text'));
end;

procedure TAtlasTrackerViewsTests.SilentHostIsInert;
var
  mHost: IAtlasTrackerHost;
begin
  mHost := TAtlasTrackerViews.Host;
  Assert.IsNotNull(mHost);
  Assert.IsNull(mHost.StartTicker(1000, procedure begin end), 'kein Takt');
  Assert.IsFalse(mHost.AppActive);
  Assert.IsFalse(mHost.DebuggerRunning);
  mHost.PopupMenu(nil, Point(1, 2));
  Assert.IsFalse(mHost.EditCommitMessage(function(AText: string): string begin Result := AText; end));
end;

procedure TAtlasTrackerViewsTests.SilentTimeAndWorkflowCancel;
var
  mItem: TAtlasTrackerWorkItem;
  mIndex, mEntry: Integer;
  mComment: string;
begin
  mIndex := 5;
  Assert.IsTrue(TAtlasTimeDecision.Later =
    TAtlasTrackerViews.Time.Book(Default(TAtlasTimeRequest), nil, nil, mItem));
  Assert.IsTrue(TAtlasTimeListAction.Close = TAtlasTrackerViews.Time.ChooseOpen(nil, mIndex));
  Assert.AreEqual(-1, mIndex);
  mEntry := 5;
  mComment := 'x';
  Assert.IsFalse(TAtlasTrackerViews.Workflow.AskState('ATL-1', nil, nil, mEntry, mComment));
  Assert.AreEqual(-1, mEntry);
  Assert.AreEqual('', mComment);
  mComment := 'x';
  Assert.IsFalse(TAtlasTrackerViews.Workflow.AskComment('Kommentar zu „Priorität“', mComment));
  Assert.AreEqual('x', mComment, 'die Vorgabe bleibt');
end;

procedure TAtlasTrackerViewsTests.SilentLinksCancel;
var
  mTitle, mDescription, mOther: string;
  mKind: TAtlasTrackerLinkKind;
  mDontAsk: Boolean;
begin
  mTitle := 'x';
  mDescription := 'y';
  Assert.IsFalse(TAtlasTrackerViews.Links.Subtask('ATL-1', 'ATL', mTitle, mDescription));
  Assert.AreEqual('', mTitle);
  Assert.AreEqual('', mDescription);
  mOther := 'z';
  Assert.IsFalse(TAtlasTrackerViews.Links.LinkIssue('ATL-1', 'YouTrack', mKind, mOther));
  Assert.AreEqual('', mOther);
  Assert.IsTrue(TAtlasBlockedChoice.Cancel = TAtlasTrackerViews.Links.AskBlocked(nil));
  mDontAsk := True;
  Assert.IsTrue(TAtlasSprintAnswer.Cancel =
    TAtlasTrackerViews.Links.AskSprint('ATL-1', 'Titel', Default(TAtlasTrackerSprintRef), mDontAsk));
  Assert.IsFalse(mDontAsk);
end;

procedure TAtlasTrackerViewsTests.SilentAttachAndReviewDoNothing;
var
  mAnswer: TAtlasAttachAnswer;
begin
  Assert.AreEqual('', TAtlasTrackerViews.Attach.LaunchProject);
  Assert.IsFalse(TAtlasTrackerViews.Attach.Ask(Default(TAtlasAttachAsk), mAnswer));
  Assert.AreEqual(0, TAtlasTrackerViews.Attach.CopyImages(nil, 4));
  Assert.IsNull(TAtlasTrackerViews.Review.Open(Default(TAtlasReviewAsk)), 'kein Dialog');
end;

procedure TAtlasTrackerViewsTests.SilentFinishHasNoDialog;
begin
  Assert.IsNull(TAtlasTrackerViews.Finish.Open(Default(TAtlasFinishResult), Default(TAtlasFinishDialogEvents)));
end;

procedure TAtlasTrackerViewsTests.SilentNewIssueIsNotConfigured;
var
  mResult: TAtlasNewIssueResult;
  mStartNow: Boolean;
begin
  mStartNow := True;
  Assert.IsFalse(TAtlasTrackerViews.NewIssue.Execute(Default(TAtlasNewIssueSetup), nil, nil, mResult, mStartNow));
  Assert.IsTrue(TAtlasNewIssueOutcome.NotConfigured = mResult.Outcome);
  Assert.IsFalse(mStartNow);
end;

procedure TAtlasTrackerViewsTests.SilentNewIssueEditorWritesNothing;
var
  mPlace: TAtlasNewIssuePlace;
  mContext: TAtlasNewIssueContext;
  mLine: string;
begin
  Assert.IsFalse(TAtlasTrackerViews.NewIssueEditor.Capture(mPlace, mContext));
  mLine := 'x';
  Assert.IsFalse(TAtlasTrackerViews.NewIssueEditor.LineAt(mPlace, mLine));
  Assert.AreEqual('', mLine);
  Assert.IsFalse(TAtlasTrackerViews.NewIssueEditor.WriteLine(mPlace, 'neu'));
end;

procedure TAtlasTrackerViewsTests.SilentIssueWindowHasNoContent;
begin
  Assert.IsNotNull(TAtlasTrackerViews.Issue);
  TAtlasTrackerViews.Issue.Prepare(nil);
  TAtlasTrackerViews.Issue.Release;
  Assert.IsNull(TAtlasTrackerViews.Issue.Show);
  Assert.IsNull(TAtlasTrackerViews.Issue.Existing);
end;

procedure TAtlasTrackerViewsTests.SilentNoticeIsNotMinimized;
begin
  Assert.IsNotNull(TAtlasTrackerViews.Notice);
  TAtlasTrackerViews.Notice.ShowNotice('Titel', 'Text', 'Aktion', nil);
  TAtlasTrackerViews.Notice.CloseNotice;
  Assert.IsFalse(TAtlasTrackerViews.Notice.Minimized);
end;

procedure TAtlasTrackerViewsTests.UsedNoticeIsReturnedUntilCleared;
var
  mWindows: TAtlasTrackerWindows;
  mNotice: TCountingNotice;
  mRef: IAtlasNoticeView;
begin
  mNotice := TCountingNotice.Create;
  mRef := mNotice;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Notice := mRef;
  TAtlasTrackerViews.Use(mWindows);
  TAtlasTrackerViews.Notice.ShowNotice('Titel', 'Text', 'Aktion', nil);
  Assert.AreEqual(1, mNotice.Shown);
  Assert.IsTrue(TAtlasTrackerViews.Notice.Minimized);
  TAtlasTrackerViews.Use(Default(TAtlasTrackerWindows));
  Assert.IsFalse(TAtlasTrackerViews.Notice.Minimized, 'nach dem Leeren wieder die stille Fassung');
  mRef := nil;
end;

procedure TAtlasTrackerViewsTests.RegisteredIsEmptyWithoutRegistry;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasTrackerViews.Registered(IInterface))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerViewsTests);

end.
