/// <summary>Tests der Ableitung von Adresse und Job aus „origin“ (#1435).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.CiRepository.Tests;

// Repository beim CI-Anbieter aus der Versionsverwaltung (#1435) ohne IDE: Zerlegen der Adresse von origin,
// Ergänzen von Adresse und Job, nur beim erwarteten Rechner.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasCiRepository.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCiRepositoryTests = class
  public
    /// <summary>Rechner und Pfad aus https-, ssh- und scp-Adressen.</summary>
    [Test]
    [TestCase('https', 'https://github.com/Firma/Kasse.git,github.com,Firma/Kasse')]
    [TestCase('Anmeldung und Port', 'https://ich@Git.Firma.de:8443/team/sub/kasse/,git.firma.de,team/sub/kasse')]
    [TestCase('git@', 'git@github.com:firma/kasse.git,github.com,firma/kasse')]
    [TestCase('ssh', 'ssh://git@gitlab.com:22/firma/kasse.git,gitlab.com,firma/kasse')]
    [TestCase('ssh über 443', 'ssh://git@ssh.github.com:443/firma/kasse.git,github.com,firma/kasse')]
    procedure SplitsOrigin(const AUrl, AHost, APath: string);
    /// <summary>Lokale Pfade und andere Texte geben nichts.</summary>
    [Test]
    [TestCase('Ordner', 'C:\Repos\kasse')]
    [TestCase('ohne Pfad', 'https://github.com/')]
    [TestCase('Datei', 'file:///srv/git/kasse.git')]
    procedure RejectsOtherTexts(const AUrl: string);
    /// <summary>Ohne Abschnitt ci: Anbieter der Einstellungen, Repository und Branch der Arbeitskopie.</summary>
    [Test]
    procedure CompletesWithoutTeamFile;
    /// <summary>Nur der Workflow in .atlas: Repository aus origin davor.</summary>
    [Test]
    procedure CompletesWorkflowOfGitHub;
    /// <summary>Selbst gehostet: Rechner von ci.url, sein Pfad gehört nicht zum Projekt.</summary>
    [Test]
    procedure CompletesJobOfOwnServer;
    /// <summary>Fremde Rechner und Anbieter ohne Repository bleiben unberührt.</summary>
    [Test]
    procedure KeepsForeignHostsAndOtherProviders;
    /// <summary>Was in .atlas steht, geht vor.</summary>
    [Test]
    procedure KeepsWhatTeamFileNames;
  end;

implementation

uses
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Tracker.Issues.Internals.CiRepository;

const
  cGitHubOrigin = 'git@github.com:firma/kasse.git';

/// <summary>Abschnitt ci mit den drei Angaben.</summary>
function TeamCi(const AProvider, AUrl, AJob: string): TAtlasTeamCi;
begin
  Result := Default(TAtlasTeamCi);
  Result.Provider := AProvider;
  Result.Url := AUrl;
  Result.Job := AJob;
end;

{ TAtlasCiRepositoryTests }

procedure TAtlasCiRepositoryTests.SplitsOrigin(const AUrl, AHost, APath: string);
var
  mHost, mPath: string;
begin
  Assert.IsTrue(TAtlasCiRepository.Split(AUrl, mHost, mPath));
  Assert.AreEqual(AHost, mHost);
  Assert.AreEqual(APath, mPath);
end;

procedure TAtlasCiRepositoryTests.RejectsOtherTexts(const AUrl: string);
var
  mHost, mPath: string;
begin
  Assert.IsFalse(TAtlasCiRepository.Split(AUrl, mHost, mPath));
  Assert.AreEqual('', mHost);
  Assert.AreEqual('', mPath);
  Assert.IsFalse(TAtlasCiRepository.Split('', mHost, mPath), 'ohne origin');
end;

procedure TAtlasCiRepositoryTests.CompletesWithoutTeamFile;
var
  mCi: TAtlasTeamCi;
begin
  Assert.IsTrue(TAtlasCiRepository.NeedsOrigin(TeamCi('', '', ''), 'github'));
  mCi := TAtlasCiRepository.Completed(TeamCi('', '', ''), 'github', cGitHubOrigin);
  Assert.AreEqual('github', mCi.Provider);
  Assert.AreEqual('https://github.com', mCi.Url);
  Assert.AreEqual('firma/kasse', mCi.Job);
  Assert.IsTrue(mCi.Multibranch, 'Branch der Arbeitskopie');
  mCi := TAtlasCiRepository.Completed(TeamCi('gitlab', '', ''), 'jenkins', 'https://gitlab.com/firma/team/kasse');
  Assert.AreEqual('https://gitlab.com', mCi.Url);
  Assert.AreEqual('firma/team/kasse', mCi.Job);
  Assert.IsFalse(mCi.Multibranch, 'der Abschnitt bestimmt es');
end;

procedure TAtlasCiRepositoryTests.CompletesWorkflowOfGitHub;
var
  mCi: TAtlasTeamCi;
begin
  Assert.IsTrue(TAtlasCiRepository.NeedsOrigin(TeamCi('github', 'https://github.com', 'ci.yml'), 'jenkins'));
  mCi := TAtlasCiRepository.Completed(TeamCi('github', '', 'ci.yml'), 'jenkins', cGitHubOrigin);
  Assert.AreEqual('https://github.com', mCi.Url);
  Assert.AreEqual('firma/kasse/ci.yml', mCi.Job);
  // GitLab kennt keine Workflows; ein Projekt darf dort eine Nummer sein.
  Assert.IsFalse(TAtlasCiRepository.NeedsOrigin(TeamCi('gitlab', 'https://gitlab.com', '278964'), 'jenkins'));
end;

procedure TAtlasCiRepositoryTests.CompletesJobOfOwnServer;
var
  mCi: TAtlasTeamCi;
begin
  mCi := TAtlasCiRepository.Completed(TeamCi('gitlab', 'https://git.firma.de/gitlab', ''), 'jenkins',
    'https://git.firma.de/gitlab/team/kasse.git');
  Assert.AreEqual('https://git.firma.de/gitlab', mCi.Url);
  Assert.AreEqual('team/kasse', mCi.Job);
  mCi := TAtlasCiRepository.Completed(TeamCi('github', 'https://GHE.firma.de', ''), 'jenkins',
    'git@ghe.firma.de:team/kasse.git');
  Assert.AreEqual('team/kasse', mCi.Job);
end;

procedure TAtlasCiRepositoryTests.KeepsForeignHostsAndOtherProviders;
var
  mCi: TAtlasTeamCi;
begin
  mCi := TAtlasCiRepository.Completed(TeamCi('github', '', ''), 'jenkins', 'https://git.firma.de/team/kasse');
  Assert.AreEqual('', mCi.Url, 'fremder Rechner wird nicht gefragt');
  Assert.AreEqual('', mCi.Job);
  mCi := TAtlasCiRepository.Completed(TeamCi('gitlab', 'https://git.firma.de', ''), 'jenkins', cGitHubOrigin);
  Assert.AreEqual('', mCi.Job);
  Assert.IsFalse(TAtlasCiRepository.NeedsOrigin(TeamCi('', '', ''), 'jenkins'));
  Assert.IsFalse(TAtlasCiRepository.NeedsOrigin(TeamCi('teamcity', '', ''), 'github'));
  mCi := TAtlasCiRepository.Completed(TeamCi('', '', ''), 'jenkins', cGitHubOrigin);
  Assert.AreEqual('jenkins', mCi.Provider);
  Assert.AreEqual('', mCi.Url);
end;

procedure TAtlasCiRepositoryTests.KeepsWhatTeamFileNames;
var
  mCi: TAtlasTeamCi;
begin
  Assert.IsFalse(TAtlasCiRepository.NeedsOrigin(TeamCi('github', 'https://github.com', 'a/b'), 'jenkins'));
  mCi := TAtlasCiRepository.Completed(TeamCi('github', '', 'andere/kasse'), 'jenkins', cGitHubOrigin);
  Assert.AreEqual('https://github.com', mCi.Url, 'ohne Adresse github.com');
  Assert.AreEqual('andere/kasse', mCi.Job);
  mCi := TAtlasCiRepository.Completed(TeamCi('github', '', 'andere/kasse'), 'jenkins', '');
  Assert.AreEqual('https://github.com', mCi.Url, 'auch ohne Arbeitskopie');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCiRepositoryTests);

end.
