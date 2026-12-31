/// <summary>Tests des Dienstes für Rechte im Issue-Tracker (#2437) mit festen Antworten statt IDE und Netz.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.IdeRights.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Internals.IdeRights;

type
  /// <summary>Lesen im Hintergrund, Auskunft, Meldung an die Oberfläche und Abschalten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeTrackerRightsTests = class
  strict private
    /// <summary>Antworten des Trackers.</summary>
    FServer: TFakeTransport;
    /// <summary>Hält FServer; nil = kein Token.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Geprüfter Dienst.</summary>
    FRights: TAtlasIdeTrackerRights;
    /// <summary>Hält FRights.</summary>
    FHold: IAtlasTrackerRights;
    /// <summary>Hintergrundarbeit.</summary>
    FJobs: TFakeJobs;
    /// <summary>issues.rights.</summary>
    FEnabled: Boolean;
    /// <summary>Uhr der Tests in Millisekunden.</summary>
    FNow: UInt64;
    /// <summary>Anzahl der Meldungen an die Oberfläche.</summary>
    FChanges: Integer;
    /// <summary>Hooks mit festen Antworten.</summary>
    function Hooks: TAtlasTrackerRightsHooks;
    /// <summary>Server, auf dem anna in ATL lesen und anlegen darf, mit Token.</summary>
    procedure SignIn;
    /// <summary>Darf der Benutzer Issues von AAuthor in ATL bearbeiten?</summary>
    function CanUpdate(const AAuthor: string): Boolean;
    /// <summary>Darf der Benutzer in ATL kommentieren?</summary>
    function CanComment: Boolean;
  public
    /// <summary>Dienst zum Server aus SignIn.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Hält den Dienst an und räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Bis die Antwort da ist, ist alles erlaubt; danach erfährt die Oberfläche von der Sperre.</summary>
    [Test]
    procedure LocksOnceRightsArrive;
    /// <summary>Weitere Fragen lesen nicht erneut.</summary>
    [Test]
    procedure AsksServerOnce;
    /// <summary>Eigene Issues bleiben bearbeitbar; der Anmeldename kommt vom Tracker.</summary>
    [Test]
    procedure OwnIssuesUseLogin;
    /// <summary>Der Anmeldename wird nicht gefragt, wenn er keine Rolle spielt.</summary>
    [Test]
    procedure LoginOnlyWhenNeeded;
    /// <summary>„Aktualisieren“ liest neu und meldet sich wieder.</summary>
    [Test]
    procedure ReloadReadsAgain;
    /// <summary>Ohne Token bleibt alles erlaubt; nach der Anmeldung liest „Aktualisieren“ sofort.</summary>
    [Test]
    procedure WithoutTokenEverythingIsAllowed;
    /// <summary>Anderes Token: sofort neu lesen, auch kurz nach dem letzten Mal; bis zur Antwort ist alles erlaubt.
    /// </summary>
    [Test]
    procedure NewAccessReadsAtOnce;
    /// <summary>Darf der neue Zugang die Rechte nicht lesen, bleiben nicht die alten Sperren.</summary>
    [Test]
    procedure UnreadableNewAccessAllows;
    /// <summary>Die Antwort auf eine Abfrage mit dem alten Token gilt nicht mehr.</summary>
    [Test]
    procedure AnswerOfOldAccessIsIgnored;
    /// <summary>issues.rights aus: keine Abfrage, keine Sperre.</summary>
    [Test]
    procedure SwitchedOff;
    /// <summary>Unbekannter Anbieter und fehlender Server: erlaubt, ohne Abfrage.</summary>
    [Test]
    procedure UnknownProviderIsAllowed;
    /// <summary>Nach Stop meldet eine laufende Abfrage nichts mehr, und niemand hält den Dienst fest.</summary>
    [Test]
    procedure NothingAfterStop;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.Rights,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Contract;

const
  /// <summary>Adresse des Servers aus YouTrackTarget.</summary>
  cServer = 'https://beispiel.youtrack.cloud';
  /// <summary>Rechte: in ATL lesen und anlegen.</summary>
  cReporter = '[{"permission":{"key":"JetBrains.YouTrack.READ_ISSUE"},"projects":[{"key":"ATL"}]},' +
    '{"permission":{"key":"JetBrains.YouTrack.CREATE_ISSUE"},"projects":[{"key":"ATL"}]}]';
  /// <summary>Rechte: in ATL nur lesen.</summary>
  cReader = '[{"permission":{"key":"JetBrains.YouTrack.READ_ISSUE"},"projects":[{"key":"ATL"}]}]';

{ TAtlasIdeTrackerRightsTests }

procedure TAtlasIdeTrackerRightsTests.SignIn;
begin
  FServer := TFakeTransport.Create;
  FTransport := FServer;
  FServer.Answer(cServer + '/hub/api/rest/permissions/cache', 200, cReporter);
  FServer.Answer(cServer + '/api/users/me', 200, '{"login":"anna"}');
end;

procedure TAtlasIdeTrackerRightsTests.Setup;
begin
  SignIn;
  FJobs := TFakeJobs.Create;
  FEnabled := True;
  FNow := 1000;
  FChanges := 0;
  FRights := TAtlasIdeTrackerRights.Create(Hooks);
  FHold := FRights;
end;

procedure TAtlasIdeTrackerRightsTests.TearDown;
begin
  FRights.Stop;
  FRights := nil;
  FHold := nil;
  FreeAndNil(FJobs);
  FTransport := nil;
  FServer := nil;
end;

function TAtlasIdeTrackerRightsTests.Hooks: TAtlasTrackerRightsHooks;
begin
  Result := Default(TAtlasTrackerRightsHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := nil;
      if AName = TAtlasTrackerTarget.cYouTrack then
      begin
        Result := TAtlasYouTrackTracker.Create;
      end;
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := FTransport;
    end;
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := FJobs.Run(AWork, ADone);
    end;
  Result.Enabled :=
    function: Boolean
    begin
      Result := FEnabled;
    end;
  Result.Ticks :=
    function: UInt64
    begin
      Result := FNow;
    end;
  Result.Changed :=
    procedure
    begin
      Inc(FChanges);
    end;
end;

function TAtlasIdeTrackerRightsTests.CanUpdate(const AAuthor: string): Boolean;
begin
  Result := FHold.Can(TAtlasTrackerRightAsk.ForIssue(YouTrackTarget, 'ATL-7', AAuthor),
    TAtlasTrackerRight.UpdateIssue);
end;

function TAtlasIdeTrackerRightsTests.CanComment: Boolean;
begin
  Result := FHold.Can(TAtlasTrackerRightAsk.ForProject(YouTrackTarget, 'ATL'), TAtlasTrackerRight.Comment);
end;

procedure TAtlasIdeTrackerRightsTests.LocksOnceRightsArrive;
begin
  FJobs.Delayed := True;
  Assert.IsTrue(CanComment, 'noch unbekannt');
  Assert.AreEqual(0, FChanges);
  Assert.AreEqual(1, FJobs.Waiting);
  FJobs.Deliver(0);
  Assert.AreEqual(1, FChanges);
  Assert.IsFalse(CanComment);
  Assert.AreNotEqual('', FHold.Hint(TAtlasTrackerRightAsk.ForProject(YouTrackTarget, 'ATL'),
    TAtlasTrackerRight.Comment));
  Assert.AreEqual(FHold.Hint(TAtlasTrackerRightAsk.ForProject(YouTrackTarget, 'ATL'), TAtlasTrackerRight.Comment),
    TAtlasTrackerRightsPlan.Lock(FHold, TAtlasTrackerRightAsk.ForProject(YouTrackTarget, 'ATL'),
    TAtlasTrackerRight.Comment));
  Assert.AreEqual('', TAtlasTrackerRightsPlan.Lock(nil, TAtlasTrackerRightAsk.ForProject(YouTrackTarget, 'ATL'),
    TAtlasTrackerRight.Comment), 'ohne Dienst alles erlaubt');
end;

procedure TAtlasIdeTrackerRightsTests.AsksServerOnce;
var
  mCalls: Integer;
begin
  CanComment;
  mCalls := Length(FServer.Calls);
  Assert.IsTrue(mCalls > 0);
  CanComment;
  CanUpdate('ben');
  Assert.AreEqual(mCalls, Integer(Length(FServer.Calls)));
end;

procedure TAtlasIdeTrackerRightsTests.OwnIssuesUseLogin;
begin
  CanUpdate('ben');
  Assert.IsFalse(CanUpdate('ben'));
  Assert.IsTrue(CanUpdate('anna'));
end;

procedure TAtlasIdeTrackerRightsTests.LoginOnlyWhenNeeded;
begin
  // Ein neuer Server: Dort darf der Benutzer nichts anlegen, eigene Issues gibt es nicht.
  FServer := TFakeTransport.Create;
  FTransport := FServer;
  FServer.Answer(cServer + '/hub/api/rest/permissions/cache', 200, cReader);
  CanUpdate('ben');
  Assert.IsFalse(CanUpdate('ben'));
  Assert.IsFalse(string.Join(' ', FServer.Calls).Contains('/users/me'), string.Join(' ', FServer.Calls));
end;

procedure TAtlasIdeTrackerRightsTests.ReloadReadsAgain;
var
  mCalls: Integer;
begin
  CanComment;
  mCalls := Length(FServer.Calls);
  FNow := FNow + TAtlasTrackerRightsCache.cReloadMs;
  FHold.Reload(YouTrackTarget);
  Assert.AreEqual(2 * mCalls, Integer(Length(FServer.Calls)));
  Assert.AreEqual(2, FChanges);
end;

procedure TAtlasIdeTrackerRightsTests.WithoutTokenEverythingIsAllowed;
begin
  FTransport := nil;
  FServer := nil;
  Assert.IsTrue(CanComment);
  Assert.IsTrue(CanComment);
  Assert.AreEqual(0, FChanges);
  SignIn;
  FHold.Reload(YouTrackTarget);
  Assert.IsFalse(CanComment);
end;

procedure TAtlasIdeTrackerRightsTests.NewAccessReadsAtOnce;
var
  mCalls: Integer;
begin
  CanComment;
  mCalls := Length(FServer.Calls);
  FJobs.Delayed := True;
  FRights.AccessChanged;
  Assert.AreEqual(2, FChanges, 'die Sperren fallen gleich');
  Assert.IsTrue(CanComment, 'wieder unbekannt');
  Assert.AreEqual(2 * mCalls, Integer(Length(FServer.Calls)));
  FJobs.Deliver(0);
  Assert.IsFalse(CanComment);
  Assert.AreEqual(3, FChanges);
end;

procedure TAtlasIdeTrackerRightsTests.UnreadableNewAccessAllows;
begin
  CanComment;
  Assert.IsFalse(CanComment);
  // Ein Token ohne Zugriff auf den Hub: keine Antwort mit Rechten.
  FServer := TFakeTransport.Create;
  FTransport := FServer;
  FRights.AccessChanged;
  CanComment;
  Assert.IsTrue(CanComment);
end;

procedure TAtlasIdeTrackerRightsTests.AnswerOfOldAccessIsIgnored;
begin
  FJobs.Delayed := True;
  CanComment;
  FRights.AccessChanged;
  CanComment;
  Assert.AreEqual(2, FJobs.Waiting, 'neu gelesen, obwohl die alte Abfrage noch läuft');
  FJobs.Deliver(0);
  Assert.IsTrue(CanComment, 'Antwort zum alten Token');
  Assert.AreEqual(1, FChanges);
  Assert.AreEqual(2, FJobs.Waiting, 'die neue Abfrage läuft weiter');
  FJobs.Deliver(1);
  Assert.IsFalse(CanComment);
  Assert.AreEqual(2, FChanges);
end;

procedure TAtlasIdeTrackerRightsTests.SwitchedOff;
begin
  CanComment;
  Assert.IsFalse(CanComment);
  FEnabled := False;
  Assert.IsTrue(CanComment);
  FNow := FNow + TAtlasTrackerRightsCache.cReloadMs;
  FHold.Reload(YouTrackTarget);
  Assert.AreEqual(1, FChanges);
  FEnabled := True;
  Assert.IsFalse(CanComment, 'der gelesene Stand gilt wieder');
end;

procedure TAtlasIdeTrackerRightsTests.UnknownProviderIsAllowed;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := YouTrackTarget;
  mTarget.Provider := 'jira';
  Assert.IsTrue(FHold.Can(TAtlasTrackerRightAsk.ForProject(mTarget, ''), TAtlasTrackerRight.Comment));
  mTarget := TAtlasTrackerTarget.Create('youtrack', '', 'ATL', '');
  Assert.IsTrue(FHold.Can(TAtlasTrackerRightAsk.ForProject(mTarget, ''), TAtlasTrackerRight.Comment));
  FHold.Reload(mTarget);
  Assert.AreEqual(0, Integer(Length(FServer.Calls)));
end;

procedure TAtlasIdeTrackerRightsTests.NothingAfterStop;
begin
  FJobs.Delayed := True;
  CanComment;
  FRights.Stop;
  FJobs.Deliver(0);
  Assert.AreEqual(0, FChanges);
  Assert.IsTrue(CanComment, 'gestoppt: keine Sperre');
  Assert.AreEqual(1, FJobs.Waiting, 'keine neue Abfrage');
  FRights.AccessChanged;
  Assert.AreEqual(0, FChanges, 'auch nach einem Wechsel des Zugangs');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeTrackerRightsTests);

end.
