/// <summary>Tests für die Tests zur Checkliste des gezeigten Issues (Atlas.IDE.Tracker.Issues.IssueTests).</summary>
/// <remarks>Fenster und Modul Tests sind gefälscht; Kontext, Checkliste und Ablauf sind echt.</remarks>
unit Atlas.IDE.Tracker.Issues.IssueTests.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.IssueChecklists,
  Atlas.IDE.Tracker.Issues.IssueContext,
  Atlas.IDE.Tracker.Issues.IssueTests,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  /// <summary>Tests von TAtlasIdeIssueTests.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssueTestsTests = class
  private
    FContext: TAtlasIdeIssueContext;
    FChecklists: TAtlasIdeIssueChecklists;
    FTests: TAtlasIdeIssueTests;
    FCatalog: IAtlasTestCatalog;
    FLinks: TArray<TAtlasChecklistTestLink>;
    FState: TAtlasIssueViewState;
    FShown: TArray<TAtlasChecklistTestsShown>;
    FNotices: TArray<string>;
    FSettings: TAtlasSettingsSource;
    FLanguage: TAtlasLanguage;
    /// <summary>Verbindungen auf die Felder dieser Klasse.</summary>
    function Hooks: TAtlasIssueTestHooks;
    /// <summary>Einstellungen mit issues.checklistTests AEnabled und issues.preview.checklists AChecklists.</summary>
    procedure UseSettings(AEnabled, AChecklists: Boolean);
    /// <summary>Das Fenster zeigt das Issue AKey, und der Kontext nennt es.</summary>
    procedure ShowIssue(const AKey: string);
  public
    /// <summary>Angemeldete Vorschau mit gefälschtem Fenster; der erste Punkt hat einen grünen Test.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Nimmt Fenster, Einstellungen und Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Shown zeigt die Marken; wechselt der Kontext das Issue, bleibt das alte im Fenster unberührt.
    /// </summary>
    [Test]
    procedure MarksBelongToTheShownIssue;
    /// <summary>Ohne issues.checklistTests und ohne Checklisten im Fenster gibt es keine Marken.</summary>
    [Test]
    procedure SettingsHideTheMarks;
    /// <summary>Ein Wunsch aus dem Fenster ändert die Verknüpfungen, eine geschriebene Beschreibung die Marken.
    /// </summary>
    [Test]
    procedure EventsAndWritesReachTheFlow;
    /// <summary>Die Hinweise beim Beenden kommen aus dem zuletzt geladenen Stand.</summary>
    [Test]
    procedure EndNotesUseTheCachedIssue;
    /// <summary>Nach dem Abmelden und ohne Fenster kommt nichts mehr an.</summary>
    [Test]
    procedure NothingAfterStop;
  end;

implementation

uses
  Atlas.Core.Tracker.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.Views,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Development,
  Atlas.IDE.Tracker.Issues.Contract.Preview;

const
  cDescription = '- [ ] Zeitgrenze einstellbar' + #10 + '- [ ] Ergebnis bleibt';
  cPassed = 'Lauf.Tests.TLauf.Zeitgrenze';

type
  /// <summary>Gefälschtes Modul Tests: Jeder Test ist grün, gewählt und gesprungen wird nie.</summary>
  TFakeCatalog = class(TInterfacedObject, IAtlasTestCatalog)
  public
    /// <inheritdoc/>
    function StatesOf(const ANames: TArray<string>): TArray<TAtlasNamedTestState>;
    /// <inheritdoc/>
    function RanLast(const ANames: TArray<string>): TArray<Boolean>;
    /// <inheritdoc/>
    function BuiltSince(const ANames: TArray<string>; ASinceUtc: TDateTime): TArray<Boolean>;
    /// <inheritdoc/>
    function MethodsOf(const ANames: TArray<string>): TArray<string>;
    /// <inheritdoc/>
    function AllMethods: TArray<string>;
    /// <inheritdoc/>
    function AtCursor(out AFullName: string): Boolean;
    /// <inheritdoc/>
    function Pick(const ACaption: string; var ANames: TArray<string>): Boolean;
    /// <inheritdoc/>
    function GoToTest(const AFullName: string): Boolean;
    /// <inheritdoc/>
    function RunTest(const AFullName: string; out AReason: string): Boolean;
    /// <inheritdoc/>
    function RunTests(const AFileName: string; const ANames: TArray<string>; out AReason: string): Boolean;
  end;

  /// <summary>Gefälschter Inhalt des Fensters „Atlas-Issue“: merkt Marken und Hinweise, der Rest ist leer.</summary>
  TFakeView = class(TInterfacedObject, IAtlasIssueView, IAtlasIssueChecklistView)
  private
    FTests: TAtlasIdeIssueTestsTests;
  public
    /// <summary>Fälschung, die in ATests notiert.</summary>
    constructor Create(ATests: TAtlasIdeIssueTestsTests);
    /// <inheritdoc/>
    procedure ShowEmpty;
    /// <inheritdoc/>
    procedure ShowDetails(const ADetails: TAtlasTrackerDetails; ANow: TDateTime; const AStale: string;
      ACommentsOff: Boolean);
    /// <inheritdoc/>
    procedure SetAnchor(AAnchor: TDateTime);
    /// <inheritdoc/>
    procedure ShowError(const AText: string; AFix: TAtlasIssueFix);
    /// <inheritdoc/>
    /// <inheritdoc/>
    function SetImage(const AUrl: string; const AData: TBytes): Boolean;
    /// <inheritdoc/>
    procedure SetHistory(ACanBack, ACanForward: Boolean);
    /// <inheritdoc/>
    procedure ShowSummary(const AShown: TAtlasIssueSummaryShown);
    /// <inheritdoc/>
    procedure CommentDone(const AError: string);
    /// <inheritdoc/>
    procedure AddCommentDraft(const ADraft: string);
    /// <inheritdoc/>
    function HasCommentText: Boolean;
    /// <inheritdoc/>
    procedure BindComment(const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice);
    /// <inheritdoc/>
    procedure ReplaceDescription(const AText: string);
    /// <inheritdoc/>
    function ChecklistView: IAtlasIssueChecklistView;
    /// <inheritdoc/>
    procedure ShowTests(const AShown: TAtlasChecklistTestsShown);
    /// <inheritdoc/>
    procedure Reveal;
    /// <inheritdoc/>
    procedure SetFlag(AFlag: TAtlasIssueFlag; AValue: Boolean);
    /// <inheritdoc/>
    procedure SetLocks(const ALocks: TAtlasIssueLocks);
    /// <inheritdoc/>
    procedure SetStar(const AStar: TAtlasTrackerStarState);
    /// <inheritdoc/>
    procedure SetRules(const ARules: IAtlasIssueViewRules);
    /// <inheritdoc/>
    function DevelopmentActive: Boolean;
    /// <inheritdoc/>
    procedure SelectTab(ADevelopment: Boolean);
    /// <inheritdoc/>
    function DevelopmentView: IAtlasIssueDevelopmentView;
    /// <inheritdoc/>
    function GetState: TAtlasIssueViewState;
    /// <inheritdoc/>
    function GetFlags: TAtlasIssueFlags;
    /// <inheritdoc/>
    function GetEvents: TAtlasIssueViewEvents;
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasIssueViewEvents);
  end;

  /// <summary>Gefälschtes Fenster „Atlas-Issue“ mit einem festen Inhalt.</summary>
  TFakeWindow = class(TInterfacedObject, IAtlasIssueWindow)
  private
    FView: IAtlasIssueView;
  public
    /// <summary>Fenster mit dem Inhalt AView.</summary>
    constructor Create(const AView: IAtlasIssueView);
    /// <inheritdoc/>
    procedure Prepare(const AOnView: TProc<IAtlasIssueView>);
    /// <inheritdoc/>
    procedure Release;
    /// <inheritdoc/>
    function Show: IAtlasIssueView;
    /// <inheritdoc/>
    function Existing: IAtlasIssueView;
  end;

{ TFakeCatalog }

function TFakeCatalog.BuiltSince(const ANames: TArray<string>; ASinceUtc: TDateTime): TArray<Boolean>;
begin
  // Verknüpfungen fragen nicht nach dem Alter der Ergebnisse.
  Result := nil;
end;

function TFakeCatalog.MethodsOf(const ANames: TArray<string>): TArray<string>;
begin
  Result := ANames;
end;

function TFakeCatalog.AllMethods: TArray<string>;
begin
  Result := nil;
end;

function TFakeCatalog.StatesOf(const ANames: TArray<string>): TArray<TAtlasNamedTestState>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    Result[mIndex] := TAtlasNamedTestState.Passed;
  end;
end;

function TFakeCatalog.RanLast(const ANames: TArray<string>): TArray<Boolean>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    Result[mIndex] := True;
  end;
end;

function TFakeCatalog.AtCursor(out AFullName: string): Boolean;
begin
  AFullName := '';
  Result := False;
end;

function TFakeCatalog.Pick(const ACaption: string; var ANames: TArray<string>): Boolean;
begin
  Result := False;
end;

function TFakeCatalog.GoToTest(const AFullName: string): Boolean;
begin
  Result := False;
end;

function TFakeCatalog.RunTest(const AFullName: string; out AReason: string): Boolean;
begin
  AReason := 'Läuft schon.';
  Result := False;
end;

function TFakeCatalog.RunTests(const AFileName: string; const ANames: TArray<string>;
  out AReason: string): Boolean;
begin
  // Verknüpfungen führen nur einzelne Tests aus.
  AReason := '';
  Result := False;
end;

{ TFakeView }

constructor TFakeView.Create(ATests: TAtlasIdeIssueTestsTests);
begin
  inherited Create;
  FTests := ATests;
end;

procedure TFakeView.ShowEmpty;
begin
end;

procedure TFakeView.ShowDetails(const ADetails: TAtlasTrackerDetails; ANow: TDateTime; const AStale: string;
  ACommentsOff: Boolean);
begin
end;

procedure TFakeView.SetAnchor(AAnchor: TDateTime);
begin
end;

procedure TFakeView.ShowError(const AText: string; AFix: TAtlasIssueFix);
begin
  FTests.FNotices := FTests.FNotices + [AText];
end;

function TFakeView.SetImage(const AUrl: string; const AData: TBytes): Boolean;
begin
  Result := False;
end;

procedure TFakeView.SetHistory(ACanBack, ACanForward: Boolean);
begin
end;

procedure TFakeView.ShowSummary(const AShown: TAtlasIssueSummaryShown);
begin
end;

procedure TFakeView.CommentDone(const AError: string);
begin
end;

procedure TFakeView.AddCommentDraft(const ADraft: string);
begin
end;

function TFakeView.HasCommentText: Boolean;
begin
  Result := False;
end;

procedure TFakeView.BindComment(const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice);
begin
end;

procedure TFakeView.ReplaceDescription(const AText: string);
begin
end;

function TFakeView.ChecklistView: IAtlasIssueChecklistView;
begin
  Result := Self;
end;

procedure TFakeView.ShowTests(const AShown: TAtlasChecklistTestsShown);
begin
  FTests.FShown := FTests.FShown + [AShown];
end;

procedure TFakeView.Reveal;
begin
end;

procedure TFakeView.SetFlag(AFlag: TAtlasIssueFlag; AValue: Boolean);
begin
end;

procedure TFakeView.SetLocks(const ALocks: TAtlasIssueLocks);
begin
end;

procedure TFakeView.SetStar(const AStar: TAtlasTrackerStarState);
begin
end;

procedure TFakeView.SetRules(const ARules: IAtlasIssueViewRules);
begin
end;

function TFakeView.DevelopmentActive: Boolean;
begin
  Result := False;
end;

procedure TFakeView.SelectTab(ADevelopment: Boolean);
begin
end;

function TFakeView.DevelopmentView: IAtlasIssueDevelopmentView;
begin
  Result := nil;
end;

function TFakeView.GetState: TAtlasIssueViewState;
begin
  Result := FTests.FState;
end;

function TFakeView.GetFlags: TAtlasIssueFlags;
begin
  Result := [];
end;

function TFakeView.GetEvents: TAtlasIssueViewEvents;
begin
  Result := Default(TAtlasIssueViewEvents);
end;

procedure TFakeView.SetEvents(const AEvents: TAtlasIssueViewEvents);
begin
end;

{ TFakeWindow }

constructor TFakeWindow.Create(const AView: IAtlasIssueView);
begin
  inherited Create;
  FView := AView;
end;

procedure TFakeWindow.Prepare(const AOnView: TProc<IAtlasIssueView>);
begin
end;

procedure TFakeWindow.Release;
begin
end;

function TFakeWindow.Show: IAtlasIssueView;
begin
  Result := FView;
end;

function TFakeWindow.Existing: IAtlasIssueView;
begin
  Result := FView;
end;

{ TAtlasIdeIssueTestsTests }

function TAtlasIdeIssueTestsTests.Hooks: TAtlasIssueTestHooks;
begin
  Result.Catalog :=
    function: IAtlasTestCatalog
    begin
      Result := FCatalog;
    end;
  Result.Links :=
    function(ATarget: TAtlasTrackerTarget; AKey: string): TArray<TAtlasChecklistTestLink>
    begin
      Result := FLinks;
    end;
  Result.Save :=
    procedure(ATarget: TAtlasTrackerTarget; AKey: string; ALinks: TArray<TAtlasChecklistTestLink>)
    begin
      FLinks := ALinks;
    end;
end;

procedure TAtlasIdeIssueTestsTests.UseSettings(AEnabled, AChecklists: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.IssuesChecklistTests := AEnabled;
  mSettings.IssuesPreviewChecklists := AChecklists;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TAtlasIdeIssueTestsTests.ShowIssue(const AKey: string);
begin
  FContext.Select(TAtlasIssueHistoryEntry.Create(GitHubTarget, AKey));
  FState.Details := TAtlasTrackerDetails.Empty;
  FState.Details.Key := AKey;
  FState.Details.Description := cDescription;
  FState.HasDetails := True;
  FTests.Shown;
end;

procedure TAtlasIdeIssueTestsTests.Setup;
var
  mView: IAtlasIssueView;
  mWindows: TAtlasTrackerWindows;
begin
  FSettings := TAtlasSettings.Source;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  UseSettings(True, True);
  FState := Default(TAtlasIssueViewState);
  SetLength(FLinks, 1);
  FLinks[0].ItemText := 'Zeitgrenze einstellbar';
  FLinks[0].Tests := TArray<string>.Create(cPassed);
  FCatalog := TFakeCatalog.Create;
  mView := TFakeView.Create(Self);
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Issue := TFakeWindow.Create(mView);
  TAtlasTrackerViews.Use(mWindows);
  FContext := TAtlasIdeIssueContext.Create(nil, nil, nil, '');
  FContext.Start;
  FChecklists := TAtlasIdeIssueChecklists.Create(FContext, nil);
  FTests := TAtlasIdeIssueTests.Create(FContext, FChecklists, Hooks);
end;

procedure TAtlasIdeIssueTestsTests.TearDown;
begin
  FreeAndNil(FTests);
  FreeAndNil(FChecklists);
  FreeAndNil(FContext);
  TAtlasTrackerViews.Use(Default(TAtlasTrackerWindows));
  TAtlasSettings.Use(FSettings);
  FSettings := Default(TAtlasSettingsSource);
  TAtlasStrings.Language := FLanguage;
  FCatalog := nil;
  FLinks := nil;
  FShown := nil;
  FNotices := nil;
  FState := Default(TAtlasIssueViewState);
end;

procedure TAtlasIdeIssueTestsTests.MarksBelongToTheShownIssue;
begin
  FTests.Refresh;
  Assert.AreEqual(0, Integer(Length(FShown)), 'noch kein Issue');
  ShowIssue('#812');
  Assert.AreEqual(1, Integer(Length(FShown)));
  Assert.IsTrue(FShown[0].Available);
  Assert.AreEqual(1, FShown[0].Report.CoveredCount);
  // Der Kontext nennt schon das nächste Issue, das Fenster zeigt noch das alte.
  FContext.Select(TAtlasIssueHistoryEntry.Create(GitHubTarget, '#813'));
  FTests.TestsFinished;
  Assert.AreEqual(1, Integer(Length(FShown)), 'keine Marken zum falschen Issue');
  ShowIssue('#813');
  Assert.AreEqual(2, Integer(Length(FShown)));
end;

procedure TAtlasIdeIssueTestsTests.SettingsHideTheMarks;
begin
  UseSettings(False, True);
  ShowIssue('#812');
  Assert.IsFalse(FShown[0].Available, 'issues.checklistTests aus');
  UseSettings(True, False);
  FTests.Refresh;
  Assert.IsFalse(FShown[1].Available, 'issues.preview.checklists aus');
  UseSettings(True, True);
  FTests.Refresh;
  Assert.IsTrue(FShown[2].Available);
end;

procedure TAtlasIdeIssueTestsTests.EventsAndWritesReachTheFlow;
var
  mEvents: TAtlasIssueViewEvents;
  mKeep: IInterface;
begin
  mEvents := Default(TAtlasIssueViewEvents);
  mKeep := TInterfacedObject.Create;
  FTests.AddEvents(mKeep, mEvents);
  ShowIssue('#812');
  mEvents.TaskTest(TAtlasChecklistTestRequest.Create(TAtlasChecklistTestWish.RunTest,
    TAtlasChecklistItemRef.Create('', 0), cPassed));
  Assert.AreEqual('Läuft schon.', FNotices[0], 'Grund im Fenster');
  mEvents.TaskTest(TAtlasChecklistTestRequest.Create(TAtlasChecklistTestWish.Unlink,
    TAtlasChecklistItemRef.Create('Zeitgrenze einstellbar', 0), cPassed));
  Assert.AreEqual(0, Integer(Length(FLinks)), 'gelöst und gespeichert');
  Assert.AreEqual(2, Integer(Length(FShown)));
  // Wie nach dem Abhaken: Die Checkliste meldet die geschriebene Beschreibung.
  FChecklists.OnWritten();
  Assert.AreEqual(3, Integer(Length(FShown)));
end;

procedure TAtlasIdeIssueTestsTests.EndNotesUseTheCachedIssue;
var
  mNotes: TArray<string>;
begin
  Assert.AreEqual(0, Integer(Length(FTests.EndNotes(GitHubTarget, '#812'))), 'nie geladen');
  ShowIssue('#812');
  FContext.Cache.Put(GitHubTarget, FState.Details);
  mNotes := FTests.EndNotes(GitHubTarget, '#812');
  Assert.AreEqual(1, Integer(Length(mNotes)));
  Assert.AreEqual('Punkte ohne Test: „Ergebnis bleibt“', mNotes[0]);
end;

procedure TAtlasIdeIssueTestsTests.NothingAfterStop;
begin
  ShowIssue('#812');
  TAtlasTrackerViews.Use(Default(TAtlasTrackerWindows));
  FTests.Refresh;
  Assert.AreEqual(1, Integer(Length(FShown)), 'ohne Fenster');
  FContext.Stop;
  FTests.Stop;
  FTests.Refresh;
  FTests.TestsFinished;
  Assert.AreEqual(0, Integer(Length(FTests.EndNotes(GitHubTarget, '#812'))));
  Assert.AreEqual(1, Integer(Length(FShown)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssueTestsTests);

end.
