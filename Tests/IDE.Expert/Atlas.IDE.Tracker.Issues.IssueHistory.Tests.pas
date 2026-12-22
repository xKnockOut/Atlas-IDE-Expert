/// <summary>Tests der Steuerung des Reiters „Verlauf“ (Atlas.IDE.Tracker.Issues.IssueHistory).</summary>
/// <remarks>Fenster, Anbieter und Hintergrund sind gefälscht: Eine Abfrage läuft erst mit Finish, die Uhr steht. Was
/// der Reiter zeigt, steht als Text in FShown.</remarks>
unit Atlas.IDE.Tracker.Issues.IssueHistory.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.IssueHistory;

type
  /// <summary>Antwort des Trackers auf eine Abfrage.</summary>
  TAtlasFakeHistoryAnswer = record
    /// <summary>Ergebnis der Abfrage.</summary>
    Outcome: TAtlasTrackerWriteResult;
    /// <summary>Seite bei Erfolg.</summary>
    Page: TAtlasIssueActivityPage;
  end;

  /// <summary>Wartende Arbeit des Hintergrunds.</summary>
  TAtlasFakeHistoryJob = record
    /// <summary>Abfrage.</summary>
    Work: TProc;
    /// <summary>Meldung im Hauptthread.</summary>
    Done: TProc;
  end;

  /// <summary>Tests von TAtlasIdeIssueHistory.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssueHistoryTests = class
  private
    /// <summary>Steuerung.</summary>
    FHistory: TAtlasIdeIssueHistory;
    /// <summary>Hält FHistory.</summary>
    FKeep: IInterface;
    /// <summary>Inhalt des Fensters; nil = kein Fenster.</summary>
    FView: IAtlasIssueView;
    /// <summary>Gewählter Reiter.</summary>
    FTab: TAtlasIssueTab;
    /// <summary>Schalter des Fensters.</summary>
    FFlags: TAtlasIssueFlags;
    /// <summary>Was der Reiter der Reihe nach gezeigt hat.</summary>
    FShown: TArray<string>;
    /// <summary>Zuletzt gezeigter Verlauf.</summary>
    FLast: TAtlasIssueHistoryShown;
    /// <summary>Antworten der nächsten Abfragen.</summary>
    FAnswers: TArray<TAtlasFakeHistoryAnswer>;
    /// <summary>Beantwortete Abfragen als „Kennung/Cursor“.</summary>
    FAsked: TArray<string>;
    /// <summary>Wartender Hintergrund.</summary>
    FJobs: TArray<TAtlasFakeHistoryJob>;
    /// <summary>Aufrufe von Connect.</summary>
    FConnects: Integer;
    /// <summary>Abbrüche am Transport.</summary>
    FCancels: Integer;
    /// <summary>Der Anbieter kann den Verlauf.</summary>
    FWithHistory: Boolean;
    /// <summary>Es gibt ein Token.</summary>
    FWithToken: Boolean;
    /// <summary>Der Hintergrund startet nicht.</summary>
    FRefuse: Boolean;
    /// <summary>Der Hintergrund läuft sofort statt mit Finish.</summary>
    FAtOnce: Boolean;
    /// <summary>Jede Abfrage bricht mit einer Ausnahme ab.</summary>
    FRaise: Boolean;
    /// <summary>Jetzt (UTC).</summary>
    FNow: TDateTime;
    /// <summary>Einstellungen vor dem Test.</summary>
    FSettings: TAtlasSettingsSource;
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Verbindungen der Steuerung auf die Felder dieser Klasse.</summary>
    function Hooks: TAtlasIssueHistoryHooks;
    /// <summary>Anbieter und Zugang nach FWithHistory und FWithToken.</summary>
    function Connect: TAtlasIssueHistorySource;
    /// <summary>Hintergrund merken bzw. gleich ausführen; False mit FRefuse.</summary>
    function Start(const AWork, ADone: TProc): Boolean;
    /// <summary>Issue AKey im Fenster.</summary>
    procedure Select(const AKey: string);
    /// <summary>Reiter ATab anklicken; meldet „Verlauf“ wie das Fenster.</summary>
    procedure ClickTab(ATab: TAtlasIssueTab);
    /// <summary>Wünsche, die der Reiter meldet.</summary>
    function Wishes: TAtlasIssueHistoryEvents;
    /// <summary>issues.preview.history auf AValue.</summary>
    procedure UseSetting(AValue: Boolean);
    /// <summary>Nächste Antwort: Seite AItems mit der Stelle ACursor für die nächste.</summary>
    procedure Answer(const AItems: TArray<TAtlasIssueActivity>; const ACursor: string);
    /// <summary>Nächste Antwort: Fehler AError mit der Meldung AMessage des Trackers.</summary>
    procedure Fail(AError: TAtlasCiFetchError; const AMessage: string);
    /// <summary>Älteste wartende Abfrage ausführen und melden.</summary>
    procedure Finish;
    /// <summary>Feld „State“ auf AValue gesetzt, vor AMinutes Minuten.</summary>
    function Field(const AValue: string; AMinutes: Integer): TAtlasIssueActivity;
    /// <summary>Kommentar AText, vor AMinutes Minuten.</summary>
    function Comment(const AText: string; AMinutes: Integer): TAtlasIssueActivity;
    /// <summary>Zuletzt Gezeigtes; '' ohne.</summary>
    function LastShown: string;
    /// <summary>Beantwortete Abfragen in einer Zeile.</summary>
    function Asked: string;
  public
    /// <summary>Fenster mit dem Reiter „Verlauf“ und angemeldete Steuerung.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Nimmt Einstellungen und Sprache zurück und löst alles Gefangene.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gefragt wird erst mit dem Klick auf den Reiter, danach nicht noch einmal.</summary>
    [Test]
    procedure LoadsWhenTheTabIsShown;
    /// <summary>Ist der Reiter gewählt, fragt schon der Wechsel des Issues.</summary>
    [Test]
    procedure VisibleTabFollowsTheIssue;
    /// <summary>Scheitert der Verlauf des nächsten Issues, steht dort nichts vom vorigen.</summary>
    [Test]
    procedure FailureShowsNothingOfThePreviousIssue;
    /// <summary>Die Antwort zum vorigen Issue verfällt, seine Abfrage wird abgebrochen.</summary>
    [Test]
    procedure OutdatedAnswerIsDropped;
    /// <summary>Dasselbe Issue noch einmal fragt nur, wenn der Verlauf fehlt.</summary>
    [Test]
    procedure SameIssueKeepsTheHistory;
    /// <summary>Der Filter rechnet nur neu und gilt auch für das nächste Issue.</summary>
    [Test]
    procedure FilterAsksNothing;
    /// <summary>„Ältere …“ fragt ab dem Cursor und hängt an; Einträge an der Seitengrenze stehen einmal da.</summary>
    [Test]
    procedure OlderAppends;
    /// <summary>Während ältere Einträge laden, startet keine zweite Abfrage; ohne ältere Seite gar keine.</summary>
    [Test]
    procedure OlderRunsOnce;
    /// <summary>Erste Seite gescheitert: Grund samt Meldung des Trackers, der nächste Klick versucht es neu.</summary>
    [Test]
    procedure FailedFirstPageShowsTheReason;
    /// <summary>Weitere Seite gescheitert: Zeilen und „Ältere …“ bleiben, der Grund steht darunter.</summary>
    [Test]
    procedure FailedOlderPageKeepsTheRows;
    /// <summary>Ausnahme in der Abfrage zählt wie ein Fehler des Netzes.</summary>
    [Test]
    procedure ExceptionIsNetworkFailure;
    /// <summary>„Nur Felder“ ohne Zeile lädt höchstens drei ältere Seiten von selbst.</summary>
    [Test]
    procedure OnlyFieldsLooksBackThreePages;
    /// <summary>Kommt dabei eine Zeile, ist Schluss.</summary>
    [Test]
    procedure OnlyFieldsStopsAtTheFirstRow;
    /// <summary>Auch der Wechsel auf „Nur Felder“ sucht ältere Seiten, wenn sonst nichts zu sehen wäre.</summary>
    [Test]
    procedure FilterWithoutRowsLooksBack;
    /// <summary>Hintergrund, der sofort fertig ist, ändert am Ablauf nichts.</summary>
    [Test]
    procedure ImmediateBackgroundWorks;
    /// <summary>Unvollständiger Verlauf: Hinweis, auch nach weiteren Seiten.</summary>
    [Test]
    procedure TruncatedIsNoted;
    /// <summary>„Aktualisieren“ bei verdecktem Reiter fragt erst beim nächsten Zeigen.</summary>
    [Test]
    procedure HiddenRefreshWaits;
    /// <summary>„Aktualisieren“ bei sichtbarem Reiter fragt sofort von vorn; die laufende Abfrage verfällt.</summary>
    [Test]
    procedure VisibleRefreshStartsOver;
    /// <summary>Scheitert „Aktualisieren“, bleiben die bisherigen Zeilen mit dem Grund stehen.</summary>
    [Test]
    procedure FailedRefreshKeepsTheRows;
    /// <summary>„Abbrechen“ beim ersten Laden: Hinweis statt „wird geladen“, der nächste Klick lädt.</summary>
    [Test]
    procedure CancelFirstPage;
    /// <summary>„Abbrechen“ beim Suchen älterer Seiten: Es kommt keine weitere.</summary>
    [Test]
    procedure CancelOlderPages;
    /// <summary>Das versteckte Fenster hat die Abfrage abgebrochen: Ist es wieder zu sehen, lädt der Verlauf ohne
    /// Klick.</summary>
    [Test]
    procedure ShownAgainLoadsWhatWasCancelled;
    /// <summary>Wieder zu sehen, bevor der Abbruch ankommt: Es fragt gleich neu, die alte Antwort verfällt.
    /// </summary>
    [Test]
    procedure ShownAgainBeforeTheAnswer;
    /// <summary>Wieder zu sehen, und es fehlt nichts: Es wird nicht gefragt; eine Abfrage, die niemand abgebrochen
    /// hat, läuft weiter.</summary>
    [Test]
    procedure ShownAgainAsksOnlyIfNeeded;
    /// <summary>Ohne Token: keine Abfrage, der Grund steht im Reiter.</summary>
    [Test]
    procedure WithoutTokenNothingIsAsked;
    /// <summary>Kann der Anbieter keinen Verlauf, fehlt der Reiter.</summary>
    [Test]
    procedure ProviderWithoutHistoryHidesTheTab;
    /// <summary>issues.preview.history aus: kein Reiter, keine Abfrage, kein Token gelesen.</summary>
    [Test]
    procedure SettingHidesTheTab;
    /// <summary>Abgeschaltet, während ein Issue gezeigt wird: Der Stand bleibt stehen, gefragt wird nicht mehr.
    /// </summary>
    [Test]
    procedure SwitchedOffWhileShown;
    /// <summary>Neuer Inhalt des Fensters: Der bekannte Verlauf erscheint ohne Abfrage.</summary>
    [Test]
    procedure NewViewShowsTheKnownHistory;
    /// <summary>Startet der Hintergrund nicht, bleibt kein „wird geladen“ stehen.</summary>
    [Test]
    procedure RefusedRunIsRetried;
    /// <summary>Ohne Fenster geht nichts schief; eine späte Antwort bleibt im Speicher.</summary>
    [Test]
    procedure WorksWithoutWindow;
    /// <summary>Nach Stop erreicht nichts mehr Fenster oder Tracker.</summary>
    [Test]
    procedure NothingAfterStop;
  end;

implementation

uses
  Atlas.Core.Tracker.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.Preview;

const
  cMinutesPerDay = 24 * 60;
  cLoading = 'lädt';

type
  /// <summary>Gefälschter Anbieter: antwortet mit FAnswers.</summary>
  TFakeHistory = class(TInterfacedObject, IAtlasTrackerHistory)
  private
    /// <summary>Test mit den Antworten.</summary>
    FTests: TAtlasIdeIssueHistoryTests;
  public
    /// <summary>Fälschung, die bei ATests nachsieht.</summary>
    constructor Create(ATests: TAtlasIdeIssueHistoryTests);
    /// <inheritdoc/>
    function ReadHistory(const ACall: TAtlasTrackerCall; const AKey, ACursor: string;
      out APage: TAtlasIssueActivityPage): TAtlasTrackerWriteResult;
  end;

  /// <summary>Zugang, der Abbrüche zählt.</summary>
  TCancelTransport = class(TInterfacedObject, IAtlasCiTransport, IAtlasCiCancel)
  private
    /// <summary>Test, der zählt.</summary>
    FTests: TAtlasIdeIssueHistoryTests;
  public
    /// <summary>Fälschung, die bei ATests zählt.</summary>
    constructor Create(ATests: TAtlasIdeIssueHistoryTests);
    /// <inheritdoc/>
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    procedure Cancel;
  end;

  /// <summary>Gefälschter Reiter: schreibt mit, was er zeigen soll.</summary>
  TFakeHistoryView = class(TInterfacedObject, IAtlasIssueHistoryView)
  private
    /// <summary>Test, der mitschreibt.</summary>
    FTests: TAtlasIdeIssueHistoryTests;
    /// <summary>Wünsche an die Steuerung.</summary>
    FEvents: TAtlasIssueHistoryEvents;
  public
    /// <summary>Fälschung, die bei ATests mitschreibt.</summary>
    constructor Create(ATests: TAtlasIdeIssueHistoryTests);
    /// <inheritdoc/>
    procedure ShowLoading;
    /// <inheritdoc/>
    procedure ShowNote(const AText: string);
    /// <inheritdoc/>
    procedure ShowHistory(const AShown: TAtlasIssueHistoryShown);
    /// <inheritdoc/>
    function GetEvents: TAtlasIssueHistoryEvents;
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasIssueHistoryEvents);
  end;

  /// <summary>Gefälschter Inhalt des Fensters „Atlas-Issue“: Schalter, Reiter und Ereignisse, der Rest ist leer.
  /// </summary>
  TFakeView = class(TInterfacedObject, IAtlasIssueView)
  private
    /// <summary>Test mit Schaltern und Reiter.</summary>
    FTests: TAtlasIdeIssueHistoryTests;
    /// <summary>Inhalt des Reiters „Verlauf“.</summary>
    FHistory: IAtlasIssueHistoryView;
    /// <summary>Ereignisse des Fensters.</summary>
    FEvents: TAtlasIssueViewEvents;
  public
    /// <summary>Inhalt mit einem leeren Reiter „Verlauf“ für ATests.</summary>
    constructor Create(ATests: TAtlasIdeIssueHistoryTests);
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
    procedure ShowNotice(const AText: string);
    /// <inheritdoc/>
    function SetImage(const AUrl: string; const AData: TBytes): Boolean;
    /// <inheritdoc/>
    procedure SetHistory(ACanBack, ACanForward: Boolean);
    /// <inheritdoc/>
    procedure ShowSummary(const AShown: TAtlasIssueSummaryShown);
    /// <inheritdoc/>
    procedure CommentDone(const AError: string);
    /// <inheritdoc/>
    procedure BindComment(const AAssist: IAtlasCommentAssist);
    /// <inheritdoc/>
    procedure AddCommentDraft(const ADraft: string);
    /// <inheritdoc/>
    procedure ReplaceDescription(const AText: string);
    /// <inheritdoc/>
    function Parts: TAtlasIssueViewParts;
    /// <inheritdoc/>
    procedure SetFlag(AFlag: TAtlasIssueFlag; AValue: Boolean);
    /// <inheritdoc/>
    procedure SetRules(const ARules: IAtlasIssueViewRules);
    /// <inheritdoc/>
    function StatusText: string;
    /// <inheritdoc/>
    function ActiveTab: TAtlasIssueTab;
    /// <inheritdoc/>
    procedure SelectTab(ATab: TAtlasIssueTab);
    /// <inheritdoc/>
    function GetState: TAtlasIssueViewState;
    /// <inheritdoc/>
    function GetFlags: TAtlasIssueFlags;
    /// <inheritdoc/>
    function GetEvents: TAtlasIssueViewEvents;
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasIssueViewEvents);
  end;

{ TFakeHistory }

constructor TFakeHistory.Create(ATests: TAtlasIdeIssueHistoryTests);
begin
  inherited Create;
  FTests := ATests;
end;

function TFakeHistory.ReadHistory(const ACall: TAtlasTrackerCall; const AKey, ACursor: string;
  out APage: TAtlasIssueActivityPage): TAtlasTrackerWriteResult;
begin
  APage := Default(TAtlasIssueActivityPage);
  if FTests.FRaise then
  begin
    raise EInvalidOpException.Create('Abbruch');
  end;
  Assert.IsTrue((ACall.Transport <> nil) and (ACall.TimeoutMs > 0), 'Zugang und Zeitgrenze');
  Assert.IsTrue(Length(FTests.FAnswers) > 0, 'unerwartete Abfrage ' + AKey + '/' + ACursor);
  FTests.FAsked := FTests.FAsked + [AKey + '/' + ACursor];
  Result := FTests.FAnswers[0].Outcome;
  APage := FTests.FAnswers[0].Page;
  Delete(FTests.FAnswers, 0, 1);
end;

{ TCancelTransport }

constructor TCancelTransport.Create(ATests: TAtlasIdeIssueHistoryTests);
begin
  inherited Create;
  FTests := ATests;
end;

function TCancelTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  AStatus := 0;
  AText := '';
  AError := TAtlasCiFetchError.Network;
  Result := False;
end;

procedure TCancelTransport.Cancel;
begin
  Inc(FTests.FCancels);
end;

{ TFakeHistoryView }

constructor TFakeHistoryView.Create(ATests: TAtlasIdeIssueHistoryTests);
begin
  inherited Create;
  FTests := ATests;
end;

procedure TFakeHistoryView.ShowLoading;
begin
  FTests.FShown := FTests.FShown + [cLoading];
end;

procedure TFakeHistoryView.ShowNote(const AText: string);
begin
  FTests.FShown := FTests.FShown + ['Hinweis: ' + AText];
end;

procedure TFakeHistoryView.ShowHistory(const AShown: TAtlasIssueHistoryShown);
var
  mRow: TAtlasIssueActivityRow;
  mText: string;
begin
  mText := '';
  for mRow in AShown.Rows do
  begin
    mText := mText + mRow.After + ';';
  end;
  if AShown.OnlyFields then
  begin
    mText := mText + ' Felder';
  end;
  if AShown.HasOlder then
  begin
    mText := mText + ' älter';
  end;
  if AShown.Loading then
  begin
    mText := mText + ' lädt';
  end;
  if AShown.Note <> '' then
  begin
    mText := mText + ' (' + AShown.Note + ')';
  end;
  FTests.FLast := AShown;
  FTests.FShown := FTests.FShown + [mText];
end;

function TFakeHistoryView.GetEvents: TAtlasIssueHistoryEvents;
begin
  Result := FEvents;
end;

procedure TFakeHistoryView.SetEvents(const AEvents: TAtlasIssueHistoryEvents);
begin
  FEvents := AEvents;
end;

{ TFakeView }

constructor TFakeView.Create(ATests: TAtlasIdeIssueHistoryTests);
begin
  inherited Create;
  FTests := ATests;
  FHistory := TFakeHistoryView.Create(ATests);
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
end;

procedure TFakeView.ShowNotice(const AText: string);
begin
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

procedure TFakeView.BindComment(const AAssist: IAtlasCommentAssist);
begin
end;

procedure TFakeView.AddCommentDraft(const ADraft: string);
begin
end;

procedure TFakeView.ReplaceDescription(const AText: string);
begin
end;

function TFakeView.Parts: TAtlasIssueViewParts;
begin
  Result := Default(TAtlasIssueViewParts);
  Result.History := FHistory;
end;

procedure TFakeView.SetFlag(AFlag: TAtlasIssueFlag; AValue: Boolean);
begin
  if AValue then
  begin
    Include(FTests.FFlags, AFlag);
  end
  else
  begin
    Exclude(FTests.FFlags, AFlag);
  end;
end;

procedure TFakeView.SetRules(const ARules: IAtlasIssueViewRules);
begin
end;

function TFakeView.StatusText: string;
begin
  Result := '';
end;

function TFakeView.ActiveTab: TAtlasIssueTab;
begin
  // Wie im Fenster: Ein abgeschalteter Reiter ist nicht gewählt.
  Result := FTests.FTab;
  if (Result = TAtlasIssueTab.History) and not (TAtlasIssueFlag.History in FTests.FFlags) then
  begin
    Result := TAtlasIssueTab.Details;
  end;
end;

procedure TFakeView.SelectTab(ATab: TAtlasIssueTab);
begin
  FTests.FTab := ATab;
end;

function TFakeView.GetState: TAtlasIssueViewState;
begin
  Result := Default(TAtlasIssueViewState);
end;

function TFakeView.GetFlags: TAtlasIssueFlags;
begin
  Result := FTests.FFlags;
end;

function TFakeView.GetEvents: TAtlasIssueViewEvents;
begin
  Result := FEvents;
end;

procedure TFakeView.SetEvents(const AEvents: TAtlasIssueViewEvents);
begin
  FEvents := AEvents;
end;

{ TAtlasIdeIssueHistoryTests }

function TAtlasIdeIssueHistoryTests.Hooks: TAtlasIssueHistoryHooks;
begin
  Result.View :=
    function: IAtlasIssueView
    begin
      Result := FView;
    end;
  Result.Connect :=
    function(const ATarget: TAtlasTrackerTarget): TAtlasIssueHistorySource
    begin
      Result := Connect;
    end;
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := Start(AWork, ADone);
    end;
  Result.Now :=
    function: TDateTime
    begin
      Result := FNow;
    end;
end;

function TAtlasIdeIssueHistoryTests.Connect: TAtlasIssueHistorySource;
begin
  Inc(FConnects);
  Result := Default(TAtlasIssueHistorySource);
  if FWithHistory then
  begin
    Result.History := TFakeHistory.Create(Self);
  end;
  if FWithToken then
  begin
    Result.Transport := TCancelTransport.Create(Self);
  end;
end;

/// <summary>AJob ausführen: Eine Ausnahme der Abfrage fängt der Hintergrund, gemeldet wird trotzdem.</summary>
procedure RunJob(const AJob: TAtlasFakeHistoryJob);
begin
  try
    AJob.Work();
  except
    on EInvalidOpException do
    begin
      // Wie TAtlasIdeIssueContext.RunThen: nur ins Protokoll.
    end;
  end;
  AJob.Done();
end;

function TAtlasIdeIssueHistoryTests.Start(const AWork, ADone: TProc): Boolean;
var
  mJob: TAtlasFakeHistoryJob;
begin
  Result := not FRefuse;
  if not Result then
  begin
    Exit;
  end;
  mJob.Work := AWork;
  mJob.Done := ADone;
  if FAtOnce then
  begin
    RunJob(mJob);
  end
  else
  begin
    FJobs := FJobs + [mJob];
  end;
end;

procedure TAtlasIdeIssueHistoryTests.Finish;
var
  mJob: TAtlasFakeHistoryJob;
begin
  Assert.IsTrue(Length(FJobs) > 0, 'Abfrage gestartet');
  mJob := FJobs[0];
  Delete(FJobs, 0, 1);
  RunJob(mJob);
end;

procedure TAtlasIdeIssueHistoryTests.Select(const AKey: string);
begin
  FHistory.Select(GitHubTarget, AKey);
end;

procedure TAtlasIdeIssueHistoryTests.ClickTab(ATab: TAtlasIssueTab);
begin
  FTab := ATab;
  if ATab = TAtlasIssueTab.History then
  begin
    FView.Events.HistoryShown();
  end;
end;

function TAtlasIdeIssueHistoryTests.Wishes: TAtlasIssueHistoryEvents;
begin
  Result := FView.Parts.History.Events;
end;

procedure TAtlasIdeIssueHistoryTests.UseSetting(AValue: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.IssuesPreviewHistory := AValue;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TAtlasIdeIssueHistoryTests.Answer(const AItems: TArray<TAtlasIssueActivity>; const ACursor: string);
var
  mAnswer: TAtlasFakeHistoryAnswer;
begin
  mAnswer := Default(TAtlasFakeHistoryAnswer);
  mAnswer.Outcome := TAtlasTrackerWriteResult.Ok;
  mAnswer.Page.Items := AItems;
  mAnswer.Page.Cursor := ACursor;
  FAnswers := FAnswers + [mAnswer];
end;

procedure TAtlasIdeIssueHistoryTests.Fail(AError: TAtlasCiFetchError; const AMessage: string);
var
  mAnswer: TAtlasFakeHistoryAnswer;
begin
  mAnswer := Default(TAtlasFakeHistoryAnswer);
  mAnswer.Outcome := TAtlasTrackerWriteResult.Failed(AError, 0, AMessage);
  FAnswers := FAnswers + [mAnswer];
end;

function TAtlasIdeIssueHistoryTests.Field(const AValue: string; AMinutes: Integer): TAtlasIssueActivity;
begin
  Result := Default(TAtlasIssueActivity);
  Result.Kind := TAtlasIssueActivityKind.Field;
  Result.Field := 'State';
  Result.Time := FNow - AMinutes / cMinutesPerDay;
  Result.Author := TAtlasTrackerUser.Create('anna', 'Anna Muster');
  SetLength(Result.Added, 1);
  Result.Added[0] := AValue;
end;

function TAtlasIdeIssueHistoryTests.Comment(const AText: string; AMinutes: Integer): TAtlasIssueActivity;
begin
  Result := Field(AText, AMinutes);
  Result.Kind := TAtlasIssueActivityKind.Comment;
  Result.Field := '';
end;

function TAtlasIdeIssueHistoryTests.LastShown: string;
begin
  Result := '';
  if Length(FShown) > 0 then
  begin
    Result := FShown[High(FShown)];
  end;
end;

function TAtlasIdeIssueHistoryTests.Asked: string;
begin
  Result := string.Join(' ', FAsked);
end;

procedure TAtlasIdeIssueHistoryTests.Setup;
begin
  FSettings := TAtlasSettings.Source;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  UseSetting(True);
  FTab := TAtlasIssueTab.History;
  FFlags := [];
  FConnects := 0;
  FCancels := 0;
  FWithHistory := True;
  FWithToken := True;
  FRefuse := False;
  FAtOnce := False;
  FRaise := False;
  FNow := EncodeDate(2026, 12, 22) + 0.5;
  FView := TFakeView.Create(Self);
  FHistory := TAtlasIdeIssueHistory.Create(Hooks);
  FKeep := FHistory;
  FHistory.Wire(FView);
end;

procedure TAtlasIdeIssueHistoryTests.TearDown;
begin
  FHistory.Stop;
  FJobs := nil;
  FView := nil;
  FHistory := nil;
  FKeep := nil;
  FAnswers := nil;
  FAsked := nil;
  FShown := nil;
  FLast := Default(TAtlasIssueHistoryShown);
  TAtlasSettings.Use(FSettings);
  FSettings := Default(TAtlasSettingsSource);
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIdeIssueHistoryTests.LoadsWhenTheTabIsShown;
begin
  FTab := TAtlasIssueTab.Details;
  Assert.IsTrue(TAtlasIssueFlag.History in FFlags, 'Reiter ist da');
  Select('#7');
  Assert.IsTrue(TAtlasIssueFlag.History in FFlags, 'Reiter bleibt');
  Assert.AreEqual(0, Integer(Length(FJobs)), 'verdeckt fragt niemand');
  Assert.AreEqual('', LastShown);
  ClickTab(TAtlasIssueTab.History);
  Assert.AreEqual(1, Integer(Length(FJobs)));
  Assert.AreEqual(cLoading, LastShown);
  Answer([Field('Offen', 5)], '');
  Finish;
  Assert.AreEqual('Offen;', LastShown);
  Assert.AreEqual(Double(FNow), Double(FLast.Now), 1E-9, 'Uhr');
  ClickTab(TAtlasIssueTab.Details);
  ClickTab(TAtlasIssueTab.History);
  Assert.AreEqual(0, Integer(Length(FJobs)), 'der Verlauf ist schon da');
  Assert.AreEqual('Offen;', LastShown);
  Assert.AreEqual('#7/', Asked);
end;

procedure TAtlasIdeIssueHistoryTests.VisibleTabFollowsTheIssue;
begin
  Select('#7');
  Assert.AreEqual(cLoading, LastShown);
  Answer([Field('Offen', 5)], '');
  Finish;
  Select('#8');
  Assert.AreEqual(cLoading, LastShown, 'nicht der Verlauf des vorigen');
  Answer([Field('Fertig', 1)], '');
  Finish;
  Assert.AreEqual('Fertig;', LastShown);
  Assert.AreEqual('#7/ #8/', Asked);
end;

procedure TAtlasIdeIssueHistoryTests.FailureShowsNothingOfThePreviousIssue;
begin
  Select('#7');
  Answer([Field('Offen', 5)], 'c1');
  Finish;
  Select('#8');
  Fail(TAtlasCiFetchError.Network, '');
  Finish;
  Assert.AreEqual('Hinweis: Tracker nicht erreichbar.', LastShown);
  Wishes.Older();
  Assert.AreEqual(0, Integer(Length(FJobs)), 'auch nicht die Stelle der nächsten Seite');
end;

procedure TAtlasIdeIssueHistoryTests.OutdatedAnswerIsDropped;
begin
  Select('#7');
  Select('#8');
  Assert.AreEqual(1, FCancels, 'die alte Abfrage bricht ab');
  Assert.AreEqual(2, Integer(Length(FJobs)));
  Answer([Field('Offen', 5)], 'c1');
  Finish;
  Assert.AreEqual(cLoading, LastShown, 'Antwort zu #7 zählt nicht');
  Answer([Field('Fertig', 1)], '');
  Finish;
  Assert.AreEqual('Fertig;', LastShown);
end;

procedure TAtlasIdeIssueHistoryTests.SameIssueKeepsTheHistory;
begin
  Select('#7');
  Select('#7');
  Assert.AreEqual(1, Integer(Length(FJobs)), 'läuft schon');
  Fail(TAtlasCiFetchError.Network, '');
  Finish;
  Select('#7');
  Assert.AreEqual(1, Integer(Length(FJobs)), 'noch ein Versuch');
  Answer([Field('Offen', 5)], '');
  Finish;
  Select('#7');
  Assert.AreEqual(0, Integer(Length(FJobs)));
  Assert.AreEqual('Offen;', LastShown);
end;

procedure TAtlasIdeIssueHistoryTests.FilterAsksNothing;
begin
  Select('#7');
  Answer([Comment('Passt.', 1), Field('Offen', 5)], 'c1');
  Finish;
  Assert.AreEqual('Passt.;Offen; älter', LastShown);
  Wishes.Filter(True);
  Assert.AreEqual('Offen; Felder älter', LastShown);
  Wishes.Filter(False);
  Assert.AreEqual('Passt.;Offen; älter', LastShown);
  Wishes.Filter(True);
  Assert.AreEqual(0, Integer(Length(FJobs)), 'nur gerechnet');
  Select('#8');
  Answer([Comment('Danke', 1), Field('Fertig', 2)], '');
  Finish;
  Assert.AreEqual('Fertig; Felder', LastShown, 'die Wahl gilt weiter');
end;

procedure TAtlasIdeIssueHistoryTests.OlderAppends;
begin
  Select('#7');
  Answer([Field('Fertig', 1), Field('Offen', 5)], 'c1');
  Finish;
  Wishes.Older();
  Assert.AreEqual('Fertig;Offen; älter lädt', LastShown, 'die Zeilen bleiben stehen');
  // Inzwischen kam oben ein Eintrag dazu: Der letzte der ersten Seite steht auch auf der zweiten.
  Answer([Field('Offen', 5), Field('Offen', 9), Comment('Offen', 9)], '');
  Finish;
  Assert.AreEqual('Fertig;Offen;Offen;Offen;', LastShown);
  Assert.AreEqual('#7/ #7/c1', Asked);
end;

procedure TAtlasIdeIssueHistoryTests.OlderRunsOnce;
begin
  Select('#7');
  Wishes.Older();
  Assert.AreEqual(1, Integer(Length(FJobs)), 'die erste Seite lädt noch');
  Answer([Field('Fertig', 1)], 'c1');
  Finish;
  Wishes.Older();
  Wishes.Older();
  Assert.AreEqual(1, Integer(Length(FJobs)));
  Answer([Field('Offen', 5)], '');
  Finish;
  Wishes.Older();
  Assert.AreEqual(0, Integer(Length(FJobs)), 'es gibt keine ältere Seite');
end;

procedure TAtlasIdeIssueHistoryTests.FailedFirstPageShowsTheReason;
begin
  Select('#7');
  Fail(TAtlasCiFetchError.NotFound, 'Not Found');
  Finish;
  Assert.AreEqual('Hinweis: Issue #7 nicht gefunden. Antwort des Trackers: Not Found', LastShown);
  Assert.AreEqual(0, Integer(Length(FJobs)), 'nichts von selbst');
  ClickTab(TAtlasIssueTab.History);
  Assert.AreEqual(cLoading, LastShown);
  Answer([Field('Offen', 5)], '');
  Finish;
  Assert.AreEqual('Offen;', LastShown);
end;

procedure TAtlasIdeIssueHistoryTests.FailedOlderPageKeepsTheRows;
begin
  Select('#7');
  Answer([Field('Fertig', 1)], 'c1');
  Finish;
  Wishes.Older();
  Fail(TAtlasCiFetchError.Network, '');
  Finish;
  Assert.AreEqual('Fertig; älter (Tracker nicht erreichbar.)', LastShown);
  Wishes.Older();
  Assert.AreEqual('Fertig; älter lädt', LastShown, 'neuer Versuch ohne alten Grund');
  Answer([Field('Offen', 5)], '');
  Finish;
  Assert.AreEqual('Fertig;Offen;', LastShown);
  Assert.AreEqual('#7/ #7/c1 #7/c1', Asked);
end;

procedure TAtlasIdeIssueHistoryTests.ExceptionIsNetworkFailure;
begin
  Select('#7');
  FRaise := True;
  Finish;
  Assert.AreEqual('Hinweis: Tracker nicht erreichbar.', LastShown);
end;

procedure TAtlasIdeIssueHistoryTests.OnlyFieldsLooksBackThreePages;
const
  cNoFields = ' Felder älter (In den geladenen Einträgen hat sich kein Feld geändert.)';
begin
  Wishes.Filter(True);
  Select('#7');
  Answer([Comment('1', 1)], 'c1');
  Answer([Comment('2', 2)], 'c2');
  Answer([Comment('3', 3)], 'c3');
  Answer([Comment('4', 4)], 'c4');
  Finish;
  Assert.AreEqual(cLoading, LastShown, '„Noch keine Änderungen“ wäre falsch');
  Finish;
  Finish;
  Finish;
  Assert.AreEqual(0, Integer(Length(FJobs)), 'nach drei weiteren Seiten ist Schluss');
  Assert.AreEqual('#7/ #7/c1 #7/c2 #7/c3', Asked);
  Assert.AreEqual(cNoFields, LastShown);
  Wishes.Older();
  Answer([Comment('5', 5)], 'c5');
  Finish;
  Assert.AreEqual(1, Integer(Length(FJobs)), 'ein Klick sucht wieder weiter');
end;

procedure TAtlasIdeIssueHistoryTests.OnlyFieldsStopsAtTheFirstRow;
begin
  Wishes.Filter(True);
  Select('#7');
  Answer([Comment('1', 1)], 'c1');
  Answer([Comment('2', 2), Field('Offen', 3)], 'c2');
  Finish;
  Finish;
  Assert.AreEqual(0, Integer(Length(FJobs)));
  Assert.AreEqual('Offen; Felder älter', LastShown);
end;

procedure TAtlasIdeIssueHistoryTests.FilterWithoutRowsLooksBack;
begin
  Select('#7');
  Answer([Comment('1', 1)], 'c1');
  Finish;
  Assert.AreEqual('1; älter', LastShown);
  Wishes.Filter(True);
  Assert.AreEqual(1, Integer(Length(FJobs)));
  Fail(TAtlasCiFetchError.Network, '');
  Finish;
  Assert.AreEqual(' Felder älter (Tracker nicht erreichbar.)', LastShown);
  Assert.AreEqual(0, Integer(Length(FJobs)), 'nach einem Fehler nicht von selbst weiter');
  Wishes.Filter(False);
  Assert.AreEqual(0, Integer(Length(FJobs)));
end;

procedure TAtlasIdeIssueHistoryTests.ImmediateBackgroundWorks;
begin
  FAtOnce := True;
  Wishes.Filter(True);
  Answer([Comment('1', 1)], 'c1');
  Answer([Comment('2', 2)], 'c2');
  Answer([Field('Offen', 3)], '');
  Select('#7');
  Assert.AreEqual('#7/ #7/c1 #7/c2', Asked);
  Assert.AreEqual('Offen; Felder', LastShown);
end;

procedure TAtlasIdeIssueHistoryTests.TruncatedIsNoted;
const
  cNote = '(Der Verlauf ist unvollständig: Es gibt mehr Einträge, als Atlas liest, die neuesten können fehlen.)';
begin
  Select('#7');
  Answer([Field('Fertig', 1)], 'c1');
  FAnswers[0].Page.Truncated := True;
  Finish;
  Assert.AreEqual('Fertig; älter ' + cNote, LastShown);
  Wishes.Older();
  Answer([Field('Offen', 5)], '');
  Finish;
  Assert.AreEqual('Fertig;Offen; ' + cNote, LastShown);
end;

procedure TAtlasIdeIssueHistoryTests.HiddenRefreshWaits;
begin
  FHistory.Refresh;
  Assert.AreEqual(0, Integer(Length(FJobs)), 'noch kein Issue');
  Select('#7');
  Answer([Field('Offen', 5)], '');
  Finish;
  ClickTab(TAtlasIssueTab.Details);
  FHistory.Refresh;
  Assert.AreEqual(0, Integer(Length(FJobs)));
  ClickTab(TAtlasIssueTab.History);
  Assert.AreEqual(cLoading, LastShown);
  Answer([Field('Fertig', 1), Field('Offen', 5)], '');
  Finish;
  Assert.AreEqual('Fertig;Offen;', LastShown);
end;

procedure TAtlasIdeIssueHistoryTests.VisibleRefreshStartsOver;
begin
  Select('#7');
  Answer([Field('Offen', 5)], 'c1');
  Finish;
  Wishes.Older();
  FHistory.Refresh;
  Assert.AreEqual(1, FCancels);
  Assert.AreEqual(2, Integer(Length(FJobs)));
  Answer([Field('Neu', 9)], '');
  Finish;
  Assert.AreEqual(cLoading, LastShown, 'die ältere Seite zählt nicht mehr');
  Answer([Field('Fertig', 1), Field('Offen', 5)], '');
  Finish;
  Assert.AreEqual('Fertig;Offen;', LastShown);
  Assert.AreEqual('#7/ #7/c1 #7/', Asked);
end;

procedure TAtlasIdeIssueHistoryTests.FailedRefreshKeepsTheRows;
begin
  Select('#7');
  Answer([Field('Offen', 5)], '');
  Finish;
  FHistory.Refresh;
  Fail(TAtlasCiFetchError.Network, '');
  Finish;
  Assert.AreEqual('Offen; (Tracker nicht erreichbar.)', LastShown);
  ClickTab(TAtlasIssueTab.History);
  Assert.AreEqual(1, Integer(Length(FJobs)), 'der Stand ist noch alt');
end;

procedure TAtlasIdeIssueHistoryTests.CancelFirstPage;
begin
  Select('#7');
  FHistory.Cancel;
  Assert.AreEqual(1, FCancels);
  Fail(TAtlasCiFetchError.Cancelled, '');
  Finish;
  Assert.AreEqual('Hinweis: Laden abgebrochen. „Aktualisieren“ lädt den Verlauf.', LastShown);
  FHistory.Cancel;
  Assert.AreEqual(1, FCancels, 'nichts läuft');
  ClickTab(TAtlasIssueTab.History);
  Assert.AreEqual(cLoading, LastShown);
end;

procedure TAtlasIdeIssueHistoryTests.CancelOlderPages;
begin
  Select('#7');
  Answer([Field('Offen', 5)], 'c1');
  Finish;
  Wishes.Older();
  FHistory.Cancel;
  Fail(TAtlasCiFetchError.Cancelled, '');
  Finish;
  Assert.AreEqual('Offen; älter', LastShown);
  // Kann der Zugang nicht abbrechen, kommt die Seite noch an; weitere holt sie nicht nach.
  Wishes.Filter(True);
  Select('#8');
  FHistory.Cancel;
  Answer([Comment('1', 1)], 'c1');
  Finish;
  Assert.AreEqual(0, Integer(Length(FJobs)));
end;

procedure TAtlasIdeIssueHistoryTests.ShownAgainLoadsWhatWasCancelled;
begin
  Select('#7');
  FHistory.Cancel;
  Fail(TAtlasCiFetchError.Cancelled, '');
  Finish;
  FHistory.CatchUp;
  Assert.AreEqual(cLoading, LastShown);
  Answer([Field('Offen', 5)], '');
  Finish;
  Assert.AreEqual('Offen;', LastShown);
end;

procedure TAtlasIdeIssueHistoryTests.ShownAgainBeforeTheAnswer;
begin
  Select('#7');
  FHistory.Cancel;
  FHistory.CatchUp;
  Assert.AreEqual(2, Integer(Length(FJobs)));
  Fail(TAtlasCiFetchError.Cancelled, '');
  Finish;
  Assert.AreEqual(cLoading, LastShown, 'die abgebrochene Abfrage zählt nicht mehr');
  Answer([Field('Offen', 5)], '');
  Finish;
  Assert.AreEqual('Offen;', LastShown);
end;

procedure TAtlasIdeIssueHistoryTests.ShownAgainAsksOnlyIfNeeded;
begin
  FHistory.CatchUp;
  Assert.AreEqual(0, Integer(Length(FJobs)), 'noch kein Issue');
  Select('#7');
  FHistory.CatchUp;
  Assert.AreEqual(1, Integer(Length(FJobs)), 'läuft weiter');
  Assert.AreEqual(0, FCancels);
  Answer([Field('Offen', 5)], 'c1');
  Finish;
  FHistory.CatchUp;
  Wishes.Older();
  FHistory.Cancel;
  FHistory.CatchUp;
  Fail(TAtlasCiFetchError.Cancelled, '');
  Finish;
  Assert.AreEqual('Offen; älter', LastShown);
  ClickTab(TAtlasIssueTab.Details);
  FHistory.Refresh;
  FHistory.CatchUp;
  Assert.AreEqual(0, Integer(Length(FJobs)), 'der Reiter ist verdeckt');
end;

procedure TAtlasIdeIssueHistoryTests.WithoutTokenNothingIsAsked;
begin
  FWithToken := False;
  Select('#7');
  Assert.IsTrue(TAtlasIssueFlag.History in FFlags, 'der Reiter sagt, was fehlt');
  Assert.AreEqual(0, Integer(Length(FJobs)));
  Assert.AreEqual('Hinweis: Kein Zugang zum Tracker oder Token abgelehnt.', LastShown);
  FWithToken := True;
  FHistory.Refresh;
  Answer([Field('Offen', 5)], '');
  Finish;
  Assert.AreEqual('Offen;', LastShown, 'Token inzwischen eingetragen');
end;

procedure TAtlasIdeIssueHistoryTests.ProviderWithoutHistoryHidesTheTab;
begin
  FWithHistory := False;
  Select('#7');
  Assert.IsFalse(TAtlasIssueFlag.History in FFlags);
  FHistory.Refresh;
  Assert.AreEqual(0, Integer(Length(FJobs)));
  Assert.AreEqual('', LastShown);
  FWithHistory := True;
  Select('#8');
  Assert.IsTrue(TAtlasIssueFlag.History in FFlags, 'anderer Tracker');
end;

procedure TAtlasIdeIssueHistoryTests.SettingHidesTheTab;
begin
  UseSetting(False);
  Assert.IsFalse(TAtlasIdeIssueHistory.Active);
  FHistory.Wire(FView);
  Assert.IsFalse(TAtlasIssueFlag.History in FFlags);
  Select('#7');
  FHistory.Shown;
  FHistory.Refresh;
  Assert.IsFalse(TAtlasIssueFlag.History in FFlags);
  Assert.AreEqual(0, Integer(Length(FJobs)));
  Assert.AreEqual(0, FConnects, 'auch kein Zugriff auf das Token');
  UseSetting(True);
  Assert.IsTrue(TAtlasIdeIssueHistory.Active);
  Select('#8');
  Assert.IsTrue(TAtlasIssueFlag.History in FFlags, 'ab dem nächsten Issue');
end;

procedure TAtlasIdeIssueHistoryTests.SwitchedOffWhileShown;
begin
  Select('#7');
  Answer([Comment('1', 1)], 'c1');
  Finish;
  UseSetting(False);
  FConnects := 0;
  Wishes.Older();
  Assert.AreEqual('1; älter', LastShown);
  Wishes.Filter(True);
  FHistory.Refresh;
  Assert.IsTrue(TAtlasIssueFlag.History in FFlags, 'der Reiter bleibt bis zum nächsten Issue');
  Assert.AreEqual(0, Integer(Length(FJobs)));
  Assert.AreEqual(0, FConnects);
end;

procedure TAtlasIdeIssueHistoryTests.NewViewShowsTheKnownHistory;
begin
  Select('#7');
  Answer([Field('Offen', 5)], '');
  Finish;
  FView := TFakeView.Create(Self);
  FTab := TAtlasIssueTab.Details;
  FFlags := [];
  FHistory.Wire(FView);
  Assert.IsTrue(TAtlasIssueFlag.History in FFlags);
  FShown := nil;
  ClickTab(TAtlasIssueTab.History);
  Assert.AreEqual('Offen;', LastShown);
  Assert.AreEqual(0, Integer(Length(FJobs)));
end;

procedure TAtlasIdeIssueHistoryTests.RefusedRunIsRetried;
begin
  FRefuse := True;
  Select('#7');
  Assert.AreEqual('Hinweis: ', LastShown);
  FRefuse := False;
  ClickTab(TAtlasIssueTab.History);
  Answer([Field('Offen', 5)], '');
  Finish;
  Assert.AreEqual('Offen;', LastShown);
end;

procedure TAtlasIdeIssueHistoryTests.WorksWithoutWindow;
var
  mView: IAtlasIssueView;
begin
  Select('#7');
  mView := FView;
  FView := nil;
  Answer([Field('Offen', 5)], '');
  Finish;
  FHistory.Refresh;
  Select('#8');
  Assert.AreEqual(0, Integer(Length(FJobs)), 'ohne Fenster fragt niemand');
  Assert.AreEqual(cLoading, LastShown);
  FView := mView;
  ClickTab(TAtlasIssueTab.History);
  Assert.AreEqual(1, Integer(Length(FJobs)));
end;

procedure TAtlasIdeIssueHistoryTests.NothingAfterStop;
var
  mCount, mConnects: Integer;
begin
  Select('#7');
  Answer([Field('Offen', 5)], 'c1');
  Finish;
  Wishes.Older();
  mCount := Length(FShown);
  mConnects := FConnects;
  FHistory.Stop;
  Assert.AreEqual(1, FCancels, 'laufende Abfrage abgebrochen');
  Answer([Field('Neu', 9)], '');
  Finish;
  Wishes.Older();
  Wishes.Filter(True);
  ClickTab(TAtlasIssueTab.History);
  Select('#8');
  FHistory.Refresh;
  FHistory.Cancel;
  FHistory.CatchUp;
  FFlags := [];
  FHistory.Wire(FView);
  FHistory.Stop;
  Assert.AreEqual(mCount, Integer(Length(FShown)), 'nichts gezeigt');
  Assert.AreEqual(mConnects, FConnects, 'nichts gefragt');
  Assert.AreEqual(0, Integer(Length(FJobs)));
  Assert.IsFalse(TAtlasIssueFlag.History in FFlags);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssueHistoryTests);

end.
