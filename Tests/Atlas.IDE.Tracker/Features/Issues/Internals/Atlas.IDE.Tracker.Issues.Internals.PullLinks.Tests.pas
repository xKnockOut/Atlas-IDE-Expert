/// <summary>Tests für Adressen von Pull Requests aus der Antwort eines Trackers (#2456).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.PullLinks.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Welche Adresse ein Link wird, bekannte Server, Nummer und Vergleich.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerPullLinksTests = class
  public
    /// <summary>https auf einen bekannten Server bleibt, wie es ist.</summary>
    [Test]
    [TestCase('GitHub', 'https://github.com/acme/app/pull/12')]
    [TestCase('GitLab', 'https://gitlab.com/acme/app/-/merge_requests/3')]
    [TestCase('Bitbucket', 'https://bitbucket.org/acme/app/pull-requests/7?w=1#x')]
    [TestCase('Groß geschrieben', 'HTTPS://GitHub.com/Acme/App/pull/12')]
    [TestCase('Eigener Server mit Port', 'https://git.firma.example:8443/acme/app/pull/12')]
    [TestCase('Nur der Server', 'https://github.com')]
    procedure SafePageAccepts(const AUrl: string);
    /// <summary>Alles andere wird kein Link.</summary>
    [Test]
    [TestCase('http', 'http://github.com/acme/app/pull/12')]
    [TestCase('Benutzer', 'https://user@github.com/acme/app/pull/12')]
    [TestCase('Rechner hinter @', 'https://github.com@evil.example/acme/app/pull/12')]
    [TestCase('Rechner als Vorsilbe', 'https://github.com.evil.example/acme/app/pull/12')]
    [TestCase('Unterdomäne', 'https://gist.github.com/acme')]
    [TestCase('Fremder Port', 'https://github.com:8443/acme/app/pull/12')]
    [TestCase('Rechner im Pfad', 'https://evil.example/github.com/pull/12')]
    [TestCase('Rückstrich', 'https://github.com\@evil.example/acme')]
    [TestCase('Rückstrich im Pfad', 'https://github.com/acme\app')]
    [TestCase('Skript', 'javascript:alert(1)')]
    [TestCase('Datei', 'file:///C:/Windows/notepad.exe')]
    [TestCase('Anführungszeichen', 'https://github.com/acme"x')]
    [TestCase('Anführungszeichen am Ende', 'https://github.com/acme"')]
    [TestCase('Hochkomma', 'https://github.com/acme''x')]
    [TestCase('Spitze Klammer', 'https://github.com/<b>')]
    [TestCase('Gravis', 'https://github.com/acme`x')]
    procedure SafePageRejects(const AUrl: string);
    /// <summary>Leere und überlange Adressen, Zeilenumbruch, Leerzeichen und Umlaute werden kein Link.</summary>
    [Test]
    procedure SafePageRejectsBlanksAndLength;
    /// <summary>Ohne bekannte Server gibt es keinen Link.</summary>
    [Test]
    procedure SafePageNeedsServer;
    /// <summary>Drei öffentliche Server, dazu eigene nur mit https und einmal.</summary>
    [Test]
    procedure ServersOnlyHttpsWithoutDuplicates;
    /// <summary>Fremde Adresse: Die Zeile bleibt, der Link entfällt; die Eingabe bleibt unverändert.</summary>
    [Test]
    procedure CheckedClearsForeignPages;
    /// <summary>Von Atlas gebildete Seiten (GitHub Enterprise über http) bleiben ungeprüft.</summary>
    [Test]
    procedure CheckedLeavesOwnPages;
    /// <summary>Nummer aus der Adresse; 0, wenn keine da ist.</summary>
    [Test]
    [TestCase('GitHub', 'https://github.com/acme/app/pull/12,12')]
    [TestCase('GitLab', 'https://gitlab.com/acme/app/-/merge_requests/3,3')]
    [TestCase('Bitbucket', 'https://bitbucket.org/acme/app/pull-requests/7,7')]
    [TestCase('Unterseite', 'https://github.com/acme/app/pull/12/files,12')]
    [TestCase('Groß geschrieben', 'https://github.com/acme/app/PULL/12,12')]
    [TestCase('Repository heißt pull', 'https://github.com/pull/pull/pull/12,12')]
    [TestCase('Projekt bei GitLab heißt pull', 'https://gitlab.com/acme/pull/-/merge_requests/12,12')]
    [TestCase('Gruppe pull, Projekt 12', 'https://gitlab.com/pull/12/-/merge_requests/3,3')]
    [TestCase('Besitzer bei Bitbucket heißt pull', 'https://bitbucket.org/pull/app/pull-requests/7,7')]
    [TestCase('Projekt heißt merge_requests', 'https://github.com/merge_requests/app/pull/5,5')]
    [TestCase('Neun Stellen', 'https://github.com/acme/app/pull/123456789,123456789')]
    [TestCase('Zehn Stellen', 'https://github.com/acme/app/pull/1234567890,0')]
    [TestCase('Buchstaben', 'https://github.com/acme/app/pull/abc,0')]
    [TestCase('Ohne Muster', 'https://github.com/acme/app/issues/12,0')]
    [TestCase('Leer', ',0')]
    procedure NumberOf(const AUrl: string; AExpected: Integer);
    /// <summary>Groß-/Kleinschreibung, „/“ am Ende und Leerraum zählen beim Vergleich nicht.</summary>
    [Test]
    procedure MergeKeyIgnoresCaseAndTrailingSlash;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.PullLinks;

/// <summary>Ziel eines Trackers unter AUrl.</summary>
function TargetOf(const AUrl: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('youtrack', AUrl, 'ATL', '');
end;

/// <summary>Bekannte Server der Tests: die öffentlichen, der Tracker und ein eigener mit Port.</summary>
function KnownServers: TArray<string>;
begin
  Result := TAtlasTrackerPullLinks.Servers(TargetOf('https://tracker.example/youtrack'),
    TArray<TAtlasTrackerTarget>.Create(TargetOf('https://git.firma.example:8443')));
end;

/// <summary>Entwicklung mit einem Pull Request auf APage aus der Quelle ASource.</summary>
function DevelopmentOf(const ASource, APage: string): TAtlasTrackerDevelopment;
begin
  Result := TAtlasTrackerDevelopment.Empty;
  Result.PullSource := ASource;
  SetLength(Result.Pulls, 1);
  Result.Pulls[0] := Default(TAtlasTrackerPull);
  Result.Pulls[0].Title := 'Belege drucken';
  Result.Pulls[0].Page := APage;
end;

{ TAtlasTrackerPullLinksTests }

procedure TAtlasTrackerPullLinksTests.SafePageAccepts(const AUrl: string);
begin
  Assert.AreEqual(AUrl, TAtlasTrackerPullLinks.SafePage(AUrl, KnownServers));
end;

procedure TAtlasTrackerPullLinksTests.SafePageRejects(const AUrl: string);
begin
  Assert.AreEqual('', TAtlasTrackerPullLinks.SafePage(AUrl, KnownServers));
end;

procedure TAtlasTrackerPullLinksTests.SafePageRejectsBlanksAndLength;
var
  mLong: string;
begin
  Assert.AreEqual('', TAtlasTrackerPullLinks.SafePage('', KnownServers));
  Assert.AreEqual('', TAtlasTrackerPullLinks.SafePage('https://github.com/a'#13#10'b', KnownServers));
  Assert.AreEqual('', TAtlasTrackerPullLinks.SafePage('https://github.com/a b', KnownServers));
  Assert.AreEqual('', TAtlasTrackerPullLinks.SafePage('https://github.com/gr'#$00F6'e', KnownServers));
  mLong := 'https://github.com/' + StringOfChar(Char('a'), TAtlasTrackerPullLinks.cMaxUrl - 19);
  Assert.AreEqual(TAtlasTrackerPullLinks.cMaxUrl, Integer(Length(mLong)));
  Assert.AreEqual(mLong, TAtlasTrackerPullLinks.SafePage(mLong, KnownServers));
  Assert.AreEqual('', TAtlasTrackerPullLinks.SafePage(mLong + 'a', KnownServers));
end;

procedure TAtlasTrackerPullLinksTests.SafePageNeedsServer;
begin
  Assert.AreEqual('', TAtlasTrackerPullLinks.SafePage('https://github.com/acme/app/pull/12', nil));
end;

procedure TAtlasTrackerPullLinksTests.ServersOnlyHttpsWithoutDuplicates;
var
  mServers: TArray<string>;
begin
  mServers := TAtlasTrackerPullLinks.Servers(TargetOf('https://Tracker.example/youtrack'),
    TArray<TAtlasTrackerTarget>.Create(TargetOf('https://tracker.example'), TargetOf('http://intern.example'),
    TargetOf('https://GitHub.com'), TargetOf(''), TargetOf('https://git.firma.example:8443/x')));
  Assert.AreEqual('https://github.com https://gitlab.com https://bitbucket.org https://tracker.example ' +
    'https://git.firma.example:8443', string.Join(' ', mServers));
end;

procedure TAtlasTrackerPullLinksTests.CheckedClearsForeignPages;
var
  mDevelopment, mChecked: TAtlasTrackerDevelopment;
begin
  mDevelopment := DevelopmentOf('YouTrack', 'https://evil.example/acme/app/pull/12');
  mChecked := TAtlasTrackerPullLinks.Checked(mDevelopment, KnownServers);
  Assert.AreEqual(1, Integer(Length(mChecked.Pulls)));
  Assert.AreEqual('Belege drucken', mChecked.Pulls[0].Title);
  Assert.AreEqual('', mChecked.Pulls[0].Page);
  Assert.AreEqual('https://evil.example/acme/app/pull/12', mDevelopment.Pulls[0].Page, 'Eingabe');
  mChecked := TAtlasTrackerPullLinks.Checked(DevelopmentOf('YouTrack', 'https://github.com/a/b/pull/1'),
    KnownServers);
  Assert.AreEqual('https://github.com/a/b/pull/1', mChecked.Pulls[0].Page, 'bekannter Server');
end;

procedure TAtlasTrackerPullLinksTests.CheckedLeavesOwnPages;
begin
  Assert.AreEqual('http://github.firma.example/a/b/pull/1', TAtlasTrackerPullLinks.Checked(
    DevelopmentOf('', 'http://github.firma.example/a/b/pull/1'), KnownServers).Pulls[0].Page);
end;

procedure TAtlasTrackerPullLinksTests.NumberOf(const AUrl: string; AExpected: Integer);
begin
  Assert.AreEqual(AExpected, TAtlasTrackerPullLinks.NumberOf(AUrl));
end;

procedure TAtlasTrackerPullLinksTests.MergeKeyIgnoresCaseAndTrailingSlash;
begin
  Assert.AreEqual('https://github.com/a/b/pull/1',
    TAtlasTrackerPullLinks.MergeKey(' https://GitHub.com/A/b/pull/1// '));
  Assert.AreEqual('', TAtlasTrackerPullLinks.MergeKey(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerPullLinksTests);

end.
