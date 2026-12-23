unit Atlas.Plugin.Notifications.Kept.Tests;

// Dauerhafter Verlauf je Quelle in der Benachrichtigungszentrale (#3743): Einträge mit eigenem Zeitpunkt, Schlüssel
// und Gelesen-Stand, Rückmeldung an die Quelle, Frist und das Entladen des Moduls, dem der Verlauf gehört.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Contract.Kept;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasNotificationHistoryTests = class
  public
    /// <summary>Zentrale mit fester Uhr und angemeldetem Verlauf der Quelle issues.</summary>
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Die Zentrale setzt den Verlauf um; beide Schnittstellen führen zum selben Objekt.</summary>
    [Test]
    procedure CenterSupportsHistory;
    /// <summary>Eigener Zeitpunkt und Gelesen-Stand bleiben; einsortiert zwischen die Einträge der Sitzung.</summary>
    [Test]
    procedure PutSortsByTimeAndKeepsReadState;
    /// <summary>Ein bekannter Schlüssel ersetzt seinen Eintrag unter derselben Kennung, auch bei neuer Zeit.</summary>
    [Test]
    procedure SameKeyReplacesEntry;
    /// <summary>Fall 5: Zwei gleichnamige Meldungen aus verschiedenen Repositories binnen 10 Sekunden bleiben zwei; auch
    /// eine Meldung der Sitzung fasst sich nicht mit ihnen zusammen.</summary>
    [Test]
    procedure SameTitleIsNeverMerged;
    /// <summary>Ohne Anmeldung und ohne Schlüssel entsteht nichts, die Beobachter hören nichts.</summary>
    [Test]
    procedure PutWithoutKeepOrKeyAddsNothing;
    /// <summary>Quelle auf „aus“ und ausgeschaltete Zentrale: kein Eintrag, Ergebnis wie Notify.</summary>
    [Test]
    procedure OffAndDisabledTakeNothing;
    /// <summary>MarkRead meldet genau den Schlüssel, einmal, und nur bei Einträgen des Verlaufs.</summary>
    [Test]
    procedure MarkReadReportsKeyOnce;
    /// <summary>MarkAllRead ruft jede Quelle mit Verlauf einmal, mit allen eben gelesenen Schlüsseln.</summary>
    [Test]
    procedure MarkAllReadReportsOncePerSource;
    /// <summary>Die Quelle weiß schon, dass gelesen wurde, wenn die Aktion läuft.</summary>
    [Test]
    procedure RunActionReportsBeforeRunning;
    /// <summary>„Liste leeren“ meldet die entfernten Schlüssel, nicht als gelesen.</summary>
    [Test]
    procedure ClearReportsRemoved;
    /// <summary>ClearSource entfernt nur Einträge der Quelle, auch die der Sitzung, und meldet nur ihr.</summary>
    [Test]
    procedure ClearSourceLeavesOthers;
    /// <summary>Was die Quelle selbst ändert, meldet die Zentrale nicht zurück.</summary>
    [Test]
    procedure DropAndSetReadStaySilent;
    /// <summary>Nur die gewählte Quelle wird gelesen, auch ihre Einträge ohne Verlauf.</summary>
    [Test]
    procedure MarkSourceReadLeavesOthers;
    /// <summary>MaxEntries kürzt nur die Einträge der Sitzung, auch wenn der Verlauf älter ist.</summary>
    [Test]
    procedure MaxEntriesCountsSessionOnly;
    /// <summary>Ausschalten leert die Liste, ohne der Quelle etwas als entfernt zu melden; danach nimmt sie wieder auf.
    /// </summary>
    [Test]
    procedure DisablingReportsNothing;
    /// <summary>Release nimmt nur den Verlauf der Quelle heraus; danach nimmt sie nichts mehr auf.</summary>
    [Test]
    procedure ReleaseTakesHistoryOnly;
    /// <summary>Ein zweites Keep ersetzt Frist und Rückrufe; gemeldet wird nur eine andere Frist.</summary>
    [Test]
    procedure KeepReplacesDaysAndCallbacks;
    /// <summary>Während des Rückrufs ist die Zentrale frei: Ein anderer Thread liest sie.</summary>
    [Test]
    procedure CallbackRunsOutsideLock;
    /// <summary>Ein Fehler im Rückruf stört weder die Änderung noch die Beobachter.</summary>
    [Test]
    procedure FailingCallbackKeepsChange;
    /// <summary>Fall 1: Nach dem Entladen gehört nichts mehr dem Modul; geladen ersetzt es seine Einträge.</summary>
    [Test]
    procedure ReloadedModuleReplacesItsEntries;
    /// <summary>Eine Kopie in der offenen Liste behält keine Aktion eines entfernten oder ersetzten Eintrags; sonst gäbe
    /// sie später Code des entladenen Moduls frei.</summary>
    [Test]
    procedure RemovedEntriesLoseTheirActions;
    /// <summary>Das Bild gehört zum Eintrag, auch nach dem Lesen; ohne Bild und in der Sitzung gibt es keins.</summary>
    [Test]
    procedure PictureStaysWithEntry;
    /// <summary>Eine Kopie in der offenen Liste behält kein Bild eines entfernten oder ersetzten Eintrags; das Fenster
    /// liefe sonst beim Zeichnen in Code des entladenen Moduls.</summary>
    [Test]
    procedure RemovedEntriesLoseTheirPicture;
    /// <summary>Nach dem Entladen ruft auch ein bleibender Eintrag das Bild des Moduls nicht mehr.</summary>
    [Test]
    procedure UnloadedModuleLeavesNoPicture;
  private
    FCenter: IAtlasNotificationCenter;
    FCenterObject: TAtlasNotificationCenter;
    FHistory: IAtlasNotificationHistory;
    FNow: TDateTime;
    /// <summary>Schlüssel aus den Rückrufen in ihrer Reihenfolge, je Aufruf ein Text wie „read a,b“.</summary>
    FReported: TArray<string>;
    /// <summary>Wie oft das Bild aus Counted gezeichnet wurde.</summary>
    FDrawn: Integer;
    /// <summary>Rückrufe, die unter APrefix mitschreiben; Frist ADays.</summary>
    function Owner(const APrefix: string; ADays: Integer): TAtlasKeptNotificationOwner;
    /// <summary>Rückruf, der AWhat und die Schlüssel in FReported schreibt.</summary>
    function Recorder(const AWhat: string): TProc<TArray<string>>;
    /// <summary>Eintrag AKey mit dem Titel ATitle, AMinutes vor FNow, ungelesen und ohne Aktion.</summary>
    function Entry(const AKey, ATitle: string; AMinutes: Integer): TAtlasKeptNotification;
    /// <summary>Bild, das jeden Aufruf in FDrawn zählt.</summary>
    function Counted: TAtlasNotificationPicture;
    /// <summary>Eintrag „a“ mit dem Bild aus Counted.</summary>
    function EntryWithPicture: TAtlasKeptNotification;
    /// <summary>Hat AShown ein Bild? Wenn ja, wird es einmal gezeichnet.</summary>
    function Draws(const AShown: IAtlasNotification): Boolean;
    /// <summary>Titel der Liste von oben nach unten, mit Komma getrennt.</summary>
    function Titles: string;
    /// <summary>FReported mit „|“ getrennt; leert es.</summary>
    function TakeReported: string;
  end;

implementation

uses
  System.Classes,
  System.SyncObjs,
  System.Types,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Notifications.TestSupport;

const
  cIssues = TAtlasNotificationSources.cIssues;
  cBuild = TAtlasNotificationSources.cBuild;
  cInfo = TAtlasNotificationSeverity.Info;

{ TAtlasNotificationHistoryTests }

procedure TAtlasNotificationHistoryTests.Setup;
begin
  FNow := EncodeDate(2026, 12, 22) + EncodeTime(12, 0, 0, 0);
  FReported := nil;
  FDrawn := 0;
  FCenterObject := TAtlasNotificationCenter.Create(
    function: TDateTime
    begin
      Result := FNow;
    end);
  FCenter := FCenterObject;
  FHistory := FCenter as IAtlasNotificationHistory;
  FHistory.Keep(cIssues, Owner('', 30));
end;

procedure TAtlasNotificationHistoryTests.TearDown;
begin
  FHistory := nil;
  FCenter := nil;
  FCenterObject := nil;
  FReported := nil;
end;

function TAtlasNotificationHistoryTests.Recorder(const AWhat: string): TProc<TArray<string>>;
var
  mWhat: string;
begin
  mWhat := AWhat;
  Result :=
    procedure(AKeys: TArray<string>)
    begin
      FReported := FReported + TArray<string>.Create(mWhat + ' ' + string.Join(',', AKeys));
    end;
end;

function TAtlasNotificationHistoryTests.Owner(const APrefix: string; ADays: Integer): TAtlasKeptNotificationOwner;
begin
  Result.Days := ADays;
  Result.MarkedRead := Recorder(APrefix + 'read');
  Result.Removed := Recorder(APrefix + 'removed');
end;

function TAtlasNotificationHistoryTests.Entry(const AKey, ATitle: string; AMinutes: Integer): TAtlasKeptNotification;
begin
  Result := Default(TAtlasKeptNotification);
  Result.Key := AKey;
  Result.Title := ATitle;
  Result.Time := FNow - AMinutes / MinsPerDay;
end;

function TAtlasNotificationHistoryTests.Counted: TAtlasNotificationPicture;
begin
  Result :=
    procedure(ADC: THandle; const AArea: TRect)
    begin
      Inc(FDrawn);
    end;
end;

function TAtlasNotificationHistoryTests.EntryWithPicture: TAtlasKeptNotification;
begin
  Result := Entry('a', '1', 1);
  Result.Picture := Counted();
end;

function TAtlasNotificationHistoryTests.Draws(const AShown: IAtlasNotification): Boolean;
var
  mSource: IAtlasNotificationPicture;
  mPicture: TAtlasNotificationPicture;
begin
  Assert.IsTrue(Supports(AShown, IAtlasNotificationPicture, mSource));
  mPicture := mSource.Picture();
  Result := Assigned(mPicture);
  if Result then
  begin
    mPicture(0, TRect.Create(0, 0, 1, 1));
  end;
end;

function TAtlasNotificationHistoryTests.Titles: string;
var
  mEntry: IAtlasNotification;
begin
  Result := '';
  for mEntry in FCenter.Items() do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mEntry.Title;
  end;
end;

function TAtlasNotificationHistoryTests.TakeReported: string;
begin
  Result := string.Join('|', FReported);
  FReported := nil;
end;

procedure TAtlasNotificationHistoryTests.CenterSupportsHistory;
var
  mHistory: IAtlasNotificationHistory;
  mCenter: IAtlasNotificationCenter;
begin
  Assert.IsTrue(Supports(FCenter, IAtlasNotificationHistory, mHistory));
  Assert.IsTrue(Supports(mHistory, IAtlasNotificationCenter, mCenter), 'zurück zur Zentrale');
  Assert.AreSame(FCenter, mCenter, 'ein Objekt');
end;

procedure TAtlasNotificationHistoryTests.PutSortsByTimeAndKeepsReadState;
var
  mRead: TAtlasKeptNotification;
  mShown: IAtlasNotification;
begin
  FNow := FNow - 60 / MinsPerDay;
  FCenter.Notify(cBuild, cInfo, 'vor einer Stunde', '');
  FNow := FNow + 60 / MinsPerDay;
  FCenter.Notify(cBuild, cInfo, 'jetzt', '');
  mRead := Entry('b', 'gestern', 24 * 60);
  mRead.Read := True;
  mRead.Severity := TAtlasNotificationSeverity.Warning;
  mRead.Text := 'Zitat';
  Assert.AreEqual(Ord(TAtlasNotificationMode.Show), Ord(FHistory.Put(cIssues, [mRead, Entry('a', 'vorhin', 5)])));
  Assert.AreEqual('jetzt,vorhin,vor einer Stunde,gestern', Titles);
  mShown := FCenter.Items()[3];
  Assert.IsTrue(mShown.Read);
  Assert.AreEqual<TDateTime>(mRead.Time, mShown.Time);
  Assert.AreEqual(Ord(TAtlasNotificationSeverity.Warning), Ord(mShown.Severity));
  Assert.AreEqual('Zitat', mShown.Text);
  Assert.AreEqual(cIssues, mShown.Source);
  Assert.AreEqual(1, mShown.Count);
  Assert.AreEqual(3, FCenter.UnreadCount, 'gelesene zählen nicht');
end;

procedure TAtlasNotificationHistoryTests.SameKeyReplacesEntry;
var
  mId, mVersion: Integer;
  mAgain: TAtlasKeptNotification;
begin
  FHistory.Put(cIssues, [Entry('a', 'alt', 20), Entry('b', 'andere', 10)]);
  mId := FCenter.Items()[1].Id;
  mAgain := Entry('a', 'neu', 5);
  mAgain.Read := True;
  mVersion := FCenter.Version;
  FHistory.Put('ISSUES', [mAgain]);
  Assert.AreEqual('neu,andere', Titles, 'neu einsortiert, nicht doppelt');
  Assert.AreEqual(mId, FCenter.Items()[0].Id, 'Kennung bleibt');
  Assert.IsTrue(FCenter.Items()[0].Read);
  Assert.AreEqual(mVersion + 1, FCenter.Version, 'eine Meldung je Aufruf');
  Assert.AreEqual('', TakeReported);
end;

procedure TAtlasNotificationHistoryTests.SameTitleIsNeverMerged;
begin
  FHistory.Put(cIssues, [Entry('github|a/a|12', '#12 geändert', 0)]);
  FHistory.Put(cIssues, [Entry('github|b/b|12', '#12 geändert', 0)]);
  Assert.AreEqual('#12 geändert,#12 geändert', Titles);
  FCenter.Notify(cIssues, cInfo, '#12 geändert', '');
  Assert.AreEqual(3, Integer(Length(FCenter.Items())), 'Meldung der Sitzung');
  Assert.AreEqual(1, FCenter.Items()[0].Count);
end;

procedure TAtlasNotificationHistoryTests.PutWithoutKeepOrKeyAddsNothing;
var
  mVersion: Integer;
begin
  mVersion := FCenter.Version;
  Assert.AreEqual(Ord(TAtlasNotificationMode.Show), Ord(FHistory.Put(cBuild, [Entry('a', 'fremd', 0)])));
  FHistory.Put(cIssues, [Entry('', 'ohne Schlüssel', 0)]);
  FHistory.Put(cIssues, nil);
  Assert.AreEqual('', Titles);
  Assert.AreEqual(mVersion, FCenter.Version);
end;

procedure TAtlasNotificationHistoryTests.OffAndDisabledTakeNothing;
begin
  FCenter.SetMode(cIssues, TAtlasNotificationMode.Off);
  Assert.AreEqual(Ord(TAtlasNotificationMode.Off), Ord(FHistory.Put(cIssues, [Entry('a', 'aus', 0)])));
  Assert.AreEqual('', Titles);
  FCenter.SetMode(cIssues, TAtlasNotificationMode.Collect);
  Assert.AreEqual(Ord(TAtlasNotificationMode.Collect), Ord(FHistory.Put(cIssues, [Entry('a', 'nur sammeln', 0)])));
  Assert.AreEqual('nur sammeln', Titles);
  FCenterObject.Enabled := False;
  Assert.AreEqual(Ord(TAtlasNotificationMode.Show), Ord(FHistory.Put(cIssues, [Entry('b', 'Zentrale aus', 0)])));
  Assert.AreEqual('', Titles);
end;

procedure TAtlasNotificationHistoryTests.MarkReadReportsKeyOnce;
begin
  FCenter.Notify(cIssues, cInfo, 'Sitzung', '');
  FHistory.Put(cIssues, [Entry('a', 'Verlauf', 5)]);
  FCenter.MarkRead(FCenter.Items()[0].Id);
  Assert.AreEqual('', TakeReported, 'Eintrag der Sitzung');
  FCenter.MarkRead(FCenter.Items()[1].Id);
  FCenter.MarkRead(FCenter.Items()[1].Id);
  Assert.AreEqual('read a', TakeReported);
end;

procedure TAtlasNotificationHistoryTests.MarkAllReadReportsOncePerSource;
var
  mRead: TAtlasKeptNotification;
begin
  FHistory.Keep(cBuild, Owner('build ', 7));
  mRead := Entry('c', 'schon gelesen', 3);
  mRead.Read := True;
  FHistory.Put(cIssues, [Entry('a', '1', 1), Entry('b', '2', 2), mRead]);
  FCenter.MarkAllRead;
  Assert.AreEqual('read a,b', TakeReported, 'nur die Quelle mit Änderungen');
  FHistory.Put(cIssues, [Entry('d', '3', 0)]);
  FHistory.Put(cBuild, [Entry('x', '4', 0)]);
  FCenter.MarkAllRead;
  Assert.AreEqual(2, Integer(Length(FReported)));
  Assert.Contains(TakeReported, 'build read x');
  Assert.AreEqual(0, FCenter.UnreadCount);
end;

procedure TAtlasNotificationHistoryTests.RunActionReportsBeforeRunning;
var
  mEntry: TAtlasKeptNotification;
begin
  mEntry := Entry('a', 'Issue', 1);
  mEntry.Actions := [TAtlasNotificationCenter.Action('Öffnen',
    procedure
    begin
      FReported := FReported + TArray<string>.Create('run');
    end)];
  FHistory.Put(cIssues, [mEntry]);
  Assert.IsTrue(FCenter.RunAction(FCenter.Items()[0].Id, 0));
  Assert.AreEqual('read a|run', TakeReported);
  Assert.AreEqual('Issue', Titles, 'Öffnen entfernt nichts');
end;

procedure TAtlasNotificationHistoryTests.ClearReportsRemoved;
begin
  FCenter.Notify(cIssues, cInfo, 'Sitzung', '');
  FHistory.Put(cIssues, [Entry('a', '1', 1), Entry('b', '2', 2)]);
  FCenter.Clear;
  Assert.AreEqual('removed a,b', TakeReported);
  Assert.AreEqual('', Titles);
  FCenter.Clear;
  Assert.AreEqual('', TakeReported, 'nichts mehr zu melden');
end;

procedure TAtlasNotificationHistoryTests.ClearSourceLeavesOthers;
begin
  FCenter.Notify(cIssues, cInfo, 'Sitzung', '');
  FCenter.Notify(cBuild, cInfo, 'Build', '');
  FHistory.Put(cIssues, [Entry('a', '1', 1)]);
  FHistory.ClearSource(cBuild);
  Assert.AreEqual('', TakeReported, 'kein Verlauf betroffen');
  Assert.AreEqual('Sitzung,1', Titles);
  FCenter.Notify(cBuild, cInfo, 'Build', '');
  FHistory.ClearSource('Issues');
  Assert.AreEqual('removed a', TakeReported);
  Assert.AreEqual('Build', Titles);
  FHistory.ClearSource('');
  Assert.AreEqual('', Titles, 'alle Quellen');
end;

procedure TAtlasNotificationHistoryTests.DropAndSetReadStaySilent;
var
  mVersion: Integer;
begin
  FCenter.Notify(cIssues, cInfo, 'Sitzung', '');
  FHistory.Put(cIssues, [Entry('a', '1', 1), Entry('b', '2', 2), Entry('c', '3', 3)]);
  FHistory.SetRead(cIssues, TArray<string>.Create('b', 'fehlt'));
  Assert.IsTrue(FCenter.Items()[2].Read);
  Assert.AreEqual(3, FCenter.UnreadCount);
  FHistory.Drop(cIssues, TArray<string>.Create('a', 'fehlt'));
  Assert.AreEqual('Sitzung,2,3', Titles);
  Assert.AreEqual('', TakeReported);
  mVersion := FCenter.Version;
  FHistory.SetRead(cIssues, TArray<string>.Create('b'));
  FHistory.Drop(cIssues, TArray<string>.Create('a'));
  FHistory.Drop(cBuild, TArray<string>.Create('c'));
  Assert.AreEqual(mVersion, FCenter.Version, 'ohne Änderung keine Meldung');
end;

procedure TAtlasNotificationHistoryTests.MarkSourceReadLeavesOthers;
begin
  FCenter.Notify(cBuild, cInfo, 'Build', '');
  FCenter.Notify(cIssues, cInfo, 'Sitzung', '');
  FHistory.Put(cIssues, [Entry('a', '1', 1)]);
  FHistory.MarkSourceRead('Issues');
  Assert.AreEqual(1, FCenter.UnreadCount);
  Assert.IsFalse(FCenter.Items(cBuild)[0].Read);
  Assert.AreEqual('read a', TakeReported);
  FHistory.MarkSourceRead('');
  Assert.AreEqual(0, FCenter.UnreadCount, 'leer = alle Quellen');
end;

procedure TAtlasNotificationHistoryTests.MaxEntriesCountsSessionOnly;
var
  mIndex: Integer;
begin
  FHistory.Put(cIssues, [Entry('a', 'alt', 24 * 60), Entry('b', 'neu', -60)]);
  FCenter.SetMaxEntries(TAtlasNotificationCenter.cMinEntries);
  for mIndex := 1 to TAtlasNotificationCenter.cMinEntries + 2 do
  begin
    FCenter.Notify(cBuild, cInfo, IntToStr(mIndex), '');
  end;
  Assert.AreEqual(TAtlasNotificationCenter.cMinEntries, Integer(Length(FCenter.Items(cBuild))));
  Assert.AreEqual('3', FCenter.Items(cBuild)[TAtlasNotificationCenter.cMinEntries - 1].Title, 'die ältesten fielen weg');
  Assert.AreEqual(2, Integer(Length(FCenter.Items(cIssues))), 'der Verlauf bleibt');
  Assert.AreEqual('', TakeReported);
end;

procedure TAtlasNotificationHistoryTests.DisablingReportsNothing;
begin
  FHistory.Put(cIssues, [Entry('a', '1', 1)]);
  FCenterObject.Enabled := False;
  Assert.AreEqual('', Titles);
  Assert.AreEqual('', TakeReported);
  FCenterObject.Enabled := True;
  FHistory.Put(cIssues, [Entry('a', '1', 1)]);
  Assert.AreEqual('1', Titles, 'noch angemeldet');
end;

procedure TAtlasNotificationHistoryTests.ReleaseTakesHistoryOnly;
var
  mVersion: Integer;
begin
  FCenter.Notify(cIssues, cInfo, 'Sitzung', '');
  FHistory.Put(cIssues, [Entry('a', '1', 1)]);
  FHistory.Release(cIssues);
  Assert.AreEqual('Sitzung', Titles);
  Assert.AreEqual('', TakeReported);
  Assert.AreEqual(0, FHistory.DaysOf(cIssues));
  FHistory.Put(cIssues, [Entry('a', '1', 1)]);
  Assert.AreEqual('Sitzung', Titles);
  mVersion := FCenter.Version;
  FHistory.Release(cIssues);
  Assert.AreEqual(mVersion, FCenter.Version, 'schon abgemeldet');
end;

procedure TAtlasNotificationHistoryTests.KeepReplacesDaysAndCallbacks;
var
  mVersion: Integer;
begin
  Assert.AreEqual(30, FHistory.DaysOf('Issues'));
  Assert.AreEqual(0, FHistory.DaysOf(cBuild));
  FHistory.Put(cIssues, [Entry('a', '1', 1)]);
  mVersion := FCenter.Version;
  FHistory.Keep(cIssues, Owner('neu ', 30));
  Assert.AreEqual(mVersion, FCenter.Version, 'gleiche Frist: nichts zu zeigen');
  FHistory.Keep(cIssues, Owner('neu ', 7));
  Assert.AreEqual(mVersion + 1, FCenter.Version);
  Assert.AreEqual(7, FHistory.DaysOf(cIssues));
  Assert.AreEqual('1', Titles, 'Einträge bleiben');
  FCenter.MarkAllRead;
  Assert.AreEqual('neu read a', TakeReported);
end;

procedure TAtlasNotificationHistoryTests.CallbackRunsOutsideLock;
const
  /// <summary>So lange darf der andere Thread höchstens brauchen.</summary>
  cWaitMs = 5000;
var
  mOwner: TAtlasKeptNotificationOwner;
  mDone: TEvent;
  mReader: TThread;
  mFree: Boolean;
begin
  mFree := False;
  mReader := nil;
  mDone := TEvent.Create(nil, True, False, '');
  try
    mOwner := Owner('', 30);
    mOwner.MarkedRead :=
      procedure(AKeys: TArray<string>)
      begin
        mReader := TThread.CreateAnonymousThread(
          procedure
          begin
            FCenter.UnreadCount;
            FHistory.DaysOf(cIssues);
            mDone.SetEvent;
          end);
        mReader.FreeOnTerminate := False;
        mReader.Start;
        mFree := mDone.WaitFor(cWaitMs) = wrSignaled;
      end;
    FHistory.Keep(cIssues, mOwner);
    FHistory.Put(cIssues, [Entry('a', '1', 1)]);
    FCenter.MarkAllRead;
    Assert.IsTrue(mFree);
  finally
    if mReader <> nil then
    begin
      mReader.WaitFor;
      mReader.Free;
    end;
    mDone.Free;
  end;
end;

procedure TAtlasNotificationHistoryTests.FailingCallbackKeepsChange;
var
  mOwner: TAtlasKeptNotificationOwner;
  mCalls: Integer;
begin
  mCalls := 0;
  mOwner := Owner('', 30);
  mOwner.MarkedRead :=
    procedure(AKeys: TArray<string>)
    begin
      raise EInvalidOpException.Create('Datei gesperrt');
    end;
  FHistory.Keep(cIssues, mOwner);
  FHistory.Put(cIssues, [Entry('a', '1', 1)]);
  FCenter.AddListener(
    procedure
    begin
      Inc(mCalls);
    end);
  FCenter.MarkAllRead;
  Assert.AreEqual(0, FCenter.UnreadCount);
  Assert.AreEqual(1, mCalls);
end;

procedure TAtlasNotificationHistoryTests.ReloadedModuleReplacesItsEntries;
var
  mOwner: TAtlasKeptNotificationOwner;
  mEntry: TAtlasKeptNotification;
  mRun: TProc;
begin
  mRun :=
    procedure
    begin
      FReported := FReported + TArray<string>.Create('run');
    end;
  mOwner := Owner('Modul ', 30);
  FHistory.Keep(cIssues, mOwner);
  mEntry := Entry('a', 'Issue', 1);
  mEntry.Actions := [TAtlasNotificationCenter.Action('Öffnen', mRun)];
  FHistory.Put(cIssues, [mEntry]);
  Assert.AreEqual(3, FCenterObject.ReleaseOwned(OwnedIs(TArray<Pointer>.Create(PPointer(@mRun)^,
    PPointer(@mOwner.MarkedRead)^, PPointer(@mOwner.Removed)^))), 'eine Aktion, zwei Rückrufe');
  Assert.AreEqual('Issue', Titles, 'der Eintrag bleibt');
  Assert.AreEqual(0, Integer(Length(FCenter.Items()[0].Actions)));
  FCenter.MarkAllRead;
  Assert.AreEqual('', TakeReported, 'das Modul hört nichts mehr');
  FHistory.Keep(cIssues, mOwner);
  FHistory.Put(cIssues, [mEntry]);
  Assert.AreEqual('Issue', Titles, 'nicht doppelt');
  Assert.IsTrue(FCenter.RunAction(FCenter.Items()[0].Id, 0));
  Assert.AreEqual('Modul read a|run', TakeReported);
  mRun := nil;
end;

procedure TAtlasNotificationHistoryTests.RemovedEntriesLoseTheirActions;
var
  mEntry: TAtlasKeptNotification;
  mShown: TArray<IAtlasNotification>;
begin
  mEntry := Entry('a', '1', 1);
  mEntry.Actions := [TAtlasNotificationCenter.Action('Öffnen', nil)];
  FHistory.Put(cIssues, [mEntry]);
  // Kopie, wie sie das offene Fenster bis zu seinem nächsten Neuaufbau hält.
  mShown := FCenter.Items();
  mEntry.Actions := nil;
  FHistory.Put(cIssues, [mEntry]);
  Assert.AreEqual(0, Integer(Length(mShown[0].Actions)), 'ersetzt');
  mEntry.Actions := [TAtlasNotificationCenter.Action('Öffnen', nil)];
  FHistory.Put(cIssues, [mEntry]);
  mShown := FCenter.Items();
  FHistory.Release(cIssues);
  Assert.AreEqual(0, Integer(Length(mShown[0].Actions)), 'entfernt');
  mShown := nil;
end;

procedure TAtlasNotificationHistoryTests.PictureStaysWithEntry;
begin
  FHistory.Put(cIssues, [EntryWithPicture, Entry('b', 'ohne', 2)]);
  FNow := FNow + 1 / MinsPerDay;
  FCenter.Notify(cIssues, cInfo, 'Sitzung', '');
  Assert.AreEqual('Sitzung,1,ohne', Titles);
  Assert.IsFalse(Draws(FCenter.Items()[0]), 'Sitzung');
  Assert.IsTrue(Draws(FCenter.Items()[1]));
  Assert.IsFalse(Draws(FCenter.Items()[2]), 'ohne Bild');
  FCenter.MarkRead(FCenter.Items()[1].Id);
  Assert.IsTrue(FCenter.Items()[1].Read);
  Assert.IsTrue(Draws(FCenter.Items()[1]), 'gelesen');
  Assert.AreEqual(2, FDrawn);
end;

procedure TAtlasNotificationHistoryTests.RemovedEntriesLoseTheirPicture;
var
  mShown: TArray<IAtlasNotification>;
begin
  FHistory.Put(cIssues, [EntryWithPicture]);
  mShown := FCenter.Items();
  FHistory.Put(cIssues, [Entry('a', '1', 1)]);
  Assert.IsFalse(Draws(mShown[0]), 'ersetzt');
  FHistory.Put(cIssues, [EntryWithPicture]);
  Assert.IsTrue(Draws(mShown[0]), 'die Kopie folgt dem Eintrag');
  FHistory.Drop(cIssues, TArray<string>.Create('a'));
  Assert.IsFalse(Draws(mShown[0]), 'Frist abgelaufen');
  FHistory.Put(cIssues, [EntryWithPicture]);
  mShown := FCenter.Items();
  FHistory.ClearSource(cIssues);
  Assert.IsFalse(Draws(mShown[0]), 'geleert');
  FHistory.Put(cIssues, [EntryWithPicture]);
  mShown := FCenter.Items();
  FHistory.Release(cIssues);
  Assert.IsFalse(Draws(mShown[0]), 'Verlauf abgemeldet');
  mShown := nil;
end;

procedure TAtlasNotificationHistoryTests.UnloadedModuleLeavesNoPicture;
var
  mEntry: TAtlasKeptNotification;
  mShown: TArray<IAtlasNotification>;
begin
  mEntry := EntryWithPicture;
  FHistory.Put(cIssues, [mEntry]);
  mShown := FCenter.Items();
  Assert.AreEqual(1, FCenterObject.ReleaseOwned(OwnedIs(TArray<Pointer>.Create(PPointer(@mEntry.Picture)^))));
  Assert.AreEqual('1', Titles, 'der Eintrag bleibt');
  Assert.IsFalse(Draws(FCenter.Items()[0]));
  Assert.IsFalse(Draws(mShown[0]), 'Kopie im offenen Fenster');
  Assert.AreEqual(0, FDrawn);
  mShown := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNotificationHistoryTests);

end.
