unit Atlas.IDE.Tracker.Issues.Internals.IssuesContext.Tests;

// Projekt, in dem ein Issue zu einem Tracker begonnen wird: das gewählte nur, wenn es denselben Tracker hat, sonst das
// Projekt, das ohne feste Wahl gälte, oder eines der gezeigten; zu einem fremden Tracker keines. Ohne IDE und ohne
// Netz.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract.Welcome,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext;

type
  /// <summary>Wahl des Projekts bei zwei Tracker-Projekten von GitHub: Kasse und Lager.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TIssuesContextTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FPrevious: TAtlasSettingsSource;
    /// <summary>Kontext mit dem Projekt Kasse auf der Willkommensseite.</summary>
    FContext: TAtlasIdeIssuesContext;
    /// <summary>Willkommensseite des Kontexts.</summary>
    FWelcome: IAtlasTrackerWelcome;
    /// <summary>Kontext starten; AChosen ist das gewählte Tracker-Projekt (issues.welcomeProject).</summary>
    procedure StartWith(const AChosen: string);
    /// <summary>Projekt, in dem ein Issue aus dem Repository ARepository begonnen wird.</summary>
    function StartProject(const ARepository: string): string;
  public
    /// <summary>Einstellungen merken.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Kontext freigeben, Einstellungen zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gewählt ist Lager, das Issue gehört zu Kasse.</summary>
    [Test]
    procedure OtherChoiceKeepsTheTrackersProject;
    /// <summary>Kein Projekt hat diesen Tracker, auch das gewählte nicht.</summary>
    [Test]
    procedure ForeignTrackerHasNoProject;
    /// <summary>Bei „Alle zusammen“ zählt der Tracker, nicht die zuletzt bediente Zeile.</summary>
    [Test]
    procedure FocusedRowDoesNotCount;
    /// <summary>Die Liste sucht nur unter den gezeigten Projekten.</summary>
    [Test]
    procedure ListOnlyKnowsShownProjects;
    /// <summary>„Nach Stimmen“ merkt die Sortierung davor, auch wenn nur der Filter wechselt (#4334).</summary>
    [Test]
    procedure VotesRememberTheOrderBefore;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.Projects,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TrackerWelcome,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  cKasse = 'C:\Kasse\Kasse.dproj';
  cLager = 'C:\Lager\Lager.dproj';
  cKasseRepository = 'firma/kasse';
  cLagerRepository = 'firma/lager';
  cConnection = 'GitHub';
  cServer = 'https://github.com';

/// <summary>Tracker des Repositorys ARepository.</summary>
function TrackerOf(const ARepository: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, cServer, ARepository, '');
end;

{ TIssuesContextTests }

procedure TIssuesContextTests.Setup;
begin
  FPrevious := TAtlasSettings.Source;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
end;

procedure TIssuesContextTests.TearDown;
begin
  FContext.Free;
  FContext := nil;
  FWelcome := nil;
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

procedure TIssuesContextTests.StartWith(const AChosen: string);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'IssuesProjectPicker', True);
  PutSetting(mSettings, 'IssuesAllTogether', True);
  PutSetting(mSettings, 'IssuesConnections', '[{"name": "GitHub", "provider": "github", "url": "https://github.com"}]');
  PutSetting(mSettings, 'IssuesProjects',
    '[{"match": "C:\\Kasse\\Kasse.dproj", "connection": "GitHub", "project": "firma/kasse"}, ' +
    '{"match": "C:\\Lager\\Lager.dproj", "connection": "GitHub", "project": "firma/lager"}]');
  PutSetting(mSettings, 'IssuesWelcomeProject', AChosen);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
  FWelcome := TAtlasTrackerWelcomeFake.Create(cKasse);
  FContext := TAtlasIdeIssuesContext.Create(FWelcome, nil, TTrackerTestEnvironment.Current);
  FContext.Started := True;
end;

function TIssuesContextTests.StartProject(const ARepository: string): string;
begin
  Result := FContext.Selection.StartProjectOf(TrackerOf(ARepository), '');
end;

procedure TIssuesContextTests.OtherChoiceKeepsTheTrackersProject;
begin
  StartWith(TAtlasTrackerProjects.ChoiceKey(cLagerRepository, cConnection));
  Assert.AreEqual(cLager, FContext.Selection.CurrentProject, 'gewählt');
  Assert.AreEqual(cKasse, StartProject(cKasseRepository));
  Assert.AreEqual(cLager, StartProject(cLagerRepository));
end;

procedure TIssuesContextTests.ForeignTrackerHasNoProject;
begin
  StartWith(TAtlasTrackerProjects.ChoiceKey(cLagerRepository, cConnection));
  Assert.AreEqual('', StartProject('firma/fremd'));
end;

procedure TIssuesContextTests.FocusedRowDoesNotCount;
begin
  StartWith(TAtlasTrackerProjects.cTogetherKey);
  FContext.Selection.Focus(cLager);
  Assert.AreEqual(cLager, FContext.Selection.CurrentProject, 'bediente Zeile');
  Assert.AreEqual(cKasse, StartProject(cKasseRepository));
end;

procedure TIssuesContextTests.VotesRememberTheOrderBefore;
var
  mSelection: TAtlasIdeIssuesSelection;
begin
  StartWith(TAtlasTrackerProjects.cTogetherKey);
  mSelection := FContext.Selection;
  Assert.IsTrue(mSelection.OrderBefore = TAtlasMergeOrder.Updated, 'Vorgabe');
  mSelection.SetTogether(TAtlasMergeOrder.State, mSelection.Filter);
  mSelection.SetTogether(TAtlasMergeOrder.Votes, mSelection.Filter);
  mSelection.SetTogether(TAtlasMergeOrder.Votes, mSelection.Filter);
  Assert.IsTrue(mSelection.OrderBefore = TAtlasMergeOrder.State);
end;

procedure TIssuesContextTests.ListOnlyKnowsShownProjects;
begin
  StartWith(TAtlasTrackerProjects.ChoiceKey(cLagerRepository, cConnection));
  Assert.AreEqual('', FContext.Selection.ProjectOf(TrackerOf(cKasseRepository)));
  Assert.AreEqual(cLager, FContext.Selection.ProjectOf(TrackerOf(cLagerRepository)));
end;

initialization
  TDUnitX.RegisterTestFixture(TIssuesContextTests);

end.
