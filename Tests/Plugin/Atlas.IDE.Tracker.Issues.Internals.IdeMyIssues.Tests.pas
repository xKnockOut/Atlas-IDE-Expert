/// <summary>Tests zu „Meine Issues“ als Ganzem: Zusammensetzung und Lebensdauer der Dienste, ohne IDE und Netz.
/// </summary>
/// <remarks>Die Dienste laufen mit ihren echten Haken; nur Tracker, Fenster und Willkommensseite sind ersetzt (#4343).
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues.Tests;

interface

uses
  System.SyncObjs,
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Welcome,
  Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues,
  Atlas.Tests.TrackerWelcome,
  Atlas.Plugin.CiBuild.Contract;

type
  /// <summary>„Meine Issues“, das seine Freigabe meldet.</summary>
  TWatchedIssues = class(TAtlasIdeIssues)
  strict private
    /// <summary>Anzahl der Freigaben.</summary>
    class var FFreed: Integer;
  public
    /// <summary>Zählt die Freigabe.</summary>
    destructor Destroy; override;
    /// <summary>Anzahl der Freigaben.</summary>
    class property Freed: Integer read FFreed write FFreed;
  end;

  /// <summary>Tracker, der drei Issues liefert und jede Anfrage zählt; beim Halten wartet er auf Freigabe.</summary>
  TGatedNet = class(TInterfacedObject, IAtlasCiTransport)
  strict private
    /// <summary>Anzahl der Anfragen.</summary>
    FCalls: Integer;
    /// <summary>Offen, solange Anfragen durchgehen.</summary>
    FGate: TEvent;
  public
    /// <summary>Anfragen gehen durch.</summary>
    constructor Create;
    /// <summary>Gibt das Tor frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Anzahl der Anfragen bisher.</summary>
    function Calls: Integer;
    /// <summary>Zu: Anfragen warten. Offen: Sie gehen durch.</summary>
    property Gate: TEvent read FGate;
  end;

  /// <summary>Start, Abfrage, Ansicht und Ende.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeMyIssuesTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FPrevious: TAtlasSettingsSource;
    /// <summary>Willkommensseite mit dem Projekt Kasse.</summary>
    FWelcome: TAtlasTrackerWelcomeFake;
    /// <summary>Hält FWelcome.</summary>
    FWelcomeRef: IAtlasTrackerWelcome;
    /// <summary>Antworten des Trackers.</summary>
    FNet: TGatedNet;
    /// <summary>Hält FNet.</summary>
    FNetRef: IAtlasCiTransport;
    /// <summary>Geprüftes „Meine Issues“.</summary>
    FIssues: TWatchedIssues;
    /// <summary>Hält FIssues.</summary>
    FIssuesRef: IInterface;
    /// <summary>So oft meldete „Meine Issues“, dass neu gefragt wurde.</summary>
    FRequeried: Integer;
    /// <summary>Läuft einer der Dienste?</summary>
    function AnyService: Boolean;
    /// <summary>Wartet, bis der Tracker ACount Anfragen bekommen hat.</summary>
    function Asked(ACount: Integer): Boolean;
    /// <summary>Wartet, bis keine Abfrage mehr läuft.</summary>
    function Settled: Boolean;
  public
    /// <summary>„Meine Issues“ mit einem Projekt bei YouTrack, noch nicht gestartet.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Hält an und räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Start legt alle Dienste an, Stop löst sie und den Ring über den Besitzer.</summary>
    [Test]
    procedure StopReleasesEverything;
    /// <summary>Nach Stop und erneutem Start gibt es wieder Dienste, und auch danach bleibt nichts hängen.</summary>
    [Test]
    procedure SecondStartWorks;
    /// <summary>Eine Antwort, die erst nach Stop kommt, erreicht nichts mehr.</summary>
    [Test]
    procedure LateAnswerReachesNothing;
    /// <summary>„Jetzt abfragen“ fragt die Liste vor ihrer Zeit und meldet es den übrigen Zahlen.</summary>
    [Test]
    procedure QueryNowTellsTheOthers;
    /// <summary>„Nach Stimmen sortieren“ gilt auch, solange der Filter einer Kachel gilt.</summary>
    [Test]
    procedure TileFilterIsSortedByVotes;
    /// <summary>Ein neues Token gibt den Zugängen eine andere Nummer; eigene Kacheln fragen dann wieder.</summary>
    [Test]
    procedure NewTokenChangesTheAccessNumber;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.Wait,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Session,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.Files.TestSupport,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack;

const
  cProject = 'C:\Kasse\Kasse.dproj';

/// <summary>Der Tracker aus der .atlas: YouTrack, Projekt KASSE.</summary>
function TeamTracker(AProject: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://youtrack.firma.local', 'KASSE', '');
end;

/// <summary>Issue AKey mit AVotes Stimmen.</summary>
function Issue(const AKey: string; AVotes: Integer): TAtlasTrackerIssue;
begin
  Result := TAtlasTrackerIssue.Empty;
  Result.Key := AKey;
  Result.Votes := AVotes;
end;

{ TWatchedIssues }

destructor TWatchedIssues.Destroy;
begin
  Inc(FFreed);
  inherited Destroy;
end;

{ TGatedNet }

constructor TGatedNet.Create;
begin
  inherited Create;
  FGate := TEvent.Create(nil, True, True, '');
end;

destructor TGatedNet.Destroy;
begin
  FGate.Free;
  inherited Destroy;
end;

function TGatedNet.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  TInterlocked.Increment(FCalls);
  FGate.WaitFor(TTestWait.cSynchronizedMs);
  AStatus := TAtlasHttpStatus.cOk;
  AText := '[{"idReadable": "KASSE-7", "summary": "Bon fehlt"}]';
  AError := TAtlasCiFetchError.None;
  Result := True;
end;

function TGatedNet.Calls: Integer;
begin
  Result := TInterlocked.CompareExchange(FCalls, 0, 0);
end;

{ TAtlasIdeMyIssuesTests }

procedure TAtlasIdeMyIssuesTests.Setup;
var
  mSettings: TAtlasPluginSettings;
  mWindows: TAtlasTrackerWindows;
  mHooks: TAtlasIdeIssuesHooks;
begin
  FPrevious := TAtlasSettings.Source;
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.WelcomePageIssues := True;
  PutSetting(mSettings, 'WelcomePageVersions', False);
  PutSetting(mSettings, 'WelcomePageSprint', False);
  PutSetting(mSettings, 'IssuesSavedQueries', False);
  PutSetting(mSettings, 'IssuesCountsQueries', False);
  PutSetting(mSettings, 'IssuesNotify', False);
  PutSetting(mSettings, 'IssuesRights', False);
  PutSetting(mSettings, 'IssuesReactions', True);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
  TTrackerTestEnvironment.Install(TAtlasTrackerTestFiles.Create, nil);
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Services.TeamTracker := TeamTracker;
  TTrackerTestEnvironment.Use(mWindows);
  FNet := TGatedNet.Create;
  FNetRef := FNet;
  FWelcome := TAtlasTrackerWelcomeFake.Create(cProject);
  FWelcomeRef := FWelcome;
  FRequeried := 0;
  TWatchedIssues.Freed := 0;
  FIssues := TWatchedIssues.Create(FWelcomeRef, nil, TTrackerTestEnvironment.Current);
  FIssuesRef := FIssues;
  mHooks := Default(TAtlasIdeIssuesHooks);
  mHooks.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := TAtlasYouTrackTracker.Create;
    end;
  mHooks.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := FNetRef;
    end;
  mHooks.Requeried :=
    procedure
    begin
      Inc(FRequeried);
    end;
  FIssues.Context.Hooks := mHooks;
end;

procedure TAtlasIdeMyIssuesTests.TearDown;
begin
  FNet.Gate.SetEvent;
  if FIssuesRef <> nil then
  begin
    FIssues.Stop;
  end;
  FIssues := nil;
  FIssuesRef := nil;
  CheckSynchronize;
  FNet := nil;
  FNetRef := nil;
  FWelcome := nil;
  FWelcomeRef := nil;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  TTrackerTestEnvironment.Uninstall;
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

function TAtlasIdeMyIssuesTests.AnyService: Boolean;
begin
  Result := (FIssues.Services.Preview <> nil) or (FIssues.Services.Board <> nil) or
    (FIssues.Services.FlowMap <> nil) or (FIssues.Services.PaletteSearch <> nil) or
    (FIssues.Services.Notify <> nil) or (FIssues.Services.Attach <> nil) or (FIssues.Services.Reopened <> nil) or
    (FIssues.Services.Finish <> nil);
end;

function TAtlasIdeMyIssuesTests.Asked(ACount: Integer): Boolean;
begin
  Result := TTestWait.Synchronized(
    function: Boolean
    begin
      Result := FNet.Calls >= ACount;
    end);
end;

function TAtlasIdeMyIssuesTests.Settled: Boolean;
begin
  Result := TTestWait.Synchronized(
    function: Boolean
    begin
      Result := FIssues.Context.QueryProject = '';
    end);
end;

procedure TAtlasIdeMyIssuesTests.StopReleasesEverything;
begin
  Assert.IsFalse(AnyService, 'vor Start');
  FIssues.Start;
  Assert.IsTrue((FIssues.Services.Preview <> nil) and (FIssues.Services.Board <> nil) and
    (FIssues.Services.FlowMap <> nil) and (FIssues.Services.PaletteSearch <> nil) and
    (FIssues.Services.Notify <> nil) and (FIssues.Services.Attach <> nil) and
    (FIssues.Services.Reopened <> nil) and (FIssues.Services.Finish <> nil), 'gestartet');
  FIssues.Stop;
  Assert.IsFalse(AnyService, 'nach Stop');
  CheckSynchronize;
  FIssues := nil;
  FIssuesRef := nil;
  Assert.AreEqual(1, TWatchedIssues.Freed, 'kein Ring über den Besitzer');
end;

procedure TAtlasIdeMyIssuesTests.SecondStartWorks;
begin
  FIssues.Start;
  FIssues.Stop;
  FIssues.Start;
  Assert.IsTrue(FIssues.Services.Preview <> nil);
  FIssues.Stop;
  CheckSynchronize;
  FIssues := nil;
  FIssuesRef := nil;
  Assert.AreEqual(1, TWatchedIssues.Freed);
end;

procedure TAtlasIdeMyIssuesTests.LateAnswerReachesNothing;
var
  mCalls: Integer;
begin
  FIssues.Start;
  FNet.Gate.ResetEvent;
  FIssues.Shown;
  Assert.IsTrue(Asked(1), 'die Abfrage läuft');
  FNet.Gate.SetEvent;
  FIssues.Stop;
  FWelcome.ForgetContents;
  mCalls := FNet.Calls;
  CheckSynchronize;
  Assert.AreEqual('', FWelcome.Contents, 'die Kachel erfährt nichts mehr');
  Assert.AreEqual(mCalls, FNet.Calls, 'keine weitere Abfrage');
  FIssues := nil;
  FIssuesRef := nil;
  Assert.AreEqual(1, TWatchedIssues.Freed);
end;

procedure TAtlasIdeMyIssuesTests.QueryNowTellsTheOthers;
var
  mCalls: Integer;
begin
  FIssues.Start;
  FIssues.Shown;
  Assert.IsTrue(Asked(1) and Settled);
  Assert.AreEqual('KASSE-7', FIssues.View.Items[0].Key);
  mCalls := FNet.Calls;
  FIssues.Shown;
  Assert.AreEqual(0, FRequeried, 'Anzeigen allein meldet nichts');
  Assert.AreEqual(mCalls, FNet.Calls, 'noch nicht fällig');
  FIssues.QueryNow;
  Assert.AreEqual(1, FRequeried);
  Assert.IsTrue(Asked(mCalls + 1), 'vor ihrer Zeit');
  Assert.IsTrue(Settled);
end;

procedure TAtlasIdeMyIssuesTests.TileFilterIsSortedByVotes;
var
  mView: TAtlasIssuesView;
begin
  FIssues.Start;
  FIssues.SetFilter('Sprint 7', TArray<TAtlasTrackerIssue>.Create(Issue('KASSE-1', 1), Issue('KASSE-2', 5),
    Issue('KASSE-3', 3)));
  FIssues.SelectTogether(TAtlasMergeOrder.Votes, TAtlasMergeFilter.None);
  mView := FIssues.View;
  Assert.AreEqual('Sprint 7', mView.Filter);
  Assert.AreEqual('KASSE-2', mView.Items[0].Key);
  Assert.AreEqual('KASSE-3', mView.Items[1].Key);
  Assert.AreEqual('KASSE-1', mView.Items[2].Key);
end;

procedure TAtlasIdeMyIssuesTests.NewTokenChangesTheAccessNumber;
var
  mBefore: Integer;
begin
  FIssues.Start;
  mBefore := FIssues.Services.AccessNumber;
  FIssues.Services.AccessChanged;
  Assert.AreNotEqual(mBefore, FIssues.Services.AccessNumber);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeMyIssuesTests);

end.
