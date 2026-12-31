unit Atlas.IDE.Tracker.Issues.Internals.Views.Tests;

// Tests der Fenster-Auswahl des Trackers (#3140): Ohne angemeldete Fenster liefert TAtlasTrackerViews stille
// Fassungen, die nichts anzeigen und überall „Nein“ bzw. Abbruch antworten; mit Use kommt, was die Shell setzt.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Internals.Views,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerViewsTests = class
  strict private
    /// <summary>Prüfling; gehört FViewsRef.</summary>
    FViews: TAtlasTrackerViews;
    /// <summary>Hält FViews.</summary>
    FViewsRef: IAtlasTrackerViews;
  public
    [Setup]
    procedure Setup;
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
    /// <summary>Ohne Fenster wird kein Issue verschoben, und die Antwort ist leer.</summary>
    [Test]
    procedure SilentVersionsMoveNothing;
    [Test]
    procedure SilentAttachAndReviewDoNothing;
    /// <summary>Ohne Fenster keine Prüfung beim Beenden (#2053): Es geht weiter wie bisher.</summary>
    [Test]
    procedure SilentFinishHasNoDialog;
    /// <summary>Ohne Fenster wendet niemand einen Befehl an (#3804): Alles bleibt ausgewählt.</summary>
    [Test]
    procedure SilentBulkKeepsTheSelection;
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
    /// <summary>„Bekannte Fehler neu“ erreicht jede angemeldete Ansicht; ohne Registry geschieht nichts (#2437).
    /// </summary>
    [Test]
    procedure KnownErrorsChangedReachesViews;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Notifications.Contract,
  Atlas.IDE.Base.Foundation.KnownErrors,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck,
  Atlas.IDE.Tracker.Issues.Contract.Host,
  Atlas.IDE.Tracker.Issues.Contract.Links,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Contract.Notice,
  Atlas.IDE.Tracker.Issues.Contract.Prompts,
  Atlas.IDE.Tracker.Issues.Contract.Review,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView;

type
  /// <summary>Zählt, was an die Einblendung geht.</summary>
  TCountingNotice = class(TInterfacedObject, IAtlasNoticeView)
  public
    Shown: Integer;
    procedure ShowNotice(const ATitle, AText, AAction: string; const APerson: TAtlasTrackerUser;
      const AOnAction: TProc);
    procedure CloseNotice;
    function Minimized: Boolean;
    /// <inheritdoc/>
    function PictureOf(const APerson: TAtlasTrackerUser): TAtlasNotificationPicture;
    /// <inheritdoc/>
    procedure WatchPictures(const AChanged: TProc);
  end;

  /// <summary>Zählt die Meldungen „Bekannte Fehler neu“.</summary>
  TCountingKnownErrors = class(TInterfacedObject, IAtlasKnownErrorsView)
  strict private
    /// <summary>So oft gemeldet.</summary>
    FChanges: Integer;
  public
    /// <inheritdoc/>
    procedure KnownErrorsChanged;
    /// <summary>So oft gemeldet.</summary>
    property Changes: Integer read FChanges;
  end;

  /// <summary>Registry, die nur unter einer IID etwas bereitstellt; Module gibt es keine.</summary>
  TFixedRegistry = class(TInterfacedObject, IAtlasModuleRegistry)
  strict private
    /// <summary>IID der Objekte.</summary>
    FIID: TGUID;
    /// <summary>Bereitgestellte Objekte.</summary>
    FObjects: TArray<IInterface>;
  public
    /// <summary>Stellt AObjects unter AIID bereit.</summary>
    constructor Create(const AIID: TGUID; const AObjects: TArray<IInterface>);
    /// <inheritdoc/>
    function RegisterModule(const AModule: IAtlasModule): IAtlasModuleScope;
    /// <inheritdoc/>
    function UnregisterModule(const AModuleId: string): TArray<string>;
    /// <inheritdoc/>
    function Modules: TArray<IAtlasModule>;
    /// <inheritdoc/>
    function FindModule(const AModuleId: string; out AModule: IAtlasModule): Boolean;
    /// <inheritdoc/>
    function Known: TArray<TAtlasKnownModule>;
    /// <inheritdoc/>
    function ForgetModule(const AModuleId: string): Boolean;
    /// <inheritdoc/>
    function IsModuleHandle(AHandle: NativeUInt): Boolean;
    /// <inheritdoc/>
    function Provide(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration;
    /// <inheritdoc/>
    function FindAll(const AIID: TGUID): TArray<IInterface>;
    /// <inheritdoc/>
    function Provisions(const AIID: TGUID): TArray<TAtlasProvided>;
    /// <inheritdoc/>
    function Subscribe(const AListener: IAtlasRegistryListener): IAtlasRegistration;
  end;

{ TCountingKnownErrors }

procedure TCountingKnownErrors.KnownErrorsChanged;
begin
  Inc(FChanges);
end;

{ TFixedRegistry }

constructor TFixedRegistry.Create(const AIID: TGUID; const AObjects: TArray<IInterface>);
begin
  inherited Create;
  FIID := AIID;
  FObjects := AObjects;
end;

function TFixedRegistry.RegisterModule(const AModule: IAtlasModule): IAtlasModuleScope;
begin
  Result := nil;
end;

function TFixedRegistry.UnregisterModule(const AModuleId: string): TArray<string>;
begin
  Result := nil;
end;

function TFixedRegistry.Modules: TArray<IAtlasModule>;
begin
  Result := nil;
end;

function TFixedRegistry.FindModule(const AModuleId: string; out AModule: IAtlasModule): Boolean;
begin
  AModule := nil;
  Result := False;
end;

function TFixedRegistry.Known: TArray<TAtlasKnownModule>;
begin
  Result := nil;
end;

function TFixedRegistry.ForgetModule(const AModuleId: string): Boolean;
begin
  Result := False;
end;

function TFixedRegistry.IsModuleHandle(AHandle: NativeUInt): Boolean;
begin
  Result := False;
end;

function TFixedRegistry.Provide(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration;
begin
  Result := nil;
end;

function TFixedRegistry.FindAll(const AIID: TGUID): TArray<IInterface>;
begin
  Result := nil;
  if IsEqualGUID(AIID, FIID) then
  begin
    Result := FObjects;
  end;
end;

function TFixedRegistry.Provisions(const AIID: TGUID): TArray<TAtlasProvided>;
begin
  Result := nil;
end;

function TFixedRegistry.Subscribe(const AListener: IAtlasRegistryListener): IAtlasRegistration;
begin
  Result := nil;
end;

{ TCountingNotice }

procedure TCountingNotice.ShowNotice(const ATitle, AText, AAction: string; const APerson: TAtlasTrackerUser;
  const AOnAction: TProc);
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

function TCountingNotice.PictureOf(const APerson: TAtlasTrackerUser): TAtlasNotificationPicture;
begin
  Result := nil;
end;

procedure TCountingNotice.WatchPictures(const AChanged: TProc);
begin
  // Hier zählt nur die Einblendung.
end;

{ TAtlasTrackerViewsTests }

procedure TAtlasTrackerViewsTests.Setup;
begin
  FViews := TAtlasTrackerViews.Create;
  FViewsRef := FViews;
end;

procedure TAtlasTrackerViewsTests.TearDown;
begin
  FViews.Use(Default(TAtlasTrackerWindows));
  FViews := nil;
  FViewsRef := nil;
end;

procedure TAtlasTrackerViewsTests.WithoutWindowsNothingIsOpen;
begin
  Assert.IsNull(FViews.Board);
  Assert.IsNull(FViews.BoardView);
  Assert.IsNull(FViews.Flow);
  Assert.IsNull(FViews.FlowView);
  Assert.IsNull(FViews.IssueView);
  Assert.IsFalse(Assigned(FViews.Services.Registry));
end;

procedure TAtlasTrackerViewsTests.SilentPromptsAnswerNo;
var
  mPrompts: IAtlasTrackerPrompts;
  mValue, mUser, mToken: string;
begin
  mPrompts := FViews.Prompts;
  Assert.IsNotNull(mPrompts);
  mValue := 'alt';
  mUser := 'u';
  mToken := 't';
  Assert.IsFalse(mPrompts.Confirm('Sicher?'));
  Assert.IsFalse(mPrompts.ConfirmRisk('Sicher?'));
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
  mHost := FViews.Host;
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
  Assert.AreEqual<TAtlasTimeDecision>(TAtlasTimeDecision.Later,
    FViews.Time.Book(Default(TAtlasTimeRequest), nil, nil, mItem));
  Assert.AreEqual<TAtlasTimeListAction>(TAtlasTimeListAction.Close,
    FViews.Time.ChooseOpen(nil, nil, mIndex));
  Assert.AreEqual(-1, mIndex);
  mEntry := 5;
  mComment := 'x';
  Assert.IsFalse(FViews.Workflow.AskState('ATL-1', nil, nil, nil, mEntry, mComment));
  Assert.AreEqual(-1, mEntry);
  Assert.AreEqual('', mComment);
  mComment := 'x';
  Assert.IsFalse(FViews.Workflow.AskComment('Kommentar zu „Priorität“', nil, mComment));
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
  Assert.IsFalse(FViews.Links.Subtask('ATL-1', 'ATL', mTitle, mDescription));
  Assert.AreEqual('', mTitle);
  Assert.AreEqual('', mDescription);
  mOther := 'z';
  Assert.IsFalse(FViews.Links.LinkIssue('ATL-1', Default(TAtlasLinkKeyForm), mKind, mOther));
  Assert.AreEqual('', mOther);
  Assert.AreEqual<TAtlasBlockedChoice>(TAtlasBlockedChoice.Cancel, FViews.Links.AskBlocked(nil));
  mDontAsk := True;
  Assert.AreEqual<TAtlasSprintAnswer>(TAtlasSprintAnswer.Cancel,
    FViews.Links.AskSprint('ATL-1', 'Titel', Default(TAtlasTrackerSprintRef), mDontAsk));
  Assert.IsFalse(mDontAsk);
end;

procedure TAtlasTrackerViewsTests.SilentVersionsMoveNothing;
var
  mAnswer: TAtlasTrackerVersionMoveAnswer;
begin
  mAnswer.Target := 3;
  mAnswer.Checked := TArray<Integer>.Create(0, 1);
  Assert.IsFalse(FViews.Versions.AskMove(Default(TAtlasTrackerVersionMoveAsk), mAnswer));
  Assert.AreEqual(0, Integer(Length(mAnswer.Checked)));
end;

procedure TAtlasTrackerViewsTests.SilentAttachAndReviewDoNothing;
var
  mAnswer: TAtlasAttachAnswer;
begin
  Assert.AreEqual('', FViews.Attach.LaunchProject);
  Assert.IsFalse(FViews.Attach.Ask(Default(TAtlasAttachAsk), mAnswer));
  Assert.AreEqual(0, FViews.Attach.CopyImages(nil, 4));
  Assert.IsNull(FViews.Review.Open(Default(TAtlasReviewAsk)), 'kein Dialog');
end;

procedure TAtlasTrackerViewsTests.SilentFinishHasNoDialog;
begin
  Assert.IsNull(FViews.Finish.Open(Default(TAtlasFinishResult), Default(TAtlasFinishDialogEvents)));
end;

procedure TAtlasTrackerViewsTests.SilentBulkKeepsTheSelection;
var
  mRequest: TAtlasBulkRequest;
begin
  mRequest := Default(TAtlasBulkRequest);
  mRequest.Issues := TArray<TAtlasBulkIssue>.Create(TAtlasBulkIssue.Create('ATL-1', 'a'),
    TAtlasBulkIssue.Create('ATL-2', 'b'));
  Assert.AreEqual('ATL-1,ATL-2', string.Join(',', FViews.Bulk.Execute(mRequest, nil).Stay));
end;

procedure TAtlasTrackerViewsTests.SilentNewIssueIsNotConfigured;
var
  mResult: TAtlasNewIssueResult;
  mStartNow: Boolean;
begin
  mStartNow := True;
  Assert.IsFalse(FViews.NewIssue.Execute(Default(TAtlasNewIssueSetup), nil, nil, mResult, mStartNow));
  Assert.AreEqual<TAtlasNewIssueOutcome>(TAtlasNewIssueOutcome.NotConfigured, mResult.Outcome);
  Assert.IsFalse(mStartNow);
end;

procedure TAtlasTrackerViewsTests.SilentNewIssueEditorWritesNothing;
var
  mPlace: TAtlasNewIssuePlace;
  mContext: TAtlasNewIssueContext;
  mLine: string;
begin
  Assert.IsFalse(FViews.NewIssueEditor.Capture(mPlace, mContext));
  mLine := 'x';
  Assert.IsFalse(FViews.NewIssueEditor.LineAt(mPlace, mLine));
  Assert.AreEqual('', mLine);
  Assert.IsFalse(FViews.NewIssueEditor.WriteLine(mPlace, 'neu'));
end;

procedure TAtlasTrackerViewsTests.SilentIssueWindowHasNoContent;
begin
  Assert.IsNotNull(FViews.Issue);
  FViews.Issue.Prepare(nil);
  FViews.Issue.Release;
  Assert.IsNull(FViews.Issue.Show);
  Assert.IsNull(FViews.Issue.Existing);
end;

procedure TAtlasTrackerViewsTests.SilentNoticeIsNotMinimized;
var
  mPicture: TAtlasNotificationPicture;
begin
  Assert.IsNotNull(FViews.Notice);
  FViews.Notice.ShowNotice('Titel', 'Text', 'Aktion', Default(TAtlasTrackerUser), nil);
  FViews.Notice.CloseNotice;
  FViews.Notice.WatchPictures(nil);
  mPicture := FViews.Notice.PictureOf(TAtlasTrackerUser.Create('anna', 'Anna'));
  Assert.IsFalse(Assigned(mPicture));
  Assert.IsFalse(FViews.Notice.Minimized);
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
  FViews.Use(mWindows);
  FViews.Notice.ShowNotice('Titel', 'Text', 'Aktion', Default(TAtlasTrackerUser), nil);
  Assert.AreEqual(1, mNotice.Shown);
  Assert.IsTrue(FViews.Notice.Minimized);
  FViews.Use(Default(TAtlasTrackerWindows));
  Assert.IsFalse(FViews.Notice.Minimized, 'nach dem Leeren wieder die stille Fassung');
  mRef := nil;
end;

procedure TAtlasTrackerViewsTests.RegisteredIsEmptyWithoutRegistry;
begin
  Assert.AreEqual(0, Integer(Length(FViews.Registered(IInterface))));
end;

procedure TAtlasTrackerViewsTests.KnownErrorsChangedReachesViews;
var
  mWindows: TAtlasTrackerWindows;
  mRegistry: IAtlasModuleRegistry;
  mFirst, mSecond: TCountingKnownErrors;
  mFirstView, mSecondView: IAtlasKnownErrorsView;
begin
  mFirst := TCountingKnownErrors.Create;
  mFirstView := mFirst;
  mSecond := TCountingKnownErrors.Create;
  mSecondView := mSecond;
  FViews.KnownErrorsChanged;
  mRegistry := TFixedRegistry.Create(IAtlasKnownErrorsView, TArray<IInterface>.Create(mFirstView, mSecondView));
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Services.Registry :=
    function: IAtlasModuleRegistry
    begin
      Result := mRegistry;
    end;
  FViews.Use(mWindows);
  FViews.KnownErrorsChanged;
  Assert.AreEqual(1, mFirst.Changes);
  Assert.AreEqual(1, mSecond.Changes);
  FViews.Use(Default(TAtlasTrackerWindows));
  mWindows := Default(TAtlasTrackerWindows);
  mRegistry := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerViewsTests);

end.
