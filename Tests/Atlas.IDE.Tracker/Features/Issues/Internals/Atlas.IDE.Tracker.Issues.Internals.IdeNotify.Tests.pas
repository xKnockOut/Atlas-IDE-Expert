unit Atlas.IDE.Tracker.Issues.Internals.IdeNotify.Tests;

// Meldungen zu meinen Issues von der Abfrage bis zur Benachrichtigungszentrale (#1271) mit und ohne Verlauf (#3743):
// Zahl der Einträge, Punkte in „Meine Issues“, Einblendung, Öffnen und Gelesen, wer die Meldung ausgelöst hat. Der
// Tracker ist nachgestellt.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Notice,
  Atlas.IDE.Tracker.Issues.Internals.IdeNotify,
  Atlas.IDE.Tracker.Issues.TestSupport;

type
  /// <summary>Beantwortet eine Abfrage: sieht APoll und kann ihren Stand setzen; True = gelungen. Läuft im
  /// Hintergrund.</summary>
  TNotifyAnswer = reference to function(var APoll: TAtlasTrackerPoll): Boolean;

  /// <summary>Einblendung, die ihre Titel und Personen merkt; Bilder zeichnen nichts.</summary>
  TNotifyView = class(TInterfacedObject, IAtlasNoticeView)
  public
    /// <summary>„Titel|Text“ je Einblendung.</summary>
    Shown: TArray<string>;
    /// <summary>„Anmeldename Bildadresse“ je Einblendung.</summary>
    Persons: TArray<string>;
    /// <summary>Personenbilder ausgeschaltet.</summary>
    PicturesOff: Boolean;
    /// <summary>Empfänger aus WatchPictures; nil ohne.</summary>
    Changed: TProc;
    /// <inheritdoc/>
    procedure ShowNotice(const ATitle, AText, AAction: string; const APerson: TAtlasTrackerUser;
      const AOnAction: TProc);
    /// <inheritdoc/>
    procedure CloseNotice;
    /// <inheritdoc/>
    function Minimized: Boolean;
    /// <inheritdoc/>
    function PictureOf(const APerson: TAtlasTrackerUser): TAtlasNotificationPicture;
    /// <inheritdoc/>
    procedure WatchPictures(const AChanged: TProc);
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssueNotifyTests = class
  private
    /// <summary>Ordner von notify.json und notify-history.json.</summary>
    FFolder: string;
    /// <summary>Einstellungen vor dem Test.</summary>
    FSource: TAtlasSettingsSource;
    /// <summary>Zentrale des Plugins, eingeschaltet.</summary>
    FCenter: IAtlasNotificationCenter;
    /// <summary>Einblendungen.</summary>
    FView: TNotifyView;
    /// <summary>Prüfling.</summary>
    FNotify: TAtlasIdeIssueNotify;
    /// <summary>Hält FNotify.</summary>
    FNotifyRef: IInterface;
    /// <summary>Änderungen, die der nachgestellte Tracker meldet.</summary>
    FChanges: TArray<TAtlasTrackerChange>;
    /// <summary>Takt der Meldungen.</summary>
    FTick: TProc;
    /// <summary>Wie oft „wieder geöffnet?“ gefragt wurde.</summary>
    FAsked: Integer;
    /// <summary>Wie oft davon zu einer Meldung mit Zustandswechsel.</summary>
    FAskedState: Integer;
    /// <summary>Kennung, die als wieder geöffnet gilt; '' = keine.</summary>
    FReopened: string;
    /// <summary>Zugestellte Abfragen.</summary>
    FUpdates: Integer;
    /// <summary>Geöffnete Issues: „Repository Kennung Sprache“.</summary>
    FOpened: TArray<string>;
    /// <summary>Kommentar, an dem zuletzt geöffnet wurde (UTC).</summary>
    FAnchor: TDateTime;
    /// <summary>Beantwortet die Abfragen; nil = gelungen, ohne eigenen Stand.</summary>
    FAnswer: TNotifyAnswer;
    /// <summary>issues.notify an, Verlauf ADays Tage.</summary>
    procedure Configure(ADays: Integer);
    /// <summary>Meldungen neu anlegen und starten, wie beim Start der IDE.</summary>
    procedure Restart;
    /// <summary>Abfragen und auf die Zustellung warten.</summary>
    procedure Poll;
    /// <summary>Hooks mit nachgestelltem Tracker.</summary>
    function Hooks: TAtlasIssueNotifyHooks;
    /// <summary>ACount Issues mit je einem neuen Kommentar, „#1“ zuletzt; ab „#7“ in firma/b.</summary>
    procedure Comment(ACount: Integer);
    /// <summary>Kommentar ANumber zu #1 in firma/a, AMinutes alt.</summary>
    function CommentOn(ANumber, AMinutes: Integer): TAtlasTrackerChange;
    /// <summary>notify-history.json mit einer Meldung über AChanges, wie sie ein anderes IDE-Fenster
    /// schreibt.</summary>
    procedure WriteByOther(const AChanges: TArray<TAtlasTrackerChange>);
    /// <summary>Einträge der Quelle issues.</summary>
    function Items: TArray<IAtlasNotification>;
    /// <summary>Punkte in firma/a und firma/b.</summary>
    function Dots: Integer;
  public
    /// <summary>Leerer Ordner, Zentrale an, Takt und Einblendung nachgestellt; Verlauf 30 Tage.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Alles anhalten und zurücksetzen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Mit Verlauf jede Meldung einzeln, ohne Sammelmeldung; Punkte und Einblendung bleiben begrenzt.
    /// </summary>
    [Test]
    procedure HistoryKeepsEveryNotice;
    /// <summary>Eine alte Erwähnung bekommt ihren Punkt auch hinter zehn neueren Meldungen, wie ohne Verlauf (#4334).
    /// </summary>
    [Test]
    procedure OldMentionGetsItsDot;
    /// <summary>0 Tage: höchstens zehn Meldungen und eine Sammelmeldung, nichts gespeichert, wie vor #3743.</summary>
    [Test]
    procedure WithoutHistoryAsBefore;
    /// <summary>„Öffnen“ entfernt den Punkt, nicht den Eintrag.</summary>
    [Test]
    procedure OpenKeepsEntry;
    /// <summary>In „Meine Issues“ geöffnet: Eintrag gelesen. In der Zentrale gelesen: Der Punkt bleibt.</summary>
    [Test]
    procedure SeenAndReadAreOneWay;
    /// <summary>Wieder geöffnet (#2127): Der Titel zitiert, der Text nicht noch einmal.</summary>
    [Test]
    procedure ReopenedQuotesOnce;
    /// <summary>Nach dem Neustart öffnet ein Eintrag über die Verbindung von heute.</summary>
    [Test]
    procedure RestartOpensWithCurrentConnection;
    /// <summary>Eine alte, gelesene Meldung springt zu ihrem Kommentar, auch wenn das Issue inzwischen einen neueren
    /// ungesehenen hat.</summary>
    [Test]
    procedure OldEntryOpensAtItsComment;
    /// <summary>Was ein anderes IDE-Fenster schon gemeldet hat, steht nicht noch einmal im Verlauf, auch nicht in einer
    /// Zusammenfassung; Punkt und Einblendung kommen trotzdem.</summary>
    [Test]
    procedure CommentOfOtherWindowIsNotRepeated;
    /// <summary>Den Zustandswechsel hat das andere IDE-Fenster gemeldet, den Kommentar noch nicht: Der Eintrag nennt
    /// nur
    /// ihn, die Erkennung „wieder geöffnet“ sieht trotzdem die ganze Meldung.</summary>
    [Test]
    procedure ReopenedElsewhereLeavesComment;
    /// <summary>Eine Erwähnung (#2461) steht als eigener Eintrag mit ihrem Text neben den Kommentaren des Issues und
    /// öffnet genau dort, auch nach einem Neustart und obwohl ein älterer Kommentar ungesehen ist.</summary>
    [Test]
    procedure MentionOpensExactly;
    /// <summary>Eine geänderte Aufbewahrung wirkt mit Refresh.</summary>
    [Test]
    procedure RefreshAppliesDays;
    /// <summary>Der Takt holt misslungenes Speichern nach, auch ohne fällige Abfrage.</summary>
    [Test]
    procedure TickSavesLater;
    /// <summary>Nach Stop ist der Verlauf aus der Zentrale.</summary>
    [Test]
    procedure StopTakesHistoryOut;
    /// <summary>Einblendung und Eintrag zeigen, wer das Issue geändert hat; waren es zwei, niemanden.</summary>
    [Test]
    procedure PersonOfNotice;
    /// <summary>Ein eingetroffenes Bild und das Umschalten erreichen die Einträge, ohne etwas neu zu melden.</summary>
    [Test]
    procedure ChangedPicturesReachEntries;
    /// <summary>Nach Stop hält weder die Zentrale noch die Ansicht Code des Trackers, auch keine Kopie des Eintrags im
    /// offenen Fenster.</summary>
    [Test]
    procedure StopLeavesNoCode;
    /// <summary>Der Stand der Erwähnungen (#2461) geht von Abfrage zu Abfrage, auch über einen Neustart; dieselbe
    /// Erwähnung meldet sich nur einmal.</summary>
    [Test]
    procedure MentionStandSurvives;
    /// <summary>Lehnt der Tracker die Erwähnungen dauerhaft ab, steht auch nach einer gescheiterten Abfrage der neue
    /// Stand in der Datei.</summary>
    [Test]
    procedure RejectionIsSaved;
    /// <summary>Anderer Zugang (#2461): Der Anmeldename wird neu gefragt, die laufende Abfrage des alten zählt nicht,
    /// und die Punkte gehen, sobald sich ein anderer Benutzer zeigt; der Verlauf bleibt.</summary>
    [Test]
    procedure OtherAccessForgetsTheUser;
    /// <summary>„Meine Issues“ nennt den Anmeldenamen (#2645): Gefragt vor dem Wechsel des Zugangs, zählt er nicht.
    /// </summary>
    [Test]
    procedure LoginAskedWithOldAccessIsIgnored;
  end;

implementation

uses
  System.Classes,
  System.DateUtils,
  System.IOUtils,
  System.Types,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TempFolder,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Internals.IdeNotifyHistory,
  Atlas.IDE.Tracker.Issues.Internals.NotifyHistory,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.Plugin.Notifications.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Host,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.Notify,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  cHistoryDays = 30;
  cManyIssues = 12;
  cFirst = 'firma/a';
  cSecond = 'firma/b';
  /// <summary>Ab dieser Nummer liegen die Issues in cSecond.</summary>
  cFirstOfSecond = 7;

type
  /// <summary>Tracker mit festen Änderungen.</summary>
  TNotifyTracker = class(TAtlasYouTrackTracker, IAtlasTrackerProvider)
  private
    /// <summary>Was Changes meldet.</summary>
    FItems: TArray<TAtlasTrackerChange>;
    /// <summary>Beantwortet die Abfrage; nil = gelungen.</summary>
    FAnswer: TNotifyAnswer;
  public
    /// <summary>Tracker, der AItems meldet; AAnswer sieht die Abfrage.</summary>
    constructor Create(const AItems: TArray<TAtlasTrackerChange>; const AAnswer: TNotifyAnswer);
    /// <summary>Meldet die festen Änderungen.</summary>
    function Changes(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; ATimeoutMs: Integer;
      var APoll: TAtlasTrackerPoll; out AChanges: TArray<TAtlasTrackerChange>; out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>IDE mit einem Takt von Hand.</summary>
  TNotifyHost = class(TInterfacedObject, IAtlasTrackerHost)
  private
    /// <summary>Bekommt den Takt.</summary>
    FTake: TProc<TProc>;
  public
    /// <summary>ATake bekommt jeden angemeldeten Takt.</summary>
    constructor Create(const ATake: TProc<TProc>);
    /// <inheritdoc/>
    function StartTicker(AIntervalMs: Integer; const AOnTick: TProc): IInterface;
    /// <inheritdoc/>
    function AppActive: Boolean;
    /// <inheritdoc/>
    function DebuggerRunning: Boolean;
    /// <inheritdoc/>
    procedure PopupMenu(const AEntries: TAtlasTrackerMenuEntries; const APoint: TPoint);
    /// <inheritdoc/>
    function EditCommitMessage(const AEdit: TFunc<string, string>): Boolean;
  end;

{ TNotifyTracker }

constructor TNotifyTracker.Create(const AItems: TArray<TAtlasTrackerChange>; const AAnswer: TNotifyAnswer);
begin
  inherited Create;
  FItems := AItems;
  FAnswer := AAnswer;
end;

function TNotifyTracker.Changes(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  ATimeoutMs: Integer; var APoll: TAtlasTrackerPoll; out AChanges: TArray<TAtlasTrackerChange>;
  out AError: TAtlasCiFetchError): Boolean;
begin
  AChanges := FItems;
  AError := TAtlasCiFetchError.None;
  Result := not Assigned(FAnswer) or FAnswer(APoll);
  if not Result then
  begin
    AError := TAtlasCiFetchError.Server;
  end;
end;

{ TNotifyHost }

constructor TNotifyHost.Create(const ATake: TProc<TProc>);
begin
  inherited Create;
  FTake := ATake;
end;

function TNotifyHost.StartTicker(AIntervalMs: Integer; const AOnTick: TProc): IInterface;
begin
  FTake(AOnTick);
  Result := nil;
end;

function TNotifyHost.AppActive: Boolean;
begin
  Result := False;
end;

function TNotifyHost.DebuggerRunning: Boolean;
begin
  Result := False;
end;

procedure TNotifyHost.PopupMenu(const AEntries: TAtlasTrackerMenuEntries; const APoint: TPoint);
begin
  // Die Meldungen zeigen kein Menü.
end;

function TNotifyHost.EditCommitMessage(const AEdit: TFunc<string, string>): Boolean;
begin
  Result := False;
end;

{ TNotifyView }

procedure TNotifyView.ShowNotice(const ATitle, AText, AAction: string; const APerson: TAtlasTrackerUser;
  const AOnAction: TProc);
begin
  Shown := Shown + TArray<string>.Create(ATitle + '|' + AText);
  Persons := Persons + TArray<string>.Create(Trim(APerson.Login + ' ' + APerson.Avatar));
end;

procedure TNotifyView.CloseNotice;
begin
  // Shown bleibt für die Prüfung stehen.
end;

function TNotifyView.Minimized: Boolean;
begin
  Result := False;
end;

function TNotifyView.PictureOf(const APerson: TAtlasTrackerUser): TAtlasNotificationPicture;
begin
  Result := nil;
  if not PicturesOff and (APerson.Login <> '') then
  begin
    Result :=
      procedure(ADC: THandle; const AArea: TRect)
      begin
        // Nur vorhanden oder nicht zählt.
      end;
  end;
end;

procedure TNotifyView.WatchPictures(const AChanged: TProc);
begin
  Changed := AChanged;
end;

/// <summary>Repository AProject bei GitHub.</summary>
function Repository(const AProject: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, '', AProject, '');
end;

{ TAtlasIdeIssueNotifyTests }

procedure TAtlasIdeIssueNotifyTests.Setup;
var
  mWindows: TAtlasTrackerWindows;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasNotify' + TGUID.NewGuid.ToString);
  FSource := TAtlasSettings.Source;
  FAsked := 0;
  FAskedState := 0;
  FUpdates := 0;
  FAnchor := 0;
  TTrackerTestEnvironment.Install(TAtlasTrackerLocalFiles.Create, nil);
  TAtlasNotificationCenter.ReleaseDefault;
  TAtlasNotificationCenter.DefaultCenter.Enabled := True;
  FCenter := TAtlasNotificationCenter.Default;
  FView := TNotifyView.Create;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Notice := FView;
  mWindows.Host := TNotifyHost.Create(
    procedure(ATick: TProc)
    begin
      FTick := ATick;
    end);
  TTrackerTestEnvironment.Use(mWindows);
  Configure(cHistoryDays);
  Restart;
end;

procedure TAtlasIdeIssueNotifyTests.TearDown;
begin
  FNotify.Stop;
  FNotify := nil;
  FNotifyRef := nil;
  FTick := nil;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  FView := nil;
  FCenter := nil;
  TAtlasNotificationCenter.ReleaseDefault;
  TTrackerTestEnvironment.Uninstall;
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  FChanges := nil;
  FAnswer := nil;
  FOpened := nil;
  FReopened := '';
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

procedure TAtlasIdeIssueNotifyTests.Configure(ADays: Integer);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'IssuesNotify', True);
  PutSetting(mSettings, 'IssuesNotifyHistoryDays', ADays);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TAtlasIdeIssueNotifyTests.Restart;
begin
  if FNotify <> nil then
  begin
    FNotify.Stop;
  end;
  FNotify := TAtlasIdeIssueNotify.Create(Hooks, FFolder, TTrackerTestEnvironment.Current);
  FNotifyRef := FNotify;
  FNotify.Start;
end;

function TAtlasIdeIssueNotifyTests.Hooks: TAtlasIssueNotifyHooks;
begin
  Result := Default(TAtlasIssueNotifyHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := TNotifyTracker.Create(FChanges, FAnswer);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := TFakeTransport.Create;
    end;
  Result.Targets :=
    function: TArray<TAtlasTrackerTarget>
    var
      mTarget: TAtlasTrackerTarget;
    begin
      mTarget := Repository(cFirst);
      mTarget.Language := 'de';
      Result := TArray<TAtlasTrackerTarget>.Create(mTarget);
    end;
  Result.Open :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; AAnchor: TDateTime)
    begin
      FOpened := FOpened + TArray<string>.Create(string.Join(' ',
        TArray<string>.Create(ATarget.Project, AKey, ATarget.Language)));
      FAnchor := AAnchor;
    end;
  Result.Updated :=
    procedure
    begin
      Inc(FUpdates);
    end;
  Result.Reopened :=
    function(const ATarget: TAtlasTrackerTarget; const ANotice: TAtlasTrackerNotice;
      out AReopen: TAtlasTrackerReopen): Boolean
    begin
      Inc(FAsked);
      if ANotice.StateChanged then
      begin
        Inc(FAskedState);
      end;
      AReopen := Default(TAtlasTrackerReopen);
      Result := ANotice.Key = FReopened;
      if Result then
      begin
        AReopen.Key := ANotice.Key;
        AReopen.Comment := ANotice.LastComment;
        AReopen.CommentBy := ANotice.LastCommentBy;
      end;
    end;
end;

procedure TAtlasIdeIssueNotifyTests.Comment(ACount: Integer);
var
  mIndex: Integer;
  mChange: TAtlasTrackerChange;
begin
  FChanges := nil;
  for mIndex := ACount downto 1 do
  begin
    mChange := TAtlasTrackerChange.Create('#' + mIndex.ToString, TAtlasTrackerChangeKind.Comment, 'jana',
      IncMinute(TTimeZone.Local.ToUniversalTime(Now), -mIndex));
    mChange.Project := cFirst;
    if mIndex >= cFirstOfSecond then
    begin
      mChange.Project := cSecond;
    end;
    mChange.Title := 'Titel ' + mIndex.ToString;
    mChange.Text := 'Kommentar ' + mIndex.ToString;
    FChanges := FChanges + [mChange];
  end;
end;

function TAtlasIdeIssueNotifyTests.CommentOn(ANumber, AMinutes: Integer): TAtlasTrackerChange;
begin
  Result := TAtlasTrackerChange.Create('#1', TAtlasTrackerChangeKind.Comment, 'jana',
    IncMinute(TTimeZone.Local.ToUniversalTime(Now), -AMinutes));
  Result.Project := cFirst;
  Result.Title := 'Titel 1';
  Result.Text := 'Kommentar ' + ANumber.ToString;
end;

procedure TAtlasIdeIssueNotifyTests.WriteByOther(const AChanges: TArray<TAtlasTrackerChange>);
var
  mHistory: TAtlasNotifyHistory;
  mNotice: TAtlasTrackerNotice;
  mEntry: TAtlasNotifyHistoryEntry;
  mRest: Integer;
begin
  mNotice := TAtlasTrackerNotify.Summarize(AChanges, 1, mRest)[0];
  mEntry := TAtlasNotifyHistoryEntry.Create(Repository(cFirst), mNotice, mNotice.Time);
  mEntry.Title := 'anderes Fenster';
  mHistory := TAtlasNotifyHistory.Empty;
  mHistory.Add(Repository(cFirst), [mEntry]);
  Assert.IsTrue(TTrackerTestEnvironment.Files.ReplaceText(TPath.Combine(FFolder, TAtlasNotifyHistory.cFileName),
    mHistory.ToJson));
end;

procedure TAtlasIdeIssueNotifyTests.Poll;
const
  cTimeoutMs = 10000;
  cStepMs = 10;
var
  mWaited: Integer;
begin
  FUpdates := 0;
  FNotify.PollNow;
  mWaited := 0;
  while (FUpdates = 0) and (mWaited < cTimeoutMs) do
  begin
    CheckSynchronize(cStepMs);
    Inc(mWaited, cStepMs);
  end;
  Assert.AreEqual(1, FUpdates, 'Abfrage zugestellt');
end;

function TAtlasIdeIssueNotifyTests.Items: TArray<IAtlasNotification>;
begin
  Result := FCenter.Items(TAtlasNotificationSources.cIssues);
end;

function TAtlasIdeIssueNotifyTests.Dots: Integer;
begin
  Result := Length(FNotify.Unseen(Repository(cFirst))) + Length(FNotify.Unseen(Repository(cSecond)));
end;

procedure TAtlasIdeIssueNotifyTests.HistoryKeepsEveryNotice;
var
  mItems: TArray<IAtlasNotification>;
begin
  Comment(cManyIssues);
  Poll;
  mItems := Items;
  Assert.AreEqual(cManyIssues, Integer(Length(mItems)));
  Assert.IsTrue(mItems[0].Title.StartsWith('#1:'), 'neueste oben');
  Assert.IsTrue(mItems[0].Text.StartsWith('Titel 1') and mItems[0].Text.Contains('Kommentar 1'), 'Titel und Zitat');
  Assert.IsTrue(mItems[High(mItems)].Title.StartsWith('#12:'), 'keine Sammelmeldung');
  Assert.AreEqual(cManyIssues, FAsked, 'je Meldung einmal gefragt');
  Assert.AreEqual(TAtlasTrackerNotify.cMaxNotices, Dots);
  Assert.AreEqual(1, Integer(Length(FView.Shown)));
  Assert.AreEqual(mItems[0].Title + '|Titel 1', FView.Shown[0]);
end;

procedure TAtlasIdeIssueNotifyTests.OldMentionGetsItsDot;
begin
  Comment(cManyIssues);
  // „#12“ ist die älteste.
  FChanges[0].Mention := True;
  Poll;
  Assert.Contains(string.Join(' ', FNotify.Unseen(Repository(cSecond))) + ' ', '#12 ');
  Assert.AreEqual(TAtlasTrackerNotify.cMaxNotices, Dots, 'so viele Punkte wie ohne Verlauf');
  Assert.AreEqual(cManyIssues, Integer(Length(Items)), 'der Verlauf behält alle');
end;

procedure TAtlasIdeIssueNotifyTests.WithoutHistoryAsBefore;
var
  mItems: TArray<IAtlasNotification>;
begin
  Configure(0);
  Restart;
  Comment(cManyIssues);
  Poll;
  mItems := Items;
  Assert.AreEqual(TAtlasTrackerNotify.cMaxNotices + 1, Integer(Length(mItems)), 'zehn und die Sammelmeldung');
  Assert.IsTrue(mItems[0].Title.StartsWith('#1:'));
  Assert.AreEqual('Titel 1', mItems[0].Text, 'ohne Zitat');
  Assert.IsTrue(mItems[High(mItems)].Title.StartsWith('2 '));
  Assert.AreEqual(TAtlasTrackerNotify.cMaxNotices, FAsked);
  Assert.AreEqual(TAtlasTrackerNotify.cMaxNotices, Dots);
  Assert.AreEqual(1, Integer(Length(FView.Shown)));
  Assert.IsFalse(TFile.Exists(TPath.Combine(FFolder, TAtlasNotifyHistory.cFileName)));
end;

procedure TAtlasIdeIssueNotifyTests.OpenKeepsEntry;
begin
  Comment(cFirstOfSecond);
  Poll;
  Assert.IsTrue(FCenter.RunAction(Items[High(Items)].Id, 0));
  Assert.AreEqual('firma/b #7 de', string.Join('|', FOpened));
  Assert.AreEqual(cFirstOfSecond, Integer(Length(Items)));
  Assert.IsTrue(Items[High(Items)].Read);
  Assert.IsFalse(Items[0].Read);
  Assert.AreEqual(cFirstOfSecond - 1, Dots);
end;

procedure TAtlasIdeIssueNotifyTests.SeenAndReadAreOneWay;
begin
  Comment(2);
  Poll;
  FNotify.Seen(Repository(cFirst), '#2');
  Assert.IsTrue(Items[1].Read, 'in „Meine Issues“ geöffnet');
  Assert.IsFalse(Items[0].Read);
  Assert.AreEqual(1, Dots);
  FCenter.MarkRead(Items[0].Id);
  Assert.AreEqual(1, Dots, 'als gelesen markiert, aber nicht geöffnet');
end;

procedure TAtlasIdeIssueNotifyTests.ReopenedQuotesOnce;
begin
  FReopened := '#1';
  Comment(2);
  Poll;
  Assert.IsTrue(Items[0].Title.Contains('Kommentar 1'));
  Assert.AreEqual('Titel 1', Items[0].Text);
  Assert.IsTrue(Items[1].Text.Contains('Kommentar 2'));
end;

procedure TAtlasIdeIssueNotifyTests.RestartOpensWithCurrentConnection;
begin
  Comment(1);
  Poll;
  Restart;
  Assert.AreEqual(1, Integer(Length(Items)), 'nichts doppelt');
  Assert.IsFalse(Items[0].Read);
  FCenter.RunAction(Items[0].Id, 0);
  Assert.AreEqual('firma/a #1 de', string.Join('|', FOpened));
  Assert.IsTrue(Items[0].Read);
  Restart;
  Assert.IsTrue(Items[0].Read);
end;

procedure TAtlasIdeIssueNotifyTests.OldEntryOpensAtItsComment;
var
  mOld, mNew, mNewest: TAtlasTrackerChange;
begin
  mOld := CommentOn(1, 90);
  mNew := CommentOn(2, 30);
  mNewest := CommentOn(3, 10);
  FChanges := [mOld];
  Poll;
  FNotify.Seen(Repository(cFirst), '#1');
  Restart;
  FChanges := [mNew];
  Poll;

  FCenter.RunAction(Items[1].Id, 0);
  Assert.AreEqual(Double(mOld.Time), Double(FAnchor), 1E-7, 'die Meldung zum alten Kommentar');

  Restart;
  FChanges := [mNewest];
  Poll;
  FCenter.RunAction(Items[1].Id, 0);
  Assert.AreEqual(Double(mNew.Time), Double(FAnchor), 1E-7, 'gelesen, der neueste ist ungesehen');
end;

procedure TAtlasIdeIssueNotifyTests.CommentOfOtherWindowIsNotRepeated;
var
  mFirst, mSecond: TAtlasTrackerChange;
begin
  mFirst := CommentOn(1, 90);
  mSecond := CommentOn(2, 30);
  WriteByOther([mFirst]);
  FChanges := [mFirst, mSecond];
  Poll;
  Assert.AreEqual(2, Integer(Length(Items)));
  Assert.IsFalse(Items[0].Title.Contains('2 '), 'nur der zweite Kommentar: ' + Items[0].Title);
  Assert.IsTrue(Items[0].Text.Contains('Kommentar 2'));
  Assert.AreEqual('anderes Fenster', Items[1].Title);
  Assert.AreEqual(1, FAsked);
  FCenter.RunAction(Items[0].Id, 0);
  Assert.AreEqual(Double(mFirst.Time), Double(FAnchor), 1E-7, 'Punkt: beide Kommentare waren ungesehen');

  Restart;
  FView.Shown := nil;
  FAsked := 0;
  Poll;
  Assert.AreEqual(2, Integer(Length(Items)), 'beide stehen schon im Verlauf');
  Assert.AreEqual(1, Dots);
  Assert.AreEqual(1, Integer(Length(FView.Shown)), 'eingeblendet wird auch dann');
  Assert.IsTrue(FView.Shown[0].Contains('2 '), FView.Shown[0]);
  Assert.AreEqual(1, FAsked);
end;

procedure TAtlasIdeIssueNotifyTests.ReopenedElsewhereLeavesComment;
var
  mState, mComment: TAtlasTrackerChange;
begin
  mState := CommentOn(0, 90);
  mState.Kind := TAtlasTrackerChangeKind.State;
  mState.Text := '';
  mState.Value := 'Offen';
  mComment := CommentOn(1, 30);
  WriteByOther([mState]);
  FReopened := '#1';
  FChanges := [mState, mComment];
  Poll;
  Assert.AreEqual(2, Integer(Length(Items)));
  Assert.IsFalse(Items[0].Title.Contains('Offen'), Items[0].Title);
  Assert.IsTrue(Items[0].Text.Contains('Kommentar 1'), Items[0].Text);
  Assert.AreEqual(1, FAskedState);
  Assert.AreEqual(1, FAsked);
  Assert.IsTrue(FView.Shown[0].Contains('Kommentar 1'), 'Einblendung mit Grund: ' + FView.Shown[0]);
end;

procedure TAtlasIdeIssueNotifyTests.MentionOpensExactly;
var
  mOld, mMention: TAtlasTrackerChange;
begin
  FReopened := '#1';
  mOld := CommentOn(1, 40);
  mMention := CommentOn(2, 20);
  mMention.Mention := True;
  // Bearbeiteter Kommentar: entstanden vor der Änderung.
  mMention.Anchor := IncMinute(mMention.Time, -5);
  FChanges := [mOld, mMention];
  Poll;

  Assert.AreEqual(2, Integer(Length(Items)));
  Assert.AreEqual(1, FAsked, 'eine Erwähnung ist nie „wieder geöffnet“');
  Assert.IsTrue(Items[0].Text.Contains('Kommentar 2'));
  Assert.AreEqual(Items[0].Title + '|„Kommentar 2“', FView.Shown[0]);
  Assert.IsFalse(Items[1].Text.Contains('Kommentar 2'), 'nicht zweimal');
  Assert.IsTrue(FCenter.RunAction(Items[0].Id, 0));
  Assert.AreEqual(Double(mMention.Anchor), Double(FAnchor), 1E-7);

  // Noch einmal gemeldet kommt nichts dazu.
  FAnchor := 0;
  Restart;
  Poll;
  Assert.AreEqual(2, Integer(Length(Items)));
  Assert.IsTrue(FCenter.RunAction(Items[0].Id, 0));
  Assert.AreEqual(Double(mMention.Anchor), Double(FAnchor), 1E-7, 'nach dem Neustart');
end;

procedure TAtlasIdeIssueNotifyTests.RefreshAppliesDays;
begin
  Comment(1);
  Poll;
  Configure(0);
  FNotify.Refresh;
  Assert.AreEqual(0, Integer(Length(Items)));
  Assert.IsFalse(TFile.Exists(TPath.Combine(FFolder, TAtlasNotifyHistory.cFileName)));
end;

procedure TAtlasIdeIssueNotifyTests.TickSavesLater;
var
  mFile: string;
  mLock: IInterface;
begin
  mFile := TPath.Combine(FFolder, TAtlasNotifyHistory.cFileName);
  mLock := TTrackerTestEnvironment.Files.Lock(mFile + TAtlasIdeIssueNotifyHistory.cLockExtension, 0);
  Comment(1);
  Poll;
  Assert.AreEqual(1, Integer(Length(Items)));
  Assert.IsFalse(TFile.Exists(mFile));
  mLock := nil;
  FTick();
  Assert.IsTrue(TFile.Exists(mFile));
end;

procedure TAtlasIdeIssueNotifyTests.StopTakesHistoryOut;
begin
  Comment(1);
  Poll;
  FNotify.Stop;
  Assert.AreEqual(0, Integer(Length(Items)));
  Restart;
  Assert.AreEqual(1, Integer(Length(Items)));
end;

procedure TAtlasIdeIssueNotifyTests.PersonOfNotice;
const
  cAvatar = 'https://avatars.example/jana';
var
  mOther: TAtlasTrackerChange;
begin
  FChanges := [CommentOn(1, 30)];
  FChanges[0].AuthorAvatar := cAvatar;
  Poll;
  Assert.AreEqual('jana ' + cAvatar, string.Join('|', FView.Persons));
  Assert.IsTrue(HasPicture(Items[0]));
  mOther := CommentOn(3, 10);
  mOther.Author := 'ben';
  FChanges := [CommentOn(2, 20), mOther];
  FView.Persons := nil;
  // PollNow fragt frühestens nach einer Minute wieder.
  Restart;
  Poll;
  Assert.AreEqual(1, Integer(Length(FView.Persons)));
  Assert.AreEqual('', FView.Persons[0], 'zwei Personen');
  Assert.AreEqual(2, Integer(Length(Items)));
  Assert.IsFalse(HasPicture(Items[0]));
  Assert.IsTrue(HasPicture(Items[1]));
end;

procedure TAtlasIdeIssueNotifyTests.ChangedPicturesReachEntries;
var
  mId: Integer;
begin
  Comment(2);
  Poll;
  FCenter.MarkRead(Items[1].Id);
  mId := Items[0].Id;
  FView.PicturesOff := True;
  Assert.IsTrue(HasPicture(Items[0]), 'noch nicht gemeldet');
  FView.Changed();
  Assert.IsFalse(HasPicture(Items[0]));
  FView.PicturesOff := False;
  FView.Changed();
  Assert.IsTrue(HasPicture(Items[0]));
  Assert.AreEqual(2, Integer(Length(Items)));
  Assert.AreEqual(mId, Items[0].Id);
  Assert.IsFalse(Items[0].Read);
  Assert.IsTrue(Items[1].Read);
  Assert.AreEqual(1, Integer(Length(FView.Shown)), 'keine neue Einblendung');
end;

procedure TAtlasIdeIssueNotifyTests.StopLeavesNoCode;
var
  mShown: TArray<IAtlasNotification>;
begin
  Comment(1);
  Poll;
  mShown := Items;
  Assert.IsTrue(HasPicture(mShown[0]));
  FNotify.Stop;
  Assert.IsFalse(HasPicture(mShown[0]));
  Assert.AreEqual(0, Integer(Length(mShown[0].Actions)));
  Assert.IsFalse(Assigned(FView.Changed));
  Assert.AreEqual(0, TAtlasNotificationCenter.DefaultCenter.ReleaseOwned(
    function(AReference: Pointer): Boolean
    begin
      Result := True;
    end), 'nichts mehr zu entfernen');
  mShown := nil;
end;

procedure TAtlasIdeIssueNotifyTests.MentionStandSurvives;
var
  mAsked: TDateTime;
  mStand: TDateTime;
  mMention, mOther: TAtlasTrackerChange;
begin
  mAsked := 0;
  mStand := IncMinute(TTimeZone.Local.ToUniversalTime(Now), -60);
  FAnswer :=
    function(var APoll: TAtlasTrackerPoll): Boolean
    begin
      mAsked := APoll.MentionSince;
      APoll.MentionLatest := mStand;
      Result := True;
    end;
  Configure(0);
  Restart;
  mMention := CommentOn(1, 20);
  mMention.Mention := True;
  mMention.Anchor := mMention.Time;
  FChanges := [mMention, CommentOn(2, 10)];
  Poll;
  Assert.IsTrue(mAsked > mMention.Time, 'neue Verbindung: ab jetzt');
  Assert.AreEqual(1, Dots);
  FNotify.Seen(Repository(cFirst), '#1');
  // Die Erwähnung kam aus den geänderten Issues; jetzt nennt sie auch die andere Abfrage.
  Restart;
  mOther := CommentOn(3, 5);
  mOther.Key := '#2';
  FChanges := [mMention, mOther];
  Poll;
  Assert.AreEqual(Double(mStand), Double(mAsked), 1E-7);
  Assert.AreEqual('#2', string.Join(',', FNotify.Unseen(Repository(cFirst))), 'gesehen bleibt gesehen');
end;

procedure TAtlasIdeIssueNotifyTests.RejectionIsSaved;
const
  cTimeoutMs = 10000;
  cStepMs = 10;
var
  mWaited: Integer;
  mStart: TDateTime;
begin
  mStart := IncMilliSecond(TTimeZone.Local.ToUniversalTime(Now), -2);
  FAnswer :=
    function(var APoll: TAtlasTrackerPoll): Boolean
    begin
      APoll.Me := 'marco';
      APoll.Scope := [TAtlasTrackerNotifyPart.Mentioned];
      APoll.MentionStatus := TAtlasHttpStatus.cForbidden;
      Result := False;
    end;
  FNotify.PollNow;
  mWaited := 0;
  while (Length(Items) = 0) and (mWaited < cTimeoutMs) do
  begin
    CheckSynchronize(cStepMs);
    Inc(mWaited, cStepMs);
  end;
  Assert.AreEqual(1, Integer(Length(Items)), 'Fehler gemeldet');
  Assert.IsTrue(TAtlasTrackerNotify.Load(TTrackerTestEnvironment.Files,
    FFolder).Connections[0].MentionsSince >= mStart);
end;

procedure TAtlasIdeIssueNotifyTests.OtherAccessForgetsTheUser;
const
  cWaitMs = 500;
  cStepMs = 10;
var
  mAsked, mMe: string;
  mWaited, mUpdates: Integer;
begin
  mMe := 'marco';
  mAsked := '?';
  FAnswer :=
    function(var APoll: TAtlasTrackerPoll): Boolean
    begin
      mAsked := APoll.Me;
      APoll.Me := mMe;
      Result := True;
    end;
  Restart;
  Comment(1);
  Poll;
  Assert.AreEqual(1, Dots);
  Assert.AreEqual('marco', FNotify.LoginOf(Repository(cFirst)));

  // Eine Abfrage läuft noch, während der Zugang wechselt.
  mUpdates := FUpdates;
  FNotify.AccessChanged;
  FNotify.PollNow;
  FNotify.AccessChanged;
  mWaited := 0;
  while mWaited < cWaitMs do
  begin
    CheckSynchronize(cStepMs);
    Inc(mWaited, cStepMs);
  end;
  Assert.AreEqual(mUpdates, FUpdates, 'zählt nicht mehr');
  Assert.AreEqual('', FNotify.LoginOf(Repository(cFirst)));
  Assert.AreEqual('marco', TAtlasTrackerNotify.Load(TTrackerTestEnvironment.Files, FFolder).Connections[0].FormerMe,
    'auch nach einem Neustart');
  Assert.AreEqual(1, Dots, 'noch unbekannt, wer es ist');

  mMe := 'anna';
  FNotify.PollNow;
  mWaited := 0;
  while (Dots > 0) and (mWaited < cWaitMs * 10) do
  begin
    CheckSynchronize(cStepMs);
    Inc(mWaited, cStepMs);
  end;
  Assert.AreEqual('', mAsked, 'neu gefragt');
  Assert.AreEqual(0, Dots);
  Assert.AreEqual('anna', FNotify.LoginOf(Repository(cFirst)));
  Assert.AreEqual(1, Integer(Length(Items)), 'der Verlauf bleibt');
end;

procedure TAtlasIdeIssueNotifyTests.LoginAskedWithOldAccessIsIgnored;
var
  mAccess: Integer;
begin
  mAccess := FNotify.Access;
  FNotify.KeepLogin(Repository(cFirst), 'marco', mAccess);
  Assert.AreEqual('marco', FNotify.LoginOf(Repository(cFirst)));
  FNotify.AccessChanged;
  FNotify.KeepLogin(Repository(cFirst), 'marco', mAccess);
  Assert.AreEqual('', FNotify.LoginOf(Repository(cFirst)), 'gefragt mit dem alten Zugang');
  FNotify.KeepLogin(Repository(cFirst), 'anna', FNotify.Access);
  Assert.AreEqual('anna', FNotify.LoginOf(Repository(cFirst)));
  Assert.AreEqual('', TAtlasTrackerNotify.Load(TTrackerTestEnvironment.Files, FFolder).Connections[0].FormerMe);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssueNotifyTests);

end.
