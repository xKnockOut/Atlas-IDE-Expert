/// <summary>Tests des Ladens von Bildern der Personen (#2455): Token nur an den eingetragenen Server, der Bildserver
/// von
/// GitHub ohne Token, sonst keine Anfrage; nach dem Anhalten nichts mehr.</summary>
unit Atlas.IDE.Tracker.Issues.Providers.AvatarLoad.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Providers.AvatarLoad,
  Atlas.IDE.Tracker.Issues.Providers.AvatarLoad.TestSupport;

type
  /// <summary>Tests von TAtlasAvatarLoader mit nachgestelltem Netz.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasAvatarLoaderTests = class
  private
    /// <summary>Netz im Test.</summary>
    FNet: TFakeAvatarNet;
    /// <summary>Hält FNet.</summary>
    FNetRef: IInterface;
    /// <summary>Lader im Test.</summary>
    FLoader: TAtlasAvatarLoader;
    /// <summary>Hält FLoader.</summary>
    FLoaderRef: IInterface;
    /// <summary>Eingetragene Tracker.</summary>
    FTargets: TArray<TAtlasTrackerTarget>;
    /// <summary>Die Frage nach den Trackern bricht mit einer Ausnahme ab.</summary>
    FRaise: Boolean;
    /// <summary>Gestartete Aufträge.</summary>
    FRuns: Integer;
    /// <summary>Eingetragene Tracker, wie sie die Shell liefert.</summary>
    function Targets: TArray<TAtlasTrackerTarget>;
    /// <summary>Hintergrund, der sofort arbeitet.</summary>
    function Start(const AWork, ADone: TProc): Boolean;
    /// <summary>AUrl in einem eigenen Auftrag laden; Ergebnis: Bild da?</summary>
    function Load(const AUrl: string): Boolean;
    /// <summary>Zwei Bilder in einem Auftrag; nach dem ersten ändern sich die Einstellungen auf ATargets. Ergebnis:
    /// zweites Bild da?</summary>
    function LoadsSecondAfterChange(const ATargets: TArray<TAtlasTrackerTarget>): Boolean;
    /// <summary>Netz mit Token für AServers und Tracker ATargets, dazu ein neuer Lader.</summary>
    procedure Prepare(const AServers: TArray<string>; const ATargets: TArray<TAtlasTrackerTarget>);
  public
    /// <summary>YouTrack und GitHub eingetragen, für beide ein Token.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Alles Gefangene lösen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Bild beim eingetragenen Server: mit Token und Größengrenze des Speichers.</summary>
    [Test]
    procedure OwnServerGetsToken;
    /// <summary>Bildserver von GitHub: geladen, aber ohne Token.</summary>
    [Test]
    procedure GitHubImageServerGetsNoToken;
    /// <summary>GitHub Enterprise liefert Bilder selbst, mit Token.</summary>
    [Test]
    procedure EnterpriseServerGetsToken;
    /// <summary>Weder http noch fremde Rechner noch andere Schemata werden gefragt.</summary>
    [Test]
    [TestCase('http', 'http://firma.youtrack.cloud/hub/anna.png')]
    [TestCase('Fremder Rechner', 'https://boese.example/anna.png')]
    [TestCase('Benutzer vorn', 'https://firma.youtrack.cloud@boese.example/anna.png')]
    [TestCase('Anderer Port', 'https://firma.youtrack.cloud:8443/anna.png')]
    [TestCase('Datei', 'file:///C:/anna.png')]
    procedure OthersAreNeverAsked(const AUrl: string);
    /// <summary>Person ohne Bild: keine Anfrage.</summary>
    [Test]
    procedure EmptyAddressIsNeverAsked;
    /// <summary>Den Bildserver von GitHub fragt Atlas nur mit einer Verbindung zu github.com.</summary>
    [Test]
    procedure ImageServerNeedsGitHub;
    /// <summary>Ohne gespeichertes Token kein Netz; eine zweite Verbindung mit Token springt ein.</summary>
    [Test]
    procedure WithoutTokenNoNet;
    /// <summary>Nur Status 200 liefert ein Bild.</summary>
    [Test]
    [TestCase('Keine Antwort', '0')]
    [TestCase('Umleitung', '302')]
    [TestCase('Abgelehnt', '401')]
    [TestCase('Fehlt', '404')]
    procedure OnlyOkCounts(AStatus: Integer);
    /// <summary>Nach dem Anhalten startet kein Auftrag und geht keine Anfrage mehr hinaus.</summary>
    [Test]
    procedure StoppedLoadsNothing;
    /// <summary>Das Anhalten bricht die laufende Anfrage ab.</summary>
    [Test]
    procedure StopCancelsRunning;
    /// <summary>Ein Tracker gilt weiter, wenn das Projekt wechselt; nach Forget nur noch die aktuellen.</summary>
    [Test]
    procedure EarlierTrackersStayUntilForget;
    /// <summary>Geänderte Einstellungen mitten in einem Auftrag: Seine übrigen Bilder kommen trotzdem.</summary>
    [Test]
    procedure ForgetKeepsRunningJobAlive;
    /// <summary>Mitten im Auftrag gelöschter Tracker: Er wird nicht weiter gefragt.</summary>
    [Test]
    procedure ForgetStopsAskingRemovedTracker;
    /// <summary>Scheitert die Frage nach den Trackern, gelten die bisherigen; nichts dringt nach außen.</summary>
    [Test]
    procedure FailingTargetsKeepOldOnes;
    /// <summary>Der Speicher lädt über die Hooks des Laders und hält ihn.</summary>
    [Test]
    procedure StoreLoadsThroughHooks;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Avatars,
  Atlas.IDE.Tracker.Issues.Providers.AvatarStore,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  cYouTrack = 'https://firma.youtrack.cloud';
  cGitHub = 'https://github.com';
  cAnna = 'https://firma.youtrack.cloud/hub/anna.png';
  cBen = 'https://firma.youtrack.cloud/hub/ben.png';
  cOcto = 'https://avatars.githubusercontent.com/u/583231?v=4';
  cNow = 46323.5;

/// <summary>YouTrack bei AServer.</summary>
function YouTrackAt(const AServer: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, AServer, 'ATL', '');
end;

/// <summary>GitHub bei AServer.</summary>
function GitHubAt(const AServer: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, AServer, 'beispiel/atlas', '');
end;

/// <summary>Feste Zeit für den Speicher.</summary>
function FixedNow: TDateTime;
begin
  Result := cNow;
end;

{ TAtlasAvatarLoaderTests }

function TAtlasAvatarLoaderTests.Targets: TArray<TAtlasTrackerTarget>;
begin
  if FRaise then
  begin
    raise EInvalidOpException.Create('Projekt nicht lesbar');
  end;
  Result := FTargets;
end;

function TAtlasAvatarLoaderTests.Start(const AWork, ADone: TProc): Boolean;
begin
  Inc(FRuns);
  AWork();
  ADone();
  Result := True;
end;

function TAtlasAvatarLoaderTests.Load(const AUrl: string): Boolean;
var
  mData: TBytes;
  mFound: Boolean;
begin
  mFound := False;
  FLoader.Run(
    procedure
    begin
      mFound := FLoader.Download(AUrl, mData);
    end,
    procedure
    begin
      Assert.AreEqual(Ord(mFound), Ord(Length(mData) > 0), 'Daten nur bei Erfolg');
    end);
  Result := mFound;
end;

procedure TAtlasAvatarLoaderTests.Prepare(const AServers: TArray<string>;
  const ATargets: TArray<TAtlasTrackerTarget>);
begin
  FNet := TFakeAvatarNet.Create(AServers, TFakeAvatarNet.Png);
  FNetRef := FNet as IInterface;
  FTargets := ATargets;
  FLoader := TAtlasAvatarLoader.Create(TFakeAvatarNet.AccessTo(FNet), Targets, Start);
  FLoaderRef := FLoader as IInterface;
end;

procedure TAtlasAvatarLoaderTests.Setup;
begin
  FRaise := False;
  FRuns := 0;
  Prepare(TArray<string>.Create(cYouTrack, cGitHub),
    TArray<TAtlasTrackerTarget>.Create(YouTrackAt(cYouTrack), GitHubAt(cGitHub)));
end;

procedure TAtlasAvatarLoaderTests.TearDown;
begin
  FNet.OnRequest := nil;
  FLoader := nil;
  FLoaderRef := nil;
  FNet := nil;
  FNetRef := nil;
  FTargets := nil;
end;

procedure TAtlasAvatarLoaderTests.OwnServerGetsToken;
begin
  Assert.IsTrue(Load(cAnna));
  Assert.AreEqual(TFakeAvatarNet.cSigned + cAnna, FNet.Log);
  Assert.AreEqual(Integer(TAtlasAvatarStore.cMaxBytes), FNet.MaxBytes, 'Größengrenze');
end;

procedure TAtlasAvatarLoaderTests.GitHubImageServerGetsNoToken;
begin
  Assert.IsTrue(Load(cOcto));
  Assert.AreEqual(TFakeAvatarNet.cAnonymous + cOcto, FNet.Log);
end;

procedure TAtlasAvatarLoaderTests.EnterpriseServerGetsToken;
const
  cServer = 'https://git.firma.local';
  cPicture = 'https://git.firma.local/avatars/u/7';
begin
  Prepare(TArray<string>.Create(cServer), TArray<TAtlasTrackerTarget>.Create(GitHubAt(cServer)));
  Assert.IsTrue(Load(cPicture));
  Assert.AreEqual(TFakeAvatarNet.cSigned + cPicture, FNet.Log);
  Assert.IsFalse(Load(cOcto), 'github.com ist nicht eingetragen');
end;

procedure TAtlasAvatarLoaderTests.OthersAreNeverAsked(const AUrl: string);
begin
  Assert.IsFalse(Load(AUrl));
  Assert.AreEqual('', FNet.Log);
end;

procedure TAtlasAvatarLoaderTests.EmptyAddressIsNeverAsked;
begin
  Assert.IsFalse(Load(''));
  Assert.AreEqual('', FNet.Log);
end;

procedure TAtlasAvatarLoaderTests.ImageServerNeedsGitHub;
begin
  FTargets := TArray<TAtlasTrackerTarget>.Create(YouTrackAt(cYouTrack));
  Assert.IsFalse(Load(cOcto));
  Assert.AreEqual('', FNet.Log);
end;

procedure TAtlasAvatarLoaderTests.WithoutTokenNoNet;
const
  cApi = 'https://api.github.com';
begin
  Prepare(TArray<string>.Create(cApi), TArray<TAtlasTrackerTarget>.Create(YouTrackAt(cYouTrack), GitHubAt(cGitHub)));
  Assert.IsFalse(Load(cAnna), 'YouTrack ohne Token');
  Assert.IsFalse(Load(cOcto), 'GitHub ohne Token');
  Assert.AreEqual('', FNet.Log);
  FTargets := FTargets + [GitHubAt(cApi)];
  Assert.IsTrue(Load(cOcto), 'zweite Verbindung mit Token');
  Assert.AreEqual(TFakeAvatarNet.cAnonymous + cOcto, FNet.Log);
end;

procedure TAtlasAvatarLoaderTests.OnlyOkCounts(AStatus: Integer);
begin
  FNet.Status := AStatus;
  Assert.IsFalse(Load(cAnna));
  Assert.AreEqual(TFakeAvatarNet.cSigned + cAnna, FNet.Log, 'gefragt, einmal');
end;

procedure TAtlasAvatarLoaderTests.StoppedLoadsNothing;
var
  mData: TBytes;
begin
  Assert.IsTrue(Load(cAnna));
  FLoader.Stop;
  FLoader.Stop;
  Assert.IsFalse(Load(cOcto), 'kein Auftrag');
  Assert.AreEqual(1, FRuns, 'Hintergrund nicht gefragt');
  Assert.IsFalse(FLoader.Download(cAnna, mData), 'auch nicht aus einem laufenden Auftrag');
  Assert.AreEqual(TFakeAvatarNet.cSigned + cAnna, FNet.Log);
end;

procedure TAtlasAvatarLoaderTests.StopCancelsRunning;
begin
  FNet.OnRequest :=
    procedure
    begin
      FLoader.Stop;
    end;
  Assert.IsFalse(Load(cAnna));
end;

procedure TAtlasAvatarLoaderTests.EarlierTrackersStayUntilForget;
begin
  Assert.IsTrue(Load(cAnna));
  FTargets := TArray<TAtlasTrackerTarget>.Create(GitHubAt(cGitHub));
  Assert.IsTrue(Load(cAnna), 'das Fenster zeigt noch das vorige Projekt');
  FLoader.Forget;
  Assert.IsFalse(Load(cAnna), 'Verbindung gelöscht');
  Assert.IsTrue(Load(cOcto));
end;

function TAtlasAvatarLoaderTests.LoadsSecondAfterChange(const ATargets: TArray<TAtlasTrackerTarget>): Boolean;
var
  mTargets: TArray<TAtlasTrackerTarget>;
  mSecond: Boolean;
begin
  mTargets := ATargets;
  mSecond := False;
  FLoader.Run(
    procedure
    var
      mData: TBytes;
    begin
      Assert.IsTrue(FLoader.Download(cAnna, mData), 'erstes Bild');
      FTargets := mTargets;
      FLoader.Forget;
      mSecond := FLoader.Download(cBen, mData);
    end,
    procedure
    begin
      Assert.AreEqual(1, FRuns, 'ein Auftrag');
    end);
  Result := mSecond;
end;

procedure TAtlasAvatarLoaderTests.ForgetKeepsRunningJobAlive;
begin
  Assert.IsTrue(LoadsSecondAfterChange(FTargets));
  Assert.AreEqual(TFakeAvatarNet.cSigned + cAnna + ', ' + TFakeAvatarNet.cSigned + cBen, FNet.Log);
end;

procedure TAtlasAvatarLoaderTests.ForgetStopsAskingRemovedTracker;
begin
  Assert.IsFalse(LoadsSecondAfterChange(TArray<TAtlasTrackerTarget>.Create(GitHubAt(cGitHub))));
  Assert.AreEqual(TFakeAvatarNet.cSigned + cAnna, FNet.Log);
end;

procedure TAtlasAvatarLoaderTests.FailingTargetsKeepOldOnes;
begin
  FRaise := True;
  Assert.IsFalse(Load(cAnna), 'noch kein Tracker bekannt');
  FRaise := False;
  Assert.IsTrue(Load(cAnna));
  FRaise := True;
  Assert.IsTrue(Load(cAnna));
end;

procedure TAtlasAvatarLoaderTests.StoreLoadsThroughHooks;
var
  mStore: IAtlasAvatars;
  mData: TBytes;
begin
  mStore := TAtlasAvatarStore.Create(FLoader.Hooks(FixedNow), '', TTrackerTestEnvironment.Files);
  FLoader := nil;
  FLoaderRef := nil;
  Assert.IsFalse(mStore.TryGet(cOcto, mData), 'erst im Hintergrund');
  Assert.IsTrue(mStore.TryGet(cOcto, mData));
  Assert.AreEqual(TFakeAvatarNet.cAnonymous + 'https://avatars.githubusercontent.com/u/583231?v=4&s=96', FNet.Log);
end;

end.
