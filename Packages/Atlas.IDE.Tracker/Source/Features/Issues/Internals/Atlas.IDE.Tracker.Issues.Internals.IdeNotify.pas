/// <summary>Meldungen zu meinen Issues: fragt im Abstand im Hintergrund nach Änderungen und meldet sie.</summary>
/// <remarks>
/// Meldungen zu meinen Issues (#1271, issues.notify, Vorgabe aus): fragt alle
/// issues.notify.intervalMinutes (mindestens 2) im Hintergrund nach Änderungen
/// und meldet sie in der Benachrichtigungszentrale (Quelle issues).
/// - Verbindungen: der Tracker des aktuellen Projekts und die persönlichen
///   Verbindungen (issues.connections), je Anbieter und Server einmal; jede
///   fragt alle Projekte ihres Servers ab (IAtlasTrackerProvider.Changes).
/// - Umfang issues.notify.scope: mir zugewiesen, dazu von mir erstellt
///   (Vorgabe), dazu beobachtete. Eigene Änderungen melden nicht.
/// - Eine Meldung je Issue: „ATL-123: neuer Kommentar von …“, „… dir
///   zugewiesen“, „Zustand → …“; mehr als 10 auf einmal ergeben eine
///   Sammelmeldung. „Öffnen“ (in der Liste und in der Einblendung) zeigt das
///   Issue in „Atlas-Issue“ am ersten neuen Kommentar (#1264), sonst im Browser.
/// - Verlauf (#3743, issues.notify.historyDays über 0): Jede Meldung steht
///   einzeln in der Liste, ohne Sammelmeldung, und bleibt über Neustarts bis
///   zu ihrer Frist (Atlas.IDE.Tracker.Issues.Internals.IdeNotifyHistory). Punkte und
///   Einblendung ändert das nicht. Ein geöffnetes Issue gilt dort als gelesen;
///   „Als gelesen“ in der Liste lässt den Punkt stehen. Änderungen, die ein
///   anderes IDE-Fenster schon gemeldet hat, kommen nicht noch einmal hinein.
/// - Bis zum Öffnen tragen die Issues in „Meine Issues“ einen Punkt, der Titel
///   des Bereichs ebenso. Stand (letzte Abfrage, Anmeldename, Punkte) in
///   %LOCALAPPDATA%\Atlas\issues\notify.json; beim Einschalten gilt „jetzt“,
///   damit Altes nicht als neu kommt. Erwähnungen (#2461) haben dort ihren
///   eigenen Stand.
/// - Nur bei aktiver IDE (nicht minimiert, eine Eingabe in den letzten 30
///   Minuten); beim Öffnen von „Meine Issues“ sofort, höchstens einmal je
///   Minute. GitHub: If-Modified-Since und X-Poll-Interval.
/// - Fehler: Abstand verdoppelt bis 60 Minuten, eine Meldung bis zum nächsten
///   Erfolg („Tracker-Einstellungen …“). Ohne Token kein Netzzugriff und keine
///   Meldung.
/// - Protokoll anonym: nur Anbieter, Anzahl und Fehlerart, nie Adresse,
///   Kennung, Titel, Benutzer oder Token.
/// Anbieter, Transport, Ziele, Öffnen und die Einstellungsseite kommen über
/// Hooks aus „Meine Issues“.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeNotify;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Notify,
  Atlas.IDE.Tracker.Issues.Internals.IdeNotifyHistory,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  /// <summary>Alle Tracker, die abgefragt werden sollen (auch doppelte; gezählt wird je Verbindung).</summary>
  TAtlasIssueNotifyTargetsHook = reference to function: TArray<TAtlasTrackerTarget>;
  /// <summary>Issue AKey zeigen, am Kommentar zu AAnchor (UTC; 0 = oben).</summary>
  TAtlasIssueNotifyOpenHook = reference to procedure(const ATarget: TAtlasTrackerTarget; const AKey: string;
    AAnchor: TDateTime);
  /// <summary>Ist ANotice die Rückkehr eines meiner Issues (#2127)? Dann True mit AReopen für Titel und Sprung
  /// zum Kommentar.</summary>
  TAtlasIssueNotifyReopenedHook = reference to function(const ATarget: TAtlasTrackerTarget;
    const ANotice: TAtlasTrackerNotice; out AReopen: TAtlasTrackerReopen): Boolean;

  TAtlasIssueNotifyHooks = record
    Provider: TAtlasTrackerProviderHook;
    Transport: TAtlasTrackerTransportHook;
    Targets: TAtlasIssueNotifyTargetsHook;
    Open: TAtlasIssueNotifyOpenHook;
    /// <summary>Tools › Optionen › Atlas › Issue-Tracker.</summary>
    Settings: TProc;
    /// <summary>Punkte haben sich geändert („Meine Issues“ neu zeichnen).</summary>
    Changed: TProc;
    /// <summary>Andere haben Issues im Tracker geändert: Board und Sprint neu laden (#1272, #1277).</summary>
    Updated: TProc;
    /// <summary>Wieder geöffnete Issues erkennen (#2127); nil = Meldungen wie bisher.</summary>
    Reopened: TAtlasIssueNotifyReopenedHook;
  end;

  TAtlasIdeIssueNotify = class(TInterfacedObject)
  public const
    /// <summary>Takt der Prüfung, ob eine Verbindung fällig ist.</summary>
    cTickMs = 30000;
  private type
    TJob = record
      Id: string;
      /// <summary>Stand von FGeneration beim Start: Nach Aus- und Einschalten zählt eine laufende Abfrage nicht.
      /// </summary>
      Generation: Integer;
      Target: TAtlasTrackerTarget;
      Provider: IAtlasTrackerProvider;
      Poll: TAtlasTrackerPoll;
    end;
    TOutcome = record
      Job: TJob;
      /// <summary>Ohne Token: nicht gefragt, kein Fehler.</summary>
      Skipped: Boolean;
      Succeeded: Boolean;
      Error: TAtlasCiFetchError;
      Changes: TArray<TAtlasTrackerChange>;
    end;
  private
    FHooks: TAtlasIssueNotifyHooks;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    FFolder: string;
    FStarted: Boolean;
    FTicker: IInterface;
    FWorker: TAtlasWorkerSlot;
    FFile: TAtlasTrackerNotifyFile;
    FLoaded: Boolean;
    FSchedules: TDictionary<string, TAtlasTrackerNotifySchedule>;
    FGeneration: Integer;
    /// <summary>Zählt die Wechsel des Zugangs.</summary>
    FAccess: Integer;
    /// <summary>Verlauf der Meldungen (#3743).</summary>
    FHistory: TAtlasIdeIssueNotifyHistory;
    /// <summary>Takt der IDE: Verlauf pflegen und Poll(False) aufrufen, geschützt.</summary>
    procedure Tick;
    /// <summary>Tracker im Hintergrund abfragen; AOnDemand: sofort, ohne auf den Abstand zu warten.</summary>
    procedure Poll(AOnDemand: Boolean);
    /// <summary>Ergebnis einer Abfrage übernehmen, speichern und melden, wenn es noch zählt.</summary>
    procedure Delivered(const AOutcome: TOutcome);
    /// <summary>Meldungen ANotices (mindestens eine, neueste zuerst) zeigen und die neueste einblenden; ARest: weitere,
    /// die nicht mehr gezeigt werden. Mit Verlauf steht dort nur, was von AChanges noch keine Meldung enthält.
    /// </summary>
    procedure Notify(const AJob: TJob; const AChanges: TArray<TAtlasTrackerChange>;
      const ANotices: TArray<TAtlasTrackerNotice>; ARest: Integer);
    /// <summary>Fehler AError der Abfrage AJob melden.</summary>
    procedure NotifyError(const AJob: TJob; AError: TAtlasCiFetchError);
    /// <summary>Issue AKey des Trackers ATarget am Kommentar AAnchor öffnen; ohne AExact am ältesten ungesehenen, wenn
    /// der noch älter ist.</summary>
    procedure OpenIssue(const ATarget: TAtlasTrackerTarget; const AKey: string; AAnchor: TDateTime; AExact: Boolean);
    /// <summary>Gemerkten Stand einmal aus der Datei laden.</summary>
    procedure EnsureLoaded;
    /// <summary>Sind die Meldungen an (Stand geladen)?</summary>
    function SyncEnabled: Boolean;
    /// <summary>Abstand der Abfrage AId; leer ohne.</summary>
    function ScheduleOf(const AId: string): TAtlasTrackerNotifySchedule;
    /// <summary>Fällige Abfragen je Tracker; AOnDemand: alle.</summary>
    function Jobs(AOnDemand: Boolean): TArray<TJob>;
    /// <summary>Arbeit des Hintergrund-Threads für AJobs; hält AKeep bis zum Ende.</summary>
    class function Worker(const AKeep: IInterface; AOwner: TAtlasIdeIssueNotify; const AJobs: TArray<TJob>;
      const ATransport: TAtlasTrackerTransportHook): TProc; static;
    /// <summary>Ergebnis AOutcome im Hauptthread an AOwner übergeben.</summary>
    class procedure Deliver(const AKeep: IInterface; AOwner: TAtlasIdeIssueNotify; const AOutcome: TOutcome); static;
    /// <summary>Aktion „Öffnen“ einer Meldung: Issue AKey am Kommentar AAnchor (AExact wie bei OpenIssue).</summary>
    class function OpenAction(const AKeep: IInterface; AOwner: TAtlasIdeIssueNotify; const ATarget: TAtlasTrackerTarget;
      const AKey: string; AAnchor: TDateTime; AExact: Boolean): TProc; static;
    /// <summary>Aktion „Einstellungen“ einer Meldung.</summary>
    class function SettingsAction(const AKeep: IInterface; AOwner: TAtlasIdeIssueNotify): TProc; static;
  public
    /// <summary>AFolder: Ordner für notify.json und notify-history.json (%LOCALAPPDATA%\Atlas\issues). AEnvironment:
    /// Fenster, Dateizugriff und Shell.</summary>
    constructor Create(const AHooks: TAtlasIssueNotifyHooks; const AFolder: string;
      const AEnvironment: IAtlasTrackerEnvironment);
    destructor Destroy; override;
    /// <summary>Meldungen starten: Takt bei der IDE anmelden; ein zweiter Aufruf wirkt nicht.</summary>
    procedure Start;
    /// <summary>Takt und Einblendung abmelden, kurz auf die Abfrage warten; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Einstellungen geändert: ein- bzw. ausschalten, Frist des Verlaufs übernehmen und fällige Verbindungen
    /// gleich abfragen.</summary>
    procedure Refresh;
    /// <summary>Anderer Zugang (Token): Eine laufende Abfrage zählt nicht mehr, die nächste fragt den Anmeldenamen neu.
    /// Der Verlauf bleibt.</summary>
    procedure AccessChanged;
    /// <summary>„Meine Issues“ wurde geöffnet: abfragen, wenn die letzte Abfrage mindestens eine Minute her ist.
    /// </summary>
    procedure PollNow;
    /// <summary>Kennungen mit Punkt für den Tracker ATarget (GitHub: nur dieses Repository); nil ohne
    /// issues.notify.</summary>
    function Unseen(const ATarget: TAtlasTrackerTarget): TArray<string>;
    /// <summary>Erster neuer Kommentar des Issues mit Punkt (UTC); 0 ohne.</summary>
    function AnchorOf(const ATarget: TAtlasTrackerTarget; const AKey: string): TDateTime;
    /// <summary>Issue wurde geöffnet: Punkt entfernen, seine Meldungen im Verlauf gelten als gelesen.</summary>
    procedure Seen(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>Mein Anmeldename bei ATarget, wie die Meldungen ihn kennen; '' vor der ersten Abfrage.</summary>
    function LoginOf(const ATarget: TAtlasTrackerTarget): string;
    /// <summary>Anmeldename AMe bei ATarget merken, auch ohne issues.notify: von „Meine Issues“ gefragt (#2645), als
    /// Access AAccess war. Seither anderer Zugang: wirkungslos, der Name kann der des alten Benutzers sein.</summary>
    procedure KeepLogin(const ATarget: TAtlasTrackerTarget; const AMe: string; AAccess: Integer);
    /// <summary>issues.notify an?</summary>
    class function Active: Boolean; static;
    /// <summary>Stand des Zugangs; ändert sich mit AccessChanged.</summary>
    property Access: Integer read FAccess;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Winapi.Windows,
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Sources,
  Atlas.IDE.Tracker.Issues.Internals.NotifyHistory,
  Atlas.IDE.Tracker.Issues.Internals.NotifyPlan,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.NoticeText,
  Atlas.IDE.Tracker.Framework.Notify.Names,
  Atlas.Plugin.Diagnostics.UserIdle;

const
  /// <summary>Protokollzeile, wenn nur die Erwähnungen scheitern: Anbieter, Fehlerart, HTTP-Status.</summary>
  cMentionsFailed = 'Issue-Meldungen: %s, Erwähnungen nicht gelesen (%s, HTTP %d)'; // german-ok: Protokollzeile
  /// <summary>Protokollzeile, wenn es mehr Erwähnungen gibt, als eine Abfrage liest: Anbieter, gelesene Aktivitäten.
  /// </summary>
  cMentionsCut = 'Issue-Meldungen: %s, Erwähnungen nur bis zur %d. Aktivität gelesen'; // german-ok: Protokollzeile

/// <summary>Jetzt in UTC.</summary>
function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

/// <summary>Ist der Benutzer an der IDE aktiv (ohne Angabe von Windows: ja)?</summary>
function UserIsActive(const AViews: IAtlasTrackerViews): Boolean;
var
  mIdle: Cardinal;
begin
  // Ohne Angabe von Windows gilt der Benutzer als aktiv (0 ms).
  TAtlasUserIdle.IdleMs(mIdle);
  Result := TAtlasTrackerNotify.UserActive(AViews.Notice.Minimized, mIdle);
end;

/// <summary>Was bei den Erwähnungen von AProvider fehlt, ins Protokoll; anonym.</summary>
procedure LogMentions(const AProvider: string; const APoll: TAtlasTrackerPoll);
begin
  if APoll.MentionError <> TAtlasCiFetchError.None then
  begin
    TAtlasGuard.Log(Format(cMentionsFailed, [AProvider, TAtlasCiBuild.ErrorKey(APoll.MentionError),
      APoll.MentionStatus]));
  end;
  if APoll.MentionCut > 0 then
  begin
    TAtlasGuard.Log(Format(cMentionsCut, [AProvider, APoll.MentionCut]));
  end;
end;

/// <summary>AFile über AFiles in AFolder speichern; Fehler nur protokolliert.</summary>
procedure SaveFile(const AFiles: IAtlasTrackerFiles; const AFolder: string; const AFile: TAtlasTrackerNotifyFile);
begin
  if not TAtlasTrackerNotify.Save(AFiles, AFolder, AFile) then
  begin
    TAtlasGuard.Log('Issue-Meldungen: Stand nicht gespeichert');
  end;
end;

{ TAtlasIdeIssueNotify }

constructor TAtlasIdeIssueNotify.Create(const AHooks: TAtlasIssueNotifyHooks; const AFolder: string;
  const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FHooks := AHooks;
  FFolder := AFolder;
  FFile := TAtlasTrackerNotifyFile.Empty;
  FSchedules := TDictionary<string, TAtlasTrackerNotifySchedule>.Create;
  FWorker := TAtlasWorkerSlot.Create(HInstance);
  FHistory := TAtlasIdeIssueNotifyHistory.Create(AFolder, nil, AEnvironment.Files);
end;

destructor TAtlasIdeIssueNotify.Destroy;
begin
  Stop;
  FHistory.Free;
  FWorker.Free;
  FSchedules.Free;
  inherited;
end;

procedure TAtlasIdeIssueNotify.Tick;
begin
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    begin
      FHistory.Tick;
      Poll(False);
    end);
end;

procedure TAtlasIdeIssueNotify.Poll(AOnDemand: Boolean);
var
  mJobs: TArray<TJob>;
begin
  if not FStarted or not SyncEnabled then
  begin
    Exit;
  end;
  // Eine Abfrage zur Zeit; was fällig bleibt, kommt mit dem nächsten Takt.
  FWorker.Prune;
  if FWorker.Busy then
  begin
    Exit;
  end;
  mJobs := Jobs(AOnDemand);
  if Length(mJobs) = 0 then
  begin
    Exit;
  end;
  FWorker.Start(TThread.CreateAnonymousThread(Worker(Self, Self, mJobs, FHooks.Transport)));
end;

procedure TAtlasIdeIssueNotify.Delivered(const AOutcome: TOutcome);
var
  mSchedule: TAtlasTrackerNotifySchedule;
  mConnection: TAtlasTrackerNotifyConnection;
  mNotices: TArray<TAtlasTrackerNotice>;
  mChanges: TArray<TAtlasTrackerChange>;
  mRest, mDots, mIgnored: Integer;
begin
  if not FStarted or not FFile.Enabled or AOutcome.Skipped or (AOutcome.Job.Generation <> FGeneration) then
  begin
    Exit;
  end;
  mSchedule := ScheduleOf(AOutcome.Job.Id);
  if not AOutcome.Succeeded then
  begin
    // Anonym: Anbieter, Fehlerart, HTTP-Status und die Suchabfrage ohne Anmeldename; der Fehlertext des Trackers
    // kann Namen enthalten.
    TAtlasGuard.Log(Format('Issue-Meldungen: %s nicht abgefragt (%s, HTTP %d) %s', [AOutcome.Job.Target.Provider,
      TAtlasCiBuild.ErrorKey(AOutcome.Error), AOutcome.Job.Poll.FailedStatus, AOutcome.Job.Poll.FailedQuery]));
    if TAtlasNotifyPlan.ReportsError(mSchedule.Failed, AOutcome.Error) then
    begin
      NotifyError(AOutcome.Job, AOutcome.Error);
    end;
    FSchedules.AddOrSetValue(AOutcome.Job.Id, mSchedule);
    if TAtlasNotifyPlan.KeepRejection(FFile, AOutcome.Job.Id, AOutcome.Job.Poll, NowUtc) then
    begin
      SaveFile(FEnvironment.Files, FFolder, FFile);
    end;
    Exit;
  end;
  mSchedule.Succeeded(AOutcome.Job.Poll.PollSeconds);
  FSchedules.AddOrSetValue(AOutcome.Job.Id, mSchedule);
  FFile.Find(AOutcome.Job.Id, mConnection);
  mDots := Length(mConnection.Unseen);
  mChanges := TAtlasNotifyPlan.Accept(mConnection, AOutcome.Job.Poll, AOutcome.Changes, NowUtc);
  mNotices := TAtlasTrackerNotify.Summarize(mChanges, TAtlasNotifyPlan.NoticeLimit(FHistory.Active), mRest);
  // Punkte bekommt dieselbe Auswahl wie ohne Verlauf: Erwähnungen gehen vor (#4334).
  TAtlasTrackerNotify.MarkUnseen(mConnection, TAtlasTrackerNotify.Summarize(mChanges, TAtlasTrackerNotify.cMaxNotices,
    mIgnored));
  FFile.Put(mConnection);
  SaveFile(FEnvironment.Files, FFolder, FFile);
  LogMentions(AOutcome.Job.Target.Provider, AOutcome.Job.Poll);
  // Anonym: Anbieter und Anzahl.
  TAtlasGuard.Log(Format('Issue-Meldungen: %s, %d Issues geändert', [AOutcome.Job.Target.Provider,
    Length(mNotices) + mRest]));
  if Length(mNotices) = 0 then
  begin
    // Ein anderer Benutzer: Die Punkte des alten sind weg.
    if (mDots > Length(mConnection.Unseen)) and Assigned(FHooks.Changed) then
    begin
      FHooks.Changed();
    end;
    Exit;
  end;
  Notify(AOutcome.Job, mChanges, mNotices, mRest);
  if Assigned(FHooks.Changed) then
  begin
    FHooks.Changed();
  end;
  if Assigned(FHooks.Updated) then
  begin
    FHooks.Updated();
  end;
end;

type
  /// <summary>Was eine Meldung zeigt und wohin „Öffnen“ führt.</summary>
  TNoticeContent = record
    /// <summary>GitHub: das Repository der Meldung, nicht das des Projekts.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Titel der Meldung.</summary>
    Title: string;
    /// <summary>Text der Einblendung: Titel des Issues, bei einer Erwähnung ihr Text.</summary>
    Text: string;
    /// <summary>Text im Verlauf, mit Zitat.</summary>
    History: string;
    /// <summary>Kommentar, an dem das Issue öffnet (UTC); 0 ohne.</summary>
    Anchor: TDateTime;
    /// <summary>Wer die Meldung ausgelöst hat; ohne Anmeldenamen mehrere oder unbekannt.</summary>
    Person: TAtlasTrackerUser;
    /// <summary>Erwähnung (#2461): genau dort öffnen, auch wenn ein älterer Kommentar ungesehen ist.</summary>
    Exact: Boolean;
  end;

/// <summary>Wurde das Issue der Meldung ANotice wieder geöffnet (#2127)? Je Meldung genau einmal fragen: Die Erkennung
/// merkt sich ihre Antwort. Eine Erwähnung ist nie „wieder offen“.</summary>
function IsReopened(const AHooks: TAtlasIssueNotifyHooks; const ATarget: TAtlasTrackerTarget;
  const ANotice: TAtlasTrackerNotice; out AReopen: TAtlasTrackerReopen): Boolean;
begin
  AReopen := Default(TAtlasTrackerReopen);
  Result := not ANotice.Mention and Assigned(AHooks.Reopened) and
    AHooks.Reopened(TAtlasNotifyPlan.NoticeTarget(ATarget, ANotice), ANotice, AReopen);
  if not Result then
  begin
    AReopen := Default(TAtlasTrackerReopen);
  end;
end;

/// <summary>Inhalt der Meldung ANotice bei ATarget; wieder geöffnet (AReopened) mit eigenem Titel, Grund und Sprung zum
/// Kommentar aus AReopen.</summary>
function ContentOf(const ATarget: TAtlasTrackerTarget; const ANotice: TAtlasTrackerNotice; AReopened: Boolean;
  const AReopen: TAtlasTrackerReopen): TNoticeContent;
begin
  Result.Target := TAtlasNotifyPlan.NoticeTarget(ATarget, ANotice);
  Result.Title := TAtlasTrackerNoticeText.Title(ANotice);
  if AReopened then
  begin
    Result.Title := TAtlasTrackerNoticeText.ReopenedTitle(AReopen);
  end;
  Result.Text := TAtlasTrackerNoticeText.Body(ANotice);
  Result.History := TAtlasTrackerNoticeText.HistoryText(ANotice, AReopen);
  Result.Anchor := TAtlasNotifyPlan.NoticeAnchor(ANotice, AReopened, AReopen);
  Result.Person := TAtlasTrackerNoticeText.Person(ANotice);
  Result.Exact := ANotice.Mention;
end;

/// <summary>Einträge im Verlauf zur Meldung ANotice: einer aus den Meldungen AMissing über das, was dort noch nicht
/// steht; keiner, wenn ein anderes IDE-Fenster schon alles gemeldet hat. ANow: Eingang (UTC).</summary>
function EntriesOf(const ATarget: TAtlasTrackerTarget; const ANotice: TAtlasTrackerNotice;
  const AMissing: TArray<TAtlasTrackerNotice>; AReopened: Boolean; const AReopen: TAtlasTrackerReopen;
  ANow: TDateTime): TArray<TAtlasNotifyHistoryEntry>;
var
  mNotice: TAtlasTrackerNotice;
  mContent: TNoticeContent;
  mEntry: TAtlasNotifyHistoryEntry;
  mReopen: TAtlasTrackerReopen;
  mReopened: Boolean;
begin
  Result := nil;
  for mNotice in AMissing do
  begin
    if mNotice.SameSubject(ANotice) then
    begin
      // Den Zustandswechsel hat das andere Fenster gemeldet: Hier bleibt der Kommentar.
      mReopened := AReopened and (mNotice.StateChanged = ANotice.StateChanged);
      mReopen := AReopen;
      if not mReopened then
      begin
        mReopen := Default(TAtlasTrackerReopen);
      end;
      mContent := ContentOf(ATarget, mNotice, mReopened, mReopen);
      mEntry := TAtlasNotifyHistoryEntry.Create(mContent.Target, mNotice, ANow);
      mEntry.Title := mContent.Title;
      mEntry.Text := mContent.History;
      mEntry.Anchor := mContent.Anchor;
      mEntry.Person := mContent.Person;
      Result := Result + [mEntry];
    end;
  end;
end;

procedure TAtlasIdeIssueNotify.Notify(const AJob: TJob; const AChanges: TArray<TAtlasTrackerChange>;
  const ANotices: TArray<TAtlasTrackerNotice>; ARest: Integer);
var
  mContent: TNoticeContent;
  mReopen: TAtlasTrackerReopen;
  mReopened: Boolean;
  mCaption: string;
  mCenter: IAtlasNotificationCenter;
  mIndex, mIgnored: Integer;
  mMode: TAtlasNotificationMode;
  mMissing: TArray<TAtlasTrackerNotice>;
  mEntries: TArray<TAtlasNotifyHistoryEntry>;
begin
  mCenter := TAtlasNotificationCenter.Default;
  mCaption := TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.IssueNotifyOpen);
  if ARest > 0 then
  begin
    mCenter.Notify(TAtlasNotificationSources.cIssues, TAtlasNotificationSeverity.Info,
      TAtlasTrackerNoticeText.MoreTitle(ARest),
      TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.IssueNotifyMoreText));
  end;
  mContent := Default(TNoticeContent);
  mMode := TAtlasNotificationMode.Off;
  mEntries := nil;
  mMissing := TAtlasTrackerNotify.Summarize(FHistory.Missing(AJob.Target, AChanges),
    TAtlasNotifyPlan.NoticeLimit(True), mIgnored);
  // Älteste zuerst in die Liste, damit die neueste oben steht; mContent ist danach die neueste.
  for mIndex := High(ANotices) downto 0 do
  begin
    mReopened := IsReopened(FHooks, AJob.Target, ANotices[mIndex], mReopen);
    mContent := ContentOf(AJob.Target, ANotices[mIndex], mReopened, mReopen);
    if FHistory.Active then
    begin
      mEntries := mEntries + EntriesOf(AJob.Target, ANotices[mIndex], mMissing, mReopened, mReopen, NowUtc);
    end
    else
    begin
      mMode := mCenter.Notify(TAtlasNotificationSources.cIssues, TAtlasNotificationSeverity.Info, mContent.Title,
        mContent.Text, [TAtlasNotificationCenter.Action(mCaption, OpenAction(Self, Self, mContent.Target,
        ANotices[mIndex].Key, mContent.Anchor, mContent.Exact))]);
    end;
  end;
  if FHistory.Active then
  begin
    mMode := FHistory.Add(AJob.Target, mEntries);
  end;
  // Eingeblendet wird nur die neueste.
  if mMode = TAtlasNotificationMode.Show then
  begin
    FEnvironment.Views.Notice.ShowNotice(mContent.Title, mContent.Text, mCaption, mContent.Person, OpenAction(Self,
      Self, mContent.Target, ANotices[0].Key, mContent.Anchor, mContent.Exact));
  end;
end;

procedure TAtlasIdeIssueNotify.NotifyError(const AJob: TJob; AError: TAtlasCiFetchError);
var
  mTitle, mText, mCaption: string;
  mRun: TProc;
begin
  mTitle := TAtlasTrackerNoticeText.ErrorTitle(AError, AJob.Poll.FailedStatus, AJob.Target.Server);
  mText := TAtlasTrackerNoticeText.ErrorText(AJob.Poll.FailedMessage);
  mCaption := TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.IssueNotifySettings);
  mRun := SettingsAction(Self, Self);
  if TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cIssues, TAtlasNotificationSeverity.Warning,
    mTitle, mText, [TAtlasNotificationCenter.Action(mCaption, mRun)]) = TAtlasNotificationMode.Show then
  begin
    FEnvironment.Views.Notice.ShowNotice(mTitle, mText, mCaption, Default(TAtlasTrackerUser), mRun);
  end;
end;

procedure TAtlasIdeIssueNotify.OpenIssue(const ATarget: TAtlasTrackerTarget; const AKey: string; AAnchor: TDateTime;
  AExact: Boolean);
var
  mTarget: TAtlasTrackerTarget;
  mAnchor: TDateTime;
begin
  if not FStarted or not Assigned(FHooks.Open) then
  begin
    Exit;
  end;
  // Eine Meldung aus dem Verlauf kennt nur die Adresse; die Verbindung von heute hat auch die Sprache.
  mTarget := ATarget;
  if Assigned(FHooks.Targets) then
  begin
    mTarget := TAtlasNotifyPlan.KnownTarget(FHooks.Targets(), ATarget);
  end;
  // Der älteste ungesehene Kommentar, außer die Meldung ist noch älter; eine Erwähnung springt genau zu ihrem.
  mAnchor := AAnchor;
  if not AExact then
  begin
    mAnchor := TAtlasNotifyPlan.OpenAnchor(AAnchor, AnchorOf(mTarget, AKey));
  end;
  Seen(mTarget, AKey);
  FHooks.Open(mTarget, AKey, mAnchor);
end;

procedure TAtlasIdeIssueNotify.EnsureLoaded;
begin
  if FLoaded then
  begin
    Exit;
  end;
  FLoaded := True;
  FFile := TAtlasTrackerNotify.Load(FEnvironment.Files, FFolder);
end;

function TAtlasIdeIssueNotify.SyncEnabled: Boolean;
begin
  EnsureLoaded;
  Result := Active;
  // Eingeschaltet: Was vorher geschah, ist nicht neu. Ausgeschaltet: Punkte verschwinden mit der Funktion.
  if not TAtlasNotifyPlan.Switch(FFile, Result, NowUtc) then
  begin
    Exit;
  end;
  FSchedules.Clear;
  Inc(FGeneration);
  SaveFile(FEnvironment.Files, FFolder, FFile);
  if Assigned(FHooks.Changed) then
  begin
    FHooks.Changed();
  end;
end;

function TAtlasIdeIssueNotify.ScheduleOf(const AId: string): TAtlasTrackerNotifySchedule;
begin
  if not FSchedules.TryGetValue(AId, Result) then
  begin
    Result := Default(TAtlasTrackerNotifySchedule);
  end;
end;

class procedure TAtlasIdeIssueNotify.Deliver(const AKeep: IInterface; AOwner: TAtlasIdeIssueNotify;
  const AOutcome: TOutcome);
begin
  TAtlasMainThread.Queue(TAtlasFeature.Tracker,
    procedure
    begin
      if AKeep <> nil then
      begin
        AOwner.Delivered(AOutcome);
      end;
    end);
end;

/// <summary>Abfrage einer Verbindung ab ihrem Stand.</summary>
function PollOf(const AConnection: TAtlasTrackerNotifyConnection;
  const ASchedule: TAtlasTrackerNotifySchedule): TAtlasTrackerPoll;
begin
  Result := TAtlasTrackerPoll.Create(AConnection.Since, AConnection.Me,
    TAtlasIssueNotifyNames.Parse(TAtlasTrackerIssuesSettings.Current.IssuesNotifyScope));
  Result.LastModified := AConnection.LastModified;
  Result.Language := AConnection.Language;
  Result.PollSeconds := ASchedule.PollSeconds;
  if AConnection.MentionsSince > 0 then
  begin
    Result.MentionSince := AConnection.MentionsSince;
  end;
end;

function TAtlasIdeIssueNotify.Jobs(AOnDemand: Boolean): TArray<TJob>;
var
  mTarget: TAtlasTrackerTarget;
  mJob: TJob;
  mIds: THashSet<string>;
  mConnection: TAtlasTrackerNotifyConnection;
  mSchedule: TAtlasTrackerNotifySchedule;
  mNowMs: UInt64;
  mActive, mAdded: Boolean;
begin
  Result := nil;
  if not Assigned(FHooks.Targets) or not Assigned(FHooks.Provider) then
  begin
    Exit;
  end;
  mNowMs := GetTickCount64;
  mActive := UserIsActive(FEnvironment.Views);
  mAdded := False;
  mIds := THashSet<string>.Create;
  try
    for mTarget in FHooks.Targets() do
    begin
      mJob := Default(TJob);
      mJob.Id := TAtlasTrackerNotify.ConnectionId(mTarget);
      if (mJob.Id = '') or not mIds.Add(mJob.Id) then
      begin
        Continue;
      end;
      mSchedule := ScheduleOf(mJob.Id);
      if TAtlasNotifyPlan.IsDue(mSchedule, AOnDemand, mActive, mNowMs,
        TAtlasTrackerIssuesSettings.Current.IssuesNotifyIntervalMinutes) then
      begin
        mJob.Provider := FHooks.Provider(mTarget.Provider);
      end;
      if mJob.Provider = nil then
      begin
        Continue;
      end;
      mJob.Target := mTarget;
      mJob.Generation := FGeneration;
      // Neue Verbindung: ab jetzt.
      if not FFile.Find(mJob.Id, mConnection) then
      begin
        mConnection := TAtlasTrackerNotify.Fresh(mJob.Id, NowUtc);
        FFile.Put(mConnection);
        mAdded := True;
      end;
      mJob.Poll := PollOf(mConnection, mSchedule);
      mSchedule.Started(mNowMs);
      FSchedules.AddOrSetValue(mJob.Id, mSchedule);
      Result := Result + [mJob];
    end;
  finally
    mIds.Free;
  end;
  if mAdded then
  begin
    SaveFile(FEnvironment.Files, FFolder, FFile);
  end;
end;

class function TAtlasIdeIssueNotify.OpenAction(const AKeep: IInterface; AOwner: TAtlasIdeIssueNotify;
  const ATarget: TAtlasTrackerTarget; const AKey: string; AAnchor: TDateTime; AExact: Boolean): TProc;
begin
  // Eigene Routine: Jede Meldung behält ihr Issue.
  Result :=
    procedure
    begin
      if AKeep <> nil then
      begin
        AOwner.OpenIssue(ATarget, AKey, AAnchor, AExact);
      end;
    end;
end;

/// <summary>Eine Verbindung abfragen. Token aus dem Anmeldespeicher, ohne Dialog; ohne Token kein Netz
/// (Skipped). Den Anmeldenamen fragt sie einmal je Verbindung (eigene Änderungen und „dir zugewiesen“).</summary>
function PollJob(const AJob: TAtlasIdeIssueNotify.TJob;
  const ATransport: TAtlasTrackerTransportHook): TAtlasIdeIssueNotify.TOutcome;
var
  mTransport: IAtlasCiTransport;
begin
  Result := Default(TAtlasIdeIssueNotify.TOutcome);
  Result.Job := AJob;
  Result.Error := TAtlasCiFetchError.None;
  mTransport := nil;
  if Assigned(ATransport) then
  begin
    mTransport := ATransport(AJob.Provider, AJob.Target);
  end;
  Result.Skipped := mTransport = nil;
  if Result.Skipped then
  begin
    Exit;
  end;
  Result.Job.Poll.Me := TAtlasNotifyPlan.AskLogin(Result.Job.Poll.Me, AJob.Provider.ProbeUrl(AJob.Target), mTransport);
  Result.Succeeded := AJob.Provider.Changes(AJob.Target, mTransport, TAtlasTrackerNotify.cTimeoutMs,
    Result.Job.Poll, Result.Changes, Result.Error);
end;

class function TAtlasIdeIssueNotify.Worker(const AKeep: IInterface; AOwner: TAtlasIdeIssueNotify;
  const AJobs: TArray<TJob>; const ATransport: TAtlasTrackerTransportHook): TProc;
begin
  // Eigene Routine: Die anonyme Methode hält nur ihre Parameter, keinen Rahmen von Poll.
  Result :=
    procedure
    var
      mJob: TJob;
      mOutcome: TOutcome;
    begin
      for mJob in AJobs do
      begin
        if TAtlasShutdown.Signalled then
        begin
          Exit;
        end;
        mOutcome := Default(TOutcome);
        try
          mOutcome := PollJob(mJob, ATransport);
        except
          // Kein Dialog, kein Fehler an die IDE: als Netzfehler werten.
          on E: Exception do
          begin
            mOutcome := Default(TOutcome);
            mOutcome.Job := mJob;
            mOutcome.Error := TAtlasCiFetchError.Network;
            TAtlasGuard.Log('Issue-Meldungen: Abfrage mit ' + E.ClassName + ' abgebrochen');
          end;
        end;
        if TAtlasShutdown.Signalled then
        begin
          Exit;
        end;
        Deliver(AKeep, AOwner, mOutcome);
      end;
    end;
end;

class function TAtlasIdeIssueNotify.SettingsAction(const AKeep: IInterface; AOwner: TAtlasIdeIssueNotify): TProc;
begin
  Result :=
    procedure
    begin
      if (AKeep <> nil) and AOwner.FStarted and Assigned(AOwner.FHooks.Settings) then
      begin
        AOwner.FHooks.Settings();
      end;
    end;
end;

procedure TAtlasIdeIssueNotify.Start;
var
  mOwner: TAtlasIdeIssueNotify;
begin
  if FStarted then
  begin
    Exit;
  end;
  FStarted := True;
  // Eigene Variable: Takt, Verlauf und Ansicht halten nur das Objekt; Stop gibt sie frei.
  mOwner := Self;
  FHistory.Start(
    function(const ATarget: TAtlasTrackerTarget; const AIssue: string; AAnchor: TDateTime; AExact: Boolean): TProc
    begin
      Result := OpenAction(mOwner, mOwner, ATarget, AIssue, AAnchor, AExact);
    end,
    function(const APerson: TAtlasTrackerUser): TAtlasNotificationPicture
    begin
      Result := mOwner.FEnvironment.Views.Notice.PictureOf(APerson);
    end);
  FEnvironment.Views.Notice.WatchPictures(
    procedure
    begin
      mOwner.FHistory.PicturesChanged;
    end);
  FHistory.Apply(TAtlasTrackerIssuesSettings.Current.IssuesNotifyHistoryDays);
  FTicker := FEnvironment.Views.Host.StartTicker(cTickMs,
    procedure
    begin
      mOwner.Tick;
    end);
end;

procedure TAtlasIdeIssueNotify.Stop;
begin
  if not FStarted then
  begin
    Exit;
  end;
  FStarted := False;
  FTicker := nil;
  FEnvironment.Views.Notice.WatchPictures(nil);
  FEnvironment.Views.Notice.CloseNotice;
  FHistory.Stop;
  // Die Abfrage endet mit der Zeitgrenze des Transports; kurz warten, dann sich selbst überlassen.
  FWorker.Stop(TAtlasShutdown.cStopMs);
  // Die Hooks halten „Meine Issues“: Stop löst den Ring.
  FHooks := Default(TAtlasIssueNotifyHooks);
end;

procedure TAtlasIdeIssueNotify.Refresh;
begin
  if not FStarted then
  begin
    Exit;
  end;
  FHistory.Apply(TAtlasTrackerIssuesSettings.Current.IssuesNotifyHistoryDays);
  Poll(False);
end;

procedure TAtlasIdeIssueNotify.AccessChanged;
begin
  Inc(FAccess);
  if not FStarted then
  begin
    Exit;
  end;
  EnsureLoaded;
  Inc(FGeneration);
  FSchedules.Clear;
  if TAtlasNotifyPlan.ForgetLogins(FFile) then
  begin
    SaveFile(FEnvironment.Files, FFolder, FFile);
  end;
end;

procedure TAtlasIdeIssueNotify.PollNow;
begin
  if not FStarted then
  begin
    Exit;
  end;
  Poll(True);
end;

function TAtlasIdeIssueNotify.Unseen(const ATarget: TAtlasTrackerTarget): TArray<string>;
var
  mConnection: TAtlasTrackerNotifyConnection;
begin
  Result := nil;
  if not FStarted or not Active then
  begin
    Exit;
  end;
  EnsureLoaded;
  if FFile.Enabled and FFile.Find(TAtlasTrackerNotify.ConnectionId(ATarget), mConnection) then
  begin
    Result := TAtlasNotifyPlan.UnseenKeys(mConnection, ATarget);
  end;
end;

function TAtlasIdeIssueNotify.AnchorOf(const ATarget: TAtlasTrackerTarget; const AKey: string): TDateTime;
var
  mConnection: TAtlasTrackerNotifyConnection;
begin
  Result := 0;
  EnsureLoaded;
  if FFile.Find(TAtlasTrackerNotify.ConnectionId(ATarget), mConnection) then
  begin
    Result := TAtlasNotifyPlan.UnseenAnchor(mConnection, ATarget, AKey);
  end;
end;

procedure TAtlasIdeIssueNotify.Seen(const ATarget: TAtlasTrackerTarget; const AKey: string);
var
  mConnection: TAtlasTrackerNotifyConnection;
begin
  if not FStarted then
  begin
    Exit;
  end;
  FHistory.Seen(ATarget, AKey);
  EnsureLoaded;
  if not FFile.Find(TAtlasTrackerNotify.ConnectionId(ATarget), mConnection) or
    not TAtlasTrackerNotify.Seen(mConnection, AKey, TAtlasTrackerNotify.UnseenProject(ATarget)) then
  begin
    Exit;
  end;
  FFile.Put(mConnection);
  SaveFile(FEnvironment.Files, FFolder, FFile);
  if Assigned(FHooks.Changed) then
  begin
    FHooks.Changed();
  end;
end;

function TAtlasIdeIssueNotify.LoginOf(const ATarget: TAtlasTrackerTarget): string;
var
  mConnection: TAtlasTrackerNotifyConnection;
begin
  Result := '';
  if not FStarted then
  begin
    Exit;
  end;
  EnsureLoaded;
  if FFile.Find(TAtlasTrackerNotify.ConnectionId(ATarget), mConnection) then
  begin
    Result := mConnection.Me;
  end;
end;

procedure TAtlasIdeIssueNotify.KeepLogin(const ATarget: TAtlasTrackerTarget; const AMe: string; AAccess: Integer);
var
  mConnection: TAtlasTrackerNotifyConnection;
begin
  if not FStarted or (AAccess <> FAccess) then
  begin
    Exit;
  end;
  EnsureLoaded;
  FFile.Find(TAtlasTrackerNotify.ConnectionId(ATarget), mConnection);
  if TAtlasNotifyPlan.KeepLogin(FFile, ATarget, AMe, NowUtc) then
  begin
    if mConnection.FormerMe <> '' then
    begin
      // Eine laufende Abfrage fragt noch ab dem Stand von vorher, vielleicht dem eines anderen Benutzers.
      Inc(FGeneration);
    end;
    SaveFile(FEnvironment.Files, FFolder, FFile);
  end;
end;

class function TAtlasIdeIssueNotify.Active: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesNotify and
    (TAtlasTrackerIssuesSettings.Current.IssuesNotifyScope <> '');
end;

end.
