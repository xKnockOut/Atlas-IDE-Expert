/// <summary>Tests zur Steuerung des Fensters „Atlas-Issue“ (Atlas.IDE.Tracker.Issues.Internals.IssuePreview): Stimmen
/// und
/// Reaktionen (#2457) vom Öffnen des Issues bis zum Neuladen nach einem Klick.</summary>
/// <remarks>Fenster, Rechte und Antworten des Trackers sind Ersatz im Speicher; Laden, Zwischenspeicher, Sperren und
/// Schreiben laufen wie in der IDE im Hintergrund. Was jeder Klick im Einzelnen darf, steht in den Tests zu
/// IssueReactions.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssuePreview.Tests;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IssuePreview,
  Atlas.IDE.Tracker.Issues.Internals.IssueReactions.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.IssueView.TestSupport;

type
  /// <summary>Zugang, der die Abfragen von Feldleiste und Verlauf zählt; Schreiben gelingt, Lesen findet nichts.
  /// </summary>
  TCountingTransport = class(TInterfacedObject, IAtlasCiTransport, IAtlasCiSend)
  strict private
    /// <summary>Abfragen der Felder; der Hintergrund zählt.</summary>
    FFieldReads: Integer;
    /// <summary>Abfragen des Verlaufs; der Hintergrund zählt.</summary>
    FHistoryReads: Integer;
  public
    /// <inheritdoc/>
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer; out AResponse: TAtlasCiResponse): Boolean;
    /// <summary>Stand „Felder/Verlauf“, etwa „1/0“.</summary>
    function Reads: string;
  end;

  /// <summary>Stimmen und Reaktionen am geöffneten Fenster.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssuePreviewReactionsTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FSettings: TAtlasSettingsSource;
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Nimmt Stimmen und Reaktionen an und schreibt sie mit.</summary>
    FReactions: TFakeReactionsTracker;
    /// <summary>Teilansicht der Stimmen und Reaktionen.</summary>
    FReactionsView: TFakeReactionsView;
    /// <summary>Fehlende Rechte.</summary>
    FRights: TAskedRights;
    /// <summary>Inhalt des Fensters.</summary>
    FView: IAtlasIssueView;
    /// <summary>Dasselbe Fenster wie FView, für die Texte aus ShowError; gehalten von FView.</summary>
    FFakeView: TFakeIssueView;
    /// <summary>Prüfling.</summary>
    FPreview: TAtlasIdeIssuePreview;
    /// <summary>Hält Anbieter, Teilansichten, Rechte und Prüfling.</summary>
    FKeep: TArray<IInterface>;
    /// <summary>Zählt die Abfragen, wenn ein Test ihn setzt; gehalten von FNetRef.</summary>
    FNet: TCountingTransport;
    /// <summary>Hält FNet.</summary>
    FNetRef: IAtlasCiTransport;
    /// <summary>Es gibt ein Token.</summary>
    FWithToken: Boolean;
    /// <summary>Der Tracker antwortet auf die Frage nach dem Issue.</summary>
    FOnline: Boolean;
    /// <summary>Der Tracker liefert die Kommentare mit; sonst weiß er nicht, ob man abgestimmt hat.</summary>
    FWithComments: Boolean;
    /// <summary>Gemeldete Zahlen der Stimmen („ATL-12=7“), jede mit „|“ am Ende.</summary>
    FVoteCounts: string;
    /// <summary>Wie oft das Issue gelesen wurde.</summary>
    FReads: Integer;
    /// <summary>Zu, solange der Tracker mit der Antwort wartet.</summary>
    FGate: TEvent;
    /// <summary>Issue AKey von anna mit 6 Stimmen; False ohne Verbindung.</summary>
    function Answer(const AKey: string; out ADetails: TAtlasTrackerDetails): Boolean;
    /// <summary>Zugang mit dem Token, nil ohne.</summary>
    function Transport: IAtlasCiTransport;
    /// <summary>Fenster mit den Teilansichten öffnen.</summary>
    procedure OpenWindow;
    /// <summary>Prüfling anlegen und anmelden.</summary>
    procedure StartPreview;
    /// <summary>Nachrichten zustellen, bis AReached gilt.</summary>
    procedure WaitFor(const AReached: TFunc<Boolean>; const AWhat: string);
    /// <summary>ATL-12 öffnen und warten, bis die Stimme frei ist.</summary>
    procedure ShowLoaded;
    /// <summary>Warten, bis das Fenster das Issue AKey zeigt.</summary>
    procedure WaitForIssue(const AKey: string);
  public
    /// <summary>Offenes Fenster, Tracker erreichbar, Token vorhanden, alle Rechte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Hält den Prüfling an und stellt Einstellungen, Sprache und Fenster wieder her.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gelesen sind Stimme und Reaktion frei, vorher nicht.</summary>
    [Test]
    procedure ReadIssueIsFree;
    /// <summary>Kennt die Antwort die eigene Stimme nicht, zeigt das Fenster die gemerkte (#4333).</summary>
    [Test]
    procedure KnownOwnVoteStaysShown;
    /// <summary>Ein Klick geht an den Tracker, danach liest die Vorschau das Issue neu; „Meine Issues“ erfährt die neue
    /// Zahl.</summary>
    [Test]
    procedure ClickWritesAndReadsAgain;
    /// <summary>Während ein anderes Issue schon gewählt ist und wartet, kommt der Klick am bisherigen zurück: Das
    /// Neuladen verdrängt die Wahl nicht.</summary>
    [Test]
    procedure ReadingAgainKeepsTheNextIssue;
    /// <summary>Ohne das Recht zum Kommentieren ist nur das Reagieren gesperrt, mit dem Autor in der Frage; gelesene
    /// Rechte geben es frei.</summary>
    [Test]
    procedure CommentRightLocksReacting;
    /// <summary>Ohne Token gesperrt; ein eingetragenes wirkt am offenen Fenster, sobald die Dienste es
    /// melden.</summary>
    [Test]
    procedure MissingTokenLocks;
    /// <summary>Ohne Verbindung nennt die Sperre den Grund des Ladens.</summary>
    [Test]
    procedure FailedReadLocksWithTheReason;
    /// <summary>Ein geändertes Tag steht auch in Feldleiste und Verlauf: Beide lesen neu.</summary>
    [Test]
    procedure WrittenTagRefreshesFieldsAndHistory;
    /// <summary>Solange das gewählte Issue lädt, gehören die Verknüpfungen zum noch gezeigten: Der Klick bleibt in
    /// dessen Projekt.</summary>
    [Test]
    procedure LinkOpensInTheShownProject;
    /// <summary>#4630: Scheitert das Neuladen nach dem Anlegen einer Unteraufgabe, erscheint die Meldung
    /// nicht über dem nächsten Issue.</summary>
    [Test]
    procedure SubtaskNoticeStaysAtItsIssue;
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.Contract.Development,
  Atlas.IDE.Tracker.Issues.Contract.Links,
  Atlas.IDE.Tracker.Issues.Contract.Reactions,
  Atlas.IDE.Tracker.Issues.Contract.ReactionsView,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

type
  /// <summary>Antwort auf die Frage nach einem Issue; False ohne Verbindung.</summary>
  TIssueAnswer = reference to function(const AKey: string; out ADetails: TAtlasTrackerDetails): Boolean;

  /// <summary>YouTrack mit einem festen Issue; Stimmen und Reaktionen gehen an einen Ersatz.</summary>
  TOneIssueTracker = class(TAtlasYouTrackTracker, IAtlasTrackerProvider, IAtlasTrackerReactions,
    IAtlasTrackerLinkWriter)
  private
    /// <summary>Liefert das Issue.</summary>
    FAnswer: TIssueAnswer;
    /// <summary>Nimmt Stimmen und Reaktionen an.</summary>
    FWriter: IAtlasTrackerReactions;
  public
    /// <summary>AAnswer liefert das Issue, AWriter schreibt.</summary>
    constructor Create(const AAnswer: TIssueAnswer; const AWriter: IAtlasTrackerReactions);
    /// <summary>Das feste Issue statt einer Abfrage.</summary>
    function Details(const ACall: TAtlasTrackerCall; const AKey: string; AComments: Boolean;
      out ADetails: TAtlasTrackerDetails; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function ReactionNames: TArray<string>;
    /// <inheritdoc/>
    function Vote(const ACall: TAtlasTrackerCall; const AKey: string; AOn: Boolean): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function React(const ACall: TAtlasTrackerCall; const AKey: string; const AComment: TAtlasTrackerComment;
      const AReaction: TAtlasTrackerReaction; AOn: Boolean): TAtlasTrackerWriteResult;
    /// <summary>Gelingt immer; die Unteraufgabe heißt ATL-99.</summary>
    function CreateSubtask(const ACall: TAtlasTrackerCall; const AParentKey, ATitle, ADescription: string;
      out AKey: string; out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Dialoge zu Verknüpfungen: nur „Unteraufgabe anlegen“ bestätigt.</summary>
  TSubtaskDialogs = class(TInterfacedObject, IAtlasLinkDialogs)
  public
    /// <inheritdoc/>
    function Subtask(const AParentKey, AProject: string; out ATitle, ADescription: string): Boolean;
    /// <inheritdoc/>
    function LinkIssue(const AKey: string; const AForm: TAtlasLinkKeyForm; out AKind: TAtlasTrackerLinkKind;
      out AOtherKey: string): Boolean;
    /// <inheritdoc/>
    function AskBlocked(const ABlockers: TArray<TAtlasTrackerLink>): TAtlasBlockedChoice;
    /// <inheritdoc/>
    function AskSprint(const AKey, ATitle: string; const ASprint: TAtlasTrackerSprintRef;
      out ADontAsk: Boolean): TAtlasSprintAnswer;
  end;

  /// <summary>Reiter „Entwicklung“, der nichts zeigt.</summary>
  TNoDevelopmentView = class(TInterfacedObject, IAtlasIssueDevelopmentView)
  private
    /// <summary>Ereignisse der Steuerung.</summary>
    FEvents: TAtlasIssueDevelopmentEvents;
  public
    /// <inheritdoc/>
    procedure ShowLoading;
    /// <inheritdoc/>
    procedure ShowNote(const AText: string);
    /// <inheritdoc/>
    procedure ShowDevelopment(const ADevelopment: TAtlasIssueDevelopment; const ATrackerNote, AVcsNote: string);
    /// <inheritdoc/>
    procedure ShowDiff(const ATitle: string; const ALines: TArray<string>);
    /// <inheritdoc/>
    function GetDevelopment: TAtlasIssueDevelopment;
    /// <inheritdoc/>
    function GetHasDevelopment: Boolean;
    /// <inheritdoc/>
    function GetEvents: TAtlasIssueDevelopmentEvents;
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasIssueDevelopmentEvents);
  end;

  /// <summary>Checkliste, die nichts zeigt.</summary>
  TNoChecklistView = class(TInterfacedObject, IAtlasIssueChecklistView)
  public
    /// <inheritdoc/>
    procedure ShowTests(const AShown: TAtlasChecklistTestsShown);
    /// <inheritdoc/>
    procedure Reveal;
    /// <inheritdoc/>
    procedure RevealAcceptance;
  end;

  /// <summary>Offenes Fenster, das seinen Inhalt gleich bei der Anmeldung anbindet.</summary>
  TWiredIssueWindow = class(TFakeIssueWindow, IAtlasIssueWindow)
  private
    /// <summary>Bindet den Inhalt an.</summary>
    FOnView: TProc<IAtlasIssueView>;
  public
    /// <summary>Merkt sich AOnView.</summary>
    procedure Prepare(const AOnView: TProc<IAtlasIssueView>);
    /// <summary>Löst die Steuerung.</summary>
    procedure Release;
    /// <summary>Zeigt den Inhalt; beim ersten Mal bindet ihn die Steuerung an.</summary>
    function Show: IAtlasIssueView;
  end;

{ TCountingTransport }

function TCountingTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  if AUrl.Contains('/activities') then
  begin
    TInterlocked.Increment(FHistoryReads);
  end
  else if AUrl.Contains('/api/issues/ATL-12?') then
  begin
    TInterlocked.Increment(FFieldReads);
  end;
  AStatus := 404;
  AText := '';
  AError := TAtlasCiFetchError.None;
  Result := True;
end;

function TCountingTransport.Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer;
  out AResponse: TAtlasCiResponse): Boolean;
begin
  AResponse := TAtlasCiResponse.Failed(TAtlasCiFetchError.None);
  AResponse.Status := 200;
  Result := True;
end;

function TCountingTransport.Reads: string;
begin
  Result := IntToStr(TInterlocked.Add(FFieldReads, 0)) + '/' + IntToStr(TInterlocked.Add(FHistoryReads, 0));
end;

{ TOneIssueTracker }

constructor TOneIssueTracker.Create(const AAnswer: TIssueAnswer; const AWriter: IAtlasTrackerReactions);
begin
  inherited Create;
  FAnswer := AAnswer;
  FWriter := AWriter;
end;

function TOneIssueTracker.Details(const ACall: TAtlasTrackerCall; const AKey: string; AComments: Boolean;
  out ADetails: TAtlasTrackerDetails; out AError: TAtlasCiFetchError): Boolean;
begin
  AError := TAtlasCiFetchError.Network;
  Result := FAnswer(AKey, ADetails);
end;

function TOneIssueTracker.ReactionNames: TArray<string>;
begin
  Result := FWriter.ReactionNames;
end;

function TOneIssueTracker.Vote(const ACall: TAtlasTrackerCall; const AKey: string;
  AOn: Boolean): TAtlasTrackerWriteResult;
begin
  Result := FWriter.Vote(ACall, AKey, AOn);
end;

function TOneIssueTracker.React(const ACall: TAtlasTrackerCall; const AKey: string;
  const AComment: TAtlasTrackerComment; const AReaction: TAtlasTrackerReaction; AOn: Boolean): TAtlasTrackerWriteResult;
begin
  Result := FWriter.React(ACall, AKey, AComment, AReaction, AOn);
end;

function TOneIssueTracker.CreateSubtask(const ACall: TAtlasTrackerCall; const AParentKey, ATitle,
  ADescription: string; out AKey: string; out AError: TAtlasCiFetchError): Boolean;
begin
  AKey := 'ATL-99';
  AError := TAtlasCiFetchError.None;
  Result := True;
end;

{ TSubtaskDialogs }

function TSubtaskDialogs.Subtask(const AParentKey, AProject: string; out ATitle, ADescription: string): Boolean;
begin
  ATitle := 'Teil';
  ADescription := '';
  Result := True;
end;

function TSubtaskDialogs.LinkIssue(const AKey: string; const AForm: TAtlasLinkKeyForm;
  out AKind: TAtlasTrackerLinkKind; out AOtherKey: string): Boolean;
begin
  AKind := Default(TAtlasTrackerLinkKind);
  AOtherKey := '';
  Result := False;
end;

function TSubtaskDialogs.AskBlocked(const ABlockers: TArray<TAtlasTrackerLink>): TAtlasBlockedChoice;
begin
  Result := Default(TAtlasBlockedChoice);
end;

function TSubtaskDialogs.AskSprint(const AKey, ATitle: string; const ASprint: TAtlasTrackerSprintRef;
  out ADontAsk: Boolean): TAtlasSprintAnswer;
begin
  ADontAsk := False;
  Result := Default(TAtlasSprintAnswer);
end;

{ TNoDevelopmentView }

procedure TNoDevelopmentView.ShowLoading;
begin
  // zeigt nichts
end;

procedure TNoDevelopmentView.ShowNote(const AText: string);
begin
  // zeigt nichts
end;

procedure TNoDevelopmentView.ShowDevelopment(const ADevelopment: TAtlasIssueDevelopment; const ATrackerNote,
  AVcsNote: string);
begin
  // zeigt nichts
end;

procedure TNoDevelopmentView.ShowDiff(const ATitle: string; const ALines: TArray<string>);
begin
  // zeigt nichts
end;

function TNoDevelopmentView.GetDevelopment: TAtlasIssueDevelopment;
begin
  Result := Default(TAtlasIssueDevelopment);
end;

function TNoDevelopmentView.GetHasDevelopment: Boolean;
begin
  Result := False;
end;

function TNoDevelopmentView.GetEvents: TAtlasIssueDevelopmentEvents;
begin
  Result := FEvents;
end;

procedure TNoDevelopmentView.SetEvents(const AEvents: TAtlasIssueDevelopmentEvents);
begin
  FEvents := AEvents;
end;

{ TNoChecklistView }

procedure TNoChecklistView.ShowTests(const AShown: TAtlasChecklistTestsShown);
begin
  // zeigt nichts
end;

procedure TNoChecklistView.RevealAcceptance;
begin
  // zeigt nichts
end;

procedure TNoChecklistView.Reveal;
begin
  // zeigt nichts
end;

{ TWiredIssueWindow }

procedure TWiredIssueWindow.Prepare(const AOnView: TProc<IAtlasIssueView>);
begin
  FOnView := AOnView;
end;

procedure TWiredIssueWindow.Release;
begin
  FOnView := nil;
end;

function TWiredIssueWindow.Show: IAtlasIssueView;
var
  mWire: TProc<IAtlasIssueView>;
begin
  Result := inherited Show;
  mWire := FOnView;
  FOnView := nil;
  if Assigned(mWire) then
  begin
    mWire(Result);
  end;
end;

{ TAtlasIssuePreviewReactionsTests }

function TAtlasIssuePreviewReactionsTests.Answer(const AKey: string; out ADetails: TAtlasTrackerDetails): Boolean;
const
  cTimeoutMs = 10000;
begin
  FGate.WaitFor(cTimeoutMs);
  ADetails := TAtlasTrackerDetails.Empty;
  ADetails.Key := AKey;
  ADetails.Author := 'anna';
  ADetails.Votes.Known := True;
  ADetails.Votes.Count := 6;
  ADetails.CommentsLoaded := FWithComments;
  Result := FOnline;
  Inc(FReads);
end;

function TAtlasIssuePreviewReactionsTests.Transport: IAtlasCiTransport;
begin
  Result := FNetRef;
  if FWithToken and (FNet = nil) then
  begin
    Result := TNotFoundTransport.Create;
  end;
end;

procedure TAtlasIssuePreviewReactionsTests.OpenWindow;
var
  mView: TFakeIssueView;
  mParts: TAtlasIssueViewParts;
  mWindows: TAtlasTrackerWindows;
begin
  FReactionsView := TFakeReactionsView.Create;
  mParts := Default(TAtlasIssueViewParts);
  mParts.Reactions := FReactionsView;
  mParts.Checklist := TNoChecklistView.Create;
  mParts.Development := TNoDevelopmentView.Create;
  mView := TFakeIssueView.Create;
  FFakeView := mView;
  FView := mView;
  mView.UseParts(mParts);
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Issue := TWiredIssueWindow.Create(FView);
  mWindows.Links := TSubtaskDialogs.Create;
  TTrackerTestEnvironment.Use(mWindows);
end;

procedure TAtlasIssuePreviewReactionsTests.StartPreview;
var
  mHooks: TAtlasIssuePreviewHooks;
  mProvider: IAtlasTrackerProvider;
begin
  mProvider := TOneIssueTracker.Create(Answer, FReactions);
  mHooks := Default(TAtlasIssuePreviewHooks);
  mHooks.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mProvider;
    end;
  mHooks.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := Transport;
    end;
  mHooks.Rights := FRights;
  mHooks.Votes :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; ACount: Integer)
    begin
      FVoteCounts := FVoteCounts + AKey + '=' + IntToStr(ACount) + '|';
    end;
  FPreview := TAtlasIdeIssuePreview.Create(mHooks, '', TTrackerTestEnvironment.Current);
  FKeep := FKeep + [IInterface(FPreview)];
  FPreview.Start;
end;

procedure TAtlasIssuePreviewReactionsTests.Setup;
begin
  FSettings := TAtlasSettings.Source;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  FWithToken := True;
  FOnline := True;
  FWithComments := True;
  FReads := 0;
  FVoteCounts := '';
  FGate := TEvent.Create(nil, True, True, '');
  FReactions := TFakeReactionsTracker.Create;
  FRights := TAskedRights.Create([]);
  FKeep := [IInterface(FReactions), IInterface(FRights)];
  OpenWindow;
  StartPreview;
end;

procedure TAtlasIssuePreviewReactionsTests.TearDown;
begin
  FGate.SetEvent;
  if FPreview <> nil then
  begin
    FPreview.Stop;
  end;
  CheckSynchronize;
  FPreview := nil;
  FFakeView := nil;
  FView := nil;
  FReactionsView := nil;
  FNet := nil;
  FNetRef := nil;
  FReactions := nil;
  FRights := nil;
  FVoteCounts := '';
  FKeep := nil;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  TAtlasSettings.Use(FSettings);
  FSettings := Default(TAtlasSettingsSource);
  TAtlasStrings.Language := FLanguage;
  FreeAndNil(FGate);
end;

procedure TAtlasIssuePreviewReactionsTests.WaitFor(const AReached: TFunc<Boolean>; const AWhat: string);
const
  cTimeoutMs = 10000;
  cStepMs = 10;
var
  mDeadline: TAtlasDeadline;
begin
  mDeadline := TAtlasDeadline.After(cTimeoutMs);
  while not AReached() and not mDeadline.Reached do
  begin
    CheckSynchronize(cStepMs);
  end;
  Assert.IsTrue(AReached(), AWhat);
end;

procedure TAtlasIssuePreviewReactionsTests.ShowLoaded;
begin
  FPreview.Show(YouTrackTarget, 'ATL-12');
  WaitFor(
    function: Boolean
    begin
      Result := FReactionsView.Rules.Shown and (FReactionsView.Rules.VoteLock = '');
    end, 'Issue gelesen');
end;

procedure TAtlasIssuePreviewReactionsTests.WaitForIssue(const AKey: string);
begin
  WaitFor(
    function: Boolean
    begin
      Result := FView.State.HasDetails and (FView.State.Details.Key = AKey);
    end, AKey);
end;

procedure TAtlasIssuePreviewReactionsTests.ReadIssueIsFree;
begin
  FPreview.Show(YouTrackTarget, 'ATL-12');
  Assert.AreEqual('Wird geladen …', FReactionsView.Rules.VoteLock, 'noch nicht gelesen');
  ShowLoaded;
  Assert.AreEqual('', FReactionsView.Rules.ReactLock);
  Assert.AreEqual(6, FView.State.Details.Votes.Count);
end;

procedure TAtlasIssuePreviewReactionsTests.KnownOwnVoteStaysShown;
var
  mCached: TAtlasTrackerDetails;
begin
  mCached := TAtlasTrackerDetails.Empty;
  mCached.Key := 'ATL-12';
  mCached.Votes.Known := True;
  mCached.Votes.Count := 5;
  mCached.Votes.Own := True;
  mCached.Fetched := TAtlasIdeIssueContext.NowUtc;
  FPreview.Parts.Context.Cache.Put(YouTrackTarget, mCached);
  FWithComments := False;
  ShowLoaded;
  Assert.AreEqual(6, FView.State.Details.Votes.Count, 'frische Zahl');
  Assert.IsTrue(FView.State.Details.Votes.Own, 'gemerkte Stimme');
end;

procedure TAtlasIssuePreviewReactionsTests.ClickWritesAndReadsAgain;
var
  mEvents: TAtlasIssueReactionsEvents;
begin
  ShowLoaded;
  mEvents := FReactionsView.GetEvents;
  mEvents.Vote(True);
  Assert.AreEqual('7*|', FReactionsView.Shown, 'zählt sofort');
  WaitFor(
    function: Boolean
    begin
      Result := FReads = 2;
    end, 'neu gelesen');
  Assert.AreEqual('stimmen ATL-12|', FReactions.Calls);
  Assert.StartsWith('ATL-12=6|ATL-12=7|', FVoteCounts);
end;

procedure TAtlasIssuePreviewReactionsTests.ReadingAgainKeepsTheNextIssue;
var
  mEvents: TAtlasIssueReactionsEvents;
begin
  ShowLoaded;
  // Ohne Antwort lädt das Issue neu, und die Fehlerzeile zeigt, dass der Klick zurück ist.
  FReactions.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Timeout, 0, '');
  FGate.ResetEvent;
  FPreview.Refresh;
  FPreview.Show(YouTrackTarget, 'ATL-13');
  mEvents := FReactionsView.GetEvents;
  mEvents.Vote(True);
  WaitFor(
    function: Boolean
    begin
      Result := FFakeView.Notices <> nil;
    end, 'Klick zurück');
  FGate.SetEvent;
  WaitForIssue('ATL-13');
end;

procedure TAtlasIssuePreviewReactionsTests.CommentRightLocksReacting;
begin
  FRights.Denied := [TAtlasTrackerRight.Comment];
  ShowLoaded;
  Assert.AreEqual('Comment ATL-12 anna', FReactionsView.Rules.ReactLock);
  FRights.Denied := [];
  FPreview.UpdateWrite;
  Assert.AreEqual('', FReactionsView.Rules.ReactLock, 'Rechte gelesen');
end;

procedure TAtlasIssuePreviewReactionsTests.MissingTokenLocks;
begin
  ShowLoaded;
  FWithToken := False;
  FPreview.UpdateWrite;
  Assert.AreEqual(TAtlasReactionMessages.Text(TAtlasReactionMessageId.NoToken), FReactionsView.Rules.VoteLock);
  FWithToken := True;
  FPreview.UpdateWrite;
  Assert.AreEqual('', FReactionsView.Rules.VoteLock);
end;

procedure TAtlasIssuePreviewReactionsTests.FailedReadLocksWithTheReason;
begin
  FOnline := False;
  FPreview.Show(YouTrackTarget, 'ATL-12');
  WaitFor(
    function: Boolean
    begin
      Result := FReactionsView.Rules.VoteLock =
        TAtlasIssueMessages.FetchError(TAtlasCiFetchError.Network, 'ATL-12');
    end, 'Grund des Ladens');
  Assert.IsFalse(FView.State.HasDetails);
end;

procedure TAtlasIssuePreviewReactionsTests.WrittenTagRefreshesFieldsAndHistory;
var
  mEvents: TAtlasIssueViewEvents;
begin
  FNet := TCountingTransport.Create;
  FNetRef := FNet;
  ShowLoaded;
  FView.SelectTab(TAtlasIssueTab.History);
  mEvents := FView.GetEvents;
  mEvents.Shown();
  WaitFor(
    function: Boolean
    begin
      Result := FNet.Reads = '1/1';
    end, 'Felder und Verlauf gelesen');
  mEvents.Tag(TAtlasIssueTagRequest.Create(TAtlasIssueTagWish.Remove, TAtlasIssueTag.Create('6-5', 'wichtig', '', '')));
  WaitFor(
    function: Boolean
    begin
      Result := FNet.Reads = '2/2';
    end, 'nach dem Tag beides neu gelesen');
end;

procedure TAtlasIssuePreviewReactionsTests.LinkOpensInTheShownProject;
var
  mEvents: TAtlasIssueViewEvents;
  mOther: TAtlasTrackerTarget;
  mLink: TAtlasTrackerLink;
begin
  ShowLoaded;
  mOther := YouTrackTarget;
  mOther.Project := 'KASSE';
  FGate.ResetEvent;
  FPreview.Show(mOther, 'KASSE-7');
  Assert.AreEqual('KASSE', FPreview.Parts.Context.Current.Target.Project, 'gewählt, noch ohne Antwort');
  mLink := Default(TAtlasTrackerLink);
  mLink.Key := 'ATL-5';
  mLink.Local := True;
  mEvents := FView.GetEvents;
  mEvents.OpenLink(mLink);
  FGate.SetEvent;
  WaitForIssue('ATL-5');
  Assert.AreEqual(YouTrackTarget.Project, FPreview.Parts.Context.Current.Target.Project);
end;

procedure TAtlasIssuePreviewReactionsTests.SubtaskNoticeStaysAtItsIssue;
var
  mEvents: TAtlasIssueViewEvents;
begin
  ShowLoaded;
  FOnline := False;
  mEvents := FView.GetEvents;
  mEvents.CreateSubtask();
  WaitFor(
    function: Boolean
    begin
      Result := FView.State.Stale.Contains(TAtlasIssueMessages.FetchError(TAtlasCiFetchError.Network, 'ATL-12'));
    end, 'Neuladen gescheitert');
  FOnline := True;
  FPreview.Show(YouTrackTarget, 'ATL-13');
  WaitForIssue('ATL-13');
  Assert.AreEqual('', FView.State.Stale);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssuePreviewReactionsTests);

end.
