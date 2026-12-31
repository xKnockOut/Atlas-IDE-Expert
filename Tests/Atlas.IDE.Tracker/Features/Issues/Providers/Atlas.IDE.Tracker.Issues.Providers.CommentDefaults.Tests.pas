/// <summary>Tests der Vorgabe für die Sichtbarkeit von Kommentaren aus den Einstellungen (#2436).</summary>
unit Atlas.IDE.Tracker.Issues.Providers.CommentDefaults.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract.CommentGroups;

type
  /// <summary>Vorgabe je Tracker-Projekt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCommentDefaultsTests = class
  strict private
    /// <summary>Quelle der Einstellungen vor dem Test.</summary>
    FSource: TAtlasSettingsSource;
    /// <summary>Geprüfte Vorgaben.</summary>
    FDefaults: IAtlasCommentDefaults;
    /// <summary>Einstellungen mit den Zeilen AProjects (issues.projects).</summary>
    procedure UseProjects(const AProjects: string);
  public
    /// <summary>Merkt sich die Quelle der Einstellungen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stellt die Quelle wieder her.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Gruppe gilt für das Projekt der Kennung, auf demselben Server.</summary>
    [Test]
    procedure MatchesTrackerProject;
    /// <summary>Eine Zeile ohne Projekt gilt für alle Projekte der Verbindung ohne eigene Gruppe.</summary>
    [Test]
    procedure RowWithoutProjectCoversOthers;
    /// <summary>Geänderte Einstellungen gelten sofort.</summary>
    [Test]
    procedure FollowsSettings;
    /// <summary>Ohne Einstellungen für alle.</summary>
    [Test]
    procedure WithoutSettingsEveryone;
    /// <summary>Im Hintergrund werden die Einstellungen nicht gelesen, nur das zuletzt Gelesene.</summary>
    [Test]
    procedure ReadsSettingsOnlyInMainThread;
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Providers.CommentDefaults;

const
  /// <summary>Verbindungen zu YouTrack und GitHub.</summary>
  cConnections = '[{"name":"Firma","provider":"youtrack","url":"https://beispiel.youtrack.cloud/"},' +
    '{"name":"Zweite","provider":"youtrack","url":"https://andere.youtrack.cloud"},' +
    '{"name":"GitHub","provider":"github","url":"https://github.com"}]';

{ TAtlasCommentDefaultsTests }

procedure TAtlasCommentDefaultsTests.Setup;
begin
  FSource := TAtlasSettings.Source;
  FDefaults := TAtlasCommentDefaults.Create;
end;

procedure TAtlasCommentDefaultsTests.TearDown;
begin
  FDefaults := nil;
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
end;

procedure TAtlasCommentDefaultsTests.UseProjects(const AProjects: string);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'IssuesConnections', cConnections);
  PutSetting(mSettings, 'IssuesProjects', AProjects);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TAtlasCommentDefaultsTests.MatchesTrackerProject;
begin
  UseProjects('[{"match":"C:\\A","connection":"Zweite","project":"ATL","commentVisibility":"Fremd"},' +
    '{"match":"C:\\B","connection":"Firma","project":"WEB"},' +
    '{"match":"C:\\C","connection":"Firma","project":"ATL","commentVisibility":" Nur Entwicklung "}]');
  Assert.AreEqual('Nur Entwicklung', FDefaults.GroupFor(YouTrackTarget, 'atl-12'));
  Assert.AreEqual('', FDefaults.GroupFor(YouTrackTarget, 'WEB-12'));
  Assert.AreEqual('Nur Entwicklung', FDefaults.GroupFor(YouTrackTarget, ''), 'Projekt des Ziels');
  Assert.AreEqual('', FDefaults.GroupFor(GitHubTarget, '#12'));
end;

procedure TAtlasCommentDefaultsTests.RowWithoutProjectCoversOthers;
begin
  UseProjects('[{"match":"C:\\A","connection":"Firma","project":"","commentVisibility":"Alle Teams"},' +
    '{"match":"C:\\C","connection":"Firma","project":"ATL","commentVisibility":"Nur Entwicklung"},' +
    '{"match":"C:\\D","connection":"Firma","project":"","commentVisibility":"Zweite Zeile"}]');
  Assert.AreEqual('Nur Entwicklung', FDefaults.GroupFor(YouTrackTarget, 'ATL-1'));
  Assert.AreEqual('Alle Teams', FDefaults.GroupFor(YouTrackTarget, 'WEB-1'), 'die erste Zeile ohne Projekt');
end;

procedure TAtlasCommentDefaultsTests.FollowsSettings;
var
  mSettings: TAtlasPluginSettings;
begin
  UseProjects('[{"match":"C:\\C","connection":"Firma","project":"ATL","commentVisibility":"Alt"}]');
  Assert.AreEqual('Alt', FDefaults.GroupFor(YouTrackTarget, 'ATL-1'));
  mSettings := TAtlasSettings.Stored;
  PutSetting(mSettings, 'IssuesProjects',
    '[{"match":"C:\\C","connection":"Firma","project":"ATL","commentVisibility":"Neu"}]');
  TAtlasSettings.Update(mSettings);
  Assert.AreEqual('Neu', FDefaults.GroupFor(YouTrackTarget, 'ATL-1'));
end;

procedure TAtlasCommentDefaultsTests.WithoutSettingsEveryone;
begin
  TAtlasSettings.Use(Default(TAtlasSettingsSource));
  Assert.AreEqual('', FDefaults.GroupFor(YouTrackTarget, 'ATL-1'));
end;

procedure TAtlasCommentDefaultsTests.ReadsSettingsOnlyInMainThread;
var
  mThread: TThread;
  mBefore, mAfter: string;
begin
  UseProjects('[{"match":"C:\\C","connection":"Firma","project":"ATL","commentVisibility":"Nur Entwicklung"}]');
  mThread := TThread.CreateAnonymousThread(
    procedure
    begin
      mBefore := FDefaults.GroupFor(YouTrackTarget, 'ATL-1');
    end);
  mThread.FreeOnTerminate := False;
  try
    mThread.Start;
    mThread.WaitFor;
  finally
    mThread.Free;
  end;
  mAfter := FDefaults.GroupFor(YouTrackTarget, 'ATL-1');
  Assert.AreEqual('', mBefore, 'im Hintergrund noch nichts gelesen');
  Assert.AreEqual('Nur Entwicklung', mAfter);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCommentDefaultsTests);

end.
