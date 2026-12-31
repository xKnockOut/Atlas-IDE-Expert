/// <summary>Tests der Rechte in YouTrack (#2437): Hub-Adressen, Zuordnung der Rechte und Projekte, Fehler.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackRights.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.TestSupport;

type
  /// <summary>Lesen aus dem Zwischenspeicher der Rechte im Hub gegen festen Antworten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackRightsTests = class
  strict private
    /// <summary>Fester Server.</summary>
    FServer: TFakeTransport;
    /// <summary>Hält FServer.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Zuletzt gelesene Rechte.</summary>
    FRights: TAtlasTrackerRights;
    /// <summary>Fehler des letzten Lesens.</summary>
    FError: TAtlasCiFetchError;
    /// <summary>Liest die Rechte von ATarget über FServer.</summary>
    function Load(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Der Hub von beispiel.youtrack.cloud antwortet mit den Einträgen AEntries; gelesen wird sofort.
    /// </summary>
    procedure LoadCache(const AEntries: string);
    /// <summary>AExpected ist der gelesene Stand von ARight in AProject.</summary>
    procedure CheckState(AExpected: TAtlasTrackerRightState; const AProject: string; ARight: TAtlasTrackerRight);
  public
    /// <summary>Neuer Server ohne Antworten (404).</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Antworten und Rechte frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Fragt den Hub desselben Servers nach Rechten mit Projektkürzeln.</summary>
    [Test]
    procedure AsksHubOfServer;
    /// <summary>Rechte gelten je Projekt; ein nicht genanntes Recht fehlt.</summary>
    [Test]
    procedure ReadsRightsPerProject;
    /// <summary>„Private Felder bearbeiten“ schließt „Issue bearbeiten“ ein.</summary>
    [Test]
    procedure PrivateUpdateIncludesUpdate;
    /// <summary>Anhänge und Zeiten gibt es unter mehreren Schlüsseln.</summary>
    [Test]
    [TestCase('Anhang', 'CREATE_ATTACHMENT_ISSUE,6')]
    [TestCase('Anhang, alter Name', 'CREATE_ATTACHMENT,6')]
    [TestCase('Zeit anlegen', 'CREATE_WORK_ITEM,5')]
    [TestCase('Zeit ändern', 'UPDATE_WORK_ITEM,5')]
    procedure AcceptsEveryKeyOfRight(const AKey: string; ARight: Integer);
    /// <summary>Eigene Issues bleiben ohne „Issue bearbeiten“ bearbeitbar, wenn man anlegen darf.</summary>
    [Test]
    procedure OwnIssuesStayEditable;
    /// <summary>Überall lesbar: Die Projektliste des Hubs sagt, welche Projekte es gibt.</summary>
    [Test]
    procedure GlobalReaderAsksForProjects;
    /// <summary>Ohne lesbare Projektliste gelten nur die genannten Projekte als bekannt.</summary>
    [Test]
    procedure WithoutProjectListOnlyNamedOnesAreKnown;
    /// <summary>Fehlt für ein Projekt schon das Leserecht, sagt die Antwort dazu nichts Verlässliches.</summary>
    [Test]
    procedure ProjectWithoutReadRightIsUnknown;
    /// <summary>Ein Projekt ohne Kürzel lässt sich nicht zuordnen: Das Recht ist sonst unbekannt.</summary>
    [Test]
    procedure ProjectWithoutKeyMakesRightUnclear;
    /// <summary>Nur Rechte anderer Dienste: nichts bekannt, kein Fehler.</summary>
    [Test]
    procedure OtherServicesSayNothing;
    /// <summary>YouTrack unter einem Pfad: erst der Hub darunter, dann der am Server.</summary>
    [Test]
    procedure PathTriesHubOfServerToo;
    /// <summary>Lehnt der Hub ab, wird nicht weiter gesucht.</summary>
    [Test]
    procedure RefusalStopsSearch;
    /// <summary>Kein JSON-Array: ungültige Antwort.</summary>
    [Test]
    procedure InvalidAnswerFails;
    /// <summary>Ohne Server oder Transport geht keine Anfrage hinaus.</summary>
    [Test]
    procedure WithoutServerIsNotConfigured;
    /// <summary>Der Anbieter bietet das Lesen an; die Rechte gelten je Server.</summary>
    [Test]
    procedure ProviderOffersRights;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackRights;

const
  /// <summary>Hub des Servers aus YouTrackTarget.</summary>
  cHub = 'https://beispiel.youtrack.cloud/hub/api/rest/';
  /// <summary>Lesen in ATL und WEB erlaubt.</summary>
  cReader = '{"permission":{"key":"JetBrains.YouTrack.READ_ISSUE"},"global":false,' +
    '"projects":[{"id":"1","key":"ATL"},{"id":"2","key":"WEB"}]}';

/// <summary>Eintrag für das Recht AKey im Projekt ATL.</summary>
function InAtl(const AKey: string): string;
begin
  Result := '{"permission":{"key":"JetBrains.YouTrack.' + AKey + '"},"global":false,"projects":[{"id":"1","key":"ATL"}]}';
end;

/// <summary>Eintrag für das überall erteilte Recht AKey.</summary>
function Everywhere(const AKey: string): string;
begin
  Result := '{"permission":{"key":"JetBrains.YouTrack.' + AKey + '"},"global":true}';
end;

{ TAtlasYouTrackRightsTests }

procedure TAtlasYouTrackRightsTests.Setup;
begin
  FServer := TFakeTransport.Create;
  FTransport := FServer;
  FRights := TAtlasTrackerRights.Unknown;
end;

procedure TAtlasYouTrackRightsTests.TearDown;
begin
  FTransport := nil;
  FServer := nil;
  FRights := TAtlasTrackerRights.Unknown;
end;

function TAtlasYouTrackRightsTests.Load(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := TAtlasYouTrackRights.Load(TAtlasTrackerCall.Create(ATarget, FTransport, 1000), FRights, FError);
end;

procedure TAtlasYouTrackRightsTests.LoadCache(const AEntries: string);
begin
  FServer.Answer(cHub + 'permissions/cache', 200, '[' + AEntries + ']');
  Assert.IsTrue(Load(YouTrackTarget));
end;

procedure TAtlasYouTrackRightsTests.CheckState(AExpected: TAtlasTrackerRightState; const AProject: string;
  ARight: TAtlasTrackerRight);
begin
  Assert.AreEqual(Ord(AExpected), Ord(FRights.StateOf(AProject, ARight)), AProject + ' ' + IntToStr(Ord(ARight)));
end;

procedure TAtlasYouTrackRightsTests.AsksHubOfServer;
begin
  LoadCache(cReader);
  Assert.AreEqual(1, Integer(Length(FServer.Calls)));
  Assert.AreEqual(cHub + 'permissions/cache?fields=permission%28key%29%2Cglobal%2Cprojects%28id%2Ckey%29',
    FServer.Calls[0]);
end;

procedure TAtlasYouTrackRightsTests.ReadsRightsPerProject;
begin
  LoadCache(cReader + ',' + InAtl('CREATE_COMMENT') + ',' + InAtl('LINK_ISSUE') + ',' + InAtl('UPDATE_PROJECT'));
  CheckState(TAtlasTrackerRightState.Granted, 'ATL', TAtlasTrackerRight.Comment);
  CheckState(TAtlasTrackerRightState.Granted, 'ATL', TAtlasTrackerRight.LinkIssue);
  CheckState(TAtlasTrackerRightState.Granted, 'ATL', TAtlasTrackerRight.UpdateProject);
  CheckState(TAtlasTrackerRightState.Denied, 'WEB', TAtlasTrackerRight.Comment);
  CheckState(TAtlasTrackerRightState.Denied, 'ATL', TAtlasTrackerRight.UpdateIssue);
  CheckState(TAtlasTrackerRightState.Denied, 'ATL', TAtlasTrackerRight.CreateIssue);
  CheckState(TAtlasTrackerRightState.Unknown, 'NEU', TAtlasTrackerRight.Comment);
  // Hängt am einzelnen Tag, der Hub sagt dazu nichts.
  CheckState(TAtlasTrackerRightState.Unknown, 'ATL', TAtlasTrackerRight.SetTag);
end;

procedure TAtlasYouTrackRightsTests.PrivateUpdateIncludesUpdate;
begin
  LoadCache(cReader + ',' + InAtl('PRIVATE_UPDATE_ISSUE') + ',' + Everywhere('UPDATE_ISSUE'));
  CheckState(TAtlasTrackerRightState.Granted, 'ATL', TAtlasTrackerRight.UpdatePrivate);
  CheckState(TAtlasTrackerRightState.Denied, 'WEB', TAtlasTrackerRight.UpdatePrivate);
  CheckState(TAtlasTrackerRightState.Granted, 'WEB', TAtlasTrackerRight.UpdateIssue);
  TearDown;
  Setup;
  LoadCache(cReader + ',' + InAtl('PRIVATE_UPDATE_ISSUE'));
  CheckState(TAtlasTrackerRightState.Granted, 'ATL', TAtlasTrackerRight.UpdateIssue);
end;

procedure TAtlasYouTrackRightsTests.AcceptsEveryKeyOfRight(const AKey: string; ARight: Integer);
begin
  LoadCache(cReader + ',' + InAtl(AKey));
  CheckState(TAtlasTrackerRightState.Granted, 'ATL', TAtlasTrackerRight(ARight));
  CheckState(TAtlasTrackerRightState.Denied, 'WEB', TAtlasTrackerRight(ARight));
end;

procedure TAtlasYouTrackRightsTests.OwnIssuesStayEditable;
begin
  LoadCache(cReader + ',' + InAtl('CREATE_ISSUE'));
  CheckState(TAtlasTrackerRightState.OwnOnly, 'ATL', TAtlasTrackerRight.UpdateIssue);
  CheckState(TAtlasTrackerRightState.OwnOnly, 'ATL', TAtlasTrackerRight.LinkIssue);
  CheckState(TAtlasTrackerRightState.Denied, 'ATL', TAtlasTrackerRight.UpdatePrivate);
  CheckState(TAtlasTrackerRightState.Denied, 'WEB', TAtlasTrackerRight.UpdateIssue);
end;

procedure TAtlasYouTrackRightsTests.GlobalReaderAsksForProjects;
begin
  FServer.Answer(cHub + 'projects?fields=key&$top=', 200, '{"type":"ProjectsPage","projects":[{"key":"ATL"}]}');
  LoadCache(Everywhere('READ_ISSUE') + ',' + InAtl('CREATE_ISSUE') + ',' + InAtl('LINK_ISSUE'));
  Assert.AreEqual('ATL', string.Join(',', FRights.Projects), 'jedes Projekt einmal');
  CheckState(TAtlasTrackerRightState.Denied, 'ATL', TAtlasTrackerRight.Comment);
  CheckState(TAtlasTrackerRightState.Unknown, 'NEU', TAtlasTrackerRight.Comment);
end;

procedure TAtlasYouTrackRightsTests.WithoutProjectListOnlyNamedOnesAreKnown;
begin
  LoadCache(Everywhere('READ_ISSUE') + ',' + InAtl('CREATE_COMMENT'));
  CheckState(TAtlasTrackerRightState.Denied, 'ATL', TAtlasTrackerRight.LogTime);
  CheckState(TAtlasTrackerRightState.Unknown, 'WEB', TAtlasTrackerRight.Comment);
end;

procedure TAtlasYouTrackRightsTests.ProjectWithoutReadRightIsUnknown;
begin
  LoadCache(InAtl('CREATE_ISSUE'));
  CheckState(TAtlasTrackerRightState.Granted, 'ATL', TAtlasTrackerRight.CreateIssue);
  CheckState(TAtlasTrackerRightState.Unknown, 'ATL', TAtlasTrackerRight.UpdateIssue);
end;

procedure TAtlasYouTrackRightsTests.ProjectWithoutKeyMakesRightUnclear;
begin
  LoadCache(cReader + ',{"permission":{"key":"JetBrains.YouTrack.CREATE_COMMENT"},"projects":[{"id":"9"}]}');
  CheckState(TAtlasTrackerRightState.Unknown, 'ATL', TAtlasTrackerRight.Comment);
  CheckState(TAtlasTrackerRightState.Denied, 'ATL', TAtlasTrackerRight.LogTime);
end;

procedure TAtlasYouTrackRightsTests.OtherServicesSayNothing;
begin
  LoadCache('{"permission":{"key":"jetbrains.jetpass.user-read"},"global":true},7,null');
  Assert.IsTrue(FRights.Reported = []);
end;

procedure TAtlasYouTrackRightsTests.PathTriesHubOfServerToo;
begin
  FServer.Answer('https://firma.example/youtrack/hub/', 200, '<html>YouTrack</html>');
  FServer.Answer('https://firma.example/hub/api/rest/permissions/cache', 200, '[' + cReader + ']');
  Assert.IsTrue(Load(TAtlasTrackerTarget.Create('youtrack', 'https://firma.example/youtrack', 'ATL', '')));
  Assert.AreEqual(2, Integer(Length(FServer.Calls)));
  CheckState(TAtlasTrackerRightState.Denied, 'ATL', TAtlasTrackerRight.Comment);
end;

procedure TAtlasYouTrackRightsTests.RefusalStopsSearch;
begin
  FServer.Answer('https://firma.example/youtrack/hub/', 401, '');
  Assert.IsFalse(Load(TAtlasTrackerTarget.Create('youtrack', 'https://firma.example/youtrack', 'ATL', '')));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(FError));
  Assert.AreEqual(1, Integer(Length(FServer.Calls)));
end;

procedure TAtlasYouTrackRightsTests.InvalidAnswerFails;
begin
  FServer.Answer(cHub, 200, '{"error":"x"}');
  Assert.IsFalse(Load(YouTrackTarget));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(FError));
  Assert.IsTrue(FRights.Reported = []);
end;

procedure TAtlasYouTrackRightsTests.WithoutServerIsNotConfigured;
begin
  Assert.IsFalse(Load(TAtlasTrackerTarget.Create('youtrack', '', 'ATL', '')));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(FError));
  Assert.AreEqual(0, Integer(Length(FServer.Calls)));
  Assert.IsFalse(TAtlasYouTrackRights.Load(TAtlasTrackerCall.Create(YouTrackTarget, nil, 1000), FRights, FError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(FError));
end;

procedure TAtlasYouTrackRightsTests.ProviderOffersRights;
var
  mProvider: IAtlasTrackerProvider;
  mReader: IAtlasTrackerRightsReader;
  mOther: TAtlasTrackerTarget;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerRightsReader, mReader));
  mOther := YouTrackTarget;
  mOther.Project := 'WEB';
  Assert.AreEqual(mReader.RightsId(YouTrackTarget), mReader.RightsId(mOther), 'ein Stand je Server');
  Assert.AreEqual('', mReader.RightsId(TAtlasTrackerTarget.Create('youtrack', '', 'ATL', '')));
  FServer.Answer(cHub + 'permissions/cache', 200, '[' + cReader + ']');
  Assert.IsTrue(mReader.ReadRights(TAtlasTrackerCall.Create(YouTrackTarget, FTransport, 1000), FRights, FError));
  CheckState(TAtlasTrackerRightState.Denied, 'ATL', TAtlasTrackerRight.Comment);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackRightsTests);

end.
