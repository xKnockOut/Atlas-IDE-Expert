/// <summary>Tests zum Laden von „Diese Woche“ (#2441): wann es den Reiter gibt und was er bekommt, gegen einen
/// Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.TimeBooking.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek,
  Atlas.IDE.Tracker.Issues.IdeWorkflow,
  Atlas.IDE.Tracker.Issues.TimeBooking,
  Atlas.IDE.Tracker.Issues.TimeClock,
  Atlas.IDE.Tracker.Issues.TimeStore,
  Atlas.Tests.TrackerPages;

type
  /// <summary>Merkt sich, was der Reiter zeigen soll.</summary>
  TWeekSpy = class(TInterfacedObject, IAtlasTimeWeekView)
  private
    FWeeks: Integer;
    FWeek: TAtlasTimeWeek;
    FFailure: string;
  public
    /// <inheritdoc/>
    procedure ShowWeek(const AWeek: TAtlasTimeWeek);
    /// <inheritdoc/>
    procedure ShowFailed(const AText: string);
    /// <summary>Gab es schon eine Antwort?</summary>
    function Answered: Boolean;
    /// <summary>So oft kam eine Woche.</summary>
    property Weeks: Integer read FWeeks;
    /// <summary>Zuletzt gezeigte Woche.</summary>
    property Week: TAtlasTimeWeek read FWeek;
    /// <summary>Grund, warum keine Woche kam; '' ohne.</summary>
    property Failure: string read FFailure;
  end;

  /// <summary>Tests von TAtlasIdeTimeBooking.WeekHandler und TAtlasIdeTrackerSync.ReadTime.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTimeBookingWeekTests = class
  private
    FSettings: TAtlasSettingsSource;
    FLanguage: TAtlasLanguage;
    FFolder: string;
    FClock: TAtlasTimeClock;
    FStore: TAtlasTimeStore;
    FSync: TAtlasIdeTrackerSync;
    FBooking: TAtlasIdeTimeBooking;
    FBookingRef: IInterface;
    /// <summary>Antworten des Trackers.</summary>
    FPages: TTrackerPages;
    /// <summary>Hält FPages.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Liegt ein Token im Anmeldespeicher?</summary>
    FHasToken: Boolean;
    FSpy: TWeekSpy;
    FView: IAtlasTimeWeekView;
    /// <summary>Einstellung issues.timeWeek auf AOn; Zeiterfassung an.</summary>
    procedure UseSettings(AOn: Boolean);
    /// <summary>Woche für das Projekt ATL laden und auf die Antwort warten.</summary>
    procedure LoadWeek;
  public
    /// <summary>YouTrack mit Token, issues.timeWeek an, Texte auf Deutsch.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Alles freigeben, Einstellungen und Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>issues.timeWeek aus: kein Reiter, keine Anfrage.</summary>
    [Test]
    procedure SwitchedOffHasNoWeek;
    /// <summary>GitHub, ein unbekannter Anbieter oder ein leeres Ziel (kein Projekt offen): kein Reiter.</summary>
    [Test]
    procedure WithoutReaderOrServerNoWeek;
    /// <summary>Erst der Reiter fragt, und zwar einmal nach der laufenden Woche; die Woche kommt an die Ansicht.
    /// </summary>
    [Test]
    procedure LoadsTheCurrentWeek;
    /// <summary>Ohne Token steht der Grund im Reiter, ohne Anfrage.</summary>
    [Test]
    procedure WithoutTokenNamesTheReason;
    /// <summary>Token abgelehnt: der Grund statt der Woche.</summary>
    [Test]
    procedure RejectedTokenNamesTheReason;
    /// <summary>Nach dem Anhalten fragt der Reiter nicht mehr und bekommt nichts.</summary>
    [Test]
    procedure NothingAfterStop;
    /// <summary>„Offene Zeitbuchungen“ gibt dem Dialog den Lader mit, bei GitHub keinen.</summary>
    [Test]
    procedure DialogGetsTheLoader;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Files,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.TimeWeek,
  Atlas.IDE.Tracker.Issues.Views,
  Atlas.IDE.Tracker.Issues.YouTrackWorkItems,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.Wait;

const
  /// <summary>Server der Tests.</summary>
  cServer = 'https://tracker.example';
  /// <summary>Tag der Unix-Zeit 0.</summary>
  cUnixDay = 25569;
  /// <summary>Millisekunden eines Tages.</summary>
  cMsPerDay = 86400000;

type
  /// <summary>Dialoge, die sich nur merken, ob „Offene Zeitbuchungen“ einen Lader bekam.</summary>
  TTimeDialogsSpy = class(TInterfacedObject, IAtlasTimeDialogs)
  private
    FShown: Integer;
    FWithWeek: Boolean;
  public
    /// <inheritdoc/>
    function Book(const ARequest: TAtlasTimeRequest; const AOnBook: TAtlasTimeBookEvent;
      const APrepare: TAtlasTimeBookPrepared; out AItem: TAtlasTrackerWorkItem): TAtlasTimeDecision;
    /// <inheritdoc/>
    function ChooseOpen(const AItems: TArray<TAtlasTimeOpen>; const AWeek: TAtlasTimeWeekOpen;
      out AIndex: Integer): TAtlasTimeListAction;
    /// <summary>So oft erschien die Liste.</summary>
    property Shown: Integer read FShown;
    /// <summary>Zuletzt mit Lader für die Woche.</summary>
    property WithWeek: Boolean read FWithWeek;
  end;

function TTimeDialogsSpy.Book(const ARequest: TAtlasTimeRequest; const AOnBook: TAtlasTimeBookEvent;
  const APrepare: TAtlasTimeBookPrepared; out AItem: TAtlasTrackerWorkItem): TAtlasTimeDecision;
begin
  AItem := Default(TAtlasTrackerWorkItem);
  Result := TAtlasTimeDecision.Later;
end;

function TTimeDialogsSpy.ChooseOpen(const AItems: TArray<TAtlasTimeOpen>; const AWeek: TAtlasTimeWeekOpen;
  out AIndex: Integer): TAtlasTimeListAction;
begin
  Inc(FShown);
  FWithWeek := Assigned(AWeek);
  AIndex := -1;
  Result := TAtlasTimeListAction.Close;
end;

/// <summary>Ziel beim Anbieter AProvider auf dem Server der Tests.</summary>
function TargetAt(const AProvider: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(AProvider, cServer, 'ATL', '');
end;

/// <summary>Adresse der Buchungen der laufenden Woche.</summary>
function WeekUrl: string;
var
  mMonday: Integer;
begin
  mMonday := TAtlasTimeWeekPlan.Monday(Date);
  Result := TAtlasYouTrackWorkItems.PageUrl(TargetAt(TAtlasTrackerTarget.cYouTrack), mMonday, mMonday + 6, 0);
end;

/// <summary>Anbieter zum Namen, wie ihn der Kontext der Issues liefert.</summary>
function ProviderNamed(const AName: string): IAtlasTrackerProvider;
begin
  Result := nil;
  if AName = TAtlasTrackerTarget.cYouTrack then
  begin
    Result := TAtlasYouTrackTracker.Create;
  end
  else if AName = TAtlasTrackerTarget.cGitHub then
  begin
    Result := TAtlasGitHubTracker.Create;
  end;
end;

{ TWeekSpy }

procedure TWeekSpy.ShowWeek(const AWeek: TAtlasTimeWeek);
begin
  Inc(FWeeks);
  FWeek := AWeek;
end;

procedure TWeekSpy.ShowFailed(const AText: string);
begin
  FFailure := AText;
end;

function TWeekSpy.Answered: Boolean;
begin
  Result := (FWeeks > 0) or (FFailure <> '');
end;

{ TAtlasTimeBookingWeekTests }

procedure TAtlasTimeBookingWeekTests.SetUp;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FSettings := TAtlasSettings.Source;
  UseSettings(True);
  TAtlasTrackerFiles.Install(TAtlasTrackerLocalFiles.Create, nil);
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-timebooking-' + TGUID.NewGuid.ToString);
  ForceDirectories(FFolder);
  FClock := TAtlasTimeClock.Create(
    function: TDateTime
    begin
      Result := Now;
    end, 10);
  FStore := TAtlasTimeStore.Create(TPath.Combine(FFolder, 'time.json'), FClock, nil);
  FPages := TTrackerPages.Create;
  FTransport := FPages;
  FHasToken := True;
  FSync := TAtlasIdeTrackerSync.Create(
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := nil;
      if FHasToken then
      begin
        Result := FTransport;
      end;
    end, nil);
  FBooking := TAtlasIdeTimeBooking.Create(FSync,
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := ProviderNamed(AName);
    end, nil, nil, FStore, nil);
  FBookingRef := FBooking;
  FSpy := TWeekSpy.Create;
  FView := FSpy;
end;

procedure TAtlasTimeBookingWeekTests.TearDown;
begin
  FBooking.Stop;
  FreeAndNil(FSync);
  FBooking := nil;
  FBookingRef := nil;
  FreeAndNil(FStore);
  FreeAndNil(FClock);
  FSpy := nil;
  FView := nil;
  FPages := nil;
  FTransport := nil;
  TAtlasTrackerViews.Use(Default(TAtlasTrackerWindows));
  TAtlasTrackerFiles.Uninstall;
  TDirectory.Delete(FFolder, True);
  FFolder := '';
  TAtlasSettings.Use(FSettings);
  FSettings := Default(TAtlasSettingsSource);
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasTimeBookingWeekTests.UseSettings(AOn: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.IssuesTimeTracking := True;
  mSettings.IssuesTimeWeek := AOn;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TAtlasTimeBookingWeekTests.LoadWeek;
var
  mOpen: TAtlasTimeWeekOpen;
begin
  mOpen := FBooking.WeekHandler(TargetAt(TAtlasTrackerTarget.cYouTrack));
  Assert.IsTrue(Assigned(mOpen), 'Reiter vorhanden');
  Assert.AreEqual('', FPages.Calls, 'erst der Reiter fragt');
  mOpen(FView);
  Assert.IsTrue(TTestWait.Synchronized(
    function: Boolean
    begin
      Result := FSpy.Answered;
    end), 'Antwort im Hauptthread');
end;

procedure TAtlasTimeBookingWeekTests.SwitchedOffHasNoWeek;
begin
  UseSettings(False);
  Assert.IsFalse(Assigned(FBooking.WeekHandler(TargetAt(TAtlasTrackerTarget.cYouTrack))));
  Assert.AreEqual('', FPages.Calls);
end;

procedure TAtlasTimeBookingWeekTests.WithoutReaderOrServerNoWeek;
begin
  Assert.IsFalse(Assigned(FBooking.WeekHandler(TargetAt(TAtlasTrackerTarget.cGitHub))), 'GitHub');
  Assert.IsFalse(Assigned(FBooking.WeekHandler(TargetAt('jira'))), 'unbekannter Anbieter');
  Assert.IsFalse(Assigned(FBooking.WeekHandler(Default(TAtlasTrackerTarget))), 'kein Projekt');
  Assert.IsFalse(Assigned(FBooking.WeekHandler(TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, '', '',
    ''))), 'ohne Server');
end;

procedure TAtlasTimeBookingWeekTests.LoadsTheCurrentWeek;
begin
  FPages.Answer(WeekUrl, Format('[{"date":%d,"duration":{"minutes":85},"type":{"name":"Test"},' +
    '"issue":{"idReadable":"ATL-9","summary":"Parser"}}]', [(Int64(Trunc(Date)) - cUnixDay) * cMsPerDay]));
  LoadWeek;
  Assert.AreEqual('', FSpy.Failure);
  Assert.AreEqual(1, FSpy.Weeks, 'genau eine Antwort');
  Assert.AreEqual(TAtlasTimeWeekPlan.Monday(Date), FSpy.Week.Monday);
  Assert.AreEqual(1, Integer(Length(FSpy.Week.Rows)));
  Assert.AreEqual('ATL-9', FSpy.Week.Rows[0].Key);
  Assert.AreEqual(85, FSpy.Week.Total);
  Assert.AreEqual(WeekUrl, FPages.Calls, 'eine Anfrage, nur lesend');
end;

procedure TAtlasTimeBookingWeekTests.WithoutTokenNamesTheReason;
begin
  FHasToken := False;
  LoadWeek;
  Assert.AreEqual('Kein Tracker oder kein Token für dieses Projekt.', FSpy.Failure);
  Assert.AreEqual('', FPages.Calls);
end;

procedure TAtlasTimeBookingWeekTests.RejectedTokenNamesTheReason;
begin
  FPages.Reject(WeekUrl, 401);
  LoadWeek;
  Assert.AreEqual('Kein Zugang zum Tracker oder Token abgelehnt.', FSpy.Failure);
  Assert.AreEqual(0, FSpy.Weeks);
end;

procedure TAtlasTimeBookingWeekTests.NothingAfterStop;
var
  mOpen: TAtlasTimeWeekOpen;
begin
  mOpen := FBooking.WeekHandler(TargetAt(TAtlasTrackerTarget.cYouTrack));
  FBooking.Stop;
  mOpen(FView);
  CheckSynchronize(50);
  Assert.IsFalse(FSpy.Answered);
  Assert.AreEqual('', FPages.Calls);
end;

procedure TAtlasTimeBookingWeekTests.DialogGetsTheLoader;
var
  mDialogs: TTimeDialogsSpy;
  mWindows: TAtlasTrackerWindows;
begin
  mDialogs := TTimeDialogsSpy.Create;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Time := mDialogs;
  TAtlasTrackerViews.Use(mWindows);
  FBooking.ShowOpen(TargetAt(TAtlasTrackerTarget.cYouTrack));
  Assert.IsTrue(mDialogs.WithWeek, 'YouTrack');
  FBooking.ShowOpen(TargetAt(TAtlasTrackerTarget.cGitHub));
  Assert.IsFalse(mDialogs.WithWeek, 'GitHub');
  Assert.AreEqual(2, mDialogs.Shown);
end;

end.
