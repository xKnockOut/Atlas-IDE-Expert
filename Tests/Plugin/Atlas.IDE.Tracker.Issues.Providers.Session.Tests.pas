/// <summary>Tests der Sitzung „Meine Issues“ hinter IAtlasIssuesSession, ohne IDE, Tracker und Netz.</summary>
unit Atlas.IDE.Tracker.Issues.Providers.Session.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract.Session;

type
  /// <summary>TAtlasIssuesSession ohne Start: Was erst mit der Sitzung entsteht, fehlt, und nichts stürzt ab.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssuesSessionProviderTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FPrevious: TAtlasSettingsSource;
    /// <summary>Prüfling ohne gewähltes Projekt.</summary>
    FSession: IAtlasIssuesSession;
  public
    /// <summary>Vorgaben der Einstellungen, Sitzung anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sitzung freigeben, Einstellungen zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Vorschau, Suche und Kacheln gibt es erst nach Start.</summary>
    [Test]
    procedure PartsAreMissingBeforeStart;
    /// <summary>Fenster, die es noch nicht gibt, lassen sich ohne Fehler aufrufen.</summary>
    [Test]
    procedure CommandsWithoutPartsDoNothing;
    /// <summary>„Issue anlegen“ gibt es erst nach Start.</summary>
    [Test]
    procedure CreateIssueNeedsTheStart;
    /// <summary>Stop ohne Start ist erlaubt, auch zweimal.</summary>
    [Test]
    procedure StopWithoutStart;
    /// <summary>Eine Kachel hält die Sitzung, auch wenn die Shell sie losgelassen hat.</summary>
    [Test]
    procedure TilesKeepTheSession;
    /// <summary>Die Angebote für andere Module bleiben je Aufruf dieselben und lassen sich lösen.</summary>
    [Test]
    procedure OffersCanBeDetached;
    /// <summary>Gelöste Angebote kennen die Sitzung nicht mehr, auch wenn es sie nicht mehr gibt (Regel 3).</summary>
    [Test]
    procedure DetachedOffersOutliveTheSession;
    /// <summary>Eine ausgeblendete Leiste bleibt es bis zum Einblenden; nur eine Änderung meldet True.</summary>
    [Test]
    procedure HiddenMentionIsKept;
  end;

implementation

uses
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TrackerWelcome,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.Welcome,
  Atlas.IDE.Tracker.Issues.Providers.Session,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  cProject = 'C:\Projekte\Kasse.dproj';
  cUnit = 'Kasse.Bon';

{ TAtlasIssuesSessionProviderTests }

procedure TAtlasIssuesSessionProviderTests.Setup;
var
  mWelcome: IAtlasTrackerWelcome;
begin
  FPrevious := TAtlasSettings.Source;
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  mWelcome := TAtlasTrackerWelcomeFake.Create('');
  FSession := TAtlasIssuesSession.Create(mWelcome, Default(TAtlasIdeIssuesHooks), nil, nil,
    TTrackerTestEnvironment.Current);
end;

procedure TAtlasIssuesSessionProviderTests.TearDown;
begin
  FSession := nil;
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

procedure TAtlasIssuesSessionProviderTests.PartsAreMissingBeforeStart;
begin
  Assert.IsTrue(FSession.Lookups = nil, 'Kurzabfrage');
  Assert.IsTrue(FSession.CommitPulls = nil, 'Pull Requests');
  Assert.IsTrue(FSession.PaletteSearch = nil, 'Befehlspalette');
  Assert.IsTrue(FSession.Tests.Review = nil, 'Prüfen');
  Assert.IsTrue(FSession.Tiles.Sprint = nil, 'Sprint');
  Assert.IsTrue(FSession.Tiles.Versions = nil, 'Versionen');
  Assert.IsFalse(FSession.Tiles.SprintActive);
  Assert.IsFalse(FSession.Tiles.VersionsActive);
  Assert.IsTrue(FSession.Tiles.Issues <> nil, 'Meine Issues');
end;

procedure TAtlasIssuesSessionProviderTests.CommandsWithoutPartsDoNothing;
begin
  FSession.Commands.ShowBoard;
  FSession.Commands.ShowFlowMap;
  Assert.IsFalse(FSession.CanStart);
end;

procedure TAtlasIssuesSessionProviderTests.CreateIssueNeedsTheStart;
begin
  Assert.IsFalse(FSession.Commands.CanCreateIssue);
end;

procedure TAtlasIssuesSessionProviderTests.StopWithoutStart;
begin
  FSession.Stop;
  FSession.Stop;
  Assert.IsTrue(FSession.Tiles.Sprint = nil);
end;

procedure TAtlasIssuesSessionProviderTests.TilesKeepTheSession;
var
  mTiles: IAtlasIssuesTiles;
begin
  mTiles := FSession.Tiles;
  FSession := nil;
  Assert.IsTrue(mTiles.Issues <> nil);
  Assert.IsTrue(mTiles.Sprint = nil);
end;

procedure TAtlasIssuesSessionProviderTests.OffersCanBeDetached;
var
  mOffers: IAtlasIssuesOffers;
begin
  mOffers := FSession.NewOffers;
  Assert.IsTrue(mOffers.Work = mOffers.Work, 'Arbeitsstand');
  Assert.IsTrue(mOffers.Handoff = mOffers.Handoff, 'Notizen');
  Assert.IsTrue(mOffers.Queries = mOffers.Queries, 'Abfragen');
  Assert.IsTrue(mOffers.KnownErrors = mOffers.KnownErrors, 'bekannte Fehler');
  Assert.IsTrue(mOffers.Links = mOffers.Links, 'Issue-Links');
  Assert.IsTrue(mOffers.NewIssue <> nil, 'Issue anlegen');
  mOffers.Detach;
  Assert.IsTrue(mOffers.Work <> nil, 'nach dem Lösen');
end;

procedure TAtlasIssuesSessionProviderTests.DetachedOffersOutliveTheSession;
var
  mOffers: IAtlasIssuesOffers;
  mIssue: TAtlasIssueWorkIssue;
begin
  mOffers := FSession.NewOffers;
  mOffers.Detach;
  FSession := nil;
  Assert.IsFalse(mOffers.Work.ActiveIssue(cProject, mIssue));
  Assert.AreEqual('', mOffers.Links.Url('312'));
  Assert.AreEqual(1, Integer(Length(mOffers.Work.Statuses(cProject, TArray<string>.Create('ATL-1')))));
end;

procedure TAtlasIssuesSessionProviderTests.HiddenMentionIsKept;
begin
  Assert.IsFalse(FSession.MentionHidden(cProject, cUnit), 'anfangs');
  Assert.IsTrue(FSession.HideMention(cProject, cUnit, True), 'ausblenden');
  Assert.IsTrue(FSession.MentionHidden(cProject, cUnit), 'ausgeblendet');
  Assert.IsFalse(FSession.HideMention(cProject, cUnit, True), 'schon ausgeblendet');
  Assert.IsTrue(FSession.HideMention(cProject, cUnit, False), 'einblenden');
  Assert.IsFalse(FSession.MentionHidden(cProject, cUnit), 'eingeblendet');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssuesSessionProviderTests);

end.
