/// <summary>Tests des Dienstes für die Sichtbarkeit neuer Kommentare (#2436) mit festen Antworten statt IDE und Netz.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Internals.IdeCommentGroups.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.IdeCommentGroups,
  Atlas.IDE.Tracker.Issues.Internals.IdeRights;

type
  /// <summary>Vorgabe, Lesen im Hintergrund, Zwischenspeicher und Anhalten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeCommentGroupsTests = class
  strict private
    /// <summary>Antworten des Trackers.</summary>
    FServer: TFakeTransport;
    /// <summary>Hält FServer; nil = kein Token.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Geprüfter Dienst.</summary>
    FService: TAtlasIdeCommentGroups;
    /// <summary>Hält FService.</summary>
    FHold: IInterface;
    /// <summary>Hintergrundarbeit.</summary>
    FJobs: TFakeJobs;
    /// <summary>Uhr der Tests in Millisekunden.</summary>
    FNow: UInt64;
    /// <summary>Hooks mit festen Antworten.</summary>
    function Hooks: TAtlasTrackerRightsHooks;
    /// <summary>Auswahl für ATL-7, gezeigt.</summary>
    function Shown: IAtlasAudienceChoice;
  public
    /// <summary>Dienst zu einem Server mit zwei Gruppen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Hält den Dienst an und räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Vorgabe des Projekts ist gewählt, die Gruppen kommen vom Server.</summary>
    [Test]
    procedure OffersGroupsAndDefault;
    /// <summary>Das zweite Feld fragt nicht erneut, nach cFreshMs schon.</summary>
    [Test]
    procedure KeepsGroupsForAWhile;
    /// <summary>Ohne Recht auf die Gruppen hat jedes Projekt sein eigenes Team, auch im Speicher: Es zählt das
    /// Projekt aus der Kennung, nicht das des Ziels.</summary>
    [Test]
    procedure KeepsTeamsApartByIssueProject;
    /// <summary>Ein Fehler wird nicht gemerkt.</summary>
    [Test]
    procedure ErrorIsAskedAgain;
    /// <summary>Dieselbe Auswahl (im Fenster „Atlas-Issue“ je Projekt gemerkt) fragt nach einem Fehler beim nächsten
    /// Binden erneut.</summary>
    [Test]
    procedure SameChoiceAsksAgain;
    /// <summary>Gruppen einer Abfrage mit dem alten Zugang erreichen keine Auswahl mehr.</summary>
    [Test]
    procedure OldAnswerReachesNobody;
    /// <summary>GitHub, unbekannte Anbieter und ein Feld ohne Issue haben keine Auswahl.</summary>
    [Test]
    procedure NoChoiceWithoutVisibility;
    /// <summary>Ohne Token und ohne Hintergrundarbeit bleibt es bei „Für alle“ und der Vorgabe.</summary>
    [Test]
    procedure WithoutTokenOnlyDefault;
    /// <summary>Mit einem anderen Zugang wird neu gelesen, auch wenn eine ältere Abfrage erst danach
    /// antwortet.</summary>
    [Test]
    procedure OtherAccessReadsAgain;
    /// <summary>Nach Stop meldet eine laufende Abfrage nichts mehr, und es gibt keine neue Auswahl.</summary>
    [Test]
    procedure NothingAfterStop;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommentGroups;

const
  /// <summary>Adresse des Servers aus YouTrackTarget.</summary>
  cServer = 'https://beispiel.youtrack.cloud';
  /// <summary>Zwei Gruppen.</summary>
  cGroups = '[{"id":"3-2","name":"Team B"},{"id":"3-1","name":"Nur Entwicklung"}]';

type
  /// <summary>Feste Vorgabe für ATL.</summary>
  TFixedDefaults = class(TInterfacedObject, IAtlasCommentDefaults)
  public
    /// <inheritdoc/>
    procedure Refresh;
    /// <inheritdoc/>
    function GroupFor(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
  end;

{ TFixedDefaults }

procedure TFixedDefaults.Refresh;
begin
  // Die Vorgabe steht fest.
end;

function TFixedDefaults.GroupFor(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
begin
  Result := '';
  if AKey.StartsWith('ATL-') then
  begin
    Result := 'Nur Entwicklung';
  end;
end;

{ TAtlasIdeCommentGroupsTests }

procedure TAtlasIdeCommentGroupsTests.Setup;
begin
  FServer := TFakeTransport.Create;
  FTransport := FServer;
  FServer.Answer(cServer + '/api/groups', 200, cGroups);
  FJobs := TFakeJobs.Create;
  FNow := 1000;
  FService := TAtlasIdeCommentGroups.Create(Hooks);
  FHold := FService;
end;

procedure TAtlasIdeCommentGroupsTests.TearDown;
begin
  FService.Stop;
  FService := nil;
  FHold := nil;
  FreeAndNil(FJobs);
  FTransport := nil;
  FServer := nil;
end;

function TAtlasIdeCommentGroupsTests.Hooks: TAtlasTrackerRightsHooks;
begin
  Result := Default(TAtlasTrackerRightsHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := nil;
      if AName = TAtlasTrackerTarget.cYouTrack then
      begin
        Result := TAtlasYouTrackTracker.Create(TFixedDefaults.Create as IAtlasCommentDefaults);
      end
      else if AName = TAtlasTrackerTarget.cGitHub then
      begin
        Result := TAtlasGitHubTracker.Create;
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
  Result.Ticks :=
    function: UInt64
    begin
      Result := FNow;
    end;
end;

function TAtlasIdeCommentGroupsTests.Shown: IAtlasAudienceChoice;
begin
  Result := FService.Choice(YouTrackTarget, 'ATL-7');
  Result.Watch(nil);
end;

procedure TAtlasIdeCommentGroupsTests.OffersGroupsAndDefault;
var
  mChoice: IAtlasAudienceChoice;
begin
  FJobs.Delayed := True;
  mChoice := Shown;
  Assert.AreEqual(2, Integer(Length(mChoice.Rows)), 'für alle und die Vorgabe');
  Assert.AreEqual('', mChoice.Audience.Group.Id);
  FJobs.Deliver(0);
  Assert.AreEqual(3, Integer(Length(mChoice.Rows)));
  Assert.AreEqual('3-1', mChoice.Audience.Group.Id);
  Assert.AreEqual('Nur Entwicklung', mChoice.Audience.Group.Name);
end;

procedure TAtlasIdeCommentGroupsTests.KeepsGroupsForAWhile;
begin
  Shown;
  Assert.AreEqual(1, Integer(Length(FServer.Calls)));
  FNow := FNow + TAtlasIdeCommentGroups.cFreshMs - 1;
  Assert.AreEqual(3, Integer(Length(Shown.Rows)));
  Assert.AreEqual(1, Integer(Length(FServer.Calls)));
  FNow := FNow + 1;
  Assert.AreEqual(3, Integer(Length(Shown.Rows)));
  Assert.AreEqual(2, Integer(Length(FServer.Calls)));
end;

procedure TAtlasIdeCommentGroupsTests.KeepsTeamsApartByIssueProject;
var
  mOther: IAtlasAudienceChoice;
begin
  FServer := TFakeTransport.Create;
  FTransport := FServer;
  FServer.Answer(cServer + '/api/groups', 403, '');
  FServer.Answer(cServer + '/api/admin/projects/ATL?', 200, '{"team":{"id":"9-1","name":"Nur Entwicklung"}}');
  FServer.Answer(cServer + '/api/admin/projects/OPS?', 200, '{"team":{"id":"9-2","name":"OPS Team"}}');
  Assert.AreEqual('9-1', Shown.Audience.Group.Id);
  mOther := FService.Choice(YouTrackTarget, 'OPS-5');
  mOther.Watch(nil);
  Assert.AreEqual(2, Integer(Length(mOther.Rows)), 'für alle und das Team von OPS');
  mOther.Select(1);
  Assert.AreEqual('9-2', mOther.Audience.Group.Id);
  Assert.AreEqual(4, Integer(Length(FServer.Calls)), 'je Projekt Gruppen und Team');
  Assert.AreEqual('9-1', Shown.Audience.Group.Id);
  Assert.AreEqual(4, Integer(Length(FServer.Calls)), 'ATL steht noch im Speicher');
end;

procedure TAtlasIdeCommentGroupsTests.ErrorIsAskedAgain;
begin
  FServer := TFakeTransport.Create;
  FTransport := FServer;
  FServer.Answer(cServer + '/api/groups', 500, '');
  Assert.IsFalse(Shown.NoGroups);
  Assert.AreEqual(2, Integer(Length(Shown.Rows)));
  Assert.AreEqual(2, Integer(Length(FServer.Calls)));
end;

procedure TAtlasIdeCommentGroupsTests.SameChoiceAsksAgain;
var
  mChoice: IAtlasAudienceChoice;
begin
  // Ohne Token gelesen, danach eines hinterlegt.
  FTransport := nil;
  mChoice := Shown;
  Assert.AreEqual(2, Integer(Length(mChoice.Rows)));
  FServer := TFakeTransport.Create;
  FTransport := FServer;
  FServer.Answer(cServer + '/api/groups', 200, cGroups);
  mChoice.Watch(nil);
  Assert.AreEqual(3, Integer(Length(mChoice.Rows)));
end;

procedure TAtlasIdeCommentGroupsTests.OldAnswerReachesNobody;
var
  mChoice: IAtlasAudienceChoice;
begin
  FJobs.Delayed := True;
  mChoice := Shown;
  FService.AccessChanged;
  FJobs.Deliver(0);
  Assert.AreEqual(2, Integer(Length(mChoice.Rows)), 'für alle und die Vorgabe');
  Assert.IsFalse(mChoice.NoGroups);
  FJobs.Delayed := False;
  mChoice.Watch(nil);
  Assert.AreEqual(3, Integer(Length(mChoice.Rows)), 'mit dem neuen Zugang');
end;

procedure TAtlasIdeCommentGroupsTests.NoChoiceWithoutVisibility;
var
  mTarget: TAtlasTrackerTarget;
begin
  Assert.IsNull(FService.Choice(YouTrackTarget, ''));
  mTarget := YouTrackTarget;
  mTarget.Provider := TAtlasTrackerTarget.cGitHub;
  Assert.IsNull(FService.Choice(mTarget, '#7'));
  mTarget.Provider := 'jira';
  Assert.IsNull(FService.Choice(mTarget, 'ATL-7'));
end;

procedure TAtlasIdeCommentGroupsTests.WithoutTokenOnlyDefault;
begin
  FTransport := nil;
  FServer := nil;
  Assert.AreEqual(2, Integer(Length(Shown.Rows)));
  FJobs.Refuse := True;
  Assert.AreEqual(2, Integer(Length(Shown.Rows)));
  Assert.IsFalse(Shown.NoGroups);
end;

procedure TAtlasIdeCommentGroupsTests.OtherAccessReadsAgain;
begin
  Shown;
  FService.AccessChanged;
  FJobs.Delayed := True;
  Shown;
  Assert.AreEqual(2, Integer(Length(FServer.Calls)), 'nicht aus dem Speicher');
  FService.AccessChanged;
  FJobs.Deliver(0);
  Shown;
  Assert.AreEqual(3, Integer(Length(FServer.Calls)), 'die ältere Antwort zählt nicht');
end;

procedure TAtlasIdeCommentGroupsTests.NothingAfterStop;
var
  mChoice: IAtlasAudienceChoice;
begin
  FJobs.Delayed := True;
  mChoice := Shown;
  FService.Stop;
  FJobs.Deliver(0);
  Assert.AreEqual(2, Integer(Length(mChoice.Rows)));
  Assert.IsNull(FService.Choice(YouTrackTarget, 'ATL-7'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeCommentGroupsTests);

end.
