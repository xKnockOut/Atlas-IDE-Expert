/// <summary>Tests des Dienstes der Issue-Nennungen im Code (#2139) mit festen Antworten statt IDE, Netz und Server.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Providers.Mentions.Tests;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Tests.TrackerPages,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Providers.Mentions,
  Atlas.IDE.Tracker.Issues.Contract.MentionHooks;

type
  /// <summary>Takt, Hintergrundarbeit, Ausblenden und Abschalten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssueMentionsTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FSource: TAtlasSettingsSource;
    /// <summary>Ordner des Zwischenspeichers.</summary>
    FFolder: string;
    /// <summary>Antworten des Trackers.</summary>
    FPages: TTrackerPages;
    /// <summary>Hält FPages.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Geprüfter Dienst.</summary>
    FMentions: TAtlasIdeIssueMentions;
    /// <summary>Hält FMentions.</summary>
    FHold: IAtlasIssueMentions;
    /// <summary>Aktives Projekt.</summary>
    FProject: string;
    /// <summary>Uhr der Tests (UTC).</summary>
    FNow: TDateTime;
    /// <summary>Zustand je Projekt.</summary>
    FStates: TDictionary<string, TAtlasIssuesState>;
    /// <summary>Hintergrundarbeit.</summary>
    FJobs: TFakeJobs;
    /// <summary>Antwort des Servers; '' = keiner läuft.</summary>
    FAnswer: string;
    /// <summary>Anzahl der Meldungen an den Zuhörer.</summary>
    FChanges: Integer;
    /// <summary>Anzahl der Fragen an den Server.</summary>
    FAsked: Integer;
    /// <summary>Offene Fragen an den Server; nur mit FJobs.Delayed.</summary>
    FQuestions: TList<TProc<string>>;
    /// <summary>Abfrage, die „Meine Issues“ zeigt.</summary>
    FQuery: string;
    /// <summary>Was der Zuhörer bei jeder Meldung sah: „Tracker-Projekt [wartet];“.</summary>
    FSeen: string;
    /// <summary>Stellt issues.mentions und die Genauigkeit ein.</summary>
    procedure Switch(AOn: Boolean; const AKind: string);
    /// <summary>Hooks mit festen Antworten.</summary>
    function Hooks: TAtlasMentionHooks;
    /// <summary>Antwort des Servers.</summary>
    function Ask(const ACommand, AArguments: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
    /// <summary>Tracker des Projekts: Repository beispiel/&lt;Name des Projekts>.</summary>
    function Target(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Gemerkter Zustand von AProject.</summary>
    function StateOf(AProject: string): TAtlasIssuesState;
    /// <summary>Der Dienst meldet eine Änderung: Stand der Liste zu cOther merken.</summary>
    procedure Changed;
    /// <summary>ACount Takte.</summary>
    procedure Ticks(ACount: Integer);
    /// <summary>Leiste über AFileName als „Anzahl Liste“; '' ohne.</summary>
    function Bar(const AFileName: string): string;
  public
    /// <summary>Dienst mit einem Issue zu Shop.Kasse.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Hält den Dienst an und räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Nach drei Takten stehen Leiste, Marke und Liste.</summary>
    [Test]
    procedure ShowsMentionsAfterThreeTicks;
    /// <summary>Ein zweiter Dienst nimmt den Stand von der Platte und fragt den Tracker nicht.</summary>
    [Test]
    procedure SecondStartUsesCache;
    /// <summary>issues.mentions aus: keine Abfrage; später ausgeschaltet: alles weg.</summary>
    [Test]
    procedure SwitchedOff;
    /// <summary>Ausblenden merkt sich das Projekt, Einblenden nimmt es zurück.</summary>
    [Test]
    procedure HidesPerProject;
    /// <summary>Ohne laufenden Server später noch einmal; der Tracker wird nicht neu gefragt.</summary>
    [Test]
    procedure WaitsForServer;
    /// <summary>Tracker gewechselt, während die Arbeit läuft: Das alte Ergebnis verfällt.</summary>
    [Test]
    procedure DropsResultsOfOtherTracker;
    /// <summary>Nach Stop kommt nichts mehr an, und kein Takt arbeitet.</summary>
    [Test]
    procedure NothingAfterStop;
    /// <summary>Genauigkeit „line“: keine Marke für die Klasse; der Stempel ändert sich.</summary>
    [Test]
    procedure FollowsMinimumKind;
    /// <summary>„Jetzt abfragen“ holt sofort neu.</summary>
    [Test]
    procedure ExpireFetchesAgain;
    /// <summary>Gescheiterte Abfrage steht im Titel der Liste.</summary>
    [Test]
    procedure FailureIsNamed;
    /// <summary>Ohne Tracker bzw. ohne Unit sagt die Liste, warum sie leer ist, und wartet nicht.</summary>
    [Test]
    procedure ListNamesMissingTracker;
    /// <summary>Der Zuhörer erfährt von Auswertung, Fehler und Ausblenden, aber nicht von jedem Takt.</summary>
    [Test]
    procedure TellsListener;
    /// <summary>Nur Units haben Nennungen.</summary>
    [Test]
    procedure OnlyPascalUnits;
    /// <summary>Nach einer Frage an den Server hält nichts den Dienst fest.</summary>
    [Test]
    procedure IsFreedAfterAsking;
    /// <summary>Projekt gewechselt, während der Server antwortet (gleicher Tracker): Die Antwort gilt für das
    /// gefragte Projekt, das neue wird danach gefragt.</summary>
    [Test]
    procedure AnswerCountsForAskedProject;
    /// <summary>„Jetzt abfragen“ ohne Netz: Das Datum des alten Stands bleibt, ein anderes Projekt wird trotzdem
    /// zugeordnet.</summary>
    [Test]
    procedure ExpireWithoutNetworkKeepsIssues;
    /// <summary>Der Zuhörer sieht nie den Augenblick ohne Tracker; beim Anhalten erfährt er nichts.</summary>
    [Test]
    procedure ListenerSeesNewTracker;
    /// <summary>Eine andere Abfrage in „Meine Issues“ verwirft den Stand nicht.</summary>
    [Test]
    procedure QueryOfMyIssuesDoesNotMatter;
    /// <summary>Eine gleichnamige Unit außerhalb des Projekts bekommt nichts; „/“ und „\“ sind gleich.</summary>
    [Test]
    procedure SameNameElsewhereIsSilent;
    /// <summary>Anderes Projekt am selben Tracker: Die Liste wartet, bis die Namen zugeordnet sind.</summary>
    [Test]
    procedure ListWaitsForNamesOfNewProject;
  end;

implementation

uses
  System.IOUtils,
  System.DateUtils,
  Atlas.Tests.TempFolder,
  Atlas.Tests.FixedSettings,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  /// <summary>Erste Seite der offenen Issues von beispiel/Shop.</summary>
  cPage = 'https://api.github.com/repos/beispiel/Shop/issues?state=open&per_page=100&page=1';
  /// <summary>Ein Issue, das Klasse und Unit nennt.</summary>
  cIssues = '[{"number":7,"title":"Buchen","body":"TKasse in Shop.Kasse.pas"}]';
  /// <summary>Antwort des fertigen Servers.</summary>
  cAnswer = '{"complete":true,"units":[{"name":"Shop.Kasse","file":"C:/P/Shop.Kasse.pas"}],' +
    '"symbols":[{"name":"TKasse","unit":"Shop.Kasse"}]}';
  /// <summary>Datei der genannten Unit.</summary>
  cFile = 'C:/P/Shop.Kasse.pas';
  /// <summary>Kopf der genannten Klasse.</summary>
  cHead = '  TKasse = class';
  /// <summary>Unit, die kein Issue nennt.</summary>
  cOther = 'C:/P/Shop.Lager.pas';
  /// <summary>Zweites Projekt am selben Tracker.</summary>
  cTwin = 'D:/Q/Shop.dproj';

type
  /// <summary>Dienst, der seine Freigabe meldet.</summary>
  TWatchedMentions = class(TAtlasIdeIssueMentions)
  strict private
    /// <summary>Anzahl der Freigaben.</summary>
    class var FFreed: Integer;
  public
    /// <summary>Zählt die Freigabe.</summary>
    destructor Destroy; override;
    /// <summary>Anzahl der Freigaben.</summary>
    class property Freed: Integer read FFreed;
  end;

{ TWatchedMentions }

destructor TWatchedMentions.Destroy;
begin
  Inc(FFreed);
  inherited Destroy;
end;

{ TAtlasIdeIssueMentionsTests }

procedure TAtlasIdeIssueMentionsTests.Setup;
begin
  FSource := TAtlasSettings.Source;
  TTrackerTestEnvironment.Install(TAtlasTrackerLocalFiles.Create, nil);
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasIdeMentions-' + TGUID.NewGuid.ToString);
  ForceDirectories(FFolder);
  FPages := TTrackerPages.Create;
  FTransport := FPages;
  FPages.Answer(cPage, cIssues);
  FStates := TDictionary<string, TAtlasIssuesState>.Create;
  FJobs := TFakeJobs.Create;
  FQuestions := TList<TProc<string>>.Create;
  FProject := 'C:/P/Shop.dproj';
  FNow := EncodeDate(2026, 12, 22) + EncodeTime(8, 0, 0, 0);
  FAnswer := cAnswer;
  FAsked := 0;
  FChanges := 0;
  FQuery := '';
  FSeen := '';
  Switch(True, 'symbol');
  FMentions := TAtlasIdeIssueMentions.Create(Hooks, FFolder, TTrackerTestEnvironment.Current);
  FHold := FMentions;
  FMentions.Start;
end;

procedure TAtlasIdeIssueMentionsTests.TearDown;
begin
  FMentions.Stop;
  FMentions := nil;
  FHold := nil;
  FreeAndNil(FQuestions);
  FreeAndNil(FJobs);
  FreeAndNil(FStates);
  FTransport := nil;
  FPages := nil;
  FProject := '';
  FAnswer := '';
  FQuery := '';
  FSeen := '';
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  TTrackerTestEnvironment.Install(nil, nil);
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasIdeIssueMentionsTests.Switch(AOn: Boolean; const AKind: string);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'IssuesMentions', AOn);
  PutSetting(mSettings, 'IssuesMentionsMinimumKind', AKind);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

function TAtlasIdeIssueMentionsTests.Hooks: TAtlasMentionHooks;
begin
  Result := Default(TAtlasMentionHooks);
  Result.Target := Target;
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := FJobs.Run(AWork, ADone);
    end;
  Result.Ask := Ask;
  Result.Hidden :=
    function(AProject, AUnitName: string): Boolean
    begin
      Result := StateOf(AProject).MentionHidden(AUnitName);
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
  Result.Project :=
    function: string
    begin
      Result := FProject;
    end;
  Result.Hide :=
    function(const AProject, AUnitName: string; AHidden: Boolean): Boolean
    var
      mState: TAtlasIssuesState;
    begin
      mState := StateOf(AProject);
      Result := mState.HideMention(AUnitName, AHidden);
      if Result then
      begin
        FStates.AddOrSetValue(AProject, mState);
      end;
    end;
  Result.FilesOf :=
    function(AProject: string): TAtlasMentionFileAt
    begin
      Result := nil;
    end;
  Result.Changed := Changed;
  Result.NowUtc :=
    function: TDateTime
    begin
      Result := FNow;
    end;
end;

procedure TAtlasIdeIssueMentionsTests.Changed;
const
  cWaits: array[Boolean] of string = (';', ' wartet;');
begin
  Inc(FChanges);
  FSeen := FSeen + FHold.Target.Project + cWaits[FHold.ListOf(cOther).Waiting];
end;

function TAtlasIdeIssueMentionsTests.Ask(const ACommand, AArguments: string; ATimeoutMs: Cardinal;
  const ADone: TProc<string>): Boolean;
begin
  Inc(FAsked);
  Assert.AreEqual('atlas.server.mentionNames', ACommand);
  Assert.IsTrue(AArguments.Contains('TKasse'));
  Assert.IsTrue(AArguments.Contains('"project":"') and AArguments.Contains(ExtractFileName(FProject)),
    'gefragt wird für das aktive Projekt');
  Result := FAnswer <> '';
  if Result and FJobs.Delayed then
  begin
    FQuestions.Add(ADone);
  end
  else if Result then
  begin
    ADone(FAnswer);
  end;
end;

function TAtlasIdeIssueMentionsTests.Target(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := FProject <> '';
  ATarget := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://github.com',
    'beispiel/' + ChangeFileExt(FProject.Substring(FProject.LastIndexOf('/') + 1), ''), FQuery);
end;

function TAtlasIdeIssueMentionsTests.StateOf(AProject: string): TAtlasIssuesState;
begin
  if not FStates.ContainsKey(AProject) then
  begin
    Exit(TAtlasIssuesState.Empty);
  end;
  Result := FStates[AProject];
end;

procedure TAtlasIdeIssueMentionsTests.Ticks(ACount: Integer);
var
  mIndex: Integer;
begin
  for mIndex := 1 to ACount do
  begin
    FMentions.Tick;
  end;
end;

function TAtlasIdeIssueMentionsTests.Bar(const AFileName: string): string;
var
  mBar: TAtlasMentionBar;
begin
  Result := '';
  if FHold.BarOf(AFileName, mBar) then
  begin
    Result := IntToStr(mBar.Count) + ' ' + mBar.List;
  end;
end;

procedure TAtlasIdeIssueMentionsTests.ShowsMentionsAfterThreeTicks;
begin
  Assert.AreEqual('', Bar(cFile));
  Ticks(3);
  Assert.AreEqual('1 #7 Buchen', Bar(cFile));
  Assert.AreEqual('#7', string.Join(',', FHold.KeysAt(cFile, cHead)));
  Assert.AreEqual('', string.Join(',', FHold.KeysAt('C:/P/Shop.Lager.pas', cHead)));
  Assert.AreEqual(1, Integer(Length(FHold.ListOf(cFile).Rows)));
  Assert.AreEqual('beispiel/Shop', FHold.Target.Project);
  Assert.AreEqual(1, FAsked);
  Ticks(3);
  Assert.AreEqual(1, FAsked, 'fertig: keine weitere Frage');
end;

procedure TAtlasIdeIssueMentionsTests.SecondStartUsesCache;
begin
  Ticks(3);
  Assert.AreEqual(cPage, FPages.Calls);
  FMentions.Stop;
  FMentions := TAtlasIdeIssueMentions.Create(Hooks, FFolder, TTrackerTestEnvironment.Current);
  FHold := FMentions;
  FMentions.Start;
  Ticks(2);
  Assert.AreEqual('1 #7 Buchen', Bar(cFile));
  Assert.AreEqual(cPage, FPages.Calls, 'keine zweite Abfrage');
end;

procedure TAtlasIdeIssueMentionsTests.SwitchedOff;
begin
  Switch(False, 'symbol');
  Ticks(3);
  Assert.AreEqual('', FPages.Calls);
  Switch(True, 'symbol');
  Ticks(3);
  Assert.AreEqual('1 #7 Buchen', Bar(cFile));
  Switch(False, 'symbol');
  Ticks(1);
  Assert.AreEqual('', Bar(cFile));
  Assert.AreEqual('', string.Join(',', FHold.KeysAt(cFile, cHead)));
end;

procedure TAtlasIdeIssueMentionsTests.HidesPerProject;
var
  mStamp: Integer;
begin
  Ticks(3);
  mStamp := FHold.Stamp;
  FHold.SetHidden(cFile, True);
  Assert.AreEqual('', Bar(cFile));
  Assert.AreNotEqual(mStamp, FHold.Stamp);
  Assert.AreEqual('#7', string.Join(',', FHold.KeysAt(cFile, cHead)), 'Marken bleiben');
  Assert.AreEqual('Shop.Kasse', string.Join(',', FStates[FProject].MentionsHidden));
  FHold.SetHidden(cFile, False);
  Assert.AreEqual('1 #7 Buchen', Bar(cFile));
end;

procedure TAtlasIdeIssueMentionsTests.WaitsForServer;
begin
  FAnswer := '';
  Ticks(5);
  Assert.AreEqual(1, FAsked, 'nicht in jedem Takt');
  Assert.IsTrue(FHold.ListOf(cFile).Title.Contains('Shop.Kasse'));
  FAnswer := cAnswer;
  FNow := IncSecond(FNow, 30);
  Ticks(1);
  Assert.AreEqual('1 #7 Buchen', Bar(cFile));
  Assert.AreEqual(cPage, FPages.Calls);
end;

procedure TAtlasIdeIssueMentionsTests.DropsResultsOfOtherTracker;
begin
  Ticks(1);
  FJobs.Delayed := True;
  Ticks(2);
  Assert.AreEqual(1, FJobs.Waiting, 'eine Arbeit zugleich');
  FProject := 'C:/P/Lager.dproj';
  FJobs.Delayed := False;
  FAnswer := '';
  Ticks(1);
  FJobs.Deliver(0);
  Ticks(3);
  Assert.AreEqual(0, FAsked, 'das Issue von Shop gilt nicht für Lager');
  Assert.AreEqual('beispiel/Lager', FHold.Target.Project);
end;

procedure TAtlasIdeIssueMentionsTests.NothingAfterStop;
begin
  Ticks(1);
  FJobs.Delayed := True;
  Ticks(1);
  FMentions.Stop;
  FJobs.Deliver(0);
  Ticks(3);
  FHold.SetHidden(cFile, True);
  Assert.AreEqual(0, FAsked);
  Assert.AreEqual(0, Integer(FStates.Count));
  Assert.AreEqual('', Bar(cFile));
end;

procedure TAtlasIdeIssueMentionsTests.FollowsMinimumKind;
var
  mStamp: Integer;
begin
  Ticks(3);
  mStamp := FHold.Stamp;
  Switch(True, 'line');
  Ticks(1);
  Assert.AreNotEqual(mStamp, FHold.Stamp);
  Assert.AreEqual('', string.Join(',', FHold.KeysAt(cFile, cHead)));
  Switch(True, 'unit');
  Ticks(1);
  Assert.AreEqual('#7', string.Join(',', FHold.KeysAt(cFile, 'unit Shop.Kasse;')));
end;

procedure TAtlasIdeIssueMentionsTests.ExpireFetchesAgain;
begin
  Ticks(3);
  FHold.Expire;
  Ticks(1);
  Assert.AreEqual(cPage + ' | ' + cPage, FPages.Calls);
end;

procedure TAtlasIdeIssueMentionsTests.FailureIsNamed;
begin
  FPages.Reject(cPage, 401);
  Ticks(3);
  Assert.IsTrue(FHold.ListOf(cFile).Title.Contains('Token') or FHold.ListOf(cFile).Title.Contains('token'),
    FHold.ListOf(cFile).Title);
end;

procedure TAtlasIdeIssueMentionsTests.ListNamesMissingTracker;
begin
  FProject := '';
  Ticks(2);
  Assert.IsTrue(FHold.ListOf(cFile).Title.ToLower.Contains('tracker'), FHold.ListOf(cFile).Title);
  Assert.IsFalse(FHold.ListOf(cFile).Waiting);
  FProject := 'C:/P/Shop.dproj';
  Ticks(1);
  Assert.IsTrue(FHold.ListOf(cFile).Waiting, 'erst der Stand von der Platte');
  Assert.IsFalse(FHold.ListOf('C:/P/Shop.dpr').Waiting, 'keine Unit');
  Ticks(2);
  Assert.IsFalse(FHold.ListOf(cFile).Waiting);
end;

procedure TAtlasIdeIssueMentionsTests.TellsListener;
var
  mBefore: Integer;
begin
  Ticks(2);
  mBefore := FChanges;
  Ticks(1);
  Assert.AreEqual(mBefore + 1, FChanges, 'Auswertung');
  Ticks(3);
  Assert.AreEqual(mBefore + 1, FChanges, 'nichts Neues');
  FHold.SetHidden(cFile, True);
  FHold.SetHidden(cFile, True);
  Assert.AreEqual(mBefore + 2, FChanges, 'ausgeblendet');
  FPages.Reject(cPage, 500);
  FHold.Expire;
  Ticks(1);
  Assert.AreEqual(mBefore + 3, FChanges, 'Fehler');
end;

procedure TAtlasIdeIssueMentionsTests.OnlyPascalUnits;
begin
  Ticks(3);
  Assert.AreEqual('', Bar('C:/P/Shop.Kasse.dfm'));
end;

procedure TAtlasIdeIssueMentionsTests.IsFreedAfterAsking;
var
  mBefore: Integer;
begin
  mBefore := TWatchedMentions.Freed;
  FMentions.Stop;
  FMentions := TWatchedMentions.Create(Hooks, FFolder, TTrackerTestEnvironment.Current);
  FHold := FMentions;
  FMentions.Start;
  Ticks(3);
  Assert.AreEqual(1, FAsked);
  FMentions.Stop;
  // Der nächste Dienst löst den letzten Halter.
  FMentions := TAtlasIdeIssueMentions.Create(Hooks, FFolder, TTrackerTestEnvironment.Current);
  FHold := FMentions;
  Assert.AreEqual(mBefore + 1, TWatchedMentions.Freed);
end;

procedure TAtlasIdeIssueMentionsTests.AnswerCountsForAskedProject;
var
  mAnswered: TProc<string>;
begin
  Ticks(2);
  FJobs.Delayed := True;
  Ticks(1);
  Assert.AreEqual(1, FAsked);
  FJobs.Delayed := False;
  FProject := cTwin;
  Ticks(1);
  mAnswered := FQuestions[0];
  mAnswered(cAnswer);
  Ticks(1);
  Assert.AreEqual(2, FAsked, 'das zweite Projekt ist noch nicht zugeordnet');
end;

procedure TAtlasIdeIssueMentionsTests.ExpireWithoutNetworkKeepsIssues;
begin
  Ticks(3);
  FPages.Reject(cPage, 500);
  FHold.Expire;
  Ticks(1);
  // Der Titel nennt die Ortszeit des Rechners.
  Assert.Contains(FHold.ListOf(cFile).Title, FormatDateTime('dd.mm.yyyy', TTimeZone.Local.ToLocalTime(FNow),
    TFormatSettings.Invariant));
  FProject := cTwin;
  Ticks(1);
  Assert.AreEqual(2, FAsked);
end;

procedure TAtlasIdeIssueMentionsTests.ListenerSeesNewTracker;
begin
  Ticks(3);
  FSeen := '';
  FProject := 'C:/P/Lager.dproj';
  Ticks(1);
  Assert.AreEqual('beispiel/Lager wartet;', FSeen);
  FMentions.Stop;
  Assert.AreEqual('beispiel/Lager wartet;', FSeen);
end;

procedure TAtlasIdeIssueMentionsTests.QueryOfMyIssuesDoesNotMatter;
begin
  Ticks(3);
  FQuery := 'is:open label:dringend';
  Ticks(1);
  Assert.AreEqual('1 #7 Buchen', Bar(cFile));
  Assert.AreEqual(cPage, FPages.Calls);
end;

procedure TAtlasIdeIssueMentionsTests.SameNameElsewhereIsSilent;
const
  cElsewhere = 'D:/Fremd/Shop.Kasse.pas';
begin
  Ticks(3);
  Assert.AreEqual('', Bar(cElsewhere));
  Assert.AreEqual('', string.Join(',', FHold.KeysAt(cElsewhere, cHead)));
  Assert.AreEqual(0, Integer(Length(FHold.ListOf(cElsewhere).Rows)));
  Assert.IsFalse(FHold.ListOf(cElsewhere).Waiting);
  Assert.AreEqual('1 #7 Buchen', Bar('c:\p\shop.kasse.pas'));
end;

procedure TAtlasIdeIssueMentionsTests.ListWaitsForNamesOfNewProject;
begin
  Ticks(3);
  Assert.IsFalse(FHold.ListOf(cOther).Waiting);
  FSeen := '';
  FJobs.Delayed := True;
  FProject := cTwin;
  Ticks(1);
  Assert.IsTrue(FHold.ListOf(cOther).Waiting);
  FJobs.Delayed := False;
  FQuestions[0](cAnswer);
  Assert.IsFalse(FHold.ListOf(cOther).Waiting);
  Assert.AreEqual('beispiel/Shop wartet;beispiel/Shop;', FSeen);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssueMentionsTests);

end.
