/// <summary>Erfasste Zeit buchen, nur mit issues.timeTracking.</summary>
/// <remarks>
/// Die Uhr und das Statusfeld stehen in Atlas.IDE.Tracker.Issues.Internals.TimeTracking,
/// die Ablage in Atlas.IDE.Tracker.Issues.Internals.TimeStore, die Dialoge hinter
/// IAtlasTimeDialogs.
/// - Der Dialog „… buchen?“ mit Dauer, Arbeitstyp
///   (YouTrack, nachgeladen) bzw. Kommentar (GitHub) und Beschreibung aus den
///   Commit-Betreffen (Versionsverwaltung im Hintergrund). „Buchen“ und
///   „Verwerfen“ ziehen die angezeigte Zeit ab, „Später“ behält sie.
/// - „Offene Zeitbuchungen …“: Liste aus time.json, buchen oder verwerfen; mit
///   issues.timeWeek und einem Tracker, der Buchungen liest (YouTrack), daneben
///   die eigene gebuchte Zeit dieser Woche. Sie wird bei jedem Öffnen neu
///   geladen und nirgends abgelegt: persönliche Daten, und nach einer Buchung
///   wäre jeder Zwischenstand falsch.
/// - Rechte (#2437): Ohne Recht ist „Buchen“ gesperrt, auch wenn die Rechte erst
///   bei offenem Dialog ankommen (RightsChanged). Von selbst (Suggest) zeigt
///   Atlas den Dialog dann nicht; eine Zeile nennt den Grund, die Zeit bleibt
///   unter „Offene Zeitbuchungen …“.
/// Gebucht wird nur nach Klick, im Hintergrund über TAtlasIdeTrackerSync.
/// Protokoll anonym: Anbieter und Entscheidung, nie Kennung, Adresse oder
/// Beschreibung.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.TimeBooking;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Internals.TimeStore,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek,
  Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow;

type
  /// <summary>Anbieter zum Namen; nil ohne.</summary>
  TAtlasIdeTimeProvider = reference to function(const AName: string): IAtlasTrackerProvider;

  TAtlasIdeTimeBooking = class(TInterfacedObject)
  private
    FSync: TAtlasIdeTrackerSync;
    FProvider: TAtlasIdeTimeProvider;
    /// <summary>Rechte im Tracker (#2437); nil = alles erlaubt.</summary>
    FRights: IAtlasTrackerRights;
    FReport: TProc<string>;
    FStore: TAtlasTimeStore;
    FSettled: TProc;
    FOffering: Boolean;
    /// <summary>Sitzung des offenen Buchungsdialogs (IAtlasTimeBookSession); nil ohne.</summary>
    FSession: IInterface;
    FStopped: Boolean;
    /// <summary>Anbieter von AIssue; nil ohne.</summary>
    function ProviderOf(const AIssue: TAtlasTimeIssue): IAtlasTrackerProvider;
    /// <summary>Bucht im Hintergrund: Work Item bzw. (GitHub) Kommentar mit Aufwand und Beschreibung.</summary>
    function BookHandler(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const AKey: string; AMode: TAtlasTimeBookMode): TAtlasTimeBookEvent;
    /// <summary>Bindet den Dialog an die Sitzung und lädt Arbeitstypen und „Zeiterfassung aus“ nach.</summary>
    function PrepareHandler(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const AKey: string; const ASession: IInterface): TAtlasTimeBookPrepared;
    /// <summary>Buchung für AIssue anbieten, mit Hinweis AText.</summary>
    procedure ShowBook(const AIssue: TAtlasTimeIssue; const AText: string);
    /// <summary>Gebucht oder verworfen: genau die gezeigte Zeit abziehen; was währenddessen dazukam, bleibt.
    /// </summary>
    procedure Settle(const AIssue: TAtlasTimeIssue; ASeconds: Int64);
  public
    /// <summary>ASync: Buchen im Hintergrund; AProvider: Anbieter zum Namen; ARights: Rechte im Tracker (darf nil
    /// sein); AReport: Zeile in die Meldungsansicht; AStore: Ablage (gehört dem Aufrufer); ASettled: nach jedem
    /// Abziehen (Statusfeld nachführen).</summary>
    constructor Create(ASync: TAtlasIdeTrackerSync; const AProvider: TAtlasIdeTimeProvider;
      const ARights: IAtlasTrackerRights; const AReport: TProc<string>; AStore: TAtlasTimeStore;
      const ASettled: TProc);
    /// <summary>issues.timeTracking an?</summary>
    class function Active: Boolean; static;
    /// <summary>Buchen von AIssue anbieten; mit AFolder und ABranch die Commits gegen ABase als Beschreibung.
    /// </summary>
    procedure Offer(const AIssue: TAtlasTimeIssue; const AFolder, ABranch, ABase: string);
    /// <summary>Wie Offer, aber von selbst (nach Wechsel bzw. Ende): Ist das Buchen gesperrt (#2437), statt des Dialogs
    /// eine Zeile mit dem Grund; die Zeit bleibt.</summary>
    procedure Suggest(const AIssue: TAtlasTimeIssue; const AFolder, ABranch, ABase: string);
    /// <summary>Rechte im Tracker gelesen (#2437): offenen Buchungsdialog sperren bzw. freigeben.</summary>
    procedure RightsChanged;
    /// <summary>Tracker, auf dem AIssue liegt.</summary>
    class function TargetOf(const AIssue: TAtlasTimeIssue): TAtlasTrackerTarget; static;
    /// <summary>Lädt den Reiter „Diese Woche“ mit den eigenen Buchungen bei ATarget; nil mit issues.timeWeek aus, ohne
    /// Server oder wenn der Anbieter keine Buchungen liest.</summary>
    function WeekHandler(const ATarget: TAtlasTrackerTarget): TAtlasTimeWeekOpen;
    /// <summary>Befehl „Offene Zeitbuchungen …“; „Diese Woche“ kommt von ATarget.</summary>
    procedure ShowOpen(const ATarget: TAtlasTrackerTarget);
    /// <summary>Rückrufe lösen; danach wirkungslos (beim Entladen).</summary>
    procedure Stop;
    /// <summary>Ein Buchungsdialog ist offen.</summary>
    property Offering: Boolean read FOffering;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.TimePlan,
  Atlas.IDE.Tracker.Issues.Internals.TimeWeek,
  Atlas.IDE.Tracker.Issues.Internals.Workflow,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Vcs,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.Views,
  Atlas.IDE.Tracker.Issues.Internals.TimeLog;

type
  /// <summary>Der offene Buchungsdialog für nachgeladene Werte; nil, sobald er geschlossen ist.</summary>
  IAtlasTimeBookSession = interface
    ['{2F6E4A81-9C3B-4D57-B0A2-6E1D8F4C3B97}']
    function Dialog: IAtlasTimeBookView;
    procedure SetDialog(const ADialog: IAtlasTimeBookView);
    /// <summary>Issue, auf das gebucht wird.</summary>
    function Issue: TAtlasTimeIssue;
  end;

  TAtlasTimeBookSession = class(TInterfacedObject, IAtlasTimeBookSession)
  private
    FDialog: IAtlasTimeBookView;
    /// <summary>Issue, auf das gebucht wird.</summary>
    FIssue: TAtlasTimeIssue;
  public
    /// <summary>Sitzung für eine Buchung auf AIssue.</summary>
    constructor Create(const AIssue: TAtlasTimeIssue);
    function Dialog: IAtlasTimeBookView;
    procedure SetDialog(const ADialog: IAtlasTimeBookView);
    /// <inheritdoc/>
    function Issue: TAtlasTimeIssue;
  end;

{ TAtlasTimeBookSession }

constructor TAtlasTimeBookSession.Create(const AIssue: TAtlasTimeIssue);
begin
  inherited Create;
  FIssue := AIssue;
end;

function TAtlasTimeBookSession.Issue: TAtlasTimeIssue;
begin
  Result := FIssue;
end;

function TAtlasTimeBookSession.Dialog: IAtlasTimeBookView;
begin
  Result := FDialog;
end;

procedure TAtlasTimeBookSession.SetDialog(const ADialog: IAtlasTimeBookView);
begin
  FDialog := ADialog;
end;

const
  cDecisionNames: array[TAtlasTimeDecision] of string = ('später', 'gebucht', 'verworfen');

/// <summary>Fehlertext im Buchungsdialog: wie beim Schreiben ins Issue.</summary>
function ErrorTextOf(const AKey: string): TAtlasTimeErrorText;
begin
  Result :=
    function(const AResult: TAtlasTrackerWriteResult): string
    begin
      Result := TAtlasWorkflowMessages.WriteError(AKey, AResult);
    end;
end;

/// <summary>Gibt die gelesenen Buchungen als Woche ab AMonday an AView, sonst den Grund.</summary>
function WeekDone(const AView: IAtlasTimeWeekView; AMonday: Integer): TAtlasIdeTimeReadDone;
var
  mView: IAtlasTimeWeekView;
begin
  mView := AView;
  Result :=
    procedure(const ARead: TAtlasTrackerTimeRead)
    begin
      if ARead.Succeeded then
      begin
        mView.ShowWeek(TAtlasTimeWeekPlan.Build(AMonday, ARead));
      end
      else
      begin
        mView.ShowFailed(TAtlasTimeWeekPlan.ErrorText(ARead.Error));
      end;
    end;
end;

/// <summary>Work Item, wenn der Anbieter Zeit buchen kann, sonst Kommentar (GitHub).</summary>
function ModeOf(const AProvider: IAtlasTrackerProvider): TAtlasTimeBookMode;
begin
  Result := TAtlasTimeBookMode.Comment;
  if TAtlasIdeTrackerSync.TimeWriterOf(AProvider) <> nil then
  begin
    Result := TAtlasTimeBookMode.WorkItem;
  end;
end;

{ TAtlasIdeTimeBooking }

constructor TAtlasIdeTimeBooking.Create(ASync: TAtlasIdeTrackerSync; const AProvider: TAtlasIdeTimeProvider;
  const ARights: IAtlasTrackerRights; const AReport: TProc<string>; AStore: TAtlasTimeStore; const ASettled: TProc);
begin
  inherited Create;
  FSync := ASync;
  FProvider := AProvider;
  FRights := ARights;
  FReport := AReport;
  FStore := AStore;
  FSettled := ASettled;
end;

class function TAtlasIdeTimeBooking.Active: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesTimeTracking;
end;

class function TAtlasIdeTimeBooking.TargetOf(const AIssue: TAtlasTimeIssue): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(AIssue.Provider, AIssue.Url, AIssue.Project, '');
end;

function TAtlasIdeTimeBooking.BookHandler(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
  const AKey: string; AMode: TAtlasTimeBookMode): TAtlasTimeBookEvent;
var
  mOwner: TAtlasIdeTimeBooking;
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
  mKey: string;
  mMode: TAtlasTimeBookMode;
begin
  // Eigene Routine: Die Methodenreferenz hält nur diese Werte, keinen Rahmen von ShowBook.
  mOwner := Self;
  mProvider := AProvider;
  mTarget := ATarget;
  mKey := AKey;
  mMode := AMode;
  Result :=
    procedure(const AItem: TAtlasTrackerWorkItem; const ADone: TAtlasTrackerSendDone)
    var
      mComment: string;
    begin
      if mOwner.FStopped or (mOwner.FSync = nil) then
      begin
        ADone(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Cancelled, 0, ''));
        Exit;
      end;
      if mMode = TAtlasTimeBookMode.WorkItem then
      begin
        mOwner.FSync.BookTime(mProvider, mTarget, mKey, AItem, ADone);
        Exit;
      end;
      // GitHub: Aufwand als Kommentar, die Beschreibung darunter.
      mComment := TAtlasTimePlan.BookComment(TAtlasTimeMessages.Fmt(TAtlasTimeMessageId.TimeBookComment,
        [TAtlasTimeRounding.DurationText(AItem.Minutes)]), AItem.Text);
      mOwner.FSync.Apply(mProvider, mTarget, mKey, TAtlasTrackerWrite.CommentOnly(mComment), ADone);
    end;
end;

function TAtlasIdeTimeBooking.PrepareHandler(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const AKey: string; const ASession: IInterface): TAtlasTimeBookPrepared;
var
  mOwner: TAtlasIdeTimeBooking;
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
  mKey: string;
  mSession: IAtlasTimeBookSession;
begin
  mOwner := Self;
  mProvider := AProvider;
  mTarget := ATarget;
  mKey := AKey;
  mSession := ASession as IAtlasTimeBookSession;
  Result :=
    procedure(const ADialog: IAtlasTimeBookView)
    var
      mWriter: IAtlasTrackerTimeWriter;
    begin
      mSession.SetDialog(ADialog);
      // Fehlt das Recht, gleich gesperrt zeigen; was erst jetzt gelesen wird, meldet RightsChanged.
      mOwner.RightsChanged;
      mWriter := TAtlasIdeTrackerSync.TimeWriterOf(mProvider);
      if (mWriter = nil) or (mOwner.FSync = nil) then
      begin
        Exit;
      end;
      ADialog.SetOffCheck(
        function(const AResult: TAtlasTrackerWriteResult): Boolean
        begin
          Result := mWriter.IsTrackingOff(AResult);
        end);
      // Ohne Leserecht bleibt die Klappliste frei beschreibbar und „Buchen“ frei.
      mOwner.FSync.TimeSettings(mProvider, mTarget, mKey,
        procedure(ASettings: TAtlasTrackerTimeSettings; AResult: TAtlasTrackerWriteResult)
        begin
          if mSession.Dialog = nil then
          begin
            Exit;
          end;
          mSession.Dialog.SetWorkTypes(ASettings.WorkTypes);
          if AResult.Succeeded and not ASettings.Enabled then
          begin
            mSession.Dialog.SetTrackingOff;
          end;
        end);
    end;
end;

procedure TAtlasIdeTimeBooking.Settle(const AIssue: TAtlasTimeIssue; ASeconds: Int64);
begin
  FStore.Subtract(AIssue, ASeconds);
  if Assigned(FSettled) then
  begin
    FSettled();
  end;
end;

procedure TAtlasIdeTimeBooking.Offer(const AIssue: TAtlasTimeIssue; const AFolder, ABranch, ABase: string);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeTimeBooking;
  mIssue: TAtlasTimeIssue;
  mFolder, mBranch, mBase, mCommits: string;
begin
  if FStopped or FOffering or not Active or AIssue.IsEmpty then
  begin
    Exit;
  end;
  if not TAtlasTimePlan.ReadsCommits(AFolder, ABranch) then
  begin
    ShowBook(AIssue, '');
    Exit;
  end;
  // Beschreibung aus den Commit-Betreffen: Versionsverwaltung im Hintergrund, Dialog danach.
  mKeep := Self;
  mOwner := Self;
  mIssue := AIssue;
  mFolder := AFolder;
  mBranch := ABranch;
  mBase := ABase;
  mCommits := '';
  if not TAtlasTrackerVcs.Run(
    procedure
    var
      mVcs: IAtlasVersionControl;
      mWork: IAtlasVcsLocalWork;
    begin
      mVcs := TAtlasTrackerVcs.ForFolder(mFolder, TAtlasIdeTrackerSync.cVcsTimeoutMs);
      if Supports(mVcs, IAtlasVcsLocalWork, mWork) then
      begin
        mCommits := TAtlasTrackerWorkflow.CommitsFor(mWork, mBranch, mBase, mIssue.Key);
      end;
    end,
    procedure
    begin
      if (mKeep <> nil) and not mOwner.FStopped then
      begin
        TAtlasGuard.Run(TAtlasFeature.Tracker,
          procedure
          begin
            mOwner.ShowBook(mIssue, TAtlasTrackerWorkflow.CommitSubjects(mCommits));
          end);
      end;
    end) then
  begin
    ShowBook(AIssue, '');
  end;
end;

function TAtlasIdeTimeBooking.ProviderOf(const AIssue: TAtlasTimeIssue): IAtlasTrackerProvider;
begin
  Result := nil;
  if Assigned(FProvider) then
  begin
    Result := FProvider(AIssue.Provider);
  end;
end;

procedure TAtlasIdeTimeBooking.Suggest(const AIssue: TAtlasTimeIssue; const AFolder, ABranch, ABase: string);
var
  mMode: TAtlasTimeBookMode;
  mLock: string;
  mTotal: Int64;
begin
  mMode := ModeOf(ProviderOf(AIssue));
  mLock := TAtlasTimePlan.BookLock(FRights, AIssue, mMode);
  if TAtlasTimePlan.Suggests(mMode, mLock) then
  begin
    Offer(AIssue, AFolder, ABranch, ABase);
    Exit;
  end;
  // Der Dialog ließe sich nur wegklicken. Die Zeit bleibt in time.json; damit sie niemand übersieht, eine Zeile.
  FStore.Flush;
  mTotal := FStore.SavedTotal(AIssue);
  if Active and TAtlasTimePlan.Offers(mTotal) and Assigned(FReport) then
  begin
    FReport(TAtlasTimeMessages.Fmt(TAtlasTimeMessageId.TimeBookLocked,
      [TAtlasTimeRounding.DurationText(TAtlasTimeRounding.Minutes(mTotal, 1)), AIssue.Key, mLock]));
  end;
end;

procedure TAtlasIdeTimeBooking.RightsChanged;
var
  mSession: IAtlasTimeBookSession;
begin
  if Supports(FSession, IAtlasTimeBookSession, mSession) and (mSession.Dialog <> nil) then
  begin
    mSession.Dialog.SetLock(TAtlasTimePlan.BookLock(FRights, mSession.Issue, ModeOf(ProviderOf(mSession.Issue))));
  end;
end;

procedure TAtlasIdeTimeBooking.ShowBook(const AIssue: TAtlasTimeIssue; const AText: string);
var
  mTotal: Int64;
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
  mMode: TAtlasTimeBookMode;
  mSession: IAtlasTimeBookSession;
  mItem: TAtlasTrackerWorkItem;
  mDecision: TAtlasTimeDecision;
  mRequest: TAtlasTimeRequest;
begin
  if FStopped or FOffering or not Active then
  begin
    Exit;
  end;
  FStore.Flush;
  mTotal := FStore.SavedTotal(AIssue);
  if not TAtlasTimePlan.Offers(mTotal) then
  begin
    Exit;
  end;
  mProvider := ProviderOf(AIssue);
  mTarget := TAtlasTimePlan.TargetOf(AIssue);
  mMode := ModeOf(mProvider);
  FOffering := True;
  mSession := TAtlasTimeBookSession.Create(AIssue);
  FSession := mSession;
  try
    mRequest := TAtlasTimeRequest.Create(AIssue.Key, mTotal, TAtlasTrackerIssuesSettings.Current.IssuesTimeRounding,
      Date, AText,
      mMode);
    mRequest.ErrorText := ErrorTextOf(AIssue.Key);
    mDecision := TAtlasTrackerViews.Time.Book(mRequest, BookHandler(mProvider, mTarget, AIssue.Key, mMode),
      PrepareHandler(mProvider, mTarget, AIssue.Key, mSession), mItem);
  finally
    // Nachgeladene Werte kommen danach nicht mehr an den freigegebenen Dialog.
    mSession.SetDialog(nil);
    FSession := nil;
    FOffering := False;
  end;
  if FStopped then
  begin
    Exit;
  end;
  // Anonym: Anbieter und Entscheidung, nie Kennung oder Beschreibung.
  TAtlasGuard.Log(Format('Zeiterfassung: Buchungsdialog %s, %s', [AIssue.Provider, cDecisionNames[mDecision]]));
  case mDecision of
    TAtlasTimeDecision.Booked:
      begin
        Settle(AIssue, mTotal);
        if Assigned(FReport) then
        begin
          FReport(TAtlasTimeMessages.Fmt(TAtlasTimeMessageId.TimeBookDone,
            [TAtlasTimeRounding.DurationText(mItem.Minutes), AIssue.Key]));
        end;
      end;
    TAtlasTimeDecision.Discarded:
      Settle(AIssue, mTotal);
  else
    // Später: Die Zeit bleibt für „Offene Zeitbuchungen …“.
  end;
end;

function TAtlasIdeTimeBooking.WeekHandler(const ATarget: TAtlasTrackerTarget): TAtlasTimeWeekOpen;
var
  mOwner: TAtlasIdeTimeBooking;
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
begin
  Result := nil;
  mProvider := nil;
  if Assigned(FProvider) then
  begin
    mProvider := FProvider(ATarget.Provider);
  end;
  if not TAtlasTrackerIssuesSettings.Current.IssuesTimeWeek or (ATarget.Server = '') or
    (TAtlasTimeWeekPlan.ReaderOf(mProvider) = nil) then
  begin
    Exit;
  end;
  // Eigene Routine wie BookHandler: kein Rahmen von ShowOpen.
  mOwner := Self;
  mTarget := ATarget;
  Result :=
    procedure(const AView: IAtlasTimeWeekView)
    var
      mMonday: Integer;
    begin
      if mOwner.FSync <> nil then
      begin
        mMonday := TAtlasTimeWeekPlan.Monday(Date);
        mOwner.FSync.ReadTime(mProvider, mTarget, mMonday, mMonday + TAtlasTimeWeekPlan.cDays - 1,
          WeekDone(AView, mMonday));
      end;
    end;
end;

procedure TAtlasIdeTimeBooking.ShowOpen(const ATarget: TAtlasTrackerTarget);
var
  mLog: TAtlasTimeLog;
  mItems: TArray<TAtlasTimeOpen>;
  mIndex: Integer;
  mAction: TAtlasTimeListAction;
begin
  if FStopped or FOffering then
  begin
    Exit;
  end;
  FStore.Flush;
  if not FStore.Read(mLog) then
  begin
    mLog := TAtlasTimeLog.Empty;
  end;
  mItems := mLog.Open;
  mAction := TAtlasTrackerViews.Time.ChooseOpen(mItems, WeekHandler(ATarget), mIndex);
  if (mIndex < 0) or (mIndex > High(mItems)) then
  begin
    Exit;
  end;
  case mAction of
    TAtlasTimeListAction.Book:
      Offer(mItems[mIndex].Issue, '', '', '');
    TAtlasTimeListAction.Discard:
      if TAtlasTrackerViews.Prompts.Confirm(TAtlasTimeMessages.Fmt(TAtlasTimeMessageId.TimeResetConfirm,
        [mItems[mIndex].Issue.Key,
        TAtlasTimeRounding.DurationText(TAtlasTimeRounding.Minutes(mItems[mIndex].Seconds, 1))])) then
      begin
        Settle(mItems[mIndex].Issue, mItems[mIndex].Seconds);
      end;
  else
    // Schließen.
  end;
end;

procedure TAtlasIdeTimeBooking.Stop;
begin
  FStopped := True;
  FSync := nil;
  FProvider := nil;
  FRights := nil;
  FReport := nil;
  FSettled := nil;
end;

end.
