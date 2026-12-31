/// <summary>Tests der Sichtbarkeit von Kommentaren in YouTrack (#2436): Lesen, Gruppen, Schreiben und Vorgabe.
/// </summary>
unit Atlas.IDE.Tracker.Issues.YouTrackVisibility.Tests;

interface

uses
  System.JSON,
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.Attach,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommentGroups,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.TestSupport;

type
  /// <summary>Transport, der auch Anhänge und ihre Kommentare annimmt.</summary>
  TFakeVisibilityTransport = class(TFakeMethodTransport, IAtlasCiPost)
  public
    /// <inheritdoc/>
    function Post(const AUrl, AContentType: string; const ABody: TBytes; ATimeoutMs: Integer;
      out AResponse: TAtlasCiResponse): Boolean;
  end;

  /// <summary>Feste Vorgabe für das Projekt ATL.</summary>
  TFixedCommentDefaults = class(TInterfacedObject, IAtlasCommentDefaults)
  strict private
    /// <summary>Name der Gruppe.</summary>
    FGroup: string;
  public
    /// <summary>Kommentare an ATL-… gehen an AGroup.</summary>
    constructor Create(const AGroup: string);
    /// <inheritdoc/>
    procedure Refresh;
    /// <inheritdoc/>
    function GroupFor(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
  end;

  /// <summary>Lesen der Sichtbarkeit und der Gruppen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackVisibilityTests = class
  strict private
    /// <summary>Sichtbarkeit des Kommentars AJson.</summary>
    function VisibilityOf(const AJson: string): TAtlasCommentVisibility;
  public
    /// <summary>Ohne Angabe und mit „UnlimitedVisibility“ sieht jeder den Kommentar.</summary>
    [Test]
    procedure EveryoneSeesIt;
    /// <summary>Beschränkt auf eine Gruppe, auf einen Benutzer, auf beides.</summary>
    [Test]
    procedure ReadsGroupsAndUsers;
    /// <summary>Beschränkt, aber die Namen darf der Benutzer nicht sehen: das Schloss bleibt.</summary>
    [Test]
    procedure LimitedWithoutNames;
    /// <summary>Die Einzelheiten eines Issues tragen die Sichtbarkeit je Kommentar, und die Anfrage nennt sie.
    /// </summary>
    [Test]
    procedure DetailsCarryVisibility;
    /// <summary>Gruppen ohne „Alle Benutzer“ und ohne unbrauchbare Einträge.</summary>
    [Test]
    procedure SkipsUselessGroups;
    /// <summary>Kein JSON oder keine Liste ist ein Fehler.</summary>
    [Test]
    procedure RejectsBrokenGroups;
    /// <summary>Ohne Kennung auf einer Seite zählt der Name.</summary>
    [Test]
    procedure SameGroupByIdOrName;
  end;

  /// <summary>Gruppen vom Server und Schreiben an sie.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackAudienceTests = class
  strict private
    /// <summary>Fester Server.</summary>
    FServer: TFakeVisibilityTransport;
    /// <summary>Hält FServer.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Beantwortet /api/groups mit „Nur Entwicklung“ (3-2) und „Support“ (3-5).</summary>
    procedure AnswerGroups;
    /// <summary>Aufruf bei YouTrack über FServer.</summary>
    function Call: TAtlasTrackerCall;
    /// <summary>„In Arbeit“ mit Kommentar „intern“ für AAudience.</summary>
    function Change(const AAudience: TAtlasCommentAudience): TAtlasTrackerWrite;
    /// <summary>Aufrufe ohne den Server, mit „ | “ verbunden.</summary>
    function Calls: string;
    /// <summary>ABody ist der Kommentar AText nur für die Gruppe mit der Kennung AGroup.</summary>
    procedure CheckGroup(const ABody, AText, AGroup: string);
    /// <summary>Hängt „app.log“ an ATL-1 an, den Kommentar für AAudience; ADefault ist die Vorgabe des Projekts.
    /// </summary>
    function Attached(const ADefault: string; AWithComment: Boolean;
      const AAudience: TAtlasCommentAudience): TAtlasAttachOutcome;
  public
    /// <summary>Neuer Server ohne Antworten (404).</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Server frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Liest die Gruppen des Benutzers.</summary>
    [Test]
    procedure ReadsGroups;
    /// <summary>Darf er sie nicht lesen, bleibt das Team des Projekts.</summary>
    [Test]
    procedure FallsBackToTeam;
    /// <summary>Sieht er gar keine Gruppe, ist die Liste leer und kein Fehler.</summary>
    [Test]
    procedure HiddenGroupsAreNoError;
    /// <summary>Ein abgelehnter Zugang (401) ist ein Fehler, keine leere Liste; das Team wird nicht erst gefragt.
    /// </summary>
    [Test]
    procedure RejectedTokenIsAnError;
    /// <summary>Der abgelehnte Zugang steht auch am nicht geschriebenen Kommentar, statt „Gruppe fehlt“.</summary>
    [Test]
    procedure RejectedTokenIsNamedOnWrite;
    /// <summary>Ein Fehler des Servers bleibt ein Fehler.</summary>
    [Test]
    procedure ServerErrorStaysError;
    /// <summary>Ohne Projekt gibt es kein Team, ohne Adresse gar keine Anfrage.</summary>
    [Test]
    procedure AsksOnlyWhatIsKnown;
    /// <summary>Beschränkt: erst der Kommentar mit der Gruppe, dann der Befehl ohne Kommentar.</summary>
    [Test]
    procedure LimitedCommentGoesAlone;
    /// <summary>Ist nur der Name bekannt, wird die Gruppe gesucht.</summary>
    [Test]
    procedure FindsGroupByName;
    /// <summary>Gibt es die Gruppe nicht, wird nichts geschrieben.</summary>
    [Test]
    procedure MissingGroupWritesNothing;
    /// <summary>Lassen sich die Gruppen nicht lesen, wird nichts geschrieben und der Fehler gemeldet.</summary>
    [Test]
    procedure UnreadGroupsWriteNothing;
    /// <summary>Darf der Benutzer die Gruppen nicht lesen, zählt das Team des Projekts aus der Kennung, nicht das des
    /// Ziels (Verknüpfung in ein anderes Projekt, Verbindung ohne Projekt).</summary>
    [Test]
    [TestCase('anderes Projekt', 'ATL')]
    [TestCase('ohne Projekt', '')]
    procedure TeamOfIssueProjectCounts(const AProject: string);
    /// <summary>Eine Kennung ohne Projekt lässt das Projekt des Ziels stehen.</summary>
    [Test]
    procedure KeyWithoutProjectKeepsTarget;
    /// <summary>Scheitert der Kommentar, bleibt das Issue unverändert.</summary>
    [Test]
    procedure FailedCommentStopsChange;
    /// <summary>Lehnt der Tracker nur die Änderung ab, nennt das Ergebnis den schon geschriebenen Kommentar.</summary>
    [Test]
    procedure RejectedChangeNamesWrittenComment;
    /// <summary>„Beenden“: Lehnt der Tracker nur die Übergabe ab, steht der beschränkte Kommentar schon; der zweite
    /// Versuch schreibt ihn nicht noch einmal.</summary>
    [Test]
    procedure EndRepeatsOnlyRejectedChange;
    /// <summary>Für alle: ein Befehl mit Kommentar wie bisher.</summary>
    [Test]
    procedure PublicCommentStaysInCommand;
    /// <summary>Der Weg ohne Sichtbarkeit nimmt keinen beschränkten Kommentar an.</summary>
    [Test]
    procedure PlainWriteRefusesLimited;
    /// <summary>Ohne eigene Wahl gilt die Vorgabe des Projekts, „für alle“ setzt sich durch.</summary>
    [Test]
    procedure ProviderUsesDefault;
    /// <summary>Kommentar zu einem Feld der Feldleiste (#2434): ebenfalls mit der Vorgabe; gibt es die Gruppe nicht,
    /// bleibt auch das Feld.</summary>
    [Test]
    procedure FieldCommentUsesDefault;
    /// <summary>Kommentar zu Anhängen: ebenfalls mit der Vorgabe.</summary>
    [Test]
    procedure AttachCommentUsesDefault;
    /// <summary>Board: Lehnt der Tracker den ersten Wert ab, geht der Kommentar trotzdem nur einmal hinaus.</summary>
    [Test]
    procedure BoardSendsLimitedCommentOnce;
    /// <summary>Board: Auch mit einem Übergang der Zustandsmaschine gilt die gewählte Gruppe.</summary>
    [Test]
    procedure BoardTransitionKeepsGroup;
    /// <summary>Anhängen: Die gewählte Gruppe kommt an, eine fehlende nennt das Ergebnis.</summary>
    [Test]
    procedure AttachUsesChosenGroup;
    /// <summary>Anhängen: Fehlt die Gruppe des Kommentars, wird auch keine Datei hochgeladen, ob sie gewählt oder
    /// vorgegeben ist.</summary>
    [Test]
    [TestCase('Auswahl', 'Support,Vertrieb')]
    [TestCase('Vorgabe', 'Vertrieb,')]
    procedure AttachWithoutGroupUploadsNothing(const ADefault, AChosen: string);
    /// <summary>Anhängen: Lassen sich die Gruppen nicht lesen, wird auch keine Datei hochgeladen.</summary>
    [Test]
    procedure AttachWithUnreadGroupsUploadsNothing;
    /// <summary>Anhängen: Die Gruppe wird einmal gesucht, und zwar vor dem Hochladen.</summary>
    [Test]
    procedure AttachFindsGroupBeforeUpload;
    /// <summary>Anhängen ohne Kommentar: Die Gruppe spielt keine Rolle.</summary>
    [Test]
    procedure AttachWithoutCommentNeedsNoGroup;
    /// <summary>Anhängen ohne Datei: Der Text allein geht hinaus; ohne Text wird auch nichts gesucht.</summary>
    [Test]
    procedure AttachWithoutFilesSendsOnlyText;
    /// <summary>Ohne Kommentar gibt es nichts zu beschränken.</summary>
    [Test]
    procedure NothingToLimitWithoutComment;
  end;

implementation

uses
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Internals.EndSteps,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackVisibility,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackComments,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackParse,
  Atlas.IDE.Tracker.Issues.Contract.Transitions,
  Atlas.Plugin.CiBuild.Contract;

const
  /// <summary>Server der Tests.</summary>
  cServer = 'https://beispiel.youtrack.cloud';
  /// <summary>Zwei Gruppen, die der Benutzer sieht.</summary>
  cGroups = '[{"id":"3-5","name":"Support"},{"id":"3-2","name":"Nur Entwicklung"}]';

{ TFakeVisibilityTransport }

function TFakeVisibilityTransport.Post(const AUrl, AContentType: string; const ABody: TBytes; ATimeoutMs: Integer;
  out AResponse: TAtlasCiResponse): Boolean;
begin
  Result := Send('POST', AUrl, TEncoding.UTF8.GetString(ABody), ATimeoutMs, AResponse);
end;

{ TFixedCommentDefaults }

constructor TFixedCommentDefaults.Create(const AGroup: string);
begin
  inherited Create;
  FGroup := AGroup;
end;

procedure TFixedCommentDefaults.Refresh;
begin
end;

function TFixedCommentDefaults.GroupFor(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
begin
  Result := '';
  if AKey.StartsWith('ATL-') then
  begin
    Result := FGroup;
  end;
end;

{ TAtlasYouTrackVisibilityTests }

function TAtlasYouTrackVisibilityTests.VisibilityOf(const AJson: string): TAtlasCommentVisibility;
var
  mComment: TJSONObject;
begin
  mComment := TJsonRead.ParseObject(AJson);
  try
    Result := TAtlasYouTrackVisibilityJson.Read(mComment);
  finally
    mComment.Free;
  end;
end;

procedure TAtlasYouTrackVisibilityTests.EveryoneSeesIt;
begin
  Assert.IsFalse(VisibilityOf('{"text":"a"}').Limited, 'ohne Angabe');
  Assert.IsFalse(VisibilityOf('{"visibility":null}').Limited, 'null');
  Assert.IsFalse(VisibilityOf('{"visibility":{"$type":"UnlimitedVisibility"}}').Limited, 'ausdrücklich');
end;

procedure TAtlasYouTrackVisibilityTests.ReadsGroupsAndUsers;
begin
  Assert.AreEqual('Nur Entwicklung', VisibilityOf('{"visibility":{"$type":"LimitedVisibility",' +
    '"permittedGroups":[{"id":"3-2","name":"Nur Entwicklung"}],"permittedUsers":[]}}').Names);
  Assert.AreEqual('A. Beispiel', VisibilityOf('{"visibility":{"$type":"LimitedVisibility",' +
    '"permittedUsers":[{"login":"abe","fullName":"A. Beispiel"}]}}').Names);
  Assert.AreEqual('Support, abe', VisibilityOf('{"visibility":{"$type":"LimitedVisibility",' +
    '"permittedUsers":[{"login":"abe"}],"permittedGroups":[{"id":"3-5","name":"Support"}]}}').Names);
end;

procedure TAtlasYouTrackVisibilityTests.LimitedWithoutNames;
var
  mVisibility: TAtlasCommentVisibility;
begin
  mVisibility := VisibilityOf('{"visibility":{"$type":"LimitedVisibility","permittedGroups":[{"id":"3-2"}]}}');
  Assert.IsTrue(mVisibility.Limited);
  Assert.AreEqual('', mVisibility.Names);
  // Namenlose Einträge hinterlassen auch neben anderen keine Lücke.
  Assert.AreEqual('Support, abe', VisibilityOf('{"visibility":{"$type":"LimitedVisibility","permittedGroups":[' +
    '{"id":"3-2"},{"id":"3-5","name":"Support"}],"permittedUsers":[{"id":"1-1"},{"login":"abe"}]}}').Names);
end;

procedure TAtlasYouTrackVisibilityTests.DetailsCarryVisibility;
var
  mDetails: TAtlasTrackerDetails;
begin
  Assert.IsTrue(TAtlasYouTrackParse.ParseDetails('{"idReadable":"ATL-1","summary":"x","comments":[' +
    '{"text":"offen","created":1},{"text":"intern","created":2,"visibility":{"$type":"LimitedVisibility",' +
    '"permittedGroups":[{"id":"3-2","name":"Nur Entwicklung"}]}}]}', YouTrackTarget, True, mDetails));
  Assert.AreEqual(2, Integer(Length(mDetails.Comments)));
  Assert.IsFalse(mDetails.Comments[0].Visibility.Limited);
  Assert.AreEqual('Nur Entwicklung', mDetails.Comments[1].Visibility.Names);
  Assert.Contains(TAtlasYouTrackApi.DetailsUrl(YouTrackTarget, 'ATL-1', True), 'permittedGroups');
  mDetails := Default(TAtlasTrackerDetails);
end;

procedure TAtlasYouTrackVisibilityTests.SkipsUselessGroups;
var
  mGroups: TArray<TAtlasCommentGroup>;
begin
  Assert.IsTrue(TAtlasYouTrackVisibilityJson.ParseGroups('[{"id":"3-5","name":"support"},' +
    '{"id":"3-0","name":"Alle","allUsersGroup":true},{"id":"3-2","name":"Entwicklung"},{"id":"3-9"},7,' +
    '{"name":"ohne Kennung"}]', mGroups));
  Assert.AreEqual(2, Integer(Length(mGroups)));
  Assert.AreEqual('support', mGroups[0].Name);
  Assert.AreEqual('3-2', mGroups[1].Id);
end;

procedure TAtlasYouTrackVisibilityTests.RejectsBrokenGroups;
var
  mGroups: TArray<TAtlasCommentGroup>;
begin
  Assert.IsFalse(TAtlasYouTrackVisibilityJson.ParseGroups('kaputt', mGroups));
  Assert.IsFalse(TAtlasYouTrackVisibilityJson.ParseGroups('7', mGroups));
  Assert.IsTrue(TAtlasYouTrackVisibilityJson.ParseGroups('{"team":null}', mGroups), 'Projekt ohne Team');
  Assert.AreEqual(0, Integer(Length(mGroups)));
end;

procedure TAtlasYouTrackVisibilityTests.SameGroupByIdOrName;
begin
  Assert.IsTrue(TAtlasCommentGroup.Create('3-2', 'Alt').SameAs(TAtlasCommentGroup.Create('3-2', 'Neu')));
  Assert.IsFalse(TAtlasCommentGroup.Create('3-2', 'Gleich').SameAs(TAtlasCommentGroup.Create('3-5', 'Gleich')));
  Assert.IsTrue(TAtlasCommentGroup.Create('3-2', 'Support').SameAs(TAtlasCommentGroup.Create('', 'support ')));
end;

{ TAtlasYouTrackAudienceTests }

procedure TAtlasYouTrackAudienceTests.Setup;
begin
  FServer := TFakeVisibilityTransport.Create;
  FTransport := FServer;
end;

procedure TAtlasYouTrackAudienceTests.TearDown;
begin
  FTransport := nil;
  FServer := nil;
end;

procedure TAtlasYouTrackAudienceTests.AnswerGroups;
begin
  FServer.Answer('GET', cServer + '/api/groups?', 200, cGroups);
end;

function TAtlasYouTrackAudienceTests.Call: TAtlasTrackerCall;
begin
  Result := TAtlasTrackerCall.Create(YouTrackTarget, FTransport, 5000);
end;

function TAtlasYouTrackAudienceTests.Change(const AAudience: TAtlasCommentAudience): TAtlasTrackerWrite;
begin
  Result := TAtlasTrackerWrite.CommentOnly('intern');
  Result.StateField := 'State';
  Result.State := 'Fertig';
  Result.Audience := AAudience;
end;

function TAtlasYouTrackAudienceTests.Calls: string;
begin
  Result := string.Join(' | ', FServer.Calls).Replace(cServer, '');
end;

procedure TAtlasYouTrackAudienceTests.CheckGroup(const ABody, AText, AGroup: string);
begin
  Assert.AreEqual('{"text":"' + AText + '","visibility":{"$type":"LimitedVisibility","permittedGroups":[{"id":"' +
    AGroup + '"}]}}', ABody);
end;

procedure TAtlasYouTrackAudienceTests.ReadsGroups;
var
  mGroups: TArray<TAtlasCommentGroup>;
  mError: TAtlasCiFetchError;
begin
  AnswerGroups;
  Assert.IsTrue(TAtlasYouTrackComments.Groups(Call, mGroups, mError));
  Assert.AreEqual(2, Integer(Length(mGroups)));
  Assert.AreEqual('Nur Entwicklung', mGroups[1].Name);
end;

procedure TAtlasYouTrackAudienceTests.FallsBackToTeam;
var
  mGroups: TArray<TAtlasCommentGroup>;
  mError: TAtlasCiFetchError;
begin
  FServer.Answer('GET', cServer + '/api/groups?', 403, '');
  FServer.Answer('GET', cServer + '/api/admin/projects/ATL?fields=team', 200,
    '{"team":{"id":"9-1","name":"Atlas Team"}}');
  Assert.IsTrue(TAtlasYouTrackComments.Groups(Call, mGroups, mError));
  Assert.AreEqual(1, Integer(Length(mGroups)));
  Assert.AreEqual('9-1', mGroups[0].Id);
end;

procedure TAtlasYouTrackAudienceTests.HiddenGroupsAreNoError;
var
  mGroups: TArray<TAtlasCommentGroup>;
  mError: TAtlasCiFetchError;
begin
  FServer.Answer('GET', cServer + '/api/groups?', 403, '');
  Assert.IsTrue(TAtlasYouTrackComments.Groups(Call, mGroups, mError));
  Assert.AreEqual(0, Integer(Length(mGroups)));
end;

procedure TAtlasYouTrackAudienceTests.RejectedTokenIsAnError;
var
  mGroups: TArray<TAtlasCommentGroup>;
  mError: TAtlasCiFetchError;
begin
  FServer.Answer('GET', cServer + '/api/groups?', 401, '');
  FServer.Answer('GET', cServer + '/api/admin/projects/ATL?fields=team', 401, '');
  Assert.IsFalse(TAtlasYouTrackComments.Groups(Call, mGroups, mError), '401 ist keine leere Liste');
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(mError));
  Assert.AreEqual(1, Integer(Length(FServer.Calls)), 'keine zweite Anfrage mit demselben Zugang');
end;

procedure TAtlasYouTrackAudienceTests.RejectedTokenIsNamedOnWrite;
var
  mResult: TAtlasTrackerWriteResult;
begin
  FServer.Answer('GET', cServer + '/api/groups?', 401, '');
  FServer.Answer('GET', cServer + '/api/admin/projects/ATL?fields=team', 401, '');
  FServer.Answer('POST', cServer, 200, '{}');
  mResult := TAtlasYouTrackComments.Apply(Call, 'ATL-1',
    Change(TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('', 'Support'))));
  Assert.AreEqual('', mResult.MissingGroup);
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(mResult.Error));
  Assert.Contains(TAtlasWorkflowMessages.WriteError('ATL-1', mResult), '(401)');
  Assert.AreEqual(0, Integer(Length(FServer.Bodies)));
end;

procedure TAtlasYouTrackAudienceTests.ServerErrorStaysError;
var
  mGroups: TArray<TAtlasCommentGroup>;
  mError: TAtlasCiFetchError;
begin
  FServer.Answer('GET', cServer + '/api/groups?', 500, '');
  Assert.IsFalse(TAtlasYouTrackComments.Groups(Call, mGroups, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Server), Ord(mError));
  Assert.IsFalse(TAtlasYouTrackComments.Groups(TAtlasTrackerCall.Create(YouTrackTarget, nil, 5000), mGroups, mError));
end;

procedure TAtlasYouTrackAudienceTests.AsksOnlyWhatIsKnown;
var
  mCall: TAtlasTrackerCall;
  mGroups: TArray<TAtlasCommentGroup>;
  mError: TAtlasCiFetchError;
begin
  mCall := Call;
  mCall.Target.Project := '';
  Assert.IsTrue(TAtlasYouTrackComments.Groups(mCall, mGroups, mError));
  Assert.AreEqual(1, Integer(Length(FServer.Calls)), 'kein Team ohne Projekt');
  mCall.Target.Url := '';
  Assert.IsFalse(TAtlasYouTrackComments.Groups(mCall, mGroups, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mError));
  Assert.AreEqual(1, Integer(Length(FServer.Calls)), 'keine Anfrage ohne Adresse');
end;

procedure TAtlasYouTrackAudienceTests.LimitedCommentGoesAlone;
begin
  FServer.Answer('POST', cServer, 200, '{}');
  Assert.IsTrue(TAtlasYouTrackComments.Apply(Call, 'ATL-1',
    Change(TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('3-2', 'Nur Entwicklung')))).Succeeded);
  Assert.AreEqual('POST /api/issues/ATL-1/comments?fields=id | POST /api/commands', Calls);
  CheckGroup(FServer.Bodies[0], 'intern', '3-2');
  Assert.DoesNotContain(FServer.Bodies[1], 'intern');
end;

procedure TAtlasYouTrackAudienceTests.FindsGroupByName;
begin
  AnswerGroups;
  FServer.Answer('POST', cServer, 200, '{}');
  Assert.IsTrue(TAtlasYouTrackComments.Apply(Call, 'ATL-1',
    Change(TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('', 'support')))).Succeeded);
  CheckGroup(FServer.Bodies[0], 'intern', '3-5');
end;

procedure TAtlasYouTrackAudienceTests.MissingGroupWritesNothing;
var
  mResult: TAtlasTrackerWriteResult;
begin
  AnswerGroups;
  FServer.Answer('POST', cServer, 200, '{}');
  mResult := TAtlasYouTrackComments.Apply(Call, 'ATL-1',
    Change(TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('', 'Vertrieb'))));
  Assert.IsFalse(mResult.Succeeded);
  Assert.AreEqual(0, Integer(Length(FServer.Bodies)));
  Assert.Contains(TAtlasWorkflowMessages.WriteError('ATL-1', mResult), 'Vertrieb');
end;

procedure TAtlasYouTrackAudienceTests.UnreadGroupsWriteNothing;
var
  mResult: TAtlasTrackerWriteResult;
begin
  FServer.Answer('GET', cServer + '/api/groups?', 500, '');
  FServer.Answer('POST', cServer, 200, '{}');
  mResult := TAtlasYouTrackComments.Apply(Call, 'ATL-1',
    Change(TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('', 'Support'))));
  Assert.IsFalse(mResult.Succeeded);
  Assert.AreEqual(Ord(TAtlasCiFetchError.Server), Ord(mResult.Error));
  Assert.AreEqual(0, Integer(Length(FServer.Bodies)));
end;

procedure TAtlasYouTrackAudienceTests.TeamOfIssueProjectCounts(const AProject: string);
var
  mCall: TAtlasTrackerCall;
begin
  FServer.Answer('GET', cServer + '/api/groups?', 403, '');
  FServer.Answer('GET', cServer + '/api/admin/projects/ATL?fields=team', 200,
    '{"team":{"id":"9-1","name":"ATL Team"}}');
  FServer.Answer('GET', cServer + '/api/admin/projects/OPS?fields=team', 200,
    '{"team":{"id":"9-2","name":"OPS Team"}}');
  FServer.Answer('POST', cServer, 200, '{}');
  mCall := Call;
  mCall.Target.Project := AProject;
  Assert.AreEqual('', TAtlasYouTrackComments.Apply(mCall, 'OPS-5',
    Change(TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('', 'OPS Team')))).MissingGroup);
  CheckGroup(FServer.Bodies[0], 'intern', '9-2');
end;

procedure TAtlasYouTrackAudienceTests.KeyWithoutProjectKeepsTarget;
begin
  Assert.AreEqual('OPS', TAtlasYouTrackApi.TargetOfKey(YouTrackTarget, 'OPS-5').Project);
  Assert.AreEqual('ATL', TAtlasYouTrackApi.TargetOfKey(YouTrackTarget, '7').Project);
end;

procedure TAtlasYouTrackAudienceTests.FailedCommentStopsChange;
begin
  FServer.Answer('POST', cServer + '/api/issues', 403, '{"error_description":"Nein"}');
  FServer.Answer('POST', cServer + '/api/commands', 200, '{}');
  Assert.AreEqual('Nein', TAtlasYouTrackComments.Apply(Call, 'ATL-1',
    Change(TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('3-2', '')))).Message);
  Assert.AreEqual('POST /api/issues/ATL-1/comments?fields=id', Calls);
end;

procedure TAtlasYouTrackAudienceTests.RejectedChangeNamesWrittenComment;
var
  mLimited: TAtlasCommentAudience;
  mResult: TAtlasTrackerWriteResult;
begin
  FServer.Answer('POST', cServer + '/api/issues/ATL-1', 200, '{}');
  FServer.Answer('POST', cServer + '/api/issues/ATL-2', 400, '{}');
  FServer.Answer('POST', cServer + '/api/commands', 400, '{"error_description":"Wert unbekannt"}');
  mLimited := TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('3-2', ''));
  mResult := TAtlasYouTrackComments.Apply(Call, 'ATL-1', Change(mLimited));
  Assert.AreEqual('Wert unbekannt', mResult.Message);
  Assert.IsTrue(mResult.CommentWritten, 'der Kommentar steht');
  Assert.IsFalse(TAtlasYouTrackComments.Apply(Call, 'ATL-2', Change(mLimited)).CommentWritten,
    'schon der Kommentar scheiterte');
  Assert.IsFalse(TAtlasYouTrackComments.Apply(Call, 'ATL-1', Change(TAtlasCommentAudience.Everyone)).CommentWritten,
    'für alle steckt er im abgelehnten Befehl');
  Setup;
  FServer.Answer('POST', cServer, 200, '{}');
  Assert.IsFalse(TAtlasYouTrackComments.Apply(Call, 'ATL-1', Change(mLimited)).CommentWritten,
    'alles geschrieben, nichts zu wiederholen');
end;

procedure TAtlasYouTrackAudienceTests.EndRepeatsOnlyRejectedChange;
var
  mPlan: TAtlasTrackerEndPlan;
  mCall: TAtlasTrackerEndCall;
  mProgress: TAtlasTrackerEndProgress;
begin
  AnswerGroups;
  FServer.Answer('POST', cServer + '/api/issues', 200, '{}');
  FServer.Answer('POST', cServer + '/api/commands', 400, '{"error_description":"Unbekannter Benutzer"}');
  mPlan := TAtlasTrackerEndPlan.Create(TAtlasTrackerWrite.CommentOnly('fertig'));
  mPlan.Change.AssigneeField := 'Assignee';
  mPlan.Change.Assign := TAtlasTrackerAssign.User;
  mPlan.Change.Assignee := 'ana';
  mCall := Default(TAtlasTrackerEndCall);
  mCall.Provider := TAtlasYouTrackTracker.Create(TFixedCommentDefaults.Create('Support') as IAtlasCommentDefaults);
  Assert.IsTrue(Supports(mCall.Provider, IAtlasTrackerWriter, mCall.Writer));
  mCall.Target := YouTrackTarget;
  mCall.Transport := FTransport;
  mCall.Key := 'ATL-1';
  mCall.TimeoutMs := 5000;
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(mCall, mPlan, mProgress);
  Assert.IsTrue(mProgress.Failed);
  Assert.AreEqual('Unbekannter Benutzer', mProgress.Outcome.Message);
  // Zuständigen verbessert, jetzt nimmt der Tracker den Befehl an.
  Setup;
  AnswerGroups;
  FServer.Answer('POST', cServer, 200, '{}');
  mCall.Transport := FTransport;
  mPlan.Change.Assignee := 'anna';
  TAtlasTrackerEndSteps.Run(mCall, mPlan, mProgress);
  Assert.AreEqual('POST /api/commands', Calls, 'kein zweiter Kommentar');
  Assert.Contains(FServer.Bodies[0], 'anna');
  Assert.IsTrue(mProgress.Finished(mPlan));
end;

procedure TAtlasYouTrackAudienceTests.PublicCommentStaysInCommand;
begin
  FServer.Answer('POST', cServer, 200, '{}');
  Assert.IsTrue(TAtlasYouTrackComments.Apply(Call, 'ATL-1', Change(TAtlasCommentAudience.Everyone)).Succeeded);
  Assert.AreEqual('POST /api/commands', Calls);
  Assert.Contains(FServer.Bodies[0], '"comment":"intern"');
end;

procedure TAtlasYouTrackAudienceTests.PlainWriteRefusesLimited;
begin
  FServer.Answer('POST', cServer, 200, '{}');
  Assert.IsFalse(TAtlasYouTrackApi.ApplyChange(YouTrackTarget, FTransport, 'ATL-1',
    Change(TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('3-2', ''))), 5000).Succeeded);
  Assert.AreEqual('', Calls);
end;

procedure TAtlasYouTrackAudienceTests.ProviderUsesDefault;
var
  mWriter: IAtlasTrackerWriter;
begin
  AnswerGroups;
  FServer.Answer('POST', cServer, 200, '{}');
  mWriter := TAtlasYouTrackTracker.Create(TFixedCommentDefaults.Create('Nur Entwicklung') as IAtlasCommentDefaults);
  Assert.IsTrue(mWriter.Apply(YouTrackTarget, FTransport, 'ATL-1', TAtlasTrackerWrite.CommentOnly('a'),
    5000).Succeeded);
  CheckGroup(FServer.Bodies[0], 'a', '3-2');
  Assert.IsTrue(mWriter.Apply(YouTrackTarget, FTransport, 'ATL-1', Change(TAtlasCommentAudience.Everyone),
    5000).Succeeded);
  Assert.Contains(FServer.Bodies[1], '"comment":"intern"');
  Assert.IsTrue(mWriter.Apply(YouTrackTarget, FTransport, 'WEB-1', TAtlasTrackerWrite.CommentOnly('c'),
    5000).Succeeded, 'anderes Projekt ohne Vorgabe');
  Assert.DoesNotContain(FServer.Bodies[2], 'visibility');
end;

procedure TAtlasYouTrackAudienceTests.FieldCommentUsesDefault;
var
  mFields: IAtlasTrackerIssueFields;
  mChange: TAtlasIssueFieldChange;
  mResult: TAtlasTrackerWriteResult;
  mKey: string;
begin
  AnswerGroups;
  FServer.Answer('POST', cServer, 200, '{}');
  mChange := Default(TAtlasIssueFieldChange);
  mChange.Field.Id := '82-1';
  mChange.Field.Kind := TAtlasIssueFieldType.Choice;
  mChange.Field.TypeName := 'SingleEnumIssueCustomField';
  mChange.Values := [TAtlasIssueFieldValue.Create('67-1', 'Hoch')];
  mChange.Comment := 'intern';
  mFields := TAtlasYouTrackTracker.Create(TFixedCommentDefaults.Create('Support') as IAtlasCommentDefaults);
  Assert.IsTrue(mFields.WriteField(Call, 'ATL-1', mChange, mKey).Succeeded);
  Assert.AreEqual(2, Integer(Length(FServer.Bodies)), 'Kommentar und Wert');
  CheckGroup(FServer.Bodies[0], 'intern', '3-5');
  mChange.Audience := TAtlasCommentAudience.Everyone;
  Assert.IsTrue(mFields.WriteField(Call, 'ATL-1', mChange, mKey).Succeeded);
  Assert.AreEqual('{"text":"intern"}', FServer.Bodies[2]);
  mChange.Audience := TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('', 'Vertrieb'));
  mResult := mFields.WriteField(Call, 'ATL-1', mChange, mKey);
  Assert.AreEqual('Vertrieb', mResult.MissingGroup);
  Assert.AreEqual(4, Integer(Length(FServer.Bodies)), 'nichts geschrieben');
end;

procedure TAtlasYouTrackAudienceTests.AttachCommentUsesDefault;
var
  mAttach: IAtlasTrackerAttach;
  mSend: IAtlasCiPost;
  mNote: TAtlasAttachNote;
begin
  AnswerGroups;
  FServer.Answer('POST', cServer, 200, '{}');
  mSend := FServer;
  mAttach := TAtlasYouTrackTracker.Create(TFixedCommentDefaults.Create('Support') as IAtlasCommentDefaults);
  mNote := Default(TAtlasAttachNote);
  mNote.Key := 'ATL-1';
  mNote.Markdown := '![](a.png)';
  Assert.IsTrue(mAttach.Comment(YouTrackTarget, mSend, mNote, 5000).Succeeded);
  CheckGroup(FServer.Bodies[0], '![](a.png)', '3-5');
  mNote.Audience := TAtlasCommentAudience.Everyone;
  Assert.IsTrue(mAttach.Comment(YouTrackTarget, mSend, mNote, 5000).Succeeded);
  Assert.AreEqual('{"text":"![](a.png)"}', FServer.Bodies[1]);
end;

procedure TAtlasYouTrackAudienceTests.BoardSendsLimitedCommentOnce;
var
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mMove: TAtlasBoardMove;
  mCard: TAtlasBoardCard;
  mResult: TAtlasTrackerWriteResult;
begin
  AnswerGroups;
  FServer.Answer('POST', cServer + '/api/issues', 200, '{}');
  FServer.Answer('POST', cServer + '/api/commands', 400, '{"error_description":"Wert unbekannt"}');
  mSnapshot := TAtlasBoardSnapshot.Empty;
  mSnapshot.Field := 'State';
  mSnapshot.Columns := [TAtlasBoardColumn.Create('Fertig', ['Fertig', 'Done'], '', True)];
  mCard := Default(TAtlasBoardCard);
  mCard.Key := 'ATL-1';
  mMove := TAtlasBoardMove.Create(YouTrackTarget, FTransport, mCard, 0, 'intern', 5000);
  mBoards := TAtlasYouTrackTracker.Create(TFixedCommentDefaults.Create('Support') as IAtlasCommentDefaults);
  mResult := mBoards.MoveCard(mMove, mSnapshot);
  Assert.IsFalse(mResult.Succeeded);
  Assert.AreEqual(3, Integer(Length(FServer.Bodies)), 'ein Kommentar, zwei Werte');
  CheckGroup(FServer.Bodies[0], 'intern', '3-5');
  Assert.DoesNotContain(FServer.Bodies[2], 'intern');
  Assert.IsTrue(mResult.CommentWritten, 'die Meldung nennt ihn');
  mMove.Audience := TAtlasCommentAudience.Everyone;
  Assert.IsFalse(mBoards.MoveCard(mMove, mSnapshot).CommentWritten, 'für alle steckt er im abgelehnten Befehl');
  Setup;
  FServer.Answer('POST', cServer, 200, '{}');
  mMove.Transport := FTransport;
  mMove.Audience := TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('3-2', ''));
  Assert.IsFalse(mBoards.MoveCard(mMove, mSnapshot).CommentWritten, 'alles geschrieben');
  mSnapshot := TAtlasBoardSnapshot.Empty;
end;

procedure TAtlasYouTrackAudienceTests.BoardTransitionKeepsGroup;
var
  mBoards: IAtlasTrackerBoards;
  mSnapshot: TAtlasBoardSnapshot;
  mMove: TAtlasBoardMove;
  mCard: TAtlasBoardCard;
begin
  FServer.Answer('POST', cServer, 200, '{}');
  mSnapshot := TAtlasBoardSnapshot.Empty;
  mSnapshot.Field := 'State';
  mSnapshot.Columns := [TAtlasBoardColumn.Create('Fertig', ['Fertig'], '', True)];
  mCard := Default(TAtlasBoardCard);
  mCard.Key := 'ATL-1';
  mCard.Workflow.StateMachine := True;
  mCard.Workflow.FieldId := '92-1';
  mCard.Workflow.Transitions := [TAtlasTrackerTransition.Create('fertig', 'Fertig')];
  mMove := TAtlasBoardMove.Create(YouTrackTarget, FTransport, mCard, 0, 'intern', 5000);
  mMove.Audience := TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('3-2', 'Nur Entwicklung'));
  mBoards := TAtlasYouTrackTracker.Create;
  Assert.IsTrue(mBoards.MoveCard(mMove, mSnapshot).Succeeded);
  Assert.AreEqual(2, Integer(Length(FServer.Bodies)), 'Kommentar und Übergang');
  CheckGroup(FServer.Bodies[0], 'intern', '3-2');
  Assert.DoesNotContain(FServer.Bodies[1], 'intern');
  mSnapshot := TAtlasBoardSnapshot.Empty;
end;

procedure TAtlasYouTrackAudienceTests.AttachUsesChosenGroup;
var
  mProvider: IAtlasTrackerProvider;
  mRequest: TAtlasAttachRequest;
  mOutcome: TAtlasAttachOutcome;
begin
  AnswerGroups;
  FServer.Answer('POST', cServer, 200, '[]');
  mProvider := TAtlasYouTrackTracker.Create(TFixedCommentDefaults.Create('Support') as IAtlasCommentDefaults);
  mRequest := Default(TAtlasAttachRequest);
  mRequest.Target := YouTrackTarget;
  mRequest.Key := 'ATL-1';
  mRequest.Files := [TAtlasAttachFile.CreateText(TAtlasAttachKind.LogFile, 'app.log', 'Zeile')];
  mRequest.WithComment := True;
  mRequest.Audience := TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('', 'Nur Entwicklung'));
  mOutcome := TAtlasAttachSender.Send(mProvider, FTransport, mRequest, 5000);
  Assert.IsTrue(mOutcome.Commented);
  Assert.AreEqual('', mOutcome.MissingGroup);
  Assert.Contains(FServer.Bodies[High(FServer.Bodies)], '"permittedGroups":[{"id":"3-2"}]');
  mRequest.Audience := TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('', 'Vertrieb'));
  mOutcome := TAtlasAttachSender.Send(mProvider, FTransport, mRequest, 5000);
  Assert.IsFalse(mOutcome.Commented);
  Assert.AreEqual('Vertrieb', mOutcome.MissingGroup);
  mRequest.Files := nil;
end;

function TAtlasYouTrackAudienceTests.Attached(const ADefault: string; AWithComment: Boolean;
  const AAudience: TAtlasCommentAudience): TAtlasAttachOutcome;
var
  mProvider: IAtlasTrackerProvider;
  mRequest: TAtlasAttachRequest;
begin
  mProvider := TAtlasYouTrackTracker.Create(TFixedCommentDefaults.Create(ADefault) as IAtlasCommentDefaults);
  mRequest := Default(TAtlasAttachRequest);
  mRequest.Target := YouTrackTarget;
  mRequest.Key := 'ATL-1';
  mRequest.Files := [TAtlasAttachFile.CreateText(TAtlasAttachKind.LogFile, 'app.log', 'Zeile')];
  mRequest.WithComment := AWithComment;
  mRequest.Audience := AAudience;
  Result := TAtlasAttachSender.Send(mProvider, FTransport, mRequest, 5000);
  mRequest.Files := nil;
end;

procedure TAtlasYouTrackAudienceTests.AttachWithoutGroupUploadsNothing(const ADefault, AChosen: string);
var
  mAudience: TAtlasCommentAudience;
  mOutcome: TAtlasAttachOutcome;
begin
  AnswerGroups;
  FServer.Answer('POST', cServer, 200, '[]');
  mAudience := TAtlasCommentAudience.ProjectDefault;
  if AChosen <> '' then
  begin
    mAudience := TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('', AChosen));
  end;
  mOutcome := Attached(ADefault, True, mAudience);
  Assert.AreEqual(0, Integer(Length(FServer.Bodies)), 'nichts hochgeladen, nichts geschrieben');
  Assert.AreEqual(0, mOutcome.Uploaded);
  Assert.IsFalse(mOutcome.Succeeded);
  Assert.AreEqual('Vertrieb', mOutcome.MissingGroup);
end;

procedure TAtlasYouTrackAudienceTests.AttachWithUnreadGroupsUploadsNothing;
var
  mOutcome: TAtlasAttachOutcome;
begin
  FServer.Answer('GET', cServer + '/api/groups?', 500, '');
  FServer.Answer('POST', cServer, 200, '[]');
  mOutcome := Attached('Support', True, TAtlasCommentAudience.ProjectDefault);
  Assert.AreEqual(0, Integer(Length(FServer.Bodies)));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Server), Ord(mOutcome.Error));
  Assert.AreEqual('', mOutcome.MissingGroup);
end;

procedure TAtlasYouTrackAudienceTests.AttachFindsGroupBeforeUpload;
var
  mOutcome: TAtlasAttachOutcome;
begin
  AnswerGroups;
  FServer.Answer('POST', cServer, 200, '[]');
  mOutcome := Attached('Support', True, TAtlasCommentAudience.ProjectDefault);
  Assert.IsTrue(mOutcome.Commented);
  Assert.AreEqual(1, mOutcome.Uploaded);
  Assert.AreEqual(3, Integer(Length(FServer.Calls)), 'Gruppen, Dateien, Kommentar');
  Assert.StartsWith('GET ' + cServer + '/api/groups?', FServer.Calls[0]);
  Assert.Contains(FServer.Bodies[1], '"permittedGroups":[{"id":"3-5"}]');
end;

procedure TAtlasYouTrackAudienceTests.AttachWithoutCommentNeedsNoGroup;
var
  mOutcome: TAtlasAttachOutcome;
begin
  FServer.Answer('POST', cServer, 200, '[]');
  mOutcome := Attached('Vertrieb', False, TAtlasCommentAudience.ProjectDefault);
  Assert.IsTrue(mOutcome.Succeeded);
  Assert.AreEqual(1, mOutcome.Uploaded);
  Assert.AreEqual(1, Integer(Length(FServer.Calls)), 'nur die Dateien');
end;

procedure TAtlasYouTrackAudienceTests.AttachWithoutFilesSendsOnlyText;
var
  mProvider: IAtlasTrackerProvider;
  mRequest: TAtlasAttachRequest;
begin
  AnswerGroups;
  FServer.Answer('POST', cServer, 200, '{}');
  mProvider := TAtlasYouTrackTracker.Create(TFixedCommentDefaults.Create('Support') as IAtlasCommentDefaults);
  mRequest := Default(TAtlasAttachRequest);
  mRequest.Target := YouTrackTarget;
  mRequest.Key := 'ATL-1';
  mRequest.WithComment := True;
  Assert.IsFalse(TAtlasAttachSender.Send(mProvider, FTransport, mRequest, 5000).Commented);
  Assert.AreEqual('', Calls);
  mRequest.Comment := 'nur Text';
  Assert.IsTrue(TAtlasAttachSender.Send(mProvider, FTransport, mRequest, 5000).Commented);
  CheckGroup(FServer.Bodies[0], 'nur Text', '3-5');
end;

procedure TAtlasYouTrackAudienceTests.NothingToLimitWithoutComment;
var
  mChange: TAtlasTrackerWrite;
begin
  FServer.Answer('POST', cServer, 200, '{}');
  mChange := Change(TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('3-2', 'Nur Entwicklung')));
  mChange.Comment := ' ';
  Assert.IsTrue(TAtlasYouTrackComments.Apply(Call, 'ATL-1', mChange).Succeeded);
  Assert.AreEqual('POST /api/commands', Calls);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackVisibilityTests);
  TDUnitX.RegisterTestFixture(TAtlasYouTrackAudienceTests);

end.
