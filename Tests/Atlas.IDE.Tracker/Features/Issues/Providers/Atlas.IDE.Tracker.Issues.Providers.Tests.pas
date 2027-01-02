unit Atlas.IDE.Tracker.Issues.Providers.Tests;

// Tests des Issue-Trackers ohne Server (#765): Ziel aus .atlas, Kurztitel
// und Branch-Namen (Umlaute, Akzente, Sonderzeichen), Commit-Muster,
// Branch → Ticket, GitHub- und YouTrack-Antworten aus Beispieldateien
// (Tests\Data\GitHub, Tests\Data\YouTrack), Ablauf einer Abfrage über einen
// Transport mit festen Antworten und der Git-Hook prepare-commit-msg; Pull
// Requests mit Zustand und CI-Ampel bzw. VCS-Änderungen für den Reiter
// „Entwicklung“ (#1269). Änderungen seit einem Zeitpunkt: Atlas.IDE.Tracker.Issues.Providers.Changes.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerTargetTests = class
  public
    [Test]
    procedure GitHubWithoutUrlUsesGitHubCom;
    [Test]
    procedure GitHubProjectFromUrl;
    [Test]
    procedure ConfiguredNeedsOwnerAndRepoForGitHub;
    /// <summary>Zugangsdaten nie aus der Adresse; Eintrag im Anmeldespeicher je Server.</summary>
    [Test]
    procedure ServerAndCredentialTarget;
    [Test]
    procedure ChecksKeysRoundTrip;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerNamingTests = class
  public
    /// <summary>Abnahme: „Beginnen“ auf #753 ergibt feature/753-atlas-bereiche-und.</summary>
    [Test]
    procedure BranchNameOfMockupIssue;
    [Test]
    procedure ShortTitleReplacesUmlautsAndAccents;
    [Test]
    procedure ShortTitleDropsPrefixAndSpecialChars;
    [Test]
    procedure BranchNameIsValidRef;
    [Test]
    procedure BranchNameForYouTrackAndSvn;
    /// <summary>Commit-Muster: Vorgabe „{kennung} “, leer = unverändert, kein doppelter Präfix.</summary>
    [Test]
    procedure CommitPrefixAndPrefixed;
    [Test]
    procedure KeyOfGitHubBranch;
    [Test]
    procedure KeyOfYouTrackBranch;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubTrackerTests = class
  public
    [Test]
    procedure ApiUrls;
    /// <summary>Abnahme: Liste mit Labels aus einer Beispielantwort; Pull Requests der Suche entfallen.</summary>
    [Test]
    procedure ParsesIssuesFromFixture;
    [Test]
    procedure SearchTellsCreatedAndClosed;
    [Test]
    procedure ParsesPullsAndLinksIssues;
    /// <summary>Abnahme: PR-Ampel aus Check Runs bzw. kombiniertem Status.</summary>
    [Test]
    procedure ParsesChecksFromFixtures;
    [Test]
    procedure FetchReadsIssuesPullsAndChecks;
    [Test]
    procedure FetchReportsErrors;
    [Test]
    procedure Pages;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackTrackerTests = class
  public
    /// <summary>Abnahme: dieselbe Abfrage wie in der YouTrack-Oberfläche, mit Projekt.</summary>
    [Test]
    procedure QueryAndUrl;
    /// <summary>Abnahme: ATL-123 mit Zustand, Priorität und Sprint aus einer Beispielantwort.</summary>
    [Test]
    procedure ParsesIssuesFromFixture;
    /// <summary>Erledigt kommt aus dem Zeitstempel resolved, nicht aus dem Namen des Zustands (#3805).</summary>
    [Test]
    procedure SearchTellsCreatedAndResolved;
    [Test]
    procedure FetchAndErrors;
    [Test]
    procedure IssuePage;
  end;

  /// <summary>Issue-Vorschau (#1264): ein Issue mit Beschreibung, Feldern, Kommentaren, Anhängen und Verweisen.
  /// </summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerDetailsTests = class
  public
    [Test]
    procedure YouTrackDetailsFromFixture;
    [Test]
    procedure YouTrackWithoutComments;
    [Test]
    procedure YouTrackUrlAndTransport;
    [Test]
    procedure GitHubDetailsFromFixture;
    [Test]
    procedure GitHubCommentsAndTimeline;
    /// <summary>Abnahme: Issue, neueste Kommentare und Verweise in einem Aufruf; Dateien als Anhänge.</summary>
    [Test]
    procedure GitHubDetailsOverTransport;
    [Test]
    procedure DetailsErrors;
  end;

  /// <summary>Checklisten (#1273): Beschreibung ungekürzt lesen und zurückschreiben (GitHub PATCH, YouTrack POST).
  /// </summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerDescriptionsTests = class
  public
    [Test]
    procedure GitHubParseAndJson;
    [Test]
    procedure GitHubReadAndWrite;
    [Test]
    procedure YouTrackParseUrlAndJson;
    [Test]
    procedure YouTrackReadAndWrite;
    /// <summary>Ohne Schreibrecht (403) bzw. ohne schreibenden Transport.</summary>
    [Test]
    procedure WriteErrors;
  end;

  /// <summary>Abhängigkeiten und Unteraufgaben (#1279): Linktypen aus Fixtures (deutsch und englisch),
  /// Beziehungen von GitHub, Abhängigkeiten aus dem Text und die Anfragen beim Anlegen und Verknüpfen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerLinkProviderTests = class
  public
    [Test]
    procedure YouTrackLinksEnglish;
    [Test]
    procedure YouTrackLinksGerman;
    [Test]
    procedure YouTrackLinkTypes;
    /// <summary>Beschriftungen für die Suche: übersetzt vor englisch, jede einmal, auch bei vertauschten Seiten.
    /// </summary>
    [Test]
    procedure YouTrackLinkPhrases;
    [Test]
    procedure YouTrackCreateSubtaskRequests;
    [Test]
    procedure YouTrackAddLinkRequests;
    [Test]
    procedure GitHubRelationsFromFixtures;
    [Test]
    procedure GitHubDetailsWithRelations;
    [Test]
    procedure GitHubTextDependencies;
    [Test]
    procedure GitHubCreateSubtaskRequests;
    [Test]
    procedure GitHubAddLinkRequests;
    /// <summary>Ohne Schreib-Transport, ohne Titel bzw. mit unpassender Art wird nichts gesendet.</summary>
    [Test]
    procedure WritesRefused;
  end;

  /// <summary>Reiter „Entwicklung“ (#1269): was der Tracker zur Entwicklung eines Issues liefert.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerDevelopmentTests = class
  public
    /// <summary>Abnahme: PR ↔ Kennung über Branch, „Closes #N“ und „#N“ im Titel, mit Zustand und Ampel.</summary>
    [Test]
    procedure GitHubPullsOfIssue;
    [Test]
    procedure GitHubDevelopmentErrors;
    [Test]
    procedure YouTrackVcsChanges;
    /// <summary>Pull Requests aus der VCS-Anbindung nennen YouTrack als Quelle (#2456).</summary>
    [Test]
    procedure YouTrackPullsNameSource;
  end;

  /// <summary>Meldungen zu meinen Issues (#1271): Änderungen seit der letzten Abfrage je Anbieter.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCommitHookTests = class
  private
    FDir: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ein fremder Hook wird nie überschrieben oder entfernt.</summary>
    [Test]
    procedure InstallKeepsForeignHook;
    [Test]
    procedure PrefixFileRoundTrip;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.DateUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Naming,
  Atlas.VersionControl.Repository.BranchNames,
  Atlas.IDE.Tracker.Issues.Internals.Links,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.CommitHook,
  Atlas.VersionControl.GitDir.CommitPrefix,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi,
  Atlas.IDE.Tracker.Issues.Internals.GitHubParse,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackParse,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Tests.TempFolder,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

{ TAtlasTrackerTargetTests }

procedure TAtlasTrackerTargetTests.GitHubWithoutUrlUsesGitHubCom;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := TAtlasTrackerTarget.Create(' GitHub ', '', ' beispiel/atlas/ ', ' label:bug ');
  Assert.AreEqual('github', mTarget.Provider);
  Assert.AreEqual('https://github.com', mTarget.Url);
  Assert.AreEqual('beispiel/atlas', mTarget.Project);
  Assert.AreEqual('label:bug', mTarget.Query);
  Assert.IsTrue(mTarget.Configured);
  // YouTrack braucht eine Adresse.
  Assert.IsFalse(TAtlasTrackerTarget.Create('youtrack', '', 'ATL', '').Configured);
end;

procedure TAtlasTrackerTargetTests.GitHubProjectFromUrl;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := TAtlasTrackerTarget.Create('github', 'https://github.com/beispiel/atlas/', '', '');
  Assert.AreEqual('https://github.com', mTarget.Url);
  Assert.AreEqual('beispiel/atlas', mTarget.Project);
  // Klon-Adresse mit „.git“: Repo ohne Endung.
  mTarget := TAtlasTrackerTarget.Create('github', 'https://github.com/beispiel/atlas.git', '', '');
  Assert.AreEqual('https://github.com', mTarget.Url);
  Assert.AreEqual('beispiel/atlas', mTarget.Project);
  // Eingetragenes Projekt geht vor.
  mTarget := TAtlasTrackerTarget.Create('github', 'https://git.firma.de/team/kasse', 'team/andere', '');
  Assert.AreEqual('https://git.firma.de', mTarget.Url);
  Assert.AreEqual('team/andere', mTarget.Project);
end;

procedure TAtlasTrackerTargetTests.ConfiguredNeedsOwnerAndRepoForGitHub;
begin
  Assert.IsFalse(TAtlasTrackerTarget.Create('github', '', '', '').Configured);
  Assert.IsFalse(TAtlasTrackerTarget.Create('github', '', 'atlas', '').Configured);
  Assert.IsTrue(TAtlasTrackerTarget.Create('youtrack', 'https://yt.firma.de', '', '').Configured,
    'YouTrack ohne Projekt fragt alle Projekte');
  Assert.IsFalse(TAtlasTrackerTarget.Create('', 'https://yt.firma.de', 'ATL', '').Configured);
end;

procedure TAtlasTrackerTargetTests.ServerAndCredentialTarget;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := TAtlasTrackerTarget.Create('youtrack', 'https://YT.Firma.de:8443/youtrack', 'ATL', '');
  Assert.AreEqual('https://yt.firma.de:8443', mTarget.Server);
  Assert.AreEqual('Atlas:tracker:https://yt.firma.de:8443', mTarget.CredentialTarget);
  Assert.IsTrue(mTarget.Secure);
  mTarget := TAtlasTrackerTarget.Create('youtrack', 'https://nutzer:geheim@yt.firma.de', 'ATL', '');
  Assert.AreEqual('', mTarget.Server, 'nie Zugangsdaten aus der Adresse');
  Assert.AreEqual('', mTarget.CredentialTarget);
  Assert.IsFalse(mTarget.Configured);
  mTarget := TAtlasTrackerTarget.Create('youtrack', 'http://yt.intern', 'ATL', '');
  Assert.IsFalse(mTarget.Secure);
end;

procedure TAtlasTrackerTargetTests.ChecksKeysRoundTrip;
var
  mChecks: TAtlasTrackerChecks;
begin
  for mChecks := Low(TAtlasTrackerChecks) to High(TAtlasTrackerChecks) do
  begin
    Assert.AreEqual<TAtlasTrackerChecks>(mChecks,
      TAtlasTrackerPullRequest.ChecksOf(TAtlasTrackerPullRequest.ChecksKey(mChecks)));
  end;
  Assert.AreEqual<TAtlasTrackerChecks>(TAtlasTrackerChecks.Unknown, TAtlasTrackerPullRequest.ChecksOf('neu'));
end;

{ TAtlasTrackerNamingTests }

procedure TAtlasTrackerNamingTests.BranchNameOfMockupIssue;
begin
  Assert.AreEqual('feature/753-atlas-bereiche-und', TAtlasTrackerNaming.BranchName(
    TAtlasTrackerNaming.cGitBranchPattern, Issue('#753', 753,
      'Plugin: Atlas-Bereiche und Layouts der Willkommensseite')));
end;

procedure TAtlasTrackerNamingTests.ShortTitleReplacesUmlautsAndAccents;
begin
  Assert.AreEqual('groesse-aendern-fuer', TAtlasTrackerNaming.ShortTitle('Größe ändern für Übersicht'));
  Assert.AreEqual('ueber-aerger-oel', TAtlasTrackerNaming.ShortTitle('ÜBER ÄRGER ÖL'));
  Assert.AreEqual('strasse-cafe-creme', TAtlasTrackerNaming.ShortTitle('Straße Café Crème brûlée'));
  // #4630: auch die Großbuchstaben, Zeichen für Zeichen wie die kleinen.
  Assert.AreEqual('angstroem', TAtlasTrackerNaming.ShortTitle('Ångström'));
  Assert.AreEqual(TAtlasTrackerNaming.ShortTitle('àáâãåæçèéêëìíîï'),
    TAtlasTrackerNaming.ShortTitle('ÀÁÂÃÅÆÇÈÉÊËÌÍÎÏ'));
  Assert.AreEqual(TAtlasTrackerNaming.ShortTitle('ñòóôõøœùúûýÿ'), TAtlasTrackerNaming.ShortTitle('ÑÒÓÔÕØŒÙÚÛÝŸ'));
  Assert.AreEqual('', TAtlasTrackerNaming.ShortTitle('  …  '));
end;

procedure TAtlasTrackerNamingTests.ShortTitleDropsPrefixAndSpecialChars;
begin
  Assert.AreEqual('100-fertig', TAtlasTrackerNaming.ShortTitle('Server: 100% fertig?'));
  Assert.AreEqual('c-fehler-in', TAtlasTrackerNaming.ShortTitle('C++ Fehler in TList<T>'));
  // Nur eine Vorsilbe aus einem Wort entfällt.
  Assert.AreEqual('zwei-worte-rest', TAtlasTrackerNaming.ShortTitle('Zwei Worte: Rest'));
  Assert.AreEqual('url-https-x', TAtlasTrackerNaming.ShortTitle('URL https://x.de'));
end;

procedure TAtlasTrackerNamingTests.BranchNameIsValidRef;
var
  mName: string;
begin
  mName := TAtlasTrackerNaming.BranchName('feature/{kennung}-{kurztitel}',
    Issue('#612', 612, 'Überschrift mit Ümläuten, Akzenten (café) & Sonderzeichen: 100% fertig?'));
  Assert.AreEqual('feature/612-ueberschrift-mit-uemlaeuten', mName);
  // Muster mit Leerzeichen und Zeichen, die Git verbietet.
  mName := TAtlasTrackerNaming.BranchName(' bug fix/{kennung}..{kurztitel}~^:? ', Issue('#9', 9, 'A'));
  Assert.AreEqual('bug-fix/9.a', mName);
  Assert.IsTrue(TAtlasVcsBranchNames.Valid(mName));
  // Ohne Kurztitel kein Strich am Ende.
  Assert.AreEqual('feature/7', TAtlasTrackerNaming.BranchName(TAtlasTrackerNaming.cGitBranchPattern,
    Issue('#7', 7, '???')));
  Assert.AreEqual('feature/7-x', TAtlasTrackerNaming.BranchName('feature//{nummer}-x.lock/', Issue('#7', 7, '')));
  Assert.AreEqual('', TAtlasTrackerNaming.BranchName('///', Issue('#7', 7, '')));
end;

procedure TAtlasTrackerNamingTests.BranchNameForYouTrackAndSvn;
begin
  Assert.AreEqual('ATL-123-tracker-im-plugin', TAtlasTrackerNaming.BranchName(TAtlasTrackerNaming.cSvnBranchPattern,
    Issue('ATL-123', 123, 'Tracker im Plugin anbinden')));
  Assert.AreEqual('feature/ATL-123-tracker-im-plugin', TAtlasTrackerNaming.BranchName(
    TAtlasTrackerNaming.cGitBranchPattern, Issue('ATL-123', 123, 'Tracker im Plugin anbinden')));
  Assert.AreEqual('issue/123', TAtlasTrackerNaming.BranchName('issue/{NUMMER}', Issue('ATL-123', 123, '')));
end;

procedure TAtlasTrackerNamingTests.CommitPrefixAndPrefixed;
var
  mPrefix: string;
begin
  mPrefix := TAtlasTrackerNaming.CommitPrefix(TAtlasTrackerNaming.cCommitPattern, Issue('ATL-123', 123, 'x'));
  Assert.AreEqual('ATL-123 ', mPrefix, 'Leerzeichen am Ende bleibt');
  Assert.AreEqual('ATL-123 Parser repariert', TAtlasTrackerNaming.Prefixed('Parser repariert', mPrefix));
  Assert.AreEqual('ATL-123 Parser', TAtlasTrackerNaming.Prefixed('ATL-123 Parser', mPrefix), 'nicht doppelt');
  Assert.AreEqual('ATL-123: Parser', TAtlasTrackerNaming.Prefixed('ATL-123: Parser', mPrefix));
  // Leeres Muster: Nachricht unverändert.
  Assert.AreEqual('', TAtlasTrackerNaming.CommitPrefix('', Issue('ATL-123', 123, 'x')));
  Assert.AreEqual('Parser', TAtlasTrackerNaming.Prefixed('Parser', ''));
  Assert.AreEqual('#753 ', TAtlasTrackerNaming.CommitPrefix('{kennung} ', Issue('#753', 753, 'x')));
  Assert.AreEqual('[#753] ', TAtlasTrackerNaming.CommitPrefix('[{kennung}] ', Issue('#753', 753, 'x')));
  Assert.AreEqual('753-atlas: ', TAtlasTrackerNaming.CommitPrefix('{nummer}-{kurztitel}: ',
    Issue('#753', 753, 'Atlas')));
  Assert.AreEqual('', TAtlasTrackerNaming.CommitPrefix('{kennung} ', Issue('', 0, 'x')), 'ohne Issue kein Präfix');
end;

procedure TAtlasTrackerNamingTests.KeyOfGitHubBranch;
begin
  Assert.AreEqual('#753', TAtlasTrackerNaming.KeyOfBranch('github', '', 'feature/753-atlas-bereiche-und'));
  Assert.AreEqual('#42', TAtlasTrackerNaming.KeyOfBranch('github', '', '42-fix'));
  Assert.AreEqual('#42', TAtlasTrackerNaming.KeyOfBranch('github', '', 'bugfix/42'));
  Assert.AreEqual('#7', TAtlasTrackerNaming.KeyOfBranch('github', '', 'issue_007_x'));
  Assert.AreEqual('', TAtlasTrackerNaming.KeyOfBranch('github', '', 'main'));
  Assert.AreEqual('', TAtlasTrackerNaming.KeyOfBranch('github', '', 'release/2.1'));
  Assert.AreEqual('', TAtlasTrackerNaming.KeyOfBranch('github', '', 'v2-fix'));
  Assert.AreEqual('', TAtlasTrackerNaming.KeyOfBranch('github', '', 'feature/0-x'));
end;

procedure TAtlasTrackerNamingTests.KeyOfYouTrackBranch;
begin
  Assert.AreEqual('ATL-123', TAtlasTrackerNaming.KeyOfBranch('youtrack', 'ATL', 'feature/ATL-123-tracker'));
  Assert.AreEqual('ATL-123', TAtlasTrackerNaming.KeyOfBranch('youtrack', 'atl', 'branches/atl-123'));
  Assert.AreEqual('', TAtlasTrackerNaming.KeyOfBranch('youtrack', 'ATL', 'feature/XATL-123'));
  Assert.AreEqual('', TAtlasTrackerNaming.KeyOfBranch('youtrack', 'ATL', 'feature/KASSE-5'));
  Assert.AreEqual('KASSE-5', TAtlasTrackerNaming.KeyOfBranch('youtrack', '', 'feature/KASSE-5-x'));
  Assert.AreEqual('', TAtlasTrackerNaming.KeyOfBranch('youtrack', 'ATL', 'ATL-12a'));
  Assert.AreEqual('', TAtlasTrackerNaming.KeyOfBranch('jira', 'ATL', 'ATL-1'));
end;

{ TAtlasGitHubTrackerTests }

procedure TAtlasGitHubTrackerTests.ApiUrls;
var
  mTarget: TAtlasTrackerTarget;
begin
  Assert.AreEqual('https://api.github.com/search/issues?q=assignee%3A%40me%20state%3Aopen%20repo%3Abeispiel/atlas' +
    '%20is%3Aissue&per_page=20&sort=updated&order=desc', TAtlasGitHubApi.SearchUrl(GitHubTarget, 20));
  Assert.AreEqual('https://api.github.com/repos/beispiel/atlas/pulls?state=open&per_page=50',
    TAtlasGitHubApi.PullsUrl(GitHubTarget));
  Assert.AreEqual('https://api.github.com/repos/beispiel/atlas/commits/0123456789abcdef/check-runs?per_page=100',
    TAtlasGitHubApi.CheckRunsUrl(GitHubTarget, '0123456789abcdef'));
  Assert.AreEqual('', TAtlasGitHubApi.CheckRunsUrl(GitHubTarget, '../x'), 'nur eine Prüfsumme');
  mTarget := TAtlasTrackerTarget.Create('github', 'https://git.firma.de', 'team/kasse', 'label:"bug #1"');
  Assert.AreEqual('https://git.firma.de/api/v3', TAtlasGitHubApi.Base(mTarget));
  Assert.AreEqual('https://git.firma.de/api/v3/search/issues?q=label%3A%22bug%20%231%22%20repo%3Ateam/kasse' +
    '%20is%3Aissue&per_page=5&sort=updated&order=desc', TAtlasGitHubApi.SearchUrl(mTarget, 5));
  Assert.AreEqual('https://api.github.com', (TAtlasGitHubTracker.Create as IAtlasTrackerProvider).ApiServer(
    GitHubTarget), 'das Token geht nur an die Schnittstelle');
end;

procedure TAtlasGitHubTrackerTests.ParsesIssuesFromFixture;
var
  mIssues: TArray<TAtlasTrackerIssue>;
begin
  Assert.IsTrue(TAtlasGitHubParse.ParseIssues(Fixture('GitHub', 'search-issues.json'), '', 20, mIssues));
  Assert.AreEqual(3, Integer(Length(mIssues)), 'der Pull Request #640 entfällt');
  Assert.AreEqual('#753', mIssues[0].Key);
  Assert.AreEqual(753, mIssues[0].Number);
  Assert.AreEqual('Plugin: Atlas-Bereiche und Layouts der Willkommensseite', mIssues[0].Title);
  Assert.AreEqual(2, Integer(Length(mIssues[0].Labels)));
  Assert.AreEqual('plugin', mIssues[0].Labels[0]);
  Assert.AreEqual('willkommensseite', mIssues[0].Labels[1]);
  Assert.AreEqual('beispiel', mIssues[0].Assignee, 'Zuständig für die Palette (#1270)');
  Assert.AreEqual('beispiel', mIssues[0].AssigneeLogin, 'für „mir zugewiesen“');
  Assert.AreEqual('anna', mIssues[0].Author, 'Verfasser für die Rechte (#2437)');
  Assert.AreEqual('', mIssues[1].Author);
  Assert.AreEqual('', mIssues[1].Assignee);
  Assert.AreEqual(EncodeDateTime(2026, 11, 30, 8, 15, 0, 0), mIssues[0].Updated, 1 / SecsPerDay,
    'zuletzt geändert für „Alle zusammen“ (#2645)');
  Assert.AreEqual(Double(0), Double(mIssues[1].Updated), 'ohne updated_at unbekannt');
  Assert.AreEqual('#612', mIssues[1].Key);
  Assert.AreEqual('bug', mIssues[1].Labels[0]);
  Assert.AreEqual(0, Integer(Length(mIssues[2].Labels)));
  Assert.AreEqual('Fehler im Parser zweite Zeile', mIssues[2].Title, 'Titel einzeilig');
  Assert.IsTrue(TAtlasGitHubParse.ParseIssues(Fixture('GitHub', 'search-issues.json'), '', 1, mIssues));
  Assert.AreEqual(1, Integer(Length(mIssues)), 'höchstens AMax');
  Assert.IsFalse(TAtlasGitHubParse.ParseIssues('{"message":"x"}', '', 20, mIssues));
  Assert.IsFalse(TAtlasGitHubParse.ParseIssues('kein json', '', 20, mIssues));
end;

procedure TAtlasGitHubTrackerTests.SearchTellsCreatedAndClosed;
var
  mIssues: TArray<TAtlasTrackerIssue>;
begin
  Assert.IsTrue(TAtlasGitHubParse.ParseIssues('{"items":[' +
    '{"number":812,"title":"Speicherleck","state":"closed","created_at":"2026-11-30T08:15:00Z"},' +
    '{"number":790,"title":"Dialog","state":"open"}]}', '', 10, mIssues));
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].Resolved);
  Assert.AreEqual(EncodeDateTime(2026, 11, 30, 8, 15, 0, 0), mIssues[0].Created, 1 / SecsPerDay);
  Assert.IsFalse(mIssues[1].Resolved);
  Assert.AreEqual(Double(0), Double(mIssues[1].Created), 'ohne created_at unbekannt');
end;

procedure TAtlasGitHubTrackerTests.ParsesPullsAndLinksIssues;
var
  mPulls: TArray<TAtlasGitHubPull>;
begin
  Assert.IsTrue(TAtlasGitHubParse.ParsePulls(Fixture('GitHub', 'pulls.json'), mPulls));
  Assert.AreEqual(3, Integer(Length(mPulls)));
  Assert.AreEqual(760, mPulls[0].Number);
  Assert.AreEqual('feature/753-atlas-bereiche-und', mPulls[0].Branch);
  Assert.AreEqual('0123456789abcdef0123456789abcdef01234567', mPulls[0].Sha);
  Assert.IsTrue(mPulls[1].Draft);
  Assert.IsTrue(TAtlasGitHubParse.PullMentions(mPulls[0], 753), 'Branch mit der Nummer');
  Assert.IsTrue(TAtlasGitHubParse.PullMentions(mPulls[1], 598), '„Fixes: #598“');
  Assert.IsFalse(TAtlasGitHubParse.PullMentions(mPulls[2], 612), 'bloße Erwähnung zählt nicht');
  Assert.IsFalse(TAtlasGitHubParse.PullMentions(mPulls[2], 6120), 'Erwähnung ohne „closes“');
  Assert.IsFalse(TAtlasGitHubParse.PullMentions(mPulls[0], 75));
  Assert.IsFalse(TAtlasGitHubParse.ParsePulls('{}', mPulls));
end;

procedure TAtlasGitHubTrackerTests.ParsesChecksFromFixtures;
var
  mChecks: TAtlasTrackerChecks;
begin
  Assert.IsTrue(TAtlasGitHubParse.ParseCheckRuns(Fixture('GitHub', 'check-runs.json'), mChecks));
  Assert.AreEqual<TAtlasTrackerChecks>(TAtlasTrackerChecks.Failure, mChecks, 'rot, sobald einer fehlschlug');
  Assert.IsTrue(TAtlasGitHubParse.ParseCheckRuns(Fixture('GitHub', 'check-runs-empty.json'), mChecks));
  Assert.AreEqual<TAtlasTrackerChecks>(TAtlasTrackerChecks.Unknown, mChecks);
  Assert.IsTrue(TAtlasGitHubParse.ParseCheckRuns(
    '{"check_runs":[{"status":"completed","conclusion":"success"},{"status":"queued"}]}', mChecks));
  Assert.AreEqual<TAtlasTrackerChecks>(TAtlasTrackerChecks.Pending, mChecks);
  Assert.IsTrue(TAtlasGitHubParse.ParseCheckRuns(
    '{"check_runs":[{"status":"completed","conclusion":"success"},{"status":"completed","conclusion":"skipped"}]}',
    mChecks));
  Assert.AreEqual<TAtlasTrackerChecks>(TAtlasTrackerChecks.Success, mChecks);
  Assert.IsTrue(TAtlasGitHubParse.ParseStatus(Fixture('GitHub', 'status.json'), mChecks));
  Assert.AreEqual<TAtlasTrackerChecks>(TAtlasTrackerChecks.Success, mChecks);
  Assert.IsTrue(TAtlasGitHubParse.ParseStatus('{"state":"pending","statuses":[]}', mChecks));
  Assert.AreEqual<TAtlasTrackerChecks>(TAtlasTrackerChecks.Unknown, mChecks, 'ohne Status keine Ampel');
  Assert.IsTrue(TAtlasGitHubParse.ParseStatus('{"state":"error","statuses":[{}]}', mChecks));
  Assert.AreEqual<TAtlasTrackerChecks>(TAtlasTrackerChecks.Failure, mChecks);
  Assert.IsFalse(TAtlasGitHubParse.ParseCheckRuns('[]', mChecks));
end;

procedure TAtlasGitHubTrackerTests.FetchReadsIssuesPullsAndChecks;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mIssues: TArray<TAtlasTrackerIssue>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://api.github.com/search/issues', 200, Fixture('GitHub', 'search-issues.json'));
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/pulls', 200, Fixture('GitHub', 'pulls.json'));
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/commits/0123', 200,
    Fixture('GitHub', 'check-runs-empty.json'));
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/commits/fedcba9876543210fedcba9876543210fedcba98/check',
    200, Fixture('GitHub', 'check-runs.json'));
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsTrue(mProvider.Fetch(GitHubTarget, mTransportRef, 5000, 20, mIssues, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual(3, Integer(Length(mIssues)));
  Assert.AreEqual(760, mIssues[0].PullRequest.Number, 'PR #760 über den Branch');
  // 760 hat keine Check Runs und keinen kombinierten Status: Ampel unbekannt.
  Assert.AreEqual<TAtlasTrackerChecks>(TAtlasTrackerChecks.Unknown, mIssues[0].PullRequest.Checks);
  Assert.AreEqual(0, mIssues[1].PullRequest.Number);
  Assert.AreEqual(640, mIssues[2].PullRequest.Number);
  Assert.IsTrue(mIssues[2].PullRequest.Draft);
  Assert.AreEqual<TAtlasTrackerChecks>(TAtlasTrackerChecks.Failure, mIssues[2].PullRequest.Checks);
  Assert.AreEqual(5, Integer(Length(mTransport.Calls)), 'Suche, PRs, zwei Check-Runs, ein Status');
end;

procedure TAtlasGitHubTrackerTests.FetchReportsErrors;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mIssues: TArray<TAtlasTrackerIssue>;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitHubTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://api.github.com/search/issues', 401, '{}');
  Assert.IsFalse(mProvider.Fetch(GitHubTarget, mTransportRef, 5000, 20, mIssues, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mError);
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://api.github.com/search/issues', 422, '{}');
  Assert.IsFalse(mProvider.Fetch(GitHubTarget, mTransportRef, 5000, 20, mIssues, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError, 'ungültige Abfrage');
  mTransport.FailWith(TAtlasCiFetchError.Timeout);
  Assert.IsFalse(mProvider.Fetch(GitHubTarget, mTransportRef, 5000, 20, mIssues, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Timeout, mError);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  // Ohne Projekt: kein Netzzugriff.
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  Assert.IsFalse(mProvider.Fetch(TAtlasTrackerTarget.Create('github', '', '', ''), mTransportRef, 5000, 20, mIssues,
    mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError);
  Assert.AreEqual(0, Integer(Length(mTransport.Calls)));
end;

procedure TAtlasGitHubTrackerTests.Pages;
var
  mProvider: IAtlasTrackerProvider;
begin
  mProvider := TAtlasGitHubTracker.Create;
  Assert.AreEqual('https://github.com/beispiel/atlas/issues/753', mProvider.IssuePage(GitHubTarget, '#753'));
  Assert.AreEqual('https://github.com/beispiel/atlas/pull/760', mProvider.PullRequestPage(GitHubTarget, 760));
  Assert.AreEqual('', mProvider.IssuePage(GitHubTarget, '#x'));
  Assert.AreEqual('GitHub', mProvider.Caption);
  Assert.AreEqual('assignee:@me state:open', mProvider.DefaultQuery);
end;

{ TAtlasYouTrackTrackerTests }

procedure TAtlasYouTrackTrackerTests.QueryAndUrl;
var
  mTarget: TAtlasTrackerTarget;
begin
  Assert.AreEqual('project: ATL for: me #Unresolved', TAtlasYouTrackApi.FullQuery(YouTrackTarget));
  mTarget := TAtlasTrackerTarget.Create('youtrack', 'https://yt.firma.de', '', 'for: me State: Open');
  Assert.AreEqual('for: me State: Open', TAtlasYouTrackApi.FullQuery(mTarget));
  mTarget := TAtlasTrackerTarget.Create('youtrack', 'https://yt.firma.de', 'Atlas IDE', '');
  Assert.AreEqual('project: {Atlas IDE} for: me #Unresolved', TAtlasYouTrackApi.FullQuery(mTarget));
  Assert.AreEqual('https://beispiel.youtrack.cloud/api/issues?query=project%3A%20ATL%20for%3A%20me%20%23Unresolved' +
    '&fields=idReadable%2CnumberInProject%2Csummary%2CcustomFields%28name%2Cvalue%28name%2Cpresentation%2Clogin' +
    '%2CfullName%2CavatarUrl%29%29%2Cupdated%2Cvotes%2Creporter%28login%29%2Cwatchers%28hasStar%29' +
    '%2Ctags%28id%2Cname%2Ccolor%28background%2Cforeground%29%29&$top=20',
    TAtlasYouTrackApi.IssuesUrl(YouTrackTarget, 20));
end;

procedure TAtlasYouTrackTrackerTests.ParsesIssuesFromFixture;
var
  mIssues: TArray<TAtlasTrackerIssue>;
begin
  Assert.IsTrue(TAtlasYouTrackParse.ParseIssues(Fixture('YouTrack', 'issues.json'), YouTrackTarget.Server, 20,
    mIssues));
  Assert.AreEqual(2, Integer(Length(mIssues)), 'ohne Kennung entfällt');
  Assert.AreEqual('ATL-123', mIssues[0].Key);
  Assert.AreEqual(123, mIssues[0].Number);
  Assert.AreEqual('Tracker im Plugin anbinden', mIssues[0].Title);
  Assert.AreEqual('In Progress', mIssues[0].State);
  Assert.AreEqual('Major', mIssues[0].Priority);
  Assert.AreEqual('Sprint 42', mIssues[0].Sprint);
  Assert.AreEqual('Erika Beispiel', mIssues[0].Assignee, 'Zuständig für die Palette (#1270)');
  Assert.AreEqual('beispiel', mIssues[0].AssigneeLogin, 'für „mir zugewiesen“');
  Assert.AreEqual('anna', mIssues[0].Author, 'Verfasser für die Rechte (#2437)');
  Assert.AreEqual('', mIssues[1].Author);
  Assert.AreEqual(EncodeDateTime(2026, 11, 30, 8, 15, 0, 0), mIssues[0].Updated, 1 / SecsPerDay,
    'zuletzt geändert für „Alle zusammen“ (#2645)');
  Assert.AreEqual(Double(0), Double(mIssues[1].Updated), 'ohne updated unbekannt');
  Assert.AreEqual('ATL-7', mIssues[1].Key);
  Assert.AreEqual('', mIssues[1].Assignee);
  Assert.AreEqual('Offen', mIssues[1].State, 'deutscher Feldname, Wert als presentation');
  Assert.AreEqual('', mIssues[1].Priority);
  Assert.IsFalse(TAtlasYouTrackParse.ParseIssues('{"error":"x"}', YouTrackTarget.Server, 20, mIssues));
end;

procedure TAtlasYouTrackTrackerTests.SearchTellsCreatedAndResolved;
var
  mIssues: TArray<TAtlasTrackerIssue>;
begin
  Assert.IsTrue(TAtlasYouTrackParse.ParseIssues(Fixture('YouTrack', 'issues-similar.json'), '', 10, mIssues));
  Assert.AreEqual(3, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].Resolved);
  Assert.AreEqual('Erledigt', mIssues[0].State);
  Assert.AreEqual(EncodeDateTime(2026, 11, 30, 8, 15, 0, 0), mIssues[0].Created, 1 / SecsPerDay);
  Assert.IsFalse(mIssues[1].Resolved, 'null = offen');
  Assert.IsFalse(mIssues[2].Resolved, 'ohne resolved offen');
  Assert.AreEqual(Double(0), Double(mIssues[2].Created), 'ohne created unbekannt');
end;

procedure TAtlasYouTrackTrackerTests.FetchAndErrors;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mIssues: TArray<TAtlasTrackerIssue>;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://beispiel.youtrack.cloud/api/issues', 200, Fixture('YouTrack', 'issues.json'));
  Assert.IsTrue(mProvider.Fetch(YouTrackTarget, mTransportRef, 5000, 20, mIssues, mError));
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Assert.AreEqual(1, Integer(Length(mTransport.Calls)));
  Assert.AreEqual('https://beispiel.youtrack.cloud', mProvider.ApiServer(YouTrackTarget));
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://beispiel.youtrack.cloud/api/issues', 400, '{"error":"invalid_query"}');
  Assert.IsFalse(mProvider.Fetch(YouTrackTarget, mTransportRef, 5000, 20, mIssues, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  mTransport.FailWith(TAtlasCiFetchError.Network);
  Assert.IsFalse(mProvider.Fetch(YouTrackTarget, mTransportRef, 5000, 20, mIssues, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Network, mError);
end;

procedure TAtlasYouTrackTrackerTests.IssuePage;
var
  mProvider: IAtlasTrackerProvider;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.AreEqual('https://beispiel.youtrack.cloud/issue/ATL-123', mProvider.IssuePage(YouTrackTarget, 'ATL-123'));
  Assert.AreEqual('', mProvider.IssuePage(YouTrackTarget, 'ATL-1/../x'));
  Assert.AreEqual('', mProvider.PullRequestPage(YouTrackTarget, 5));
end;

{ TAtlasCommitHookTests }

procedure TAtlasCommitHookTests.Setup;
begin
  TTrackerTestEnvironment.Install(TAtlasTrackerLocalFiles.Create, nil);
  FDir := TPath.Combine(TPath.GetTempPath, 'atlas-hook-' + IntToStr(Random(1000000)));
  ForceDirectories(FDir);
end;

procedure TAtlasCommitHookTests.TearDown;
begin
  TTrackerTestEnvironment.Uninstall;
  TTestTempFolder.Remove(FDir);
end;

procedure TAtlasCommitHookTests.InstallKeepsForeignHook;
var
  mHooks: string;
begin
  mHooks := TPath.Combine(FDir, 'hooks');
  Assert.AreEqual<TAtlasCommitHookState>(TAtlasCommitHookState.Missing,
    TAtlasCommitHook.State(TTrackerTestEnvironment.Files, mHooks));
  Assert.IsTrue(TAtlasCommitHook.Install(TTrackerTestEnvironment.Files, mHooks, False), 'legt Ordner und Hook an');
  Assert.AreEqual<TAtlasCommitHookState>(TAtlasCommitHookState.Own,
    TAtlasCommitHook.State(TTrackerTestEnvironment.Files, mHooks));
  Assert.IsTrue(TAtlasCommitHook.Install(TTrackerTestEnvironment.Files, mHooks, True), 'eigener wird ersetzt');
  Assert.IsTrue(TAtlasCommitHook.Uninstall(TTrackerTestEnvironment.Files, mHooks));
  Assert.AreEqual<TAtlasCommitHookState>(TAtlasCommitHookState.Missing,
    TAtlasCommitHook.State(TTrackerTestEnvironment.Files, mHooks));
  TFile.WriteAllText(TAtlasCommitPrefix.HookFile(mHooks), '#!/bin/sh' + #10 + 'echo fremd' + #10);
  Assert.AreEqual<TAtlasCommitHookState>(TAtlasCommitHookState.Foreign,
    TAtlasCommitHook.State(TTrackerTestEnvironment.Files, mHooks));
  Assert.IsFalse(TAtlasCommitHook.Install(TTrackerTestEnvironment.Files, mHooks, False), 'fremder Hook bleibt');
  Assert.IsTrue(TAtlasCommitHook.Uninstall(TTrackerTestEnvironment.Files, mHooks));
  Assert.IsTrue(Pos('echo fremd', TFile.ReadAllText(TAtlasCommitPrefix.HookFile(mHooks), TEncoding.UTF8)) > 0);
  Assert.IsFalse(TAtlasCommitHook.Install(TTrackerTestEnvironment.Files, '', False));
end;

procedure TAtlasCommitHookTests.PrefixFileRoundTrip;
begin
  Assert.AreEqual('', TAtlasCommitHook.ReadPrefix(TTrackerTestEnvironment.Files, FDir));
  Assert.IsTrue(TAtlasCommitHook.WritePrefix(TTrackerTestEnvironment.Files, FDir, 'ATL-123 '));
  Assert.AreEqual('ATL-123 ', TAtlasCommitHook.ReadPrefix(TTrackerTestEnvironment.Files, FDir),
    'ohne Zeilenende, Leerzeichen bleibt');
  Assert.AreEqual(Integer(Length('ATL-123 ')), Integer(Length(TFile.ReadAllBytes(TAtlasCommitPrefix.FileOf(FDir)))),
    'ohne BOM');
  TFile.WriteAllText(TAtlasCommitPrefix.FileOf(FDir), 'ATL-7 ', TEncoding.UTF8);
  Assert.AreNotEqual('ATL-7 ', TAtlasCommitHook.ReadPrefix(TTrackerTestEnvironment.Files, FDir),
    'BOM eines Editors zählt mit: neu schreiben');
  Assert.IsTrue(TAtlasCommitHook.WritePrefix(TTrackerTestEnvironment.Files, FDir, 'ATL-7 '));
  Assert.AreEqual('ATL-7 ', TAtlasCommitHook.ReadPrefix(TTrackerTestEnvironment.Files, FDir),
    'neu geschrieben ohne BOM');
  Assert.IsTrue(TAtlasCommitHook.WritePrefix(TTrackerTestEnvironment.Files, FDir, ''));
  Assert.IsFalse(FileExists(TAtlasCommitPrefix.FileOf(FDir)));
  Assert.IsTrue(TAtlasCommitHook.WritePrefix(TTrackerTestEnvironment.Files, FDir, ''), 'ohne Datei ebenso');
  Assert.IsFalse(TAtlasCommitHook.WritePrefix(TTrackerTestEnvironment.Files, '', 'x'));
end;

{ TAtlasTrackerDetailsTests }

procedure TAtlasTrackerDetailsTests.YouTrackDetailsFromFixture;
var
  mDetails: TAtlasTrackerDetails;
begin
  Assert.IsTrue(TAtlasYouTrackParse.ParseDetails(Fixture('YouTrack', 'issue-details.json'), YouTrackTarget, True,
    mDetails));
  Assert.AreEqual('ATL-123', mDetails.Key);
  Assert.AreEqual(123, mDetails.Number);
  Assert.AreEqual('Tracker im Plugin anbinden', mDetails.Title);
  Assert.IsTrue(mDetails.Description.StartsWith('## Ziel'));
  Assert.AreEqual('In Progress', mDetails.State);
  Assert.AreEqual('Major', mDetails.Priority);
  Assert.AreEqual('Feature', mDetails.Kind);
  Assert.AreEqual('Marco B.', mDetails.Assignee, 'Benutzer mit vollem Namen');
  Assert.AreEqual('anna', mDetails.Author, 'Anmeldename des Verfassers (#2437)');
  Assert.AreEqual('anna', mDetails.Issue.Author);
  Assert.AreEqual('Sprint 42', mDetails.Sprint);
  Assert.AreEqual(2, Integer(Length(mDetails.Labels)));
  Assert.AreEqual('ui', mDetails.Labels[1]);
  Assert.IsTrue(Abs(mDetails.Created - UnixToDateTime(1761645649, True)) < 1 / SecsPerDay, 'Millisekunden seit 1970');
  Assert.IsTrue(mDetails.Updated > mDetails.Created);
  // Entfernte Anhänge entfallen; relative Adressen beim Server, fremde Rechner sind extern.
  Assert.AreEqual(2, Integer(Length(mDetails.Attachments)));
  Assert.AreEqual('skizze.png', mDetails.Attachments[0].Name);
  Assert.AreEqual('https://beispiel.youtrack.cloud/api/files/1-2?sign=abc', mDetails.Attachments[0].Url);
  Assert.AreEqual<Int64>(2048, mDetails.Attachments[0].Size);
  Assert.IsFalse(mDetails.Attachments[0].External);
  Assert.AreEqual('fremd.zip', mDetails.Attachments[1].Name);
  Assert.AreEqual<Int64>(-1, mDetails.Attachments[1].Size, 'Größe unbekannt');
  Assert.IsTrue(mDetails.Attachments[1].External);
  Assert.AreEqual(0, mDetails.AttachmentIndex('Skizze.PNG'));
  // Verknüpfungen mit Richtung.
  Assert.AreEqual(2, Integer(Length(mDetails.Links)));
  Assert.AreEqual('ATL-100', mDetails.Links[0].Key);
  Assert.AreEqual('depends on', mDetails.Links[0].Relation);
  Assert.IsTrue(mDetails.Links[0].Local);
  Assert.AreEqual('is required for', mDetails.Links[1].Relation);
  // Gelöschte Kommentare entfallen.
  Assert.IsTrue(mDetails.CommentsLoaded);
  Assert.AreEqual(2, Integer(Length(mDetails.Comments)));
  Assert.AreEqual('Marco B.', mDetails.Comments[0].Author);
  Assert.AreEqual('kollege', mDetails.Comments[1].Author);
  Assert.AreEqual('Zweiter `Code`', mDetails.Comments[1].Text);
end;

procedure TAtlasTrackerDetailsTests.YouTrackWithoutComments;
var
  mDetails: TAtlasTrackerDetails;
begin
  Assert.IsTrue(TAtlasYouTrackParse.ParseDetails(Fixture('YouTrack', 'issue-details.json'), YouTrackTarget, False,
    mDetails));
  Assert.IsFalse(mDetails.CommentsLoaded);
  Assert.AreEqual(0, Integer(Length(mDetails.Comments)));
  Assert.IsFalse(TAtlasYouTrackParse.ParseDetails('{"summary": "ohne Kennung"}', YouTrackTarget, True, mDetails));
  Assert.IsFalse(TAtlasYouTrackParse.ParseDetails('kein JSON', YouTrackTarget, True, mDetails));
end;

procedure TAtlasTrackerDetailsTests.YouTrackUrlAndTransport;
var
  mUrl: string;
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mDetails: TAtlasTrackerDetails;
  mError: TAtlasCiFetchError;
begin
  mUrl := TAtlasYouTrackApi.DetailsUrl(YouTrackTarget, 'ATL-123', False);
  Assert.IsTrue(mUrl.StartsWith('https://beispiel.youtrack.cloud/api/issues/ATL-123?fields='));
  Assert.IsFalse(mUrl.Contains('comments'), 'ohne Kommentare nicht abgefragt');
  Assert.IsTrue(TAtlasYouTrackApi.DetailsUrl(YouTrackTarget, 'ATL-123', True).Contains('comments'));
  Assert.AreEqual('', TAtlasYouTrackApi.DetailsUrl(YouTrackTarget, 'ATL 1/../x', True));
  mProvider := TAtlasYouTrackTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://beispiel.youtrack.cloud/api/issues/ATL-123', 200,
    Fixture('YouTrack', 'issue-details.json'));
  Assert.IsTrue(mProvider.Details(TAtlasTrackerCall.Create(YouTrackTarget, mTransportRef, 5000), 'ATL-123', True,
    mDetails, mError));
  Assert.AreEqual(1, Integer(Length(mTransport.Calls)), 'eine Abfrage samt Kommentaren');
  Assert.AreEqual(mProvider.IssuePage(YouTrackTarget, 'ATL-123'), mDetails.Page);
  Assert.AreEqual(2, Integer(Length(mDetails.Comments)));
end;

procedure TAtlasTrackerDetailsTests.GitHubDetailsFromFixture;
var
  mDetails: TAtlasTrackerDetails;
  mCount: Integer;
begin
  Assert.IsTrue(TAtlasGitHubParse.ParseDetails(Fixture('GitHub', 'issue-details.json'), '', mDetails, mCount));
  Assert.AreEqual('#753', mDetails.Key);
  Assert.AreEqual(753, mDetails.Number);
  Assert.AreEqual('closed (not planned)', mDetails.State);
  Assert.AreEqual(3, Integer(Length(mDetails.Labels)), 'Objekte und Texte');
  Assert.AreEqual('rohtext', mDetails.Labels[2]);
  Assert.AreEqual('xKnockOut, kollege', mDetails.Assignee, 'alle Zuständigen');
  Assert.AreEqual('anna', mDetails.Author, 'Anmeldename des Verfassers (#2437)');
  Assert.AreEqual('v1.2.0', mDetails.Sprint, 'Meilenstein');
  Assert.AreEqual('Feature', mDetails.Kind);
  Assert.AreEqual(2, mCount);
  Assert.IsTrue(Abs(mDetails.Updated - EncodeDateTime(2026, 10, 28, 10, 40, 49, 0)) < 1 / SecsPerDay);
  Assert.IsFalse(TAtlasGitHubParse.ParseDetails('{"title": "ohne Nummer"}', '', mDetails, mCount));
  Assert.AreEqual('https://api.github.com/repos/beispiel/atlas/issues/753',
    TAtlasGitHubApi.IssueApiUrl(GitHubTarget, '#753'));
  Assert.AreEqual('', TAtlasGitHubApi.IssueApiUrl(GitHubTarget, 'abc'));
end;

procedure TAtlasTrackerDetailsTests.GitHubCommentsAndTimeline;
var
  mComments: TArray<TAtlasTrackerComment>;
  mLinks: TArray<TAtlasTrackerLink>;
begin
  Assert.IsTrue(TAtlasGitHubParse.ParseComments(Fixture('GitHub', 'issue-comments.json'), '', mComments));
  Assert.AreEqual(2, Integer(Length(mComments)));
  Assert.AreEqual('xKnockOut', mComments[0].Author);
  Assert.AreEqual('Erster', mComments[0].Text);
  Assert.IsTrue(TAtlasGitHubParse.ParseTimeline(Fixture('GitHub', 'issue-timeline.json'), 'beispiel/atlas', mLinks));
  Assert.AreEqual(2, Integer(Length(mLinks)), 'doppelte und ungültige Verweise entfallen');
  Assert.AreEqual('#760', mLinks[0].Key);
  Assert.AreEqual('pull request', mLinks[0].Relation);
  Assert.IsTrue(mLinks[0].Local);
  Assert.AreEqual('https://github.com/beispiel/atlas/pull/760', mLinks[0].Page);
  Assert.AreEqual('andere/repo#12', mLinks[1].Key);
  Assert.AreEqual('cross-referenced', mLinks[1].Relation);
  Assert.IsFalse(mLinks[1].Local, 'anderes Repository im Browser');
end;

procedure TAtlasTrackerDetailsTests.GitHubDetailsOverTransport;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mDetails: TAtlasTrackerDetails;
  mError: TAtlasCiFetchError;
  mCall: string;
begin
  mProvider := TAtlasGitHubTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  // Längere Anfänge zuerst: Der Transport nimmt den ersten passenden.
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues/753/comments', 200,
    Fixture('GitHub', 'issue-comments.json'));
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues/753/timeline', 200,
    Fixture('GitHub', 'issue-timeline.json'));
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues/753', 200,
    Fixture('GitHub', 'issue-details.json'));
  Assert.IsTrue(mProvider.Details(TAtlasTrackerCall.Create(GitHubTarget, mTransportRef, 5000), '#753', True, mDetails,
    mError));
  // Issue, Kommentare, Zeitleiste; ohne Zusammenfassungen dazu Unteraufgaben, „blocked by“, „blocking“ (#1279).
  Assert.AreEqual(6, Integer(Length(mTransport.Calls)));
  Assert.AreEqual('https://api.github.com/repos/beispiel/atlas/issues/753/comments?per_page=100&page=1',
    mTransport.Calls[1]);
  Assert.AreEqual('https://github.com/beispiel/atlas/issues/753', mDetails.Page);
  Assert.IsTrue(mDetails.CommentsLoaded);
  Assert.AreEqual(2, Integer(Length(mDetails.Comments)));
  Assert.AreEqual(2, Integer(Length(mDetails.Links)));
  // Dateien aus Beschreibung und Kommentaren; andere Links bleiben Links.
  Assert.AreEqual(2, Integer(Length(mDetails.Attachments)));
  Assert.AreEqual('Protokoll.zip', mDetails.Attachments[0].Name);
  Assert.AreEqual('shot.zip', mDetails.Attachments[1].Name);
  Assert.IsTrue(mDetails.Attachments[1].External);
  // Ohne Kommentare: keine Abfrage dafür.
  mTransport.Calls := nil;
  Assert.IsTrue(mProvider.Details(TAtlasTrackerCall.Create(GitHubTarget, mTransportRef, 5000), '#753', False,
    mDetails, mError));
  Assert.IsFalse(mDetails.CommentsLoaded);
  for mCall in mTransport.Calls do
  begin
    Assert.IsFalse(mCall.Contains('/comments'));
  end;
end;

procedure TAtlasTrackerDetailsTests.DetailsErrors;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mDetails: TAtlasTrackerDetails;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitHubTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  Assert.IsFalse(mProvider.Details(TAtlasTrackerCall.Create(GitHubTarget, mTransportRef, 5000), '#1', True, mDetails,
    mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, mError, '404');
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues/2', 410, '{}');
  Assert.IsFalse(mProvider.Details(TAtlasTrackerCall.Create(GitHubTarget, mTransportRef, 5000), '#2', True, mDetails,
    mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, mError, '410: gelöscht');
  Assert.IsFalse(mProvider.Details(TAtlasTrackerCall.Create(GitHubTarget, mTransportRef, 5000), 'abc', True, mDetails,
    mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError, 'ungültige Kennung');
  Assert.IsFalse(mProvider.Details(TAtlasTrackerCall.Create(GitHubTarget, nil, 5000), '#1', True, mDetails, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError, 'ohne Token');
  // Fehler des Transports kommen bei beiden Anbietern unverändert an.
  mTransport.FailWith(TAtlasCiFetchError.Timeout);
  Assert.IsFalse(mProvider.Details(TAtlasTrackerCall.Create(GitHubTarget, mTransportRef, 5000), '#1', True, mDetails,
    mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Timeout, mError, 'GitHub: Zeitüberschreitung');
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.IsFalse(mProvider.Details(TAtlasTrackerCall.Create(YouTrackTarget, mTransportRef, 5000), 'ATL-1', True,
    mDetails, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Timeout, mError, 'YouTrack: Zeitüberschreitung');
end;

type
  /// <summary>Wie TFakeTransport, schreibt aber auch (IAtlasCiSend) und merkt sich Methode, Adresse und Inhalt.
  /// </summary>
  TFakeSendTransport = class(TFakeTransport, IAtlasCiSend)
  public
    SendStatus: Integer;
    SendFail: TAtlasCiFetchError;
    Method: string;
    Url: string;
    Body: string;
    constructor Create;
    function Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer; out AResponse: TAtlasCiResponse):
      Boolean;
  end;

{ TFakeSendTransport }

constructor TFakeSendTransport.Create;
begin
  inherited Create;
  SendStatus := 200;
end;

function TFakeSendTransport.Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer;
  out AResponse: TAtlasCiResponse): Boolean;
begin
  Method := AMethod;
  Url := AUrl;
  Body := ABody;
  AResponse := TAtlasCiResponse.Failed(SendFail);
  AResponse.Text := '{}';
  AResponse.Status := SendStatus;
  Result := SendFail = TAtlasCiFetchError.None;
end;

{ TAtlasTrackerDescriptionsTests }

procedure TAtlasTrackerDescriptionsTests.GitHubParseAndJson;
var
  mText: string;
begin
  Assert.IsTrue(TAtlasGitHubParse.ParseBody('{"number":7,"body":"- [ ] a\r\n- [x] b"}', mText));
  Assert.AreEqual('- [ ] a'#13#10'- [x] b', mText, 'Zeilenenden bleiben');
  Assert.IsTrue(TAtlasGitHubParse.ParseBody('{"number":7,"body":null}', mText), 'ohne Beschreibung');
  Assert.AreEqual('', mText);
  Assert.IsFalse(TAtlasGitHubParse.ParseBody('{"body":"x"}', mText), 'kein Issue');
  Assert.IsFalse(TAtlasGitHubParse.ParseBody('kein JSON', mText));
  Assert.AreEqual('{"body":"- [x] a\r\n\"b\""}', TAtlasGitHubApi.BodyJson('- [x] a'#13#10'"b"'));
end;

procedure TAtlasTrackerDescriptionsTests.GitHubReadAndWrite;
var
  mTransport: TFakeSendTransport;
  mTransportRef: IAtlasCiTransport;
  mEditor: IAtlasTrackerDescriptions;
  mText: string;
  mError: TAtlasCiFetchError;
begin
  mEditor := TAtlasGitHubTracker.Create;
  mTransport := TFakeSendTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/issues/753', 200,
    '{"number":753,"body":"- [ ] a"}');
  Assert.IsTrue(mEditor.Description(GitHubTarget, mTransportRef, '#753', 5000, mText, mError));
  Assert.AreEqual('- [ ] a', mText);
  Assert.IsTrue(mEditor.UpdateDescription(GitHubTarget, mTransportRef, '#753', '- [x] a', 5000, mError));
  Assert.AreEqual('PATCH', mTransport.Method);
  Assert.AreEqual('https://api.github.com/repos/beispiel/atlas/issues/753', mTransport.Url);
  Assert.AreEqual('{"body":"- [x] a"}', mTransport.Body);
end;

procedure TAtlasTrackerDescriptionsTests.YouTrackParseUrlAndJson;
var
  mText: string;
begin
  Assert.AreEqual('https://beispiel.youtrack.cloud/api/issues/ATL-131?fields=idReadable%2Cdescription',
    TAtlasYouTrackApi.IssueUrl(YouTrackTarget, 'ATL-131', 'idReadable,description'));
  Assert.AreEqual('', TAtlasYouTrackApi.IssueUrl(YouTrackTarget, 'ATL 131', 'idReadable'), 'ungültige Kennung');
  Assert.IsTrue(TAtlasYouTrackParse.ParseDescription('{"idReadable":"ATL-131","description":"* [x] a\nb"}',
    mText));
  Assert.AreEqual('* [x] a'#10'b', mText);
  Assert.IsTrue(TAtlasYouTrackParse.ParseDescription('{"idReadable":"ATL-131","description":null}', mText));
  Assert.AreEqual('', mText);
  Assert.IsFalse(TAtlasYouTrackParse.ParseDescription('{"description":"x"}', mText), 'kein Issue');
  Assert.AreEqual('{"description":"1. [ ] a"}', TAtlasYouTrackBodies.DescriptionJson('1. [ ] a'));
end;

procedure TAtlasTrackerDescriptionsTests.YouTrackReadAndWrite;
var
  mTransport: TFakeSendTransport;
  mTransportRef: IAtlasCiTransport;
  mEditor: IAtlasTrackerDescriptions;
  mText: string;
  mError: TAtlasCiFetchError;
begin
  mEditor := TAtlasYouTrackTracker.Create;
  mTransport := TFakeSendTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://beispiel.youtrack.cloud/api/issues/ATL-131?fields=idReadable%2Cdescription', 200,
    '{"idReadable":"ATL-131","description":"- [ ] a"}');
  Assert.IsTrue(mEditor.Description(YouTrackTarget, mTransportRef, 'ATL-131', 5000, mText, mError));
  Assert.AreEqual('- [ ] a', mText);
  Assert.IsTrue(mEditor.UpdateDescription(YouTrackTarget, mTransportRef, 'ATL-131', '- [x] a', 5000, mError));
  Assert.AreEqual('POST', mTransport.Method);
  Assert.AreEqual('https://beispiel.youtrack.cloud/api/issues/ATL-131?fields=idReadable', mTransport.Url);
  Assert.AreEqual('{"description":"- [x] a"}', mTransport.Body);
end;

procedure TAtlasTrackerDescriptionsTests.WriteErrors;
var
  mTransport: TFakeSendTransport;
  mTransportRef: IAtlasCiTransport;
  mReadOnly: TFakeTransport;
  mReadOnlyRef: IAtlasCiTransport;
  mEditor: IAtlasTrackerDescriptions;
  mText: string;
  mError: TAtlasCiFetchError;
begin
  mEditor := TAtlasGitHubTracker.Create;
  mTransport := TFakeSendTransport.Create;
  mTransportRef := mTransport;
  // Kein Schreibrecht: 403 heißt Unauthorized.
  mTransport.SendStatus := 403;
  Assert.IsFalse(mEditor.UpdateDescription(GitHubTarget, mTransportRef, '#753', 'x', 5000, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mError);
  // Transport lehnt ab (ohne Token, anderer Server).
  mTransport.SendStatus := 200;
  mTransport.SendFail := TAtlasCiFetchError.Unauthorized;
  Assert.IsFalse(mEditor.UpdateDescription(GitHubTarget, mTransportRef, '#753', 'x', 5000, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mError);
  // Transport ohne IAtlasCiSend: nicht einstellbar.
  mReadOnly := TFakeTransport.Create;
  mReadOnlyRef := mReadOnly;
  Assert.IsFalse(mEditor.UpdateDescription(GitHubTarget, mReadOnlyRef, '#753', 'x', 5000, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError);
  // Lesen: unbekanntes Issue, zu lange Beschreibung.
  Assert.IsFalse(mEditor.Description(GitHubTarget, mReadOnlyRef, '#9', 5000, mText, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, mError);
  mReadOnly.Answer('https://api.github.com/repos/beispiel/atlas/issues/8', 200,
    '{"number":8,"body":"' + StringOfChar('a', TAtlasTrackerDetails.cMaxDescription + 1) + '"}');
  Assert.IsFalse(mEditor.Description(GitHubTarget, mReadOnlyRef, '#8', 5000, mText, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  Assert.AreEqual('', mText);
end;

{ TAtlasTrackerLinkProviderTests }

const
  cYouTrackApi = 'https://beispiel.youtrack.cloud/api/';
  cGitHubIssues = 'https://api.github.com/repos/beispiel/atlas/issues';

function LinkOf(const ADetails: TAtlasTrackerDetails; const AKey: string): TAtlasTrackerLink;
var
  mLink: TAtlasTrackerLink;
begin
  for mLink in ADetails.Links do
  begin
    if mLink.Key = AKey then
    begin
      Exit(mLink);
    end;
  end;
  raise Exception.Create(AKey + ' fehlt');
end;

{ TAtlasTrackerLinkProviderTests }

procedure TAtlasTrackerLinkProviderTests.YouTrackLinksEnglish;
var
  mDetails: TAtlasTrackerDetails;
  mDone, mTotal: Integer;
  mBlockers: TArray<TAtlasTrackerLink>;
begin
  Assert.IsTrue(TAtlasYouTrackParse.ParseDetails(Fixture('YouTrack', 'issue-links-en.json'), YouTrackTarget, False,
    mDetails));
  Assert.AreEqual(9, Integer(Length(mDetails.Links)));
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.DependsOn,
    LinkOf(mDetails, 'ATL-129').Kind, 'Depend, INWARD');
  Assert.AreEqual('depends on', LinkOf(mDetails, 'ATL-129').Relation);
  Assert.AreEqual('In Progress', LinkOf(mDetails, 'ATL-129').State, 'Feld State');
  Assert.IsTrue(LinkOf(mDetails, 'ATL-129').StateKnown);
  Assert.IsFalse(LinkOf(mDetails, 'ATL-129').Resolved, 'resolved null');
  Assert.IsTrue(LinkOf(mDetails, 'ATL-128').Resolved);
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.Blocks,
    LinkOf(mDetails, 'ATL-140').Kind, 'Depend, OUTWARD');
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.Subtask, LinkOf(mDetails, 'ATL-131').Kind);
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.Parent, LinkOf(mDetails, 'ATL-100').Kind);
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.Duplicates, LinkOf(mDetails, 'ATL-90').Kind);
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.Relates, LinkOf(mDetails, 'ATL-77').Kind);
  Assert.IsTrue(TAtlasTrackerLinks.Progress(mDetails.Links, mDone, mTotal));
  Assert.AreEqual('2/3', TAtlasTrackerLinks.ProgressText(mDone, mTotal));
  mBlockers := TAtlasTrackerLinks.WarnOnStart(True, mDetails);
  Assert.AreEqual(1, Integer(Length(mBlockers)));
  Assert.AreEqual('ATL-129', mBlockers[0].Key);
  Assert.IsTrue(TAtlasTrackerLinks.Locked(mDetails));
  // Älteres Fixture ohne resolved: Zustand unbekannt, keine Warnung; vertauschte Beschriftungen.
  Assert.IsTrue(TAtlasYouTrackParse.ParseDetails(Fixture('YouTrack', 'issue-details.json'), YouTrackTarget, False,
    mDetails));
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.DependsOn, LinkOf(mDetails, 'ATL-100').Kind);
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.Blocks, LinkOf(mDetails, 'ATL-130').Kind);
  Assert.IsFalse(LinkOf(mDetails, 'ATL-100').StateKnown);
  Assert.IsFalse(TAtlasTrackerLinks.Locked(mDetails));
end;

procedure TAtlasTrackerLinkProviderTests.YouTrackLinksGerman;
var
  mDetails: TAtlasTrackerDetails;
begin
  Assert.IsTrue(TAtlasYouTrackParse.ParseDetails(Fixture('YouTrack', 'issue-links-de.json'), YouTrackTarget, False,
    mDetails));
  Assert.AreEqual(7, Integer(Length(mDetails.Links)));
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.DependsOn, LinkOf(mDetails, 'ATL-129').Kind);
  Assert.AreEqual('hängt ab von', LinkOf(mDetails, 'ATL-129').Relation, 'Beschriftung der Oberfläche');
  Assert.AreEqual('In Bearbeitung', LinkOf(mDetails, 'ATL-129').State, 'Feld Zustand');
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.Blocks,
    LinkOf(mDetails, 'ATL-140').Kind, 'eigener Name, deutsche Wendung');
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.Subtask, LinkOf(mDetails, 'ATL-131').Kind);
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.Subtask, LinkOf(mDetails, 'ATL-133').Kind);
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.DependsOn,
    LinkOf(mDetails, 'ATL-150').Kind, 'vertauschte Beschriftungen');
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.Duplicates, LinkOf(mDetails, 'ATL-90').Kind);
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.Relates, LinkOf(mDetails, 'ATL-77').Kind);
  Assert.AreEqual(2, Integer(Length(TAtlasTrackerLinks.OpenBlockers(mDetails.Links))), 'ATL-129 und ATL-150');
end;

procedure TAtlasTrackerLinkProviderTests.YouTrackLinkTypes;
var
  mTypes, mId: string;
begin
  mTypes := Fixture('YouTrack', 'issue-link-types.json');
  // Bekannte Namen gehen vor („Requirement“ steht davor).
  Assert.IsTrue(TAtlasYouTrackParse.ParseLinkType(mTypes, TAtlasTrackerLinkKind.DependsOn, mId));
  Assert.AreEqual('80-1t', mId, 'Issue im Pfad ist das Ziel von „is required for“');
  Assert.IsTrue(TAtlasYouTrackParse.ParseLinkType(mTypes, TAtlasTrackerLinkKind.Blocks, mId));
  Assert.AreEqual('80-1s', mId);
  Assert.IsTrue(TAtlasYouTrackParse.ParseLinkType(mTypes, TAtlasTrackerLinkKind.Subtask, mId));
  Assert.AreEqual('80-3s', mId);
  Assert.IsTrue(TAtlasYouTrackParse.ParseLinkType(mTypes, TAtlasTrackerLinkKind.Parent, mId));
  Assert.AreEqual('80-3t', mId);
  // Ohne Depend: eigener Typ mit passenden Beschriftungen.
  Assert.IsTrue(TAtlasYouTrackParse.ParseLinkType('[{"id": "80-9", "name": "Requirement", ' +
    '"sourceToTarget": "is required for", "targetToSource": "depends on"}]', TAtlasTrackerLinkKind.DependsOn, mId));
  Assert.AreEqual('80-9t', mId);
  Assert.IsFalse(TAtlasYouTrackParse.ParseLinkType('[{"id": "80-0", "name": "Relates"}]',
    TAtlasTrackerLinkKind.Subtask, mId));
  Assert.AreEqual('', mId);
  Assert.IsFalse(TAtlasYouTrackParse.ParseLinkType('kein JSON', TAtlasTrackerLinkKind.Subtask, mId));
  Assert.AreEqual('https://beispiel.youtrack.cloud/api/issueLinkTypes?fields=' +
    'id%2Cname%2ClocalizedName%2CsourceToTarget%2ClocalizedSourceToTarget%2CtargetToSource%2C' +
    'localizedTargetToSource%2Caggregation', TAtlasYouTrackApi.LinkTypesUrl(YouTrackTarget));
end;

procedure TAtlasTrackerLinkProviderTests.YouTrackLinkPhrases;

  function Phrases(const AJson: string; AKind: TAtlasTrackerLinkKind): string;
  begin
    Result := string.Join('|', TAtlasYouTrackParse.ParseLinkPhrases(AJson, AKind));
  end;

begin
  Assert.AreEqual('depends on', Phrases(Fixture('YouTrack', 'issue-link-types.json'), TAtlasTrackerLinkKind.DependsOn));
  Assert.AreEqual('ist abhängig von|depends on', Phrases(
    '[{"id":"80-0","name":"Relates","sourceToTarget":"relates to"},' +
    '{"id":"80-1","name":"Depend","sourceToTarget":"is required for","targetToSource":"depends on",' +
    '"localizedSourceToTarget":"ist erforderlich für","localizedTargetToSource":"ist abhängig von"}]',
    TAtlasTrackerLinkKind.DependsOn));
  Assert.AreEqual('depends on', Phrases('[{"id":"81-2","name":"Blocker","sourceToTarget":"depends on",' +
    '"targetToSource":"is required for","localizedSourceToTarget":"Depends on","localizedTargetToSource":null}]',
    TAtlasTrackerLinkKind.DependsOn).ToLower, 'vertauschte Seiten, gleicher Text');
  Assert.AreEqual('', Phrases('[{"id":"80-0","name":"Relates"}]', TAtlasTrackerLinkKind.DependsOn));
  Assert.AreEqual('', Phrases('<html>', TAtlasTrackerLinkKind.DependsOn));
end;

procedure TAtlasTrackerLinkProviderTests.YouTrackCreateSubtaskRequests;
var
  mTransport: TFakePostTransport;
  mTransportRef: IAtlasCiTransport;
  mWriter: IAtlasTrackerLinkWriter;
  mKey: string;
  mError: TAtlasCiFetchError;
begin
  mWriter := TAtlasYouTrackTracker.Create;
  mTransport := TFakePostTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cYouTrackApi + 'issues/ATL-130?', 200, '{"id": "2-130", "project": {"id": "0-1"}}');
  mTransport.Answer(cYouTrackApi + 'issueLinkTypes', 200, Fixture('YouTrack', 'issue-link-types.json'));
  mTransport.AnswerPost(cYouTrackApi + 'issues?', 200, '{"idReadable": "ATL-134"}');
  mTransport.AnswerPost(cYouTrackApi + 'issues/ATL-130/links/', 200, '{"id": "80-3s"}');
  Assert.IsTrue(mWriter.CreateSubtask(TAtlasTrackerCall.Create(YouTrackTarget, mTransportRef, 5000), 'ATL-130',
    ' Baum ', 'Text', mKey, mError));
  Assert.AreEqual('ATL-134', mKey);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual(2, Integer(Length(mTransport.Posts)));
  Assert.AreEqual('POST', mTransport.Methods[0]);
  Assert.AreEqual('POST', mTransport.Methods[0]);
  Assert.AreEqual(cYouTrackApi + 'issues?fields=idReadable', mTransport.Posts[0]);
  Assert.AreEqual('{"project":{"id":"0-1"},"summary":"Baum","description":"Text"}', mTransport.Bodies[0]);
  Assert.AreEqual(cYouTrackApi + 'issues/ATL-130/links/80-3s/issues?fields=id', mTransport.Posts[1]);
  Assert.AreEqual('{"idReadable":"ATL-134"}', mTransport.Bodies[1]);
  // Ohne Subtask-Typ entsteht kein loses Issue.
  mTransport := TFakePostTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cYouTrackApi + 'issues/ATL-130?', 200, '{"id": "2-130", "project": {"id": "0-1"}}');
  mTransport.Answer(cYouTrackApi + 'issueLinkTypes', 200, '[{"id": "80-0", "name": "Relates"}]');
  Assert.IsFalse(mWriter.CreateSubtask(TAtlasTrackerCall.Create(YouTrackTarget, mTransportRef, 5000), 'ATL-130',
    'Baum', '', mKey, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  Assert.AreEqual(0, Integer(Length(mTransport.Posts)));
end;

procedure TAtlasTrackerLinkProviderTests.YouTrackAddLinkRequests;
var
  mTransport: TFakePostTransport;
  mTransportRef: IAtlasCiTransport;
  mWriter: IAtlasTrackerLinkWriter;
  mError: TAtlasCiFetchError;
begin
  mWriter := TAtlasYouTrackTracker.Create;
  mTransport := TFakePostTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cYouTrackApi + 'issueLinkTypes', 200, Fixture('YouTrack', 'issue-link-types.json'));
  mTransport.AnswerPost(cYouTrackApi + 'issues/', 200, '{}');
  Assert.IsTrue(mWriter.AddLink(TAtlasTrackerCall.Create(YouTrackTarget, mTransportRef, 5000), 'ATL-130',
    TAtlasTrackerLinkKind.DependsOn, 'ATL-129', mError));
  Assert.AreEqual(cYouTrackApi + 'issues/ATL-130/links/80-1t/issues?fields=id', mTransport.Posts[0]);
  Assert.AreEqual('{"idReadable":"ATL-129"}', mTransport.Bodies[0]);
  Assert.IsTrue(mWriter.AddLink(TAtlasTrackerCall.Create(YouTrackTarget, mTransportRef, 5000), 'ATL-130',
    TAtlasTrackerLinkKind.Blocks, 'ATL-140', mError));
  Assert.AreEqual(cYouTrackApi + 'issues/ATL-130/links/80-1s/issues?fields=id', mTransport.Posts[1]);
  Assert.AreEqual('{"idReadable":"ATL-140"}', mTransport.Bodies[1]);
  // Abgelehnt vom Server.
  mTransport := TFakePostTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cYouTrackApi + 'issueLinkTypes', 200, Fixture('YouTrack', 'issue-link-types.json'));
  mTransport.AnswerPost(cYouTrackApi + 'issues/', 403, '{"error": "forbidden"}');
  Assert.IsFalse(mWriter.AddLink(TAtlasTrackerCall.Create(YouTrackTarget, mTransportRef, 5000), 'ATL-130',
    TAtlasTrackerLinkKind.DependsOn, 'ATL-129', mError));
  Assert.AreNotEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
end;

procedure TAtlasTrackerLinkProviderTests.GitHubRelationsFromFixtures;
var
  mSummary: TAtlasGitHubLinkSummary;
  mLinks, mExisting: TArray<TAtlasTrackerLink>;
  mLink: TAtlasTrackerLink;
  mIssue: TJSONObject;
begin
  mIssue := TJsonRead.ParseObject('{"issue_dependencies_summary":{"blocked_by":0,"total_blocked_by":2}}');
  try
    Assert.AreEqual(0, TAtlasGitHubParse.BlockedBy(mIssue), 'erledigte Blocker zählen nicht');
    mIssue.RemovePair('issue_dependencies_summary').Free;
    Assert.AreEqual(-1, TAtlasGitHubParse.BlockedBy(mIssue), 'ohne Angabe unbekannt');
  finally
    mIssue.Free;
  end;
  mSummary := TAtlasGitHubParse.ParseLinkSummary(Fixture('GitHub', 'issue-links-summary.json'));
  Assert.AreEqual(3, mSummary.SubIssues);
  Assert.AreEqual(1, mSummary.BlockedBy);
  Assert.AreEqual(0, mSummary.Blocking);
  mSummary := TAtlasGitHubParse.ParseLinkSummary(Fixture('GitHub', 'issue-details.json'));
  Assert.AreEqual(-1, mSummary.SubIssues, 'ältere Server: unbekannt');
  Assert.AreEqual(-1, mSummary.BlockedBy);
  Assert.IsTrue(TAtlasGitHubParse.ParseRelated(Fixture('GitHub', 'issue-sub-issues.json'), 'beispiel/atlas',
    TAtlasTrackerLinkKind.Subtask, mLinks));
  Assert.AreEqual(3, Integer(Length(mLinks)), 'ohne Nummer und Nicht-Objekte entfallen');
  Assert.AreEqual('#761', mLinks[0].Key);
  Assert.IsTrue(mLinks[0].Local);
  Assert.IsTrue(mLinks[0].Resolved);
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.Subtask, mLinks[0].Kind);
  Assert.AreEqual('sub-issue', mLinks[0].Relation);
  Assert.AreEqual('andere/repo#12', mLinks[2].Key);
  Assert.IsFalse(mLinks[2].Local);
  Assert.IsFalse(mLinks[2].Resolved);
  Assert.AreEqual('https://github.com/andere/repo/issues/12', mLinks[2].Page);
  Assert.IsFalse(TAtlasGitHubParse.ParseRelated('{}', 'beispiel/atlas', TAtlasTrackerLinkKind.Subtask, mLinks));
  // Eine Erwähnung weicht der genaueren Art; dieselbe Art nicht doppelt.
  mLink := Default(TAtlasTrackerLink);
  mLink.Key := '#761';
  mLink.Kind := TAtlasTrackerLinkKind.Mentioned;
  mExisting := TArray<TAtlasTrackerLink>.Create(mLink);
  mLink.Key := '#900';
  mLink.Kind := TAtlasTrackerLinkKind.PullRequest;
  mExisting := mExisting + [mLink];
  Assert.IsTrue(TAtlasGitHubParse.ParseRelated(Fixture('GitHub', 'issue-sub-issues.json'), 'beispiel/atlas',
    TAtlasTrackerLinkKind.Subtask, mLinks));
  TAtlasGitHubParse.MergeLinks(mExisting, mLinks);
  TAtlasGitHubParse.MergeLinks(mExisting, mLinks);
  Assert.AreEqual(4, Integer(Length(mExisting)));
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.Subtask,
    mExisting[0].Kind, 'an der Stelle der Erwähnung');
  Assert.AreEqual<Int64>(1753, TAtlasGitHubParse.ParseIssueId(Fixture('GitHub', 'issue-links-summary.json')));
  Assert.AreEqual<Int64>(0, TAtlasGitHubParse.ParseIssueId('{"number": 1}'));
end;

procedure TAtlasTrackerLinkProviderTests.GitHubDetailsWithRelations;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mDetails: TAtlasTrackerDetails;
  mError: TAtlasCiFetchError;
  mDone, mTotal: Integer;
  mCall: string;
begin
  mProvider := TAtlasGitHubTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cGitHubIssues + '/753/timeline', 200, Fixture('GitHub', 'issue-timeline.json'));
  mTransport.Answer(cGitHubIssues + '/753/sub_issues', 200, Fixture('GitHub', 'issue-sub-issues.json'));
  mTransport.Answer(cGitHubIssues + '/753/dependencies/blocked_by', 200, Fixture('GitHub', 'issue-blocked-by.json'));
  mTransport.Answer(cGitHubIssues + '/753', 200, Fixture('GitHub', 'issue-links-summary.json'));
  Assert.IsTrue(mProvider.Details(TAtlasTrackerCall.Create(GitHubTarget, mTransportRef, 5000), '#753', True, mDetails,
    mError));
  // Issue (ohne Kommentare), Zeitleiste, Unteraufgaben, „blocked by“; „blocking“ meldet 0 und wird nicht
  // gefragt, mit „blocked by“ gelten keine Abhängigkeiten aus dem Text.
  Assert.AreEqual(4, Integer(Length(mTransport.Calls)));
  for mCall in mTransport.Calls do
  begin
    Assert.IsFalse(mCall.Contains('/dependencies/blocking'), mCall);
  end;
  Assert.AreEqual(5, Integer(Length(mDetails.Links)));
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.Subtask,
    LinkOf(mDetails, 'andere/repo#12').Kind, 'Erwähnung ersetzt');
  Assert.IsTrue(TAtlasTrackerLinks.Progress(mDetails.Links, mDone, mTotal));
  Assert.AreEqual('2/3', TAtlasTrackerLinks.ProgressText(mDone, mTotal));
  Assert.AreEqual(1, Integer(Length(TAtlasTrackerLinks.OpenBlockers(mDetails.Links))));
  Assert.AreEqual('#760', TAtlasTrackerLinks.OpenBlockers(mDetails.Links)[0].Key);
end;

procedure TAtlasTrackerLinkProviderTests.GitHubTextDependencies;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mDetails: TAtlasTrackerDetails;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitHubTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cGitHubIssues + '/753/timeline', 200, '[]');
  mTransport.Answer(cGitHubIssues + '/753', 200, '{"number": 753, "title": "x", "state": "open", ' +
    '"body": "Requires: #700, #753\nDie Arbeit depends on #701.", "sub_issues_summary": {"total": 0}, ' +
    '"issue_dependencies_summary": {"total_blocked_by": 0, "total_blocking": 0}}');
  mTransport.Answer(cGitHubIssues + '/700', 200, '{"number": 700, "title": "Basis", "state": "closed"}');
  Assert.IsTrue(mProvider.Details(TAtlasTrackerCall.Create(GitHubTarget, mTransportRef, 5000), '#753', True, mDetails,
    mError));
  // Issue (ohne Kommentare), Zeitleiste, dann je Nummer aus dem Text (nicht das Issue selbst).
  Assert.AreEqual(4, Integer(Length(mTransport.Calls)));
  Assert.AreEqual(2, Integer(Length(mDetails.Links)));
  Assert.AreEqual('#700', mDetails.Links[0].Key);
  Assert.AreEqual<TAtlasTrackerLinkKind>(TAtlasTrackerLinkKind.DependsOn, mDetails.Links[0].Kind);
  Assert.AreEqual('Basis', mDetails.Links[0].Title);
  Assert.IsTrue(mDetails.Links[0].StateKnown);
  Assert.IsTrue(mDetails.Links[0].Resolved);
  Assert.AreEqual('#701', mDetails.Links[1].Key);
  Assert.IsFalse(mDetails.Links[1].StateKnown, '404: Zustand unbekannt');
  Assert.AreEqual('https://github.com/beispiel/atlas/issues/701', mDetails.Links[1].Page);
  Assert.IsFalse(TAtlasTrackerLinks.Locked(mDetails), 'unbekannt warnt nicht');
end;

procedure TAtlasTrackerLinkProviderTests.GitHubCreateSubtaskRequests;
var
  mTransport: TFakePostTransport;
  mTransportRef: IAtlasCiTransport;
  mWriter: IAtlasTrackerLinkWriter;
  mKey: string;
  mError: TAtlasCiFetchError;
begin
  mWriter := TAtlasGitHubTracker.Create;
  mTransport := TFakePostTransport.Create;
  mTransportRef := mTransport;
  // Längere Anfänge zuerst.
  mTransport.AnswerPost(cGitHubIssues + '/753/sub_issues', 201, '{}');
  mTransport.AnswerPost(cGitHubIssues, 201, '{"id": 9001, "number": 770}');
  Assert.IsTrue(mWriter.CreateSubtask(TAtlasTrackerCall.Create(GitHubTarget, mTransportRef, 5000), '#753', 'Baum',
    'Text', mKey, mError));
  Assert.AreEqual('#770', mKey);
  Assert.AreEqual(2, Integer(Length(mTransport.Posts)));
  Assert.AreEqual('POST', mTransport.Methods[0]);
  Assert.AreEqual('POST', mTransport.Methods[0]);
  Assert.AreEqual(cGitHubIssues, mTransport.Posts[0]);
  Assert.AreEqual('{"title":"Baum","body":"Text"}', mTransport.Bodies[0]);
  Assert.AreEqual(cGitHubIssues + '/753/sub_issues', mTransport.Posts[1]);
  Assert.AreEqual('{"sub_issue_id":9001}', mTransport.Bodies[1]);
  // Angelegt, aber nicht verknüpft: Kennung bleibt für die Meldung.
  mTransport := TFakePostTransport.Create;
  mTransportRef := mTransport;
  mTransport.AnswerPost(cGitHubIssues + '/753/sub_issues', 422, '{}');
  mTransport.AnswerPost(cGitHubIssues, 201, '{"id": 9002, "number": 771}');
  Assert.IsFalse(mWriter.CreateSubtask(TAtlasTrackerCall.Create(GitHubTarget, mTransportRef, 5000), '#753', 'Baum',
    '', mKey, mError));
  Assert.AreEqual('#771', mKey);
  Assert.AreEqual('{"title":"Baum"}', mTransport.Bodies[0], 'ohne Beschreibung kein body');
end;

procedure TAtlasTrackerLinkProviderTests.GitHubAddLinkRequests;
var
  mTransport: TFakePostTransport;
  mTransportRef: IAtlasCiTransport;
  mWriter: IAtlasTrackerLinkWriter;
  mError: TAtlasCiFetchError;
begin
  mWriter := TAtlasGitHubTracker.Create;
  mTransport := TFakePostTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(cGitHubIssues + '/760', 200, '{"id": 2760, "number": 760}');
  mTransport.Answer(cGitHubIssues + '/753', 200, '{"id": 1753, "number": 753}');
  mTransport.AnswerPost(cGitHubIssues, 201, '{}');
  // #753 hängt ab von #760: #753 wird von #760 blockiert.
  Assert.IsTrue(mWriter.AddLink(TAtlasTrackerCall.Create(GitHubTarget, mTransportRef, 5000), '#753',
    TAtlasTrackerLinkKind.DependsOn, '#760', mError));
  Assert.AreEqual(cGitHubIssues + '/753/dependencies/blocked_by', mTransport.Posts[0]);
  Assert.AreEqual('{"issue_id":2760}', mTransport.Bodies[0]);
  // #753 blockiert #760.
  Assert.IsTrue(mWriter.AddLink(TAtlasTrackerCall.Create(GitHubTarget, mTransportRef, 5000), '#753',
    TAtlasTrackerLinkKind.Blocks, '#760', mError));
  Assert.AreEqual(cGitHubIssues + '/760/dependencies/blocked_by', mTransport.Posts[1]);
  Assert.AreEqual('{"issue_id":1753}', mTransport.Bodies[1]);
  // Unbekanntes Issue: kein POST.
  Assert.IsFalse(mWriter.AddLink(TAtlasTrackerCall.Create(GitHubTarget, mTransportRef, 5000), '#753',
    TAtlasTrackerLinkKind.DependsOn, '#999', mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, mError);
  Assert.AreEqual(2, Integer(Length(mTransport.Posts)));
end;

procedure TAtlasTrackerLinkProviderTests.WritesRefused;
var
  mReader: TFakeTransport;
  mReaderRef: IAtlasCiTransport;
  mTransport: TFakePostTransport;
  mTransportRef: IAtlasCiTransport;
  mWriter: IAtlasTrackerLinkWriter;
  mKey: string;
  mError: TAtlasCiFetchError;
begin
  mReader := TFakeTransport.Create;
  mReaderRef := mReader;
  mWriter := TAtlasGitHubTracker.Create;
  Assert.IsFalse(mWriter.CreateSubtask(TAtlasTrackerCall.Create(GitHubTarget, mReaderRef, 5000), '#753', 'Baum', '',
    mKey, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError, 'Transport kann nicht schreiben');
  mTransport := TFakePostTransport.Create;
  mTransportRef := mTransport;
  Assert.IsFalse(mWriter.CreateSubtask(TAtlasTrackerCall.Create(GitHubTarget, mTransportRef, 5000), '#753', '  ', '',
    mKey, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError, 'ohne Titel');
  Assert.IsFalse(mWriter.AddLink(TAtlasTrackerCall.Create(GitHubTarget, mTransportRef, 5000), '#753',
    TAtlasTrackerLinkKind.Relates, '#760', mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError, 'nur „hängt ab von“ und „blockiert“');
  Assert.IsFalse(mWriter.AddLink(TAtlasTrackerCall.Create(GitHubTarget, mTransportRef, 5000), '#753',
    TAtlasTrackerLinkKind.DependsOn, '#753', mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError, 'nicht mit sich selbst');
  mWriter := TAtlasYouTrackTracker.Create;
  Assert.IsFalse(mWriter.AddLink(TAtlasTrackerCall.Create(YouTrackTarget, mTransportRef, 5000), 'ATL-130',
    TAtlasTrackerLinkKind.Blocks, 'atl-130', mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  Assert.IsFalse(mWriter.CreateSubtask(TAtlasTrackerCall.Create(YouTrackTarget, mReaderRef, 5000), 'ATL-130', 'Baum',
    '', mKey, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError);
  Assert.AreEqual(0, Integer(Length(mTransport.Posts)));
  Assert.AreEqual(0, Integer(Length(mTransport.Calls)));
end;

{ TAtlasTrackerDevelopmentTests }

procedure TAtlasTrackerDevelopmentTests.GitHubPullsOfIssue;
var
  mPulls: TArray<TAtlasGitHubPull>;
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mDevelopment: TAtlasTrackerDevelopment;
  mError: TAtlasCiFetchError;
  mUrl: string;
begin
  Assert.IsTrue(TAtlasGitHubParse.ParsePulls(Fixture('GitHub', 'pulls-all.json'), mPulls));
  Assert.AreEqual(5, Integer(Length(mPulls)));
  Assert.IsTrue(TAtlasGitHubParse.PullRefersTo(mPulls[0], 1269), 'Branch feature/1269-…');
  Assert.IsTrue(TAtlasGitHubParse.PullRefersTo(mPulls[1], 1269), 'Closes #1269');
  Assert.IsTrue(TAtlasGitHubParse.PullRefersTo(mPulls[2], 1269), '„#1269“ im Titel');
  Assert.IsFalse(TAtlasGitHubParse.PullMentions(mPulls[2], 1269),
    'für „Meine Issues“ zählt der Titel allein nicht');
  Assert.IsFalse(TAtlasGitHubParse.PullRefersTo(mPulls[3], 1269), '#12690 und Erwähnung im Text zählen nicht');
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Open, TAtlasGitHubParse.PullState(mPulls[0]));
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Merged, TAtlasGitHubParse.PullState(mPulls[1]));
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Closed, TAtlasGitHubParse.PullState(mPulls[2]));
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Draft, TAtlasGitHubParse.PullState(mPulls[4]));
  Assert.IsTrue(Abs(mPulls[0].Updated - EncodeDateTime(2026, 10, 28, 12, 0, 0, 0)) < 1 / SecsPerDay);

  mUrl := TAtlasGitHubApi.AllPullsUrl(GitHubTarget);
  Assert.AreEqual('https://api.github.com/repos/beispiel/atlas/pulls?state=all&per_page=100&sort=updated' +
    '&direction=desc', mUrl);
  mProvider := TAtlasGitHubTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(mUrl, 200, Fixture('GitHub', 'pulls-all.json'));
  mTransport.Answer(TAtlasGitHubApi.CheckRunsUrl(GitHubTarget, StringOfChar('a', 40)), 200,
    Fixture('GitHub', 'check-runs.json'));
  mTransport.Answer(TAtlasGitHubApi.CheckRunsUrl(GitHubTarget, StringOfChar('b', 40)), 200,
    Fixture('GitHub', 'check-runs-empty.json'));
  mTransport.Answer(TAtlasGitHubApi.StatusUrl(GitHubTarget, StringOfChar('b', 40)), 200,
    Fixture('GitHub', 'status.json'));
  Assert.IsTrue(mProvider.Development(GitHubTarget, mTransportRef, '#1269', 5000, mDevelopment, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual(4, Integer(Length(mDevelopment.Pulls)));
  Assert.AreEqual(1300, mDevelopment.Pulls[0].Number);
  Assert.AreEqual('feature/1269-reiter-entwicklung', mDevelopment.Pulls[0].Branch);
  Assert.AreEqual('https://github.com/beispiel/atlas/pull/1300', mDevelopment.Pulls[0].Page);
  Assert.AreEqual<TAtlasTrackerChecks>(TAtlasTrackerChecks.Failure, mDevelopment.Pulls[0].Checks, 'Check Runs');
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Merged, mDevelopment.Pulls[1].State);
  Assert.AreEqual<TAtlasTrackerChecks>(TAtlasTrackerChecks.Success,
    mDevelopment.Pulls[1].Checks, 'ohne Check Runs der Status');
  Assert.AreEqual<TAtlasTrackerChecks>(TAtlasTrackerChecks.Unknown, mDevelopment.Pulls[2].Checks, 'ohne Ampel');
  Assert.AreEqual(1287, mDevelopment.Pulls[3].Number);
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Draft, mDevelopment.Pulls[3].State);
  Assert.AreEqual(0, Integer(Length(mDevelopment.Changes)), 'GitHub liefert keine VCS-Änderungen');
  // Eine Liste, dann je PR Check Runs und ohne Ergebnis der Status (bei 1295, 1290 und 1287).
  Assert.AreEqual(mUrl, mTransport.Calls[0]);
  Assert.AreEqual(1 + 4 + 3, Integer(Length(mTransport.Calls)));
end;

procedure TAtlasTrackerDevelopmentTests.GitHubDevelopmentErrors;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mDevelopment: TAtlasTrackerDevelopment;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitHubTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  Assert.IsFalse(mProvider.Development(GitHubTarget, mTransportRef, 'abc', 5000, mDevelopment, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError, 'ungültige Kennung');
  Assert.IsFalse(mProvider.Development(GitHubTarget, nil, '#1', 5000, mDevelopment, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError, 'ohne Token');
  Assert.AreEqual(0, Integer(Length(mTransport.Calls)));
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/pulls', 401, '{}');
  Assert.IsFalse(mProvider.Development(GitHubTarget, mTransportRef, '#1', 5000, mDevelopment, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mError);
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://api.github.com/repos/beispiel/atlas/pulls', 200, '{"kein": "Array"}');
  Assert.IsFalse(mProvider.Development(GitHubTarget, mTransportRef, '#1', 5000, mDevelopment, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  mTransport.FailWith(TAtlasCiFetchError.Timeout);
  Assert.IsFalse(mProvider.Development(GitHubTarget, mTransportRef, '#1', 5000, mDevelopment, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Timeout, mError);
end;

procedure TAtlasTrackerDevelopmentTests.YouTrackVcsChanges;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mDevelopment: TAtlasTrackerDevelopment;
  mError: TAtlasCiFetchError;
  mUrl: string;
begin
  mUrl := 'https://beispiel.youtrack.cloud/api/issues/ATL-123/vcsChanges?fields=';
  mProvider := TAtlasYouTrackTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer(mUrl, 200, Fixture('YouTrack', 'vcs-changes.json'));
  Assert.IsTrue(mProvider.Development(YouTrackTarget, mTransportRef, 'ATL-123', 5000, mDevelopment, mError));
  Assert.AreEqual(2, Integer(Length(mDevelopment.Changes)), 'leere Einträge entfallen');
  Assert.AreEqual('1a2b3c4d', mDevelopment.Changes[0].Version, 'neueste zuerst');
  Assert.AreEqual('anna', mDevelopment.Changes[0].Author, 'ohne vollen Namen die Anmeldung');
  Assert.AreEqual('ATL-123 Tracker angebunden', mDevelopment.Changes[1].Text, 'erste Zeile');
  Assert.AreEqual('Marco B.', mDevelopment.Changes[1].Author);
  Assert.IsTrue(Abs(mDevelopment.Changes[1].Date - UnixToDateTime(1761600000, True)) < 1 / SecsPerDay);
  Assert.AreEqual(0, Integer(Length(mDevelopment.Pulls)));
  Assert.AreEqual('', mDevelopment.PullSource, 'ohne Pull Requests keine Quelle');
  // Ohne VCS-Anbindung (404): leer, kein Fehler.
  Assert.IsTrue(mProvider.Development(YouTrackTarget, mTransportRef, 'ATL-9', 5000, mDevelopment, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual(0, Integer(Length(mDevelopment.Changes)));
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://beispiel.youtrack.cloud/api/issues/', 401, '{}');
  Assert.IsFalse(mProvider.Development(YouTrackTarget, mTransportRef, 'ATL-123', 5000, mDevelopment, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mError);
end;

procedure TAtlasTrackerDevelopmentTests.YouTrackPullsNameSource;
var
  mTransport: TFakeTransport;
  mTransportRef: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mDevelopment: TAtlasTrackerDevelopment;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  mTransport := TFakeTransport.Create;
  mTransportRef := mTransport;
  mTransport.Answer('https://beispiel.youtrack.cloud/api/issues/ATL-123/vcsChanges?fields=', 200,
    Fixture('YouTrack', 'vcs-changes-pulls.json'));
  Assert.IsTrue(mProvider.Development(YouTrackTarget, mTransportRef, 'ATL-123', 5000, mDevelopment, mError));
  Assert.AreEqual(1, Integer(Length(mDevelopment.Pulls)));
  Assert.AreEqual('YouTrack', mDevelopment.PullSource);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerTargetTests);
  TDUnitX.RegisterTestFixture(TAtlasTrackerNamingTests);
  TDUnitX.RegisterTestFixture(TAtlasGitHubTrackerTests);
  TDUnitX.RegisterTestFixture(TAtlasYouTrackTrackerTests);
  TDUnitX.RegisterTestFixture(TAtlasTrackerDetailsTests);
  TDUnitX.RegisterTestFixture(TAtlasTrackerDescriptionsTests);
  TDUnitX.RegisterTestFixture(TAtlasTrackerLinkProviderTests);
  TDUnitX.RegisterTestFixture(TAtlasTrackerDevelopmentTests);
  TDUnitX.RegisterTestFixture(TAtlasCommitHookTests);

end.
