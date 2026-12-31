/// <summary>Tests zum Buchungsdialog der Zeiterfassung (TAtlasIdeTimeBooking): Anbieten, Buchen als Arbeitszeit oder
/// Kommentar, Verwerfen, Sperre und „Offene Zeitbuchungen …“.</summary>
/// <remarks>Den Reiter „Woche“ prüft Atlas.IDE.Tracker.Issues.Internals.TimeBooking.Tests.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.TimeBooking.Offer.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Prompts,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek,
  Atlas.IDE.Tracker.Issues.SyncBench.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.TimeBooking,
  Atlas.IDE.Tracker.Issues.Internals.TimeClock,
  Atlas.IDE.Tracker.Issues.Internals.TimeStore;

type
  /// <summary>Buchungsdialog ohne Fenster: bucht Item, wenn Books gesetzt ist, und antwortet mit Decision.</summary>
  TScriptedTimeDialog = class(TInterfacedObject, IAtlasTimeDialogs, IAtlasTimeBookView)
  strict private
    /// <summary>Anfrage des letzten Aufrufs.</summary>
    FRequest: TAtlasTimeRequest;
    /// <summary>So oft gezeigt.</summary>
    FShown: Integer;
    /// <summary>Arbeitstypen vom Tracker.</summary>
    FWorkTypes: string;
    /// <summary>Zeiterfassung im Projekt aus.</summary>
    FTrackingOff: Boolean;
    /// <summary>Prüfung auf „Zeiterfassung aus“.</summary>
    FOffCheck: TAtlasTimeOffCheck;
    /// <summary>Grund der Sperre.</summary>
    FLock: string;
    /// <summary>Ergebnis der letzten Buchung.</summary>
    FBooked: TAtlasTrackerWriteResult;
  public
    /// <summary>„Buchen“ drücken.</summary>
    Books: Boolean;
    /// <summary>Gebuchte Zeit.</summary>
    Item: TAtlasTrackerWorkItem;
    /// <summary>Entscheidung im Dialog.</summary>
    Decision: TAtlasTimeDecision;
    /// <summary>Läuft, solange der Dialog offen ist; nil ohne.</summary>
    WhileOpen: TProc;
    /// <summary>Aktion in der Liste der offenen Buchungen, stets am ersten Eintrag.</summary>
    ListAction: TAtlasTimeListAction;
    /// <summary>Leert die Vorgaben.</summary>
    procedure Clear;
    /// <inheritdoc/>
    function Book(const ARequest: TAtlasTimeRequest; const AOnBook: TAtlasTimeBookEvent;
      const APrepare: TAtlasTimeBookPrepared; out AItem: TAtlasTrackerWorkItem): TAtlasTimeDecision;
    /// <inheritdoc/>
    function ChooseOpen(const AItems: TArray<TAtlasTimeOpen>; const AWeek: TAtlasTimeWeekOpen;
      out AIndex: Integer): TAtlasTimeListAction;
    /// <inheritdoc/>
    procedure SetWorkTypes(const ATypes: TArray<string>);
    /// <inheritdoc/>
    procedure SetTrackingOff;
    /// <inheritdoc/>
    procedure SetOffCheck(const ACheck: TAtlasTimeOffCheck);
    /// <inheritdoc/>
    procedure SetLock(const AReason: string);
    /// <summary>Anfrage des letzten Aufrufs.</summary>
    property Request: TAtlasTimeRequest read FRequest;
    /// <summary>So oft gezeigt.</summary>
    property Shown: Integer read FShown;
    /// <summary>Arbeitstypen vom Tracker, durch Komma getrennt.</summary>
    property WorkTypes: string read FWorkTypes;
    /// <summary>Zeiterfassung im Projekt aus.</summary>
    property TrackingOff: Boolean read FTrackingOff;
    /// <summary>Prüfung auf „Zeiterfassung aus“.</summary>
    property OffCheck: TAtlasTimeOffCheck read FOffCheck;
    /// <summary>Grund der Sperre.</summary>
    property Lock: string read FLock;
    /// <summary>Ergebnis der letzten Buchung.</summary>
    property Booked: TAtlasTrackerWriteResult read FBooked;
  end;

  /// <summary>85 Minuten zu ATL-7 liegen in time.json.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTimeBookingOfferTests = class(TTrackerSyncBench)
  private
    FFolder: string;
    FClock: TAtlasTimeClock;
    FStore: TAtlasTimeStore;
    FBooking: TAtlasIdeTimeBooking;
    /// <summary>Hält FBooking.</summary>
    FBookingRef: IInterface;
    FDialog: TScriptedTimeDialog;
    /// <summary>Hält FDialog.</summary>
    FDialogRef: IAtlasTimeDialogs;
    FPrompts: IAtlasTrackerPrompts;
    /// <summary>Antwort auf die Rückfrage vor dem Verwerfen.</summary>
    FAgrees: Boolean;
    /// <summary>Rechte des Token; nil = alles erlaubt.</summary>
    FDenied: Boolean;
    /// <summary>So oft wurde Zeit abgezogen.</summary>
    FSettled: Integer;
    /// <summary>Zeiterfassung mit den aktuellen Rechten neu anlegen.</summary>
    procedure Restart;
    /// <summary>Dialoge anmelden, mit AWithVcs auch die Versionsverwaltung mit einem Commit.</summary>
    procedure UseWindows(AWithVcs: Boolean);
    /// <summary>Offene Sekunden zu ATL-7.</summary>
    function OpenSeconds: Integer;
  public
    /// <summary>Zeit eintragen, Dialog anmelden.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Anhalten, Datei löschen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gebucht: an den Tracker, Meldung, die Zeit ist abgezogen.</summary>
    [Test]
    procedure BookedTimeIsSettled;
    /// <summary>Später: Die Zeit bleibt; verworfen: abgezogen ohne Buchung.</summary>
    [Test]
    procedure LaterKeepsAndDiscardDrops;
    /// <summary>Ohne Arbeitszeit im Tracker (GitHub) geht der Aufwand als Kommentar hinaus.</summary>
    [Test]
    procedure GitHubBooksAsComment;
    /// <summary>Der offene Dialog bekommt die Arbeitstypen und die Prüfung auf „Zeiterfassung aus“.</summary>
    [Test]
    procedure DialogGetsWorkTypes;
    /// <summary>Zeiterfassung im Projekt aus: Der Dialog sperrt „Buchen“.</summary>
    [Test]
    procedure DialogLocksWhenTrackingIsOff;
    /// <summary>Die Beschreibung kommt aus den Commits des Branches.</summary>
    [Test]
    procedure DescriptionComesFromCommits;
    /// <summary>Ohne Recht zum Buchen kein Dialog von selbst, nur eine Zeile; von Hand geöffnet nennt er den
    /// Grund.</summary>
    [Test]
    procedure MissingRightIsNamed;
    /// <summary>„Offene Zeitbuchungen …“: Buchen öffnet den Dialog, Verwerfen fragt vorher.</summary>
    [Test]
    procedure OpenListBooksOrDiscards;
    /// <summary>Zu wenig Zeit, kein Issue, ausgeschaltet oder angehalten: kein Dialog.</summary>
    [Test]
    procedure NothingToOffer;
    /// <summary>Während der Dialog offen ist, öffnet sich kein zweiter; angehalten bucht er nicht mehr.</summary>
    [Test]
    procedure StoppedWhileOpenBooksNothing;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TempFolder,
  Atlas.Tests.Wait,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  /// <summary>Erfasste Zeit: 85 Minuten.</summary>
  cSeconds = 85 * 60;

type
  /// <summary>Rückfragen, die der Test beantwortet.</summary>
  TOfferPrompts = class(TInterfacedObject, IAtlasTrackerPrompts)
  strict private
    /// <summary>Test, der antwortet.</summary>
    FTests: TAtlasTimeBookingOfferTests;
  public
    /// <summary>Antwortet für ATests.</summary>
    constructor Create(ATests: TAtlasTimeBookingOfferTests);
    /// <inheritdoc/>
    function Confirm(const AText: string): Boolean;
    /// <inheritdoc/>
    function ConfirmRisk(const AText: string): Boolean;
    /// <inheritdoc/>
    procedure Inform(const AText: string);
    /// <inheritdoc/>
    procedure Warn(const AText: string);
    /// <inheritdoc/>
    function AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
    /// <inheritdoc/>
    function AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean;
    /// <inheritdoc/>
    function AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
    /// <inheritdoc/>
    function CopyText(const AText: string): Boolean;
  end;

/// <summary>Issue ATL-7.</summary>
function TimeIssue: TAtlasTimeIssue;
begin
  Result := TAtlasTimeIssue.Create(YouTrackTarget.Provider, YouTrackTarget.Url, YouTrackTarget.Project, 'ATL-7');
end;

{ TOfferPrompts }

constructor TOfferPrompts.Create(ATests: TAtlasTimeBookingOfferTests);
begin
  inherited Create;
  FTests := ATests;
end;

function TOfferPrompts.Confirm(const AText: string): Boolean;
begin
  FTests.FSaid := FTests.FSaid + AText + '|';
  Result := FTests.FAgrees;
end;

function TOfferPrompts.ConfirmRisk(const AText: string): Boolean;
begin
  Result := False;
end;

procedure TOfferPrompts.Inform(const AText: string);
begin
  FTests.FSaid := FTests.FSaid + AText + '|';
end;

procedure TOfferPrompts.Warn(const AText: string);
begin
  FTests.FSaid := FTests.FSaid + AText + '|';
end;

function TOfferPrompts.AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
begin
  Result := False;
end;

function TOfferPrompts.AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean;
begin
  Result := False;
end;

function TOfferPrompts.AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
begin
  Result := False;
end;

function TOfferPrompts.CopyText(const AText: string): Boolean;
begin
  Result := False;
end;

{ TScriptedTimeDialog }

procedure TScriptedTimeDialog.Clear;
begin
  WhileOpen := nil;
  FOffCheck := nil;
  FRequest := Default(TAtlasTimeRequest);
  Item := Default(TAtlasTrackerWorkItem);
end;

function TScriptedTimeDialog.Book(const ARequest: TAtlasTimeRequest; const AOnBook: TAtlasTimeBookEvent;
  const APrepare: TAtlasTimeBookPrepared; out AItem: TAtlasTrackerWorkItem): TAtlasTimeDecision;
var
  mAnswered: Boolean;
begin
  Inc(FShown);
  FRequest := ARequest;
  APrepare(Self);
  if Assigned(WhileOpen) then
  begin
    WhileOpen();
  end;
  if Books then
  begin
    mAnswered := False;
    AOnBook(Item,
      procedure(const AResult: TAtlasTrackerWriteResult)
      begin
        FBooked := AResult;
        mAnswered := True;
      end);
    Assert.IsTrue(TTestWait.Synchronized(
      function: Boolean
      begin
        Result := mAnswered;
      end), 'Ergebnis von „Buchen“');
  end;
  AItem := Item;
  Result := Decision;
end;

function TScriptedTimeDialog.ChooseOpen(const AItems: TArray<TAtlasTimeOpen>; const AWeek: TAtlasTimeWeekOpen;
  out AIndex: Integer): TAtlasTimeListAction;
begin
  AIndex := 0;
  Result := ListAction;
end;

procedure TScriptedTimeDialog.SetWorkTypes(const ATypes: TArray<string>);
begin
  FWorkTypes := string.Join(',', ATypes);
end;

procedure TScriptedTimeDialog.SetTrackingOff;
begin
  FTrackingOff := True;
end;

procedure TScriptedTimeDialog.SetOffCheck(const ACheck: TAtlasTimeOffCheck);
begin
  FOffCheck := ACheck;
end;

procedure TScriptedTimeDialog.SetLock(const AReason: string);
begin
  FLock := AReason;
end;

{ TAtlasTimeBookingOfferTests }

procedure TAtlasTimeBookingOfferTests.Setup;
var
  mSettings: TAtlasPluginSettings;
begin
  Open;
  mSettings := Values('');
  PutSetting(mSettings, 'IssuesTimeTracking', True);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
  TTrackerTestEnvironment.Install(TAtlasTrackerLocalFiles.Create, nil);
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-timeoffer-' + TGUID.NewGuid.ToString);
  ForceDirectories(FFolder);
  FClock := TAtlasTimeClock.Create(
    function: TDateTime
    begin
      Result := Now;
    end, 10);
  FStore := TAtlasTimeStore.Create(TPath.Combine(FFolder, 'time.json'), FClock, nil, TTrackerTestEnvironment.Files);
  FStore.SetTotal(TimeIssue, cSeconds, Date);
  FDialog := TScriptedTimeDialog.Create;
  FDialogRef := FDialog;
  FDialog.Item := TAtlasTrackerWorkItem.Create(85, Date, 'Test', 'Parser');
  FPrompts := TOfferPrompts.Create(Self);
  FAgrees := False;
  FDenied := False;
  FSettled := 0;
  UseWindows(False);
  Restart;
end;

procedure TAtlasTimeBookingOfferTests.TearDown;
begin
  FBooking.Stop;
  FBooking := nil;
  FBookingRef := nil;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  FDialog.Clear;
  FDialog := nil;
  FDialogRef := nil;
  FPrompts := nil;
  FreeAndNil(FStore);
  FreeAndNil(FClock);
  TTrackerTestEnvironment.Uninstall;
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
  Close;
end;

procedure TAtlasTimeBookingOfferTests.Restart;
var
  mHooks: TAtlasTimeBookingHooks;
begin
  if FBooking <> nil then
  begin
    FBooking.Stop;
  end;
  mHooks := Default(TAtlasTimeBookingHooks);
  if FDenied then
  begin
    mHooks.Rights := TDeniedRights.Create([TAtlasTrackerRight.LogTime]);
  end;
  mHooks.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := FProvider;
    end;
  mHooks.Report :=
    procedure(AText: string)
    begin
      FSaid := FSaid + AText + '|';
    end;
  mHooks.Settled :=
    procedure
    begin
      Inc(FSettled);
    end;
  FBooking := TAtlasIdeTimeBooking.Create(FSync, mHooks, FStore, TTrackerTestEnvironment.Current);
  FBookingRef := FBooking;
end;

procedure TAtlasTimeBookingOfferTests.UseWindows(AWithVcs: Boolean);
var
  mWindows: TAtlasTrackerWindows;
begin
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Time := FDialogRef;
  mWindows.Prompts := FPrompts;
  if AWithVcs then
  begin
    mWindows.Services.Vcs :=
      function: IAtlasVcsService
      begin
        Result := TOneCommitService.Create;
      end;
  end;
  TTrackerTestEnvironment.Use(mWindows);
end;

function TAtlasTimeBookingOfferTests.OpenSeconds: Integer;
begin
  FStore.Flush;
  Result := Integer(FStore.SavedTotal(TimeIssue));
end;

procedure TAtlasTimeBookingOfferTests.BookedTimeIsSettled;
begin
  FDialog.Books := True;
  FDialog.Decision := TAtlasTimeDecision.Booked;
  FBooking.Offer(TimeIssue, '', '', '');
  Assert.IsTrue(FDialog.Booked.Succeeded);
  Assert.AreEqual(Int64(cSeconds), FDialog.Request.Seconds);
  Assert.AreEqual(Ord(TAtlasTimeBookMode.WorkItem), Ord(FDialog.Request.Mode));
  Assert.IsTrue(FTracker.TakeLog.Contains('ATL-7 85 min Parser|'));
  Assert.AreEqual('Atlas: 1 h 25 min auf ATL-7 gebucht.|', FSaid);
  Assert.AreEqual(0, OpenSeconds);
  Assert.AreEqual(1, FSettled);
end;

procedure TAtlasTimeBookingOfferTests.LaterKeepsAndDiscardDrops;
begin
  FDialog.Decision := TAtlasTimeDecision.Later;
  FBooking.Offer(TimeIssue, '', '', '');
  Assert.AreEqual(cSeconds, OpenSeconds);
  FDialog.Decision := TAtlasTimeDecision.Discarded;
  FBooking.Offer(TimeIssue, '', '', '');
  Assert.AreEqual(0, OpenSeconds);
  Assert.AreEqual('', FSaid, 'ohne Meldung');
end;

procedure TAtlasTimeBookingOfferTests.GitHubBooksAsComment;
var
  mTransport: TFakePostTransport;
  mIssue: TAtlasTimeIssue;
begin
  mTransport := TFakePostTransport.Create;
  FTransport := mTransport;
  mTransport.AnswerPost('', 201, '{}');
  FProvider := ProviderNamed(TAtlasTrackerTarget.cGitHub);
  FDialog.Books := True;
  FDialog.Item := TAtlasTrackerWorkItem.Create(85, Date, '', 'Parser');
  mIssue := TAtlasTimeIssue.Create(GitHubTarget.Provider, GitHubTarget.Url, GitHubTarget.Project, '#7');
  FStore.SetTotal(mIssue, cSeconds, Date);
  FBooking.Offer(mIssue, '', '', '');
  Assert.AreEqual(Ord(TAtlasTimeBookMode.Comment), Ord(FDialog.Request.Mode));
  Assert.IsTrue(FDialog.Booked.Succeeded);
  Assert.AreEqual(1, Integer(Length(mTransport.Bodies)));
  Assert.AreEqual('{"body":"Aufwand: 1 h 25 min\n\nParser"}', mTransport.Bodies[0]);
end;

procedure TAtlasTimeBookingOfferTests.DialogGetsWorkTypes;
begin
  FDialog.WhileOpen :=
    procedure
    begin
      Assert.IsTrue(TTestWait.Synchronized(
        function: Boolean
        begin
          Result := FDialog.WorkTypes <> '';
        end), 'Arbeitstypen');
    end;
  FBooking.Offer(TimeIssue, '', '', '');
  Assert.AreEqual('Test', FDialog.WorkTypes);
  Assert.IsFalse(FDialog.TrackingOff);
  Assert.IsTrue(FDialog.OffCheck(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 409, '')));
  Assert.IsFalse(FDialog.OffCheck(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, '')));
end;

procedure TAtlasTimeBookingOfferTests.DialogLocksWhenTrackingIsOff;
begin
  FTracker.Time.Enabled := False;
  FDialog.WhileOpen :=
    procedure
    begin
      Assert.IsTrue(TTestWait.Synchronized(
        function: Boolean
        begin
          Result := FDialog.TrackingOff;
        end), 'Zeiterfassung aus');
    end;
  FBooking.Offer(TimeIssue, '', '', '');
  Assert.AreEqual(1, FDialog.Shown);
end;

procedure TAtlasTimeBookingOfferTests.DescriptionComesFromCommits;
begin
  FBooking.Offer(TimeIssue, FFolder, 'feature/7', 'main');
  Assert.AreEqual(1, FDialog.Shown, 'ohne Versionsverwaltung sofort');
  Assert.AreEqual('', FDialog.Request.Text);
  UseWindows(True);
  FBooking.Offer(TimeIssue, FFolder, 'feature/7', 'main');
  Assert.AreEqual(2, FDialog.Shown);
  Assert.AreEqual('ATL-7: Parser', FDialog.Request.Text);
end;

procedure TAtlasTimeBookingOfferTests.MissingRightIsNamed;
begin
  FBooking.Suggest(TimeIssue, '', '', '');
  Assert.AreEqual(1, FDialog.Shown, 'mit Recht');
  Assert.AreEqual('', FDialog.Lock);
  FDenied := True;
  Restart;
  FBooking.Suggest(TimeIssue, '', '', '');
  Assert.AreEqual(1, FDialog.Shown, 'ohne Recht nicht von selbst');
  Assert.AreEqual('Atlas: 1 h 25 min auf ATL-7 nicht gebucht: LogTime@ATL. Die Zeit bleibt unter ' +
    '„Offene Zeitbuchungen …“.|', FSaid);
  FBooking.Offer(TimeIssue, '', '', '');
  Assert.AreEqual('LogTime@ATL', FDialog.Lock);
end;

procedure TAtlasTimeBookingOfferTests.OpenListBooksOrDiscards;
begin
  FDialog.ListAction := TAtlasTimeListAction.Book;
  FBooking.ShowOpen(YouTrackTarget);
  Assert.AreEqual(1, FDialog.Shown, 'Buchen');
  FDialog.ListAction := TAtlasTimeListAction.Discard;
  FBooking.ShowOpen(YouTrackTarget);
  Assert.AreEqual('Erfasste Zeit für ATL-7 (1 h 25 min) verwerfen?|', FSaid);
  Assert.AreEqual(cSeconds, OpenSeconds, 'abgelehnt');
  FAgrees := True;
  FBooking.ShowOpen(YouTrackTarget);
  Assert.AreEqual(0, OpenSeconds, 'bestätigt');
  FBooking.ShowOpen(YouTrackTarget);
  Assert.AreEqual(1, FSettled, 'leere Liste');
end;

procedure TAtlasTimeBookingOfferTests.NothingToOffer;
begin
  FBooking.Offer(TAtlasTimeIssue.None, '', '', '');
  FBooking.Offer(TAtlasTimeIssue.Create(TAtlasTrackerTarget.cYouTrack, YouTrackTarget.Url, 'ATL', 'ATL-8'), '', '',
    '');
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  FBooking.Offer(TimeIssue, '', '', '');
  FBooking.Stop;
  FBooking.Offer(TimeIssue, '', '', '');
  FBooking.ShowOpen(YouTrackTarget);
  Assert.AreEqual(0, FDialog.Shown);
end;

procedure TAtlasTimeBookingOfferTests.StoppedWhileOpenBooksNothing;
begin
  FDialog.Books := True;
  FDialog.Decision := TAtlasTimeDecision.Booked;
  FDialog.WhileOpen :=
    procedure
    begin
      Assert.IsTrue(FBooking.Offering);
      FBooking.Offer(TimeIssue, '', '', '');
      FBooking.ShowOpen(YouTrackTarget);
      FBooking.Stop;
    end;
  FBooking.Offer(TimeIssue, '', '', '');
  Assert.AreEqual(1, FDialog.Shown);
  Assert.AreEqual(Ord(TAtlasCiFetchError.Cancelled), Ord(FDialog.Booked.Error));
  Assert.AreEqual(cSeconds, OpenSeconds, 'nichts abgezogen');
  Assert.AreEqual('', FSaid);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTimeBookingOfferTests);

end.
