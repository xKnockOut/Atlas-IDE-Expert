/// <summary>Tests der Abfragen aus Package-URLs (#3616).</summary>
unit Atlas.Common.Sbom.Internals.PackageUrl.Tests;

// Tests von Atlas.Common.Sbom.Internals.PackageUrl (#3616): Welche Abfrage bei OSV.dev aus einer Package-URL wird, was davon
// hinausgeht und welche nicht zu beantworten sind.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TSbomPackageUrl.</summary>
  [TestFixture]
  TSbomPackageUrlTests = class
  public
    /// <summary>pkg:github, pkg:gitlab und pkg:bitbucket werden zur Git-Abfrage; mit und ohne v zählt der Tag.
    /// </summary>
    [Test]
    procedure RepositoriesBecomeGitLookups;
    /// <summary>Nennt die Package-URL den Tag mit v, zählt er auch ohne; andere Tags gelten nur so, wie sie sind.
    /// </summary>
    [Test]
    procedure TagsAreAcceptedWithAndWithoutV;
    /// <summary>GitLab kennt Untergruppen, GitHub und Bitbucket nur Besitzer und Name.</summary>
    [Test]
    procedure OnlyGitLabHasSubgroups;
    /// <summary>Qualifier, Unterpfad, %XX, Großschreibung, .git und // hinter pkg: stören nicht.</summary>
    [Test]
    procedure PartsAreReadCleanly;
    /// <summary>Ohne Repository, mit fremden Zeichen, anderem Host oder einem Commit als Fassung: keine Abfrage.
    /// </summary>
    [Test]
    procedure UnreadableRepositoriesAreNotAsked;
    /// <summary>Paketregister gehen als Package-URL hinaus, ohne Unterpfad und Qualifier außer distro.</summary>
    [Test]
    procedure RegistriesAreAskedWithoutQualifiers;
    /// <summary>Julia nur mit uuid (#4353): Ohne sie lehnt OSV.dev die Anfrage ab.</summary>
    [Test]
    procedure JuliaIsAskedWithItsUuid;
    /// <summary>Alpine nie (#4353), andere Distributionen mit apk wie Wolfi schon.</summary>
    [Test]
    procedure AlpineIsNotAsked;
    /// <summary>Arten ohne Einträge bei OSV.dev und Texte, die keine Package-URL sind, werden nicht gefragt.</summary>
    [Test]
    procedure OtherKindsAreNotAsked;
    /// <summary>Die Fassung kommt vor Qualifier und Unterpfad, mit %XX, wo nötig; eine vorhandene bleibt.</summary>
    [Test]
    procedure VersionIsAddedOnce;
    /// <summary>Art und Host für die Meldung.</summary>
    [Test]
    procedure KindAndHost;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Internals.PackageUrl;

/// <summary>Schlüssel der einen Abfrage zu APurl; '' ohne Abfrage.</summary>
function KeyOf(const APurl: string): string;
var
  mLookups: TArray<TSbomLookup>;
begin
  Result := '';
  mLookups := TSbomPackageUrl.Lookups(APurl);
  if mLookups <> nil then
  begin
    Assert.AreEqual(1, Integer(Length(mLookups)), APurl);
    Result := mLookups[0].Key;
  end;
end;

{ TSbomPackageUrlTests }

procedure TSbomPackageUrlTests.RepositoriesBecomeGitLookups;
begin
  Assert.AreEqual('https://github.com/pyscripter/synedit@2.1.6|v2.1.6', KeyOf('pkg:github/pyscripter/synedit@2.1.6'));
  Assert.AreEqual('https://gitlab.com/libtiff/libtiff@4.5.0|v4.5.0', KeyOf('pkg:gitlab/libtiff/libtiff@4.5.0'));
  Assert.AreEqual('https://bitbucket.org/a/b@1|v1', KeyOf('pkg:bitbucket/a/b@1'));
end;

procedure TSbomPackageUrlTests.TagsAreAcceptedWithAndWithoutV;
begin
  Assert.AreEqual('https://github.com/madler/zlib@v1.3.1|1.3.1', KeyOf('pkg:github/madler/zlib@v1.3.1'));
  Assert.AreEqual('https://github.com/curl/curl@curl-8_4_0', KeyOf('pkg:github/curl/curl@curl-8_4_0'));
  Assert.AreEqual('https://github.com/a/b@version-1', KeyOf('pkg:github/a/b@version-1'));
  Assert.AreEqual('https://github.com/a/b@release/1.0', KeyOf('pkg:github/a/b@release%2F1.0'));
end;

procedure TSbomPackageUrlTests.OnlyGitLabHasSubgroups;
begin
  Assert.AreEqual('https://gitlab.com/g/s/p@1|v1', KeyOf('pkg:gitlab/g/s/p@1'));
  Assert.AreEqual('https://gitlab.com/g/s/p@1|v1', KeyOf('pkg:gitlab/g%2Fs/p@1'));
  Assert.AreEqual('', KeyOf('pkg:github/a/b/c@1'));
  Assert.AreEqual('', KeyOf('pkg:bitbucket/a/b/c@1'));
end;

procedure TSbomPackageUrlTests.PartsAreReadCleanly;
const
  cKey = 'https://github.com/davegamble/cjson@1.7.17|v1.7.17';
begin
  Assert.AreEqual(cKey, KeyOf('pkg:github/DaveGamble/cJSON@1.7.17?arch=x86&vcs_url=git%40host#tests/unity'));
  Assert.AreEqual(cKey, KeyOf('PKG:GitHub/DaveGamble/cJSON@1.7.17#a?b=c@d'));
  Assert.AreEqual(cKey, KeyOf('pkg://github/DaveGamble/%63JSON.git@1.7.17'));
  Assert.AreEqual(cKey, KeyOf('pkg:github/DaveGamble/cJSON@1.7.17?repository_url=https://github.com/DaveGamble/cJSON'));
end;

procedure TSbomPackageUrlTests.UnreadableRepositoriesAreNotAsked;
const
  cPurls: array[0..11] of string = ('pkg:github/synedit@1', 'pkg:github@1', 'pkg:github/a/b', 'pkg:github/a//b@1',
    'pkg:github/a/../b@1', 'pkg:github/a b/c@1', 'pkg:github/a/b%20c@1', 'pkg:github/a/b%FF@1',
    'pkg:github/a/b@1?repository_url=https://git.firma.example', 'pkg:github/a/b@244fd47e07d1004f0aed9c',
    'pkg:github/a/b@da39a3ee5e6b4b0d3255bfef95601890afd80709', 'pkg:github/a/b@1%00');
var
  mPurl: string;
begin
  for mPurl in cPurls do
  begin
    Assert.AreEqual('', KeyOf(mPurl), mPurl);
  end;
  Assert.AreEqual('https://github.com/a/b@20231201|v20231201', KeyOf('pkg:github/a/b@20231201'), 'Datum, kein Commit');
end;

procedure TSbomPackageUrlTests.RegistriesAreAskedWithoutQualifiers;
begin
  Assert.AreEqual('pkg:nuget/Newtonsoft.Json@12.0.1',
    KeyOf('pkg:nuget/Newtonsoft.Json@12.0.1?repository_url=https://nuget.firma.example/v3#lib'));
  Assert.AreEqual('pkg:deb/debian/curl@7.74.0-1.3?distro=debian-11',
    KeyOf('pkg:deb/debian/curl@7.74.0-1.3?arch=source&distro=debian-11'));
  Assert.AreEqual('pkg:npm/%40angular/core@17.0.1', KeyOf('pkg:npm/%40angular/core@17.0.1'));
end;

procedure TSbomPackageUrlTests.JuliaIsAskedWithItsUuid;
const
  cUuid = '?uuid=cd3eb016-35fb-5094-929b-558a96fad6f3';
begin
  Assert.AreEqual('pkg:julia/HTTP@1.0.0' + cUuid, KeyOf('pkg:julia/HTTP@1.0.0' + cUuid));
  Assert.AreEqual('pkg:julia/HTTP@1.0.0' + cUuid,
    KeyOf('pkg:julia/HTTP@1.0.0' + cUuid + '&repository_url=https://julia.firma.example#src'));
  Assert.AreEqual('', KeyOf('pkg:julia/HTTP@1.0.0'));
  Assert.AreEqual('', KeyOf('pkg:julia/HTTP@1.0.0?uuid='));
end;

procedure TSbomPackageUrlTests.AlpineIsNotAsked;
begin
  Assert.AreEqual('', KeyOf('pkg:apk/alpine/openssl@3.1.0-r0?distro=alpine-3.18'));
  Assert.AreEqual('', KeyOf('pkg:apk/Alpine/openssl@3.1.0-r0'));
  Assert.AreEqual('pkg:apk/wolfi/openssl@3.1.0-r0', KeyOf('pkg:apk/wolfi/openssl@3.1.0-r0?arch=x86_64'));
end;

procedure TSbomPackageUrlTests.OtherKindsAreNotAsked;
begin
  Assert.AreEqual('', KeyOf('pkg:generic/zeos@7.3'));
  Assert.AreEqual('', KeyOf('pkg:conan/zlib@1.3.1'));
  Assert.AreEqual('', KeyOf('https://github.com/a/b@1'));
  Assert.AreEqual('', KeyOf('pkg:'));
  Assert.AreEqual('', KeyOf(''));
end;

procedure TSbomPackageUrlTests.VersionIsAddedOnce;
begin
  Assert.AreEqual('pkg:npm/@angular/core@17.0.1?arch=x#a/b',
    TSbomPackageUrl.WithVersion('pkg:npm/@angular/core?arch=x#a/b', '17.0.1'));
  Assert.AreEqual('pkg:github/a/b@release%2F1.0%2B2%20x',
    TSbomPackageUrl.WithVersion('pkg:github/a/b', 'release/1.0+2 x'));
  Assert.AreEqual('pkg:github/a/b@2.1.5#x@y', TSbomPackageUrl.WithVersion('pkg:github/a/b@2.1.5#x@y', '3'));
  Assert.AreEqual('', TSbomPackageUrl.WithVersion('pkg:github/a/b', ''));
end;

procedure TSbomPackageUrlTests.KindAndHost;
begin
  Assert.AreEqual('pkg:github', TSbomPackageUrl.KindOf('PKG:GitHub/a/b@1'));
  Assert.AreEqual('pkg:nuget', TSbomPackageUrl.KindOf('pkg:nuget/github/x@1'));
  Assert.AreEqual('gitlab.com', TSbomPackageUrl.RepositoryHost('pkg:gitlab'));
  Assert.AreEqual('', TSbomPackageUrl.RepositoryHost('pkg:nuget'));
end;

initialization
  TDUnitX.RegisterTestFixture(TSbomPackageUrlTests);

end.
