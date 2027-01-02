/// <summary>Tests des Dienstes „offene Issues je Unit“ (#2440) mit festen Antworten statt IDE und Netz.</summary>
unit Atlas.IDE.Tracker.Issues.Providers.UnitCounts.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Tests.TrackerPages,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Host,
  Atlas.IDE.Tracker.Issues.Contract.UnitCounts,
  Atlas.IDE.Tracker.Issues.Providers.UnitCounts,
  Atlas.IDE.Tracker.Issues.Contract.MentionHooks;

type
  /// <summary>Takt, Hintergrundarbeit, Einstellung, Leiste und Klick.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeUnitCountsTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FSource: TAtlasSettingsSource;
    /// <summary>Antworten des Trackers.</summary>
    FPages: TTrackerPages;
    /// <summary>Hält FPages.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Hält die IDE der Tests.</summary>
    FHost: IAtlasTrackerHost;
    /// <summary>Geprüfter Dienst.</summary>
    FCounts: TAtlasIdeUnitCounts;
    /// <summary>Hält FCounts.</summary>
    FHold: IAtlasUnitCounts;
    /// <summary>Uhr der Tests in Millisekunden.</summary>
    FNow: UInt64;
    /// <summary>Repository des aktiven Projekts; '' ohne Tracker.</summary>
    FProject: string;
    /// <summary>Datei im vordersten Editor; '' ohne.</summary>
    FFile: string;
    /// <summary>Datei, für die die Leiste aus issues.mentions etwas zeigt.</summary>
    FBarFile: string;
    /// <summary>Hintergrundarbeit.</summary>
    FJobs: TFakeJobs;
    /// <summary>So oft sollte der Editor neu zeichnen.</summary>
    FChanges: Integer;
    /// <summary>So viele Suchen erlaubt das gemeinsame Limit noch.</summary>
    FRoom: Integer;
    /// <summary>Klick: „Repository Abfrage Unit“.</summary>
    FOpened: string;
    /// <summary>Stellt issues.counts.editor ein.</summary>
    procedure Switch(AOn: Boolean);
    /// <summary>Hooks mit festen Antworten.</summary>
    function Hooks: TAtlasUnitCountHooks;
    /// <summary>Tracker des aktiven Projekts, mit einer Abfrage aus „Meine Issues“.</summary>
    function Target(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Lässt AMs Millisekunden vergehen, dann ein Takt.</summary>
    procedure Tick(AMs: Integer);
    /// <summary>AFileName ist lange genug vorn.</summary>
    procedure Look(const AFileName: string);
    /// <summary>Hinweis hinter ALine von AFileName, „2 #7,#9“; '' ohne.</summary>
    function Hint(const AFileName, ALine: string): string;
    /// <summary>Adresse der Suche nach AUnit.</summary>
    class function PageOf(const AUnit: string): string; static;
  public
    /// <summary>Dienst mit zwei Issues zu Shop.Kasse und keinem zu Shop.Lager.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Hält den Dienst an und räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Erst nach der Ruhezeit gefragt; der Hinweis steht nur an der Zeile „unit …“ dieser Datei.</summary>
    [Test]
    procedure ShowsHintAfterRest;
    /// <summary>Eine zweite Ansicht derselben Unit fragt nicht noch einmal; ohne Treffer nichts zu zeichnen.</summary>
    [Test]
    procedure AnswersAreKept;
    /// <summary>issues.counts.editor aus: keine Abfrage, der Hinweis verschwindet.</summary>
    [Test]
    procedure SwitchedOff;
    /// <summary>IDE im Hintergrund: keine Abfrage; danach beginnt die Ruhezeit neu.</summary>
    [Test]
    procedure BackgroundAsksNothing;
    /// <summary>Ist das gemeinsame Suchlimit verbraucht (#4343), wartet die Abfrage, bis wieder Platz ist.</summary>
    [Test]
    procedure WaitsForRoom;
    /// <summary>Höchstens eine Abfrage zugleich.</summary>
    [Test]
    procedure OneRequestAtATime;
    /// <summary>Aus- und wieder eingeschaltet, während gefragt wird: Die alte Antwort verfällt.</summary>
    [Test]
    procedure DropsOldAnswer;
    /// <summary>Der Wächter schaltet die Funktion ab, während gefragt wird: Die Antwort kommt nie an. Wieder
    /// eingeschaltet fragt der Dienst neu, und eine späte Antwort gibt keine zweite Abfrage frei.</summary>
    [Test]
    procedure GuardEndsTheRequest;
    /// <summary>Die Antwort kommt nach der Rückkehr zur Datei, aber vor dem Takt: Der Hinweis wird gezeichnet.
    /// </summary>
    [Test]
    procedure DrawsAnswerBeforeTheTick;
    /// <summary>Nach Stop kommt nichts mehr an, und kein Takt arbeitet.</summary>
    [Test]
    procedure NothingAfterStop;
    /// <summary>Zeigt die Leiste aus issues.mentions etwas zur Datei: kein Hinweis und keine Abfrage.</summary>
    [Test]
    procedure MentionBarReplacesTheHint;
    /// <summary>Ohne Verbindung kein Hinweis; das Ziel ruht 10 Minuten.</summary>
    [Test]
    procedure FailurePauses;
    /// <summary>Anbieter, die nicht zählen, werden nicht in jedem Takt gefragt.</summary>
    [Test]
    procedure MissingProviderPauses;
    /// <summary>Ohne Tracker, ohne Editor und an anderen Dateien als Units nichts.</summary>
    [Test]
    procedure NeedsTrackerAndUnit;
    /// <summary>Anderes Projekt: Zahlen des alten Trackers gelten nicht.</summary>
    [Test]
    procedure FollowsTheTracker;
    /// <summary>„Jetzt abfragen“ fragt neu; der Hinweis bleibt bis dahin.</summary>
    [Test]
    procedure ExpireAsksAgain;
    /// <summary>Scheitert eine Abfrage aus der Zeit davor, ruht der Tracker nicht.</summary>
    [Test]
    procedure ExpireWhileAskingAsksAgain;
    /// <summary>Klick: Tracker ohne die Abfrage aus „Meine Issues“ und Name der Unit.</summary>
    [Test]
    procedure OpenNamesTargetAndUnit;
    /// <summary>Eine gescheiterte Abfrage hält den Dienst nicht fest.</summary>
    [Test]
    procedure IsFreedAfterAsking;
  end;

implementation

uses
  System.Types,
  Atlas.Tests.FixedSettings,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Contract.Counts,
  Atlas.IDE.Tracker.Issues.Internals.GitHubCounts,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Internals.UnitCounts,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  /// <summary>Datei mit Treffern.</summary>
  cFile = 'C:/P/Shop.Kasse.pas';
  /// <summary>Ihre erste Zeile.</summary>
  cHead = 'unit Shop.Kasse;';
  /// <summary>Datei ohne Treffer.</summary>
  cOther = 'C:/P/Shop.Lager.pas';
  /// <summary>Zwei Treffer.</summary>
  cTwo = '{"total_count":2,"items":[{"number":7},{"number":9}]}';
  /// <summary>Keine Treffer.</summary>
  cNone = '{"total_count":0,"items":[]}';

type
  /// <summary>IDE der Tests: vorn oder nicht; den Takt löst der Test aus.</summary>
  TCountHost = class(TInterfacedObject, IAtlasTrackerHost)
  strict private
    /// <summary>Die IDE ist die aktive Anwendung.</summary>
    class var FActive: Boolean;
    /// <summary>Takt des Dienstes.</summary>
    class var FOnTick: TProc;
  public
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
    /// <summary>Die IDE ist die aktive Anwendung.</summary>
    class property Active: Boolean read FActive write FActive;
    /// <summary>Takt des zuletzt gestarteten Dienstes.</summary>
    class property OnTick: TProc read FOnTick write FOnTick;
  end;

  /// <summary>Dienst, der seine Freigabe meldet.</summary>
  TWatchedCounts = class(TAtlasIdeUnitCounts)
  strict private
    /// <summary>Anzahl der Freigaben.</summary>
    class var FFreed: Integer;
  public
    /// <summary>Zählt die Freigabe.</summary>
    destructor Destroy; override;
    /// <summary>Anzahl der Freigaben.</summary>
    class property Freed: Integer read FFreed;
  end;

{ TCountHost }

function TCountHost.StartTicker(AIntervalMs: Integer; const AOnTick: TProc): IInterface;
begin
  FOnTick := AOnTick;
  Result := nil;
end;

function TCountHost.AppActive: Boolean;
begin
  Result := FActive;
end;

function TCountHost.DebuggerRunning: Boolean;
begin
  Result := False;
end;

procedure TCountHost.PopupMenu(const AEntries: TAtlasTrackerMenuEntries; const APoint: TPoint);
begin
  // Der Dienst zeigt kein Menü.
end;

function TCountHost.EditCommitMessage(const AEdit: TFunc<string, string>): Boolean;
begin
  Result := False;
end;

{ TWatchedCounts }

destructor TWatchedCounts.Destroy;
begin
  Inc(FFreed);
  inherited Destroy;
end;

{ TAtlasIdeUnitCountsTests }

procedure TAtlasIdeUnitCountsTests.Setup;
var
  mWindows: TAtlasTrackerWindows;
begin
  FSource := TAtlasSettings.Source;
  FNow := 1000000;
  TAtlasTicks.SetClock(
    function: UInt64
    begin
      Result := FNow;
    end);
  FHost := TCountHost.Create;
  TCountHost.Active := True;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Host := FHost;
  TTrackerTestEnvironment.Use(mWindows);
  FPages := TTrackerPages.Create;
  FTransport := FPages;
  FPages.Answer(PageOf('Shop.Kasse'), cTwo);
  FPages.Answer(PageOf('Shop.Lager'), cNone);
  FJobs := TFakeJobs.Create;
  FProject := 'beispiel/Shop';
  FFile := cFile;
  FBarFile := '';
  FOpened := '';
  FRoom := MaxInt;
  FChanges := 0;
  Switch(True);
  FCounts := TAtlasIdeUnitCounts.Create(Hooks, TTrackerTestEnvironment.Current);
  FHold := FCounts;
  FCounts.Start;
end;

procedure TAtlasIdeUnitCountsTests.TearDown;
begin
  FCounts.Stop;
  FCounts := nil;
  FHold := nil;
  FreeAndNil(FJobs);
  FTransport := nil;
  FPages := nil;
  FHost := nil;
  FProject := '';
  FFile := '';
  FBarFile := '';
  FOpened := '';
  TCountHost.OnTick := nil;
  TAtlasGuard.Fuse.Reset(TAtlasFeature.IssueCounts);
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  TAtlasTicks.SetClock(nil);
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
end;

procedure TAtlasIdeUnitCountsTests.Switch(AOn: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'IssuesCountsEditor', AOn);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

function TAtlasIdeUnitCountsTests.Hooks: TAtlasUnitCountHooks;
begin
  Result := Default(TAtlasUnitCountHooks);
  Result.Target := Target;
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := FJobs.Run(AWork, ADone);
    end;
  Result.Provider :=
    function(AName: string): IAtlasTrackerProvider
    begin
      Result := TAtlasGitHubTracker.Create;
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := FTransport;
    end;
  Result.FileInFront :=
    function: string
    begin
      Result := FFile;
    end;
  Result.Covered :=
    function(AFileName: string): Boolean
    begin
      Result := AFileName = FBarFile;
    end;
  Result.TakeSearch :=
    function(ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := FRoom > 0;
      if Result then
      begin
        Dec(FRoom);
      end;
    end;
  Result.Changed :=
    procedure
    begin
      Inc(FChanges);
    end;
  Result.Open :=
    procedure(ATarget: TAtlasTrackerTarget; AUnit: string)
    begin
      FOpened := FOpened + ATarget.Project + ' ' + ATarget.Query + ' ' + AUnit + ';';
    end;
end;

function TAtlasIdeUnitCountsTests.Target(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := FProject <> '';
  ATarget := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://github.com', FProject,
    'is:open assignee:@me');
end;

procedure TAtlasIdeUnitCountsTests.Tick(AMs: Integer);
begin
  FNow := FNow + UInt64(AMs);
  FCounts.Tick;
end;

procedure TAtlasIdeUnitCountsTests.Look(const AFileName: string);
begin
  FFile := AFileName;
  Tick(TAtlasUnitCounts.cSpacingMs);
  Tick(TAtlasUnitCounts.cQuietMs);
end;

function TAtlasIdeUnitCountsTests.Hint(const AFileName, ALine: string): string;
var
  mCount: TAtlasMentionCount;
begin
  Result := '';
  if FHold.HintAt(AFileName, ALine, mCount) then
  begin
    Result := IntToStr(mCount.Count) + ' ' + string.Join(',', mCount.Keys);
  end;
end;

class function TAtlasIdeUnitCountsTests.PageOf(const AUnit: string): string;
begin
  Result := TAtlasGitHubCounts.MentionUrl(TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub,
    'https://github.com', 'beispiel/Shop', ''), AUnit, 3);
end;

procedure TAtlasIdeUnitCountsTests.ShowsHintAfterRest;
begin
  Tick(0);
  Tick(400);
  Assert.AreEqual('', FPages.Calls);
  Assert.AreEqual('', Hint(cFile, cHead));
  Tick(100);
  Assert.AreEqual(PageOf('Shop.Kasse'), FPages.Calls);
  Assert.AreEqual(1, FChanges);
  Assert.AreEqual('2 #7,#9', Hint(cFile, cHead));
  Assert.AreEqual('', Hint(cFile, 'uses Shop.Kasse;'));
  Assert.AreEqual('', Hint(cOther, 'unit Shop.Lager;'));
  Assert.AreEqual('', Hint('C:/P/Shop.Kasse.dfm', cHead));
end;

procedure TAtlasIdeUnitCountsTests.AnswersAreKept;
begin
  Look(cFile);
  Look(cOther);
  Assert.AreEqual(PageOf('Shop.Kasse') + ' | ' + PageOf('Shop.Lager'), FPages.Calls);
  Look(cFile);
  Look(cOther);
  Assert.AreEqual(PageOf('Shop.Kasse') + ' | ' + PageOf('Shop.Lager'), FPages.Calls);
  Tick(TAtlasUnitCounts.cKeepMs);
  Assert.AreEqual(PageOf('Shop.Kasse') + ' | ' + PageOf('Shop.Lager') + ' | ' + PageOf('Shop.Lager'), FPages.Calls);
end;

procedure TAtlasIdeUnitCountsTests.SwitchedOff;
begin
  Switch(False);
  Look(cFile);
  Assert.AreEqual('', FPages.Calls);
  Switch(True);
  Look(cFile);
  Assert.AreEqual('2 #7,#9', Hint(cFile, cHead));
  FChanges := 0;
  Switch(False);
  Assert.AreEqual('', Hint(cFile, cHead), 'sofort, auch vor dem nächsten Takt');
  Tick(500);
  Tick(500);
  Assert.AreEqual(1, FChanges, 'einmal neu zeichnen');
end;

procedure TAtlasIdeUnitCountsTests.WaitsForRoom;
begin
  FRoom := 1;
  Look(cFile);
  Look(cOther);
  Tick(TAtlasUnitCounts.cSpacingMs);
  Assert.AreEqual(PageOf('Shop.Kasse'), FPages.Calls, 'die zweite wartet');
  FRoom := 1;
  Tick(500);
  Assert.AreEqual(PageOf('Shop.Kasse') + ' | ' + PageOf('Shop.Lager'), FPages.Calls);
  Assert.AreEqual(0, FRoom);
end;

procedure TAtlasIdeUnitCountsTests.BackgroundAsksNothing;
begin
  Tick(0);
  TCountHost.Active := False;
  Tick(5000);
  Assert.AreEqual('', FPages.Calls);
  TCountHost.Active := True;
  Tick(500);
  Assert.AreEqual('', FPages.Calls, 'die Ruhezeit beginnt neu');
  Tick(500);
  Assert.AreEqual(PageOf('Shop.Kasse'), FPages.Calls);
  TCountHost.Active := False;
  Tick(500);
  Assert.AreEqual('2 #7,#9', Hint(cFile, cHead), 'der Hinweis bleibt');
end;

procedure TAtlasIdeUnitCountsTests.OneRequestAtATime;
begin
  FJobs.Delayed := True;
  Look(cFile);
  Look(cOther);
  Look(cOther);
  Assert.AreEqual(1, FJobs.Waiting);
  FJobs.Deliver(0);
  Assert.AreEqual('2 #7,#9', Hint(cFile, cHead), 'die Antwort gilt, auch wenn die Datei nicht mehr vorn ist');
  Assert.AreEqual(0, FChanges, 'vorn ist eine andere Datei');
  Tick(500);
  Assert.AreEqual(2, FJobs.Waiting);
end;

procedure TAtlasIdeUnitCountsTests.DropsOldAnswer;
begin
  FJobs.Delayed := True;
  Look(cFile);
  Switch(False);
  Tick(500);
  Switch(True);
  Look(cFile);
  Assert.AreEqual(1, FJobs.Waiting, 'die alte Abfrage läuft noch');
  FJobs.Deliver(0);
  Assert.AreEqual('', Hint(cFile, cHead));
  Assert.AreEqual(0, FChanges);
  Tick(500);
  Assert.AreEqual(2, FJobs.Waiting);
  FJobs.Deliver(1);
  Assert.AreEqual('2 #7,#9', Hint(cFile, cHead));
end;

procedure TAtlasIdeUnitCountsTests.GuardEndsTheRequest;
begin
  FJobs.Delayed := True;
  Look(cFile);
  TAtlasGuard.Fuse.Trip(TAtlasFeature.IssueCounts);
  TCountHost.OnTick();
  TAtlasGuard.Fuse.Reset(TAtlasFeature.IssueCounts);
  Look(cFile);
  Assert.AreEqual(2, FJobs.Waiting, 'neu gefragt');
  FJobs.Deliver(0);
  Assert.AreEqual('', Hint(cFile, cHead));
  Look(cOther);
  Assert.AreEqual(2, FJobs.Waiting, 'die zweite läuft noch');
  FJobs.Deliver(1);
  Assert.AreEqual('2 #7,#9', Hint(cFile, cHead));
end;

procedure TAtlasIdeUnitCountsTests.DrawsAnswerBeforeTheTick;
begin
  FJobs.Delayed := True;
  Look(cFile);
  Look(cOther);
  FFile := cFile;
  FJobs.Deliver(0);
  Tick(0);
  Assert.AreEqual(1, FChanges);
end;

procedure TAtlasIdeUnitCountsTests.NothingAfterStop;
begin
  FJobs.Delayed := True;
  Look(cFile);
  FCounts.Stop;
  FJobs.Deliver(0);
  Look(cFile);
  FHold.Open(cFile);
  Assert.AreEqual('', Hint(cFile, cHead));
  Assert.AreEqual(0, FChanges);
  Assert.AreEqual(1, FJobs.Waiting);
  Assert.AreEqual('', FOpened);
end;

procedure TAtlasIdeUnitCountsTests.MentionBarReplacesTheHint;
begin
  FBarFile := cFile;
  Look(cFile);
  Assert.AreEqual('', FPages.Calls);
  FBarFile := '';
  Look(cFile);
  Assert.AreEqual('2 #7,#9', Hint(cFile, cHead));
  FBarFile := cFile;
  Assert.AreEqual('', Hint(cFile, cHead));
end;

procedure TAtlasIdeUnitCountsTests.FailurePauses;
begin
  FPages.Reject(PageOf('Shop.Kasse'), 500);
  Look(cFile);
  Look(cFile);
  Look(cOther);
  Assert.AreEqual(PageOf('Shop.Kasse'), FPages.Calls);
  Assert.AreEqual('', Hint(cFile, cHead));
  Assert.AreEqual(0, FChanges);
  Tick(TAtlasUnitCounts.cPauseMs);
  Assert.AreEqual(PageOf('Shop.Kasse') + ' | ' + PageOf('Shop.Lager'), FPages.Calls);
end;

procedure TAtlasIdeUnitCountsTests.MissingProviderPauses;
var
  mHooks: TAtlasUnitCountHooks;
  mAsked: Integer;
begin
  FCounts.Stop;
  mAsked := 0;
  mHooks := Hooks;
  mHooks.Provider :=
    function(AName: string): IAtlasTrackerProvider
    begin
      Inc(mAsked);
      Result := nil;
    end;
  FCounts := TAtlasIdeUnitCounts.Create(mHooks, TTrackerTestEnvironment.Current);
  FHold := FCounts;
  FCounts.Start;
  Look(cFile);
  Look(cFile);
  Assert.AreEqual(1, mAsked);
  Assert.AreEqual('', Hint(cFile, cHead));
end;

procedure TAtlasIdeUnitCountsTests.NeedsTrackerAndUnit;
begin
  FProject := '';
  Look(cFile);
  FHold.Open(cFile);
  FProject := 'beispiel/Shop';
  Look('');
  Look('C:/P/Shop.dpr');
  FHold.Open('C:/P/Shop.dpr');
  Assert.AreEqual('', FPages.Calls);
  Assert.AreEqual('', FOpened);
end;

procedure TAtlasIdeUnitCountsTests.FollowsTheTracker;
begin
  Look(cFile);
  FProject := 'beispiel/Anders';
  Tick(100);
  Assert.AreEqual('', Hint(cFile, cHead));
  Assert.AreEqual(2, FChanges, 'der Hinweis verschwindet');
  FProject := 'beispiel/Shop';
  Tick(100);
  Assert.AreEqual('2 #7,#9', Hint(cFile, cHead));
end;

procedure TAtlasIdeUnitCountsTests.ExpireAsksAgain;
begin
  Look(cFile);
  FCounts.Expire;
  Assert.AreEqual('2 #7,#9', Hint(cFile, cHead));
  Tick(TAtlasUnitCounts.cSpacingMs);
  Assert.AreEqual(PageOf('Shop.Kasse') + ' | ' + PageOf('Shop.Kasse'), FPages.Calls);
  Assert.AreEqual(1, FChanges, 'gleiche Zahl: nichts zu zeichnen');
end;

procedure TAtlasIdeUnitCountsTests.ExpireWhileAskingAsksAgain;
var
  mTransport: IAtlasCiTransport;
begin
  mTransport := FTransport;
  FTransport := nil;
  FJobs.Delayed := True;
  Look(cFile);
  FTransport := mTransport;
  FCounts.Expire;
  FJobs.Delayed := False;
  FJobs.Deliver(0);
  Assert.AreEqual('', FPages.Calls, 'ohne Token fragt niemand');
  Tick(TAtlasUnitCounts.cSpacingMs);
  Assert.AreEqual(PageOf('Shop.Kasse'), FPages.Calls);
  Assert.AreEqual('2 #7,#9', Hint(cFile, cHead));
end;

procedure TAtlasIdeUnitCountsTests.OpenNamesTargetAndUnit;
begin
  Look(cFile);
  FHold.Open(cFile);
  Assert.AreEqual('beispiel/Shop  Shop.Kasse;', FOpened);
end;

procedure TAtlasIdeUnitCountsTests.IsFreedAfterAsking;
var
  mBefore: Integer;
begin
  mBefore := TWatchedCounts.Freed;
  FCounts.Stop;
  FCounts := TWatchedCounts.Create(Hooks, TTrackerTestEnvironment.Current);
  FHold := FCounts;
  FCounts.Start;
  FPages.Reject(PageOf('Shop.Kasse'), 500);
  Look(cFile);
  FCounts.Stop;
  // Der nächste Dienst löst den letzten Halter.
  FCounts := TAtlasIdeUnitCounts.Create(Hooks, TTrackerTestEnvironment.Current);
  FHold := FCounts;
  Assert.AreEqual(mBefore + 1, TWatchedCounts.Freed);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeUnitCountsTests);

end.
