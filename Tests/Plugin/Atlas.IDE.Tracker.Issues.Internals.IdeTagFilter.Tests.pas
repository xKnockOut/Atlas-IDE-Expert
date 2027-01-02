/// <summary>Tests zum Klick auf ein Tag (#3803) auf der Seite der IDE, ohne IDE und Netz.</summary>
/// <remarks>Über die Werkzeuge von „Meine Issues“: Sie grenzen ein und fragen danach die Liste.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeTagFilter.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Contract.Welcome,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext;

type
  /// <summary>Gemeinsame Liste, Wechsel des Projekts und Wahl ohne Wirkung.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeTagFilterTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FPrevious: TAtlasSettingsSource;
    /// <summary>Willkommensseite mit dem Projekt Kasse.</summary>
    FWelcome: IAtlasTrackerWelcome;
    /// <summary>Gemeinsamer Stand von „Meine Issues“.</summary>
    FContext: TAtlasIdeIssuesContext;
    /// <summary>Werkzeuge mit FilterTag.</summary>
    FTools: IAtlasIssuesTools;
    /// <summary>So oft wurden die Listen gefragt.</summary>
    FFetches: Integer;
    /// <summary>Zwei Tracker-Projekte bei YouTrack, Kasse und Lager; gewählt ist AChosen.</summary>
    class function Settings(const AChosen: string): TAtlasPluginSettings; static;
    /// <summary>Startet „Meine Issues“ mit der Quelle ASource; der Filter der Sprint-Kachel gilt.</summary>
    procedure StartWith(const ASource: TAtlasSettingsSource);
    /// <summary>Klick auf das Tag „Eilt“ an einem Issue des Tracker-Projekts AProject.</summary>
    function Click(const AProject: string): Boolean;
  public
    /// <summary>Merkt sich die Einstellungen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt alles frei und stellt die Einstellungen wieder her.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>„Alle zusammen“: Das Tag gilt für die gemeinsame Liste, Sortierung und übrige Filter bleiben.
    /// </summary>
    [Test]
    procedure TogetherFiltersTheCommonList;
    /// <summary>Das Issue gehört zu einem anderen Tracker-Projekt: Die Kachel wechselt dorthin.</summary>
    [Test]
    procedure OtherProjectIsChosen;
    /// <summary>Das gezeigte Projekt bleibt, der Suchtext kommt dazu.</summary>
    [Test]
    procedure ShownProjectIsNarrowed;
    /// <summary>Bleibt die Wahl ohne Wirkung, steht danach wieder die alte da, und nichts ist eingegrenzt.</summary>
    [Test]
    procedure ChoiceWithoutEffectIsTakenBack;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TrackerWelcome,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.Session,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.IdeIssuesTools,
  Atlas.IDE.Tracker.Issues.Internals.MyIssuesPlan,
  Atlas.IDE.Tracker.Issues.Internals.Projects,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack;

const
  cKasse = 'C:\Kasse\Kasse.dproj';
  cLager = 'C:\Lager\Lager.dproj';
  cServer = 'https://youtrack.firma.local';
  cConnection = 'Firma';

/// <summary>Eintrag der Klappliste für das Tracker-Projekt AProject.</summary>
function KeyOf(const AProject: string): string;
begin
  Result := TAtlasTrackerProjects.ChoiceKey(AProject, cConnection);
end;

{ TAtlasIdeTagFilterTests }

procedure TAtlasIdeTagFilterTests.Setup;
begin
  FPrevious := TAtlasSettings.Source;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  FFetches := 0;
end;

procedure TAtlasIdeTagFilterTests.TearDown;
begin
  FTools := nil;
  FreeAndNil(FContext);
  FWelcome := nil;
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

class function TAtlasIdeTagFilterTests.Settings(const AChosen: string): TAtlasPluginSettings;
begin
  Result := TAtlasPluginSettings.Defaults;
  Result.WelcomePageIssues := True;
  PutSetting(Result, 'IssuesProjectPicker', True);
  PutSetting(Result, 'IssuesAllTogether', True);
  PutSetting(Result, 'IssuesConnections',
    '[{"name": "Firma", "provider": "youtrack", "url": "https://youtrack.firma.local"}]');
  PutSetting(Result, 'IssuesProjects',
    '[{"match": "C:\\Kasse\\Kasse.dproj", "connection": "Firma", "project": "KASSE"}, ' +
    '{"match": "C:\\Lager\\Lager.dproj", "connection": "Firma", "project": "LAGER"}]');
  PutSetting(Result, 'IssuesWelcomeProject', AChosen);
end;

procedure TAtlasIdeTagFilterTests.StartWith(const ASource: TAtlasSettingsSource);
var
  mHooks: TAtlasIdeIssuesHooks;
  mTools: TAtlasIssuesToolsHooks;
  mTile: TAtlasIssuesFilter;
begin
  TAtlasSettings.Use(ASource);
  FWelcome := TAtlasTrackerWelcomeFake.Create(cKasse);
  FContext := TAtlasIdeIssuesContext.Create(FWelcome, nil, TTrackerTestEnvironment.Current);
  mHooks := Default(TAtlasIdeIssuesHooks);
  mHooks.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := TAtlasYouTrackTracker.Create;
    end;
  FContext.Hooks := mHooks;
  FContext.Started := True;
  mTile := Default(TAtlasIssuesFilter);
  mTile.Caption := 'Sprint 7';
  mTile.Project := cKasse;
  FContext.Filter := mTile;
  mTools := Default(TAtlasIssuesToolsHooks);
  mTools.Fetch :=
    procedure
    begin
      Inc(FFetches);
    end;
  FTools := TAtlasIdeIssuesTools.Create(FContext, mTools);
end;

function TAtlasIdeTagFilterTests.Click(const AProject: string): Boolean;
var
  mTag: TAtlasIssueTag;
begin
  mTag := Default(TAtlasIssueTag);
  mTag.Name := 'Eilt';
  Result := FTools.FilterTag(TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, cServer, AProject, ''), mTag);
end;

procedure TAtlasIdeTagFilterTests.TogetherFiltersTheCommonList;
var
  mFilter: TAtlasMergeFilter;
begin
  StartWith(TTestSettings.Fixed(Settings(TAtlasTrackerProjects.cTogetherKey)));
  mFilter := TAtlasMergeFilter.None;
  mFilter.OpenOnly := True;
  FContext.Selection.SetTogether(TAtlasMergeOrder.Votes, mFilter);
  Assert.IsTrue(Click('LAGER'));
  Assert.AreEqual('Eilt', FContext.Selection.Filter.LabelName);
  Assert.IsTrue(FContext.Selection.Filter.OpenOnly);
  Assert.AreEqual(Integer(Ord(TAtlasMergeOrder.Votes)), Integer(Ord(FContext.Selection.Order)));
  Assert.IsTrue(FContext.Selection.TogetherMode, 'kein Wechsel');
  Assert.AreEqual('', FContext.Selection.ExtraOf(cLager), 'der Tracker bekommt nichts dazu');
  Assert.AreEqual('', FContext.Filter.Caption, 'der Filter der Sprint-Kachel verdeckte ihn');
  Assert.AreEqual(1, FFetches);
end;

procedure TAtlasIdeTagFilterTests.OtherProjectIsChosen;
begin
  StartWith(TTestSettings.Fixed(Settings(KeyOf('KASSE'))));
  Assert.IsTrue(Click('LAGER'));
  Assert.AreEqual(KeyOf('LAGER'), TAtlasTrackerIssuesSettings.Stored.IssuesWelcomeProject);
  Assert.AreEqual('tag: {Eilt}', FContext.Selection.ExtraOf(cLager));
  Assert.AreEqual('', FContext.Selection.Filter.LabelName);
  Assert.AreEqual('', FContext.Filter.Caption);
  Assert.AreEqual(1, FFetches);
end;

procedure TAtlasIdeTagFilterTests.ShownProjectIsNarrowed;
begin
  StartWith(TTestSettings.Fixed(Settings(KeyOf('KASSE'))));
  FContext.Selection.Narrow('#Fehler');
  Assert.IsTrue(Click('KASSE'));
  Assert.AreEqual(KeyOf('KASSE'), TAtlasTrackerIssuesSettings.Stored.IssuesWelcomeProject);
  Assert.AreEqual('(#Fehler) and (tag: {Eilt})', FContext.Selection.ExtraOf(cKasse));
end;

procedure TAtlasIdeTagFilterTests.ChoiceWithoutEffectIsTakenBack;
var
  mSource: TAtlasSettingsSource;
  mFixed: TAtlasPluginSettings;
begin
  // Wirksam bleibt Kasse, gespeichert wird trotzdem.
  mFixed := Settings(KeyOf('KASSE'));
  mSource := TTestSettings.Fixed(mFixed);
  mSource.Current :=
    function: TAtlasPluginSettings
    begin
      Result := mFixed;
    end;
  StartWith(mSource);
  Assert.IsFalse(Click('LAGER'));
  Assert.AreEqual(KeyOf('KASSE'), TAtlasTrackerIssuesSettings.Stored.IssuesWelcomeProject);
  Assert.AreEqual('', FContext.Selection.ExtraOf(cKasse));
  Assert.AreEqual('Sprint 7', FContext.Filter.Caption, 'nichts ist geändert');
  Assert.AreEqual(0, FFetches);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeTagFilterTests);

end.
