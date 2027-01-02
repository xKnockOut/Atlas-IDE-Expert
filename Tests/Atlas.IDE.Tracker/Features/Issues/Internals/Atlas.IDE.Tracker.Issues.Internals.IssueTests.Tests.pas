/// <summary>Tests für die Tests zur Checkliste des gezeigten Issues
/// (Atlas.IDE.Tracker.Issues.Internals.IssueTests).</summary>
/// <remarks>Fenster und Modul Tests sind gefälscht; Kontext, Checkliste und Ablauf sind echt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueTests.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tracker.Issues.Internals.IssueChecklists,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext,
  Atlas.IDE.Tracker.Issues.Internals.IssueTests,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.IssueView.TestSupport;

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
    /// <summary>Inhalt des gefälschten Fensters.</summary>
    FView: TFakeIssueView;
    /// <summary>Hält FView.</summary>
    FViewRef: IAtlasIssueView;
    /// <summary>Das Fenster; der Kontext hält es.</summary>
    FWindow: TFakeIssueWindow;
    FShown: TArray<TAtlasChecklistTestsShown>;
    FSettings: TAtlasSettingsSource;
    FLanguage: TAtlasLanguage;
    /// <summary>Verbindungen auf die Felder dieser Klasse.</summary>
    function Hooks: TAtlasIssueTestHooks;
    /// <summary>Einstellungen mit issues.checklistTests AEnabled und issues.preview.checklists AChecklists; abgehakt
    /// wird am Ende eines Laufs ohne Rückfrage.</summary>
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
    /// <summary>Kann die Checkliste am Ende eines Laufs nicht schreiben, hakt sie nach dem Schreiben ab (A12-10);
    /// lädt vorher ein Issue, nicht.</summary>
    [Test]
    procedure RefusedAutoCheckIsMadeUp;
    /// <summary>Ist das Fenster geschlossen, hakt ein Testlauf am zuletzt gezeigten Issue nichts ab; niemand sähe es
    /// (#4307).</summary>
    [Test]
    procedure ClosedWindowChecksNothing;
    /// <summary>Die Hinweise beim Beenden kommen aus dem zuletzt geladenen Stand.</summary>
    [Test]
    procedure EndNotesUseTheCachedIssue;
    /// <summary>Nach dem Abmelden und ohne Fenster kommt nichts mehr an.</summary>
    [Test]
    procedure NothingAfterStop;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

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
    function TryAllMethods(out ANames: TArray<string>): Boolean;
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

  /// <summary>Gefälschter Inhalt des Fensters „Atlas-Issue“, der die Marken der Tests merkt.</summary>
  TFakeView = class(TFakeIssueView, IAtlasIssueChecklistView)
  private
    /// <summary>Notiert die Marken.</summary>
    FTests: TAtlasIdeIssueTestsTests;
  public
    /// <summary>Fälschung, die in ATests notiert.</summary>
    constructor Create(ATests: TAtlasIdeIssueTestsTests);
    /// <inheritdoc/>
    function Parts: TAtlasIssueViewParts; override;
    /// <inheritdoc/>
    procedure ShowTests(const AShown: TAtlasChecklistTestsShown);
    /// <inheritdoc/>
    procedure Reveal;
    /// <inheritdoc/>
    procedure RevealAcceptance;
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

function TFakeCatalog.TryAllMethods(out ANames: TArray<string>): Boolean;
begin
  ANames := AllMethods;
  Result := True;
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

function TFakeView.Parts: TAtlasIssueViewParts;
begin
  Result := Default(TAtlasIssueViewParts);
  Result.Checklist := Self;
end;

procedure TFakeView.ShowTests(const AShown: TAtlasChecklistTestsShown);
begin
  FTests.FShown := FTests.FShown + [AShown];
end;

procedure TFakeView.RevealAcceptance;
begin
end;

procedure TFakeView.Reveal;
begin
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
  PutSetting(mSettings, 'IssuesChecklistTests', AEnabled);
  PutSetting(mSettings, 'IssuesPreviewChecklists', AChecklists);
  PutSetting(mSettings, 'IssuesChecklistTestsAutoCheck', True);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TAtlasIdeIssueTestsTests.ShowIssue(const AKey: string);
begin
  FContext.Select(TAtlasIssueHistoryEntry.Create(GitHubTarget, AKey));
  FContext.Shown := FContext.Current;
  FView.State.Details := TAtlasTrackerDetails.Empty;
  FView.State.Details.Key := AKey;
  FView.State.Details.Description := cDescription;
  FView.State.HasDetails := True;
  FTests.Shown;
end;

procedure TAtlasIdeIssueTestsTests.Setup;
var
  mWindows: TAtlasTrackerWindows;
begin
  FSettings := TAtlasSettings.Source;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  UseSettings(True, True);
  SetLength(FLinks, 1);
  FLinks[0].ItemText := 'Zeitgrenze einstellbar';
  FLinks[0].Tests := TArray<string>.Create(cPassed);
  FCatalog := TFakeCatalog.Create;
  FView := TFakeView.Create(Self);
  FViewRef := FView;
  mWindows := Default(TAtlasTrackerWindows);
  FWindow := TFakeIssueWindow.Create(FViewRef);
  mWindows.Issue := FWindow;
  TTrackerTestEnvironment.Use(mWindows);
  FContext := TAtlasIdeIssueContext.Create(nil, nil, nil, '', TTrackerTestEnvironment.Current);
  FContext.Start;
  FChecklists := TAtlasIdeIssueChecklists.Create(FContext, nil);
  FTests := TAtlasIdeIssueTests.Create(FContext, FChecklists, Hooks);
end;

procedure TAtlasIdeIssueTestsTests.TearDown;
begin
  FreeAndNil(FTests);
  FreeAndNil(FChecklists);
  FreeAndNil(FContext);
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  TAtlasSettings.Use(FSettings);
  FSettings := Default(TAtlasSettingsSource);
  TAtlasStrings.Language := FLanguage;
  FCatalog := nil;
  FLinks := nil;
  FShown := nil;
  FWindow := nil;
  FView := nil;
  FViewRef := nil;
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
  Assert.AreEqual('Läuft schon.', FView.Notices[0], 'Grund im Fenster');
  mEvents.TaskTest(TAtlasChecklistTestRequest.Create(TAtlasChecklistTestWish.Unlink,
    TAtlasChecklistItemRef.Create('Zeitgrenze einstellbar', 0), cPassed));
  Assert.AreEqual(0, Integer(Length(FLinks)), 'gelöst und gespeichert');
  Assert.AreEqual(2, Integer(Length(FShown)));
  // Wie nach dem Abhaken: Die Checkliste meldet die geschriebene Beschreibung.
  FChecklists.OnWriteEnded(True);
  Assert.AreEqual(3, Integer(Length(FShown)));
end;

procedure TAtlasIdeIssueTestsTests.RefusedAutoCheckIsMadeUp;
begin
  ShowIssue('#812');
  FView.State.Locks.Edit := 'Kein Recht';
  FTests.TestsFinished;
  Assert.AreEqual(0, Integer(Length(FView.Notices)), 'abgelehnt');
  FView.State.Locks.Edit := '';
  FChecklists.OnWriteEnded(True);
  // Ohne Transport endet jedes Schreiben sofort als Ablehnung des Trackers: Der Hinweis heißt, es kam an.
  Assert.AreEqual(1, Integer(Length(FView.Notices)), 'nachgeholt');
  // Die Ablehnung sperrt die Checkliste; mit der Sperre käme auch ein überzähliger Versuch nicht an.
  FView.SetFlag(TAtlasIssueFlag.ChecklistReadOnly, False);
  FChecklists.OnWriteEnded(True);
  Assert.AreEqual(1, Integer(Length(FView.Notices)), 'nur einmal');
  FView.State.Locks.Edit := 'Kein Recht';
  FTests.TestsFinished;
  FView.State.Locks.Edit := '';
  ShowIssue('#813');
  FChecklists.OnWriteEnded(True);
  Assert.AreEqual(1, Integer(Length(FView.Notices)), 'anderes Issue');
end;

procedure TAtlasIdeIssueTestsTests.ClosedWindowChecksNothing;
begin
  ShowIssue('#812');
  FWindow.Closed := True;
  FTests.TestsFinished;
  // Ohne Transport endet jedes Schreiben sofort als Ablehnung des Trackers: Der Hinweis hieße, es kam an.
  Assert.AreEqual(0, Integer(Length(FView.Notices)), 'geschlossen');
  FWindow.Closed := False;
  FTests.TestsFinished;
  Assert.AreEqual(1, Integer(Length(FView.Notices)), 'offen');
end;

procedure TAtlasIdeIssueTestsTests.EndNotesUseTheCachedIssue;
var
  mNotes: TArray<string>;
begin
  Assert.AreEqual(0, Integer(Length(FTests.EndNotes(GitHubTarget, '#812'))), 'nie geladen');
  ShowIssue('#812');
  FContext.Cache.Put(GitHubTarget, FView.State.Details);
  mNotes := FTests.EndNotes(GitHubTarget, '#812');
  Assert.AreEqual(1, Integer(Length(mNotes)));
  Assert.AreEqual('Punkte ohne Test: „Ergebnis bleibt“', mNotes[0]);
end;

procedure TAtlasIdeIssueTestsTests.NothingAfterStop;
begin
  ShowIssue('#812');
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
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
