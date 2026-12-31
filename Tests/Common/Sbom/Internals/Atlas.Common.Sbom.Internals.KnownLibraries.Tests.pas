unit Atlas.Common.Sbom.Internals.KnownLibraries.Tests;

// Tests der Paketkennungen für den Abgleich mit Schwachstellen-Datenbanken (#3616, Atlas.Common.Sbom.Internals.KnownLibraries):
// mitgelieferte C-Bibliotheken (OpenSSL, SQLite, libpq, MySQL-Client) nach Dateiname und Dateiversion, Package-URLs
// aus sbom.components und das Lebensende bekannter Fassungen ohne Updates.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSbomKnownLibrariesTests = class
  public
    /// <summary>libeay32.dll 1.0.2.21: Die vierte Stelle ist der Buchstabe (u), der Tag OpenSSL_1_0_2u.</summary>
    [Test]
    procedure OpenSsl102LetterComesFromTheFourthPart;
    /// <summary>Ab der 27. Ausgabe folgen zwei Buchstaben (1.0.2za); steht der Buchstabe schon da, bleibt er.
    /// </summary>
    [Test]
    procedure OpenSslLettersBeyondZAndGivenLetters;
    /// <summary>libssl-1_1-x64.dll und libcrypto-3-x64.dll: auch die Namen mit Architektur sind bekannt.</summary>
    [Test]
    procedure OpenSsl11And3ByFileName;
    /// <summary>sqlite3.dll, libmysql.dll und libpq.dll mit ihren Tags; Groß- und Kleinschreibung zählt nicht.
    /// </summary>
    [Test]
    procedure SqliteMysqlAndPostgresTags;
    /// <summary>libpq vor Version 10 hat drei Stellen (REL9_6_20); ab 10 zählt die dritte Stelle der Dateiversion
    /// (12.0.5 = 12.5).</summary>
    [Test]
    procedure PostgresVersionSchemes;
    /// <summary>Eine Package-URL aus sbom.components geht mit der Version hinaus; hat sie schon eine, bleibt sie.
    /// </summary>
    [Test]
    procedure PurlFromSettingsGetsTheVersion;
    /// <summary>Unbekannte DLL, fehlende oder unlesbare Version und Bibliotheken ohne Package-URL: keine Kennung.
    /// </summary>
    [Test]
    procedure UnknownOrVersionlessHasNoPackage;
    /// <summary>OpenSSL 1.0.2 ist seit dem 01.01.2020 ohne öffentliche Updates.</summary>
    [Test]
    procedure OpenSsl102IsEndOfLife;
    /// <summary>Das Lebensende gilt erst ab seinem Tag; Fassungen mit Updates und SQLite haben keins.</summary>
    [Test]
    procedure EndOfLifeDependsOnTheDate;
    /// <summary>Eine DLL aus sbom.knownLibraries: Tag aus dem Muster, Version aus der Datei.</summary>
    [Test]
    procedure SettingNamesFurtherLibraries;
    /// <summary>Ein eigener Eintrag geht der mitgelieferten Tabelle vor, auch wenn die Datei keine Version hat.
    /// </summary>
    [Test]
    procedure SettingGoesBeforeTheTable;
    /// <summary>OpenSSL ordnet OSV.dev in allen Fassungen ungenau zu, die übrigen Bibliotheken genau.</summary>
    [Test]
    procedure OpenSslIsImprecise;
    /// <summary>SQLite und PostgreSQL fragen auch Bitnami, OpenSSL auch das Repository mit den fehlenden Einträgen,
    /// MySQL nur das eigene.</summary>
    [Test]
    procedure LibrariesAskASecondSource;
    /// <summary>Zu OpenSSL vor 3.0 und MySQL ist die Auskunft von OSV.dev lückenhaft oder veraltet.</summary>
    [Test]
    procedure OldOpenSslAndMySqlAreUnreliable;
    /// <summary>libpq.dll und libmysql.dll sind nur der Client eines Produkts, das auch den Server umfasst.</summary>
    [Test]
    procedure DatabaseClientsArePartOfAProduct;
    /// <summary>Zusätze hinter der Version (Leerzeichen, - und +) zählen nicht zur Fassung.</summary>
    [Test]
    procedure VersionSuffixesAreCut;
    /// <summary>Eine zweistellige Version einer eigenen DLL bleibt zweistellig (Tag v1.3).</summary>
    [Test]
    procedure TwoPartVersionsAreKept;
    /// <summary>Das @ eines npm-Bereichs ist keine Version, ein @ hinter dem letzten / schon.</summary>
    [Test]
    procedure ScopeInThePurlIsNoVersion;
    /// <summary>Eine vierte Stelle, die kein Buchstabe sein kann (Datum statt Zähler), gibt keine Kennung; 1.0.2zz
    /// ist die letzte, die zählt.</summary>
    [Test]
    procedure OpenSslPartBeyondTheLettersIsNoVersion;
    /// <summary>Eine Hauptversion über MaxInt gibt keine Kennung statt einer Ausnahme.</summary>
    [Test]
    procedure HugePostgresVersionIsNoVersion;
    /// <summary>MySQL 5.1, PostgreSQL 9.2 und die Zwischenfassungen von MySQL stehen in der Tabelle.</summary>
    [Test]
    procedure OldAndInterimBranchesAreEndOfLife;
    /// <summary>Älter als der älteste Eintrag des Produkts: Lebensende spätestens seit dessen Tag.</summary>
    [Test]
    procedure OlderThanTheTableIsEndOfLife;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Internals.KnownLibraries;

function RuntimeLibrary(const AName, AVersion: string): TSbomComponent;
begin
  Result := Default(TSbomComponent);
  Result.Kind := TSbomComponentKind.RuntimeLibrary;
  Result.Name := AName;
  Result.Version := AVersion;
  Result.FileName := 'C:\Kasse\Win32\Release\' + AName;
end;

function PackageOf(const AComponent: TSbomComponent): TSbomPackageId;
begin
  Assert.IsTrue(TSbomKnownLibraries.TryIdentify(AComponent, nil, Result), AComponent.Name + ' ' + AComponent.Version);
end;

/// <summary>Kennung als "Repository|Tag|Produkt Version" der ersten Abfrage, für knappe Vergleiche.</summary>
function Described(const AComponent: TSbomComponent): string;
var
  mPackage: TSbomPackageId;
begin
  mPackage := PackageOf(AComponent);
  Result := mPackage.Lookups[0].Name + '|' + mPackage.Lookups[0].Version + '|' + mPackage.Product + ' ' +
    mPackage.Version;
end;

function EndOfLifeAt(const AName, AVersion: string; ANow: TDateTime): TSbomEndOfLife;
begin
  Result := TSbomKnownLibraries.EndOfLife(PackageOf(RuntimeLibrary(AName, AVersion)), ANow);
end;

{ TSbomKnownLibrariesTests }

procedure TSbomKnownLibrariesTests.OpenSsl102LetterComesFromTheFourthPart;
begin
  Assert.AreEqual('https://github.com/openssl/openssl|OpenSSL_1_0_2u|OpenSSL 1.0.2u',
    Described(RuntimeLibrary('libeay32.dll', '1.0.2.21')));
  Assert.AreEqual('https://github.com/openssl/openssl|OpenSSL_1_0_2|OpenSSL 1.0.2',
    Described(RuntimeLibrary('ssleay32.dll', '1.0.2.0')));
end;

procedure TSbomKnownLibrariesTests.OpenSslLettersBeyondZAndGivenLetters;
begin
  Assert.AreEqual('https://github.com/openssl/openssl|OpenSSL_1_0_2za|OpenSSL 1.0.2za',
    Described(RuntimeLibrary('libeay32.dll', '1.0.2.27')));
  Assert.AreEqual('https://github.com/openssl/openssl|OpenSSL_1_0_2u|OpenSSL 1.0.2u',
    Described(RuntimeLibrary('libeay32.dll', '1.0.2u')));
  Assert.AreEqual('https://github.com/openssl/openssl|OpenSSL_1_0_2u|OpenSSL 1.0.2u',
    Described(RuntimeLibrary('libeay32.dll', '1, 0, 2, 21')));
end;

procedure TSbomKnownLibrariesTests.OpenSsl11And3ByFileName;
begin
  Assert.AreEqual('https://github.com/openssl/openssl|OpenSSL_1_1_1w|OpenSSL 1.1.1w',
    Described(RuntimeLibrary('libssl-1_1-x64.dll', '1.1.1.23')));
  Assert.AreEqual('https://github.com/openssl/openssl|openssl-3.0.7|OpenSSL 3.0.7',
    Described(RuntimeLibrary('libcrypto-3-x64.dll', '3.0.7.0')));
  Assert.AreEqual('https://github.com/openssl/openssl|openssl-3.2.1|OpenSSL 3.2.1',
    Described(RuntimeLibrary('libssl-3.dll', '3.2.1')));
end;

procedure TSbomKnownLibrariesTests.SqliteMysqlAndPostgresTags;
begin
  Assert.AreEqual('https://github.com/sqlite/sqlite|version-3.45.1|SQLite 3.45.1',
    Described(RuntimeLibrary('SQLITE3.DLL', '3.45.1.0')));
  Assert.AreEqual('https://github.com/mysql/mysql-server|mysql-5.7.30|MySQL 5.7.30',
    Described(RuntimeLibrary('libmysql.dll', '5.7.30.0')));
  Assert.AreEqual('https://github.com/postgres/postgres|REL_12_5|PostgreSQL 12.5',
    Described(RuntimeLibrary('libpq.dll', '12.5')));
end;

procedure TSbomKnownLibrariesTests.PostgresVersionSchemes;
begin
  Assert.AreEqual('https://github.com/postgres/postgres|REL9_6_20|PostgreSQL 9.6.20',
    Described(RuntimeLibrary('libpq.dll', '9.6.20')));
  Assert.AreEqual('https://github.com/postgres/postgres|REL_12_5|PostgreSQL 12.5',
    Described(RuntimeLibrary('libpq.dll', '12.0.5.20345')));
end;

procedure TSbomKnownLibrariesTests.PurlFromSettingsGetsTheVersion;
var
  mLibrary: TSbomComponent;
  mPackage: TSbomPackageId;
begin
  mLibrary := Default(TSbomComponent);
  mLibrary.Kind := TSbomComponentKind.Library_;
  mLibrary.Name := 'SynEdit';
  mLibrary.Version := '2.1.6';
  mLibrary.Purl := 'pkg:github/pyscripter/synedit';
  mPackage := PackageOf(mLibrary);
  Assert.AreEqual('pkg:github/pyscripter/synedit@2.1.6', mPackage.Purl);
  Assert.AreEqual('', mPackage.Product);
  mLibrary.Purl := 'pkg:github/pyscripter/synedit@2.1.5';
  Assert.AreEqual('pkg:github/pyscripter/synedit@2.1.5', PackageOf(mLibrary).Purl);
end;

procedure TSbomKnownLibrariesTests.UnknownOrVersionlessHasNoPackage;
var
  mPackage: TSbomPackageId;
  mLibrary: TSbomComponent;
begin
  Assert.IsFalse(TSbomKnownLibraries.TryIdentify(RuntimeLibrary('midas.dll', '27.0.0.0'), nil, mPackage));
  Assert.IsFalse(TSbomKnownLibraries.TryIdentify(RuntimeLibrary('libeay32.dll', ''), nil, mPackage));
  Assert.IsFalse(TSbomKnownLibraries.TryIdentify(RuntimeLibrary('sqlite3.dll', 'unbekannt'), nil, mPackage));
  mLibrary := RuntimeLibrary('SynEdit', '');
  mLibrary.Kind := TSbomComponentKind.Library_;
  mLibrary.Purl := 'pkg:github/pyscripter/synedit';
  Assert.IsFalse(TSbomKnownLibraries.TryIdentify(mLibrary, nil, mPackage), 'Package-URL ohne Version');
end;

procedure TSbomKnownLibrariesTests.OpenSsl102IsEndOfLife;
var
  mEnd: TSbomEndOfLife;
begin
  mEnd := EndOfLifeAt('libeay32.dll', '1.0.2.21', EncodeDate(2026, 12, 15));
  Assert.AreEqual('OpenSSL 1.0.2', mEnd.Branch);
  Assert.AreEqual('2020-01-01', FormatDateTime('yyyy-mm-dd', mEnd.Since));
end;

procedure TSbomKnownLibrariesTests.EndOfLifeDependsOnTheDate;
begin
  Assert.AreEqual('', EndOfLifeAt('libcrypto-3.dll', '3.0.7', EncodeDate(2026, 9, 7)).Branch);
  Assert.AreEqual('OpenSSL 3.0', EndOfLifeAt('libcrypto-3.dll', '3.0.7', EncodeDate(2026, 9, 8)).Branch);
  Assert.AreEqual('', EndOfLifeAt('libcrypto-3.dll', '3.5.1', EncodeDate(2026, 12, 15)).Branch);
  Assert.AreEqual('OpenSSL 3.6', EndOfLifeAt('libcrypto-3.dll', '3.6.0', EncodeDate(2026, 12, 15)).Branch);
  Assert.AreEqual('MySQL 8.0', EndOfLifeAt('libmysql.dll', '8.0.36', EncodeDate(2026, 12, 15)).Branch);
  Assert.AreEqual('', EndOfLifeAt('sqlite3.dll', '3.7.1', EncodeDate(2026, 12, 15)).Branch);
  Assert.AreEqual('MySQL 5.7', EndOfLifeAt('libmysql.dll', '5.7.30', EncodeDate(2026, 12, 15)).Branch);
  Assert.AreEqual('PostgreSQL 12', EndOfLifeAt('libpq.dll', '12.5', EncodeDate(2026, 12, 15)).Branch);
  Assert.AreEqual('', EndOfLifeAt('libpq.dll', '16.2', EncodeDate(2026, 12, 15)).Branch);
end;

/// <summary>Eigene DLL AMask mit dem Tag ATag.</summary>
function SettingOf(const AMask, ATag: string): TSbomKnownLibrarySetting;
begin
  Result := Default(TSbomKnownLibrarySetting);
  Result.FileMask := AMask;
  Result.Product := 'zlib';
  Result.Repository := 'https://github.com/madler/zlib';
  Result.Tag := ATag;
end;

procedure TSbomKnownLibrariesTests.SettingNamesFurtherLibraries;
var
  mPackage: TSbomPackageId;
begin
  Assert.IsTrue(TSbomKnownLibraries.TryIdentify(RuntimeLibrary('ZLIB1.dll', '1.3.1.0'),
    [SettingOf('zlib*.dll', 'v{version}')], mPackage));
  Assert.AreEqual('https://github.com/madler/zlib@v1.3.1', mPackage.Key);
  Assert.AreEqual('zlib 1.3.1', mPackage.Product + ' ' + mPackage.Version);
  Assert.IsTrue(TSbomKnownLibraries.TryIdentify(RuntimeLibrary('zlib1.dll', '1, 2, 11, 4'),
    [SettingOf('zlib1.dll', 'R{major}_{minor}_{patch}_{build}')], mPackage));
  Assert.AreEqual('R1_2_11_4', mPackage.Lookups[0].Version);
  Assert.IsFalse(TSbomKnownLibraries.TryIdentify(RuntimeLibrary('zlibwapi.dll', '1.3.1'),
    [SettingOf('zlib1.dll', 'v{version}')], mPackage), 'andere Datei');
end;

procedure TSbomKnownLibrariesTests.SettingGoesBeforeTheTable;
var
  mPackage: TSbomPackageId;
begin
  Assert.IsTrue(TSbomKnownLibraries.TryIdentify(RuntimeLibrary('sqlite3.dll', '3.45.1.0'),
    [SettingOf('sqlite3.dll', 'v{version}')], mPackage));
  Assert.AreEqual('https://github.com/madler/zlib@v3.45.1', mPackage.Key);
  Assert.IsFalse(TSbomKnownLibraries.TryIdentify(RuntimeLibrary('sqlite3.dll', ''),
    [SettingOf('sqlite3.dll', 'v{version}')], mPackage), 'ohne Version keine Kennung');
end;

procedure TSbomKnownLibrariesTests.OpenSslIsImprecise;
begin
  Assert.IsTrue(PackageOf(RuntimeLibrary('libeay32.dll', '1.0.2.21')).Imprecise);
  Assert.IsTrue(PackageOf(RuntimeLibrary('libssl-1_1.dll', '1.1.1.11')).Imprecise);
  Assert.IsTrue(PackageOf(RuntimeLibrary('libssl-3.dll', '3.0.7.0')).Imprecise);
  Assert.IsFalse(PackageOf(RuntimeLibrary('sqlite3.dll', '3.45.1.0')).Imprecise);
end;

procedure TSbomKnownLibrariesTests.LibrariesAskASecondSource;
begin
  Assert.AreEqual('https://github.com/sqlite/sqlite@version-3.45.1 + Bitnami:sqlite@3.45.1',
    PackageOf(RuntimeLibrary('sqlite3.dll', '3.45.1.0')).Key);
  Assert.AreEqual('https://github.com/postgres/postgres@REL_16_1 + Bitnami:postgresql@16.1',
    PackageOf(RuntimeLibrary('libpq.dll', '16.0.1.0')).Key);
  Assert.AreEqual('https://github.com/openssl/openssl@openssl-3.0.7 + ' +
    'https://github.com/kzalewski/openssl-1.1.1@openssl-3.0.7', PackageOf(RuntimeLibrary('libssl-3.dll', '3.0.7')).Key);
  Assert.AreEqual('https://github.com/mysql/mysql-server@mysql-8.4.3',
    PackageOf(RuntimeLibrary('libmysql.dll', '8.4.3.0')).Key);
end;

procedure TSbomKnownLibrariesTests.DatabaseClientsArePartOfAProduct;
begin
  Assert.IsTrue(PackageOf(RuntimeLibrary('libpq.dll', '16.1')).WholeProduct);
  Assert.IsTrue(PackageOf(RuntimeLibrary('libmysql.dll', '8.4.3.0')).WholeProduct);
  Assert.IsFalse(PackageOf(RuntimeLibrary('sqlite3.dll', '3.45.1.0')).WholeProduct);
  Assert.IsFalse(PackageOf(RuntimeLibrary('libssl-3.dll', '3.0.7.0')).WholeProduct);
end;

procedure TSbomKnownLibrariesTests.OldOpenSslAndMySqlAreUnreliable;
begin
  Assert.IsTrue(PackageOf(RuntimeLibrary('libeay32.dll', '1.0.2.21')).Unreliable);
  Assert.IsTrue(PackageOf(RuntimeLibrary('libssl-1_1.dll', '1.1.1.11')).Unreliable);
  Assert.IsTrue(PackageOf(RuntimeLibrary('libmysql.dll', '8.4.3.0')).Unreliable);
  Assert.IsFalse(PackageOf(RuntimeLibrary('libssl-3.dll', '3.0.7.0')).Unreliable);
  Assert.IsFalse(PackageOf(RuntimeLibrary('sqlite3.dll', '3.45.1.0')).Unreliable);
  Assert.IsFalse(PackageOf(RuntimeLibrary('libpq.dll', '16.1')).Unreliable);
end;

procedure TSbomKnownLibrariesTests.VersionSuffixesAreCut;
begin
  Assert.AreEqual('3.45.1', PackageOf(RuntimeLibrary('sqlite3.dll', '3.45.1 (abc)')).Version);
  Assert.AreEqual('OpenSSL_1_0_2u', PackageOf(RuntimeLibrary('libeay32.dll', '1.0.2u-fips')).Lookups[0].Version);
  Assert.AreEqual('openssl-3.0.7', PackageOf(RuntimeLibrary('libssl-3.dll', '3.0.7+quic')).Lookups[0].Version);
end;

procedure TSbomKnownLibrariesTests.TwoPartVersionsAreKept;
var
  mPackage: TSbomPackageId;
begin
  Assert.IsTrue(TSbomKnownLibraries.TryIdentify(RuntimeLibrary('zlib1.dll', '1.3'),
    [SettingOf('zlib*.dll', 'v{version}')], mPackage));
  Assert.AreEqual('v1.3', mPackage.Lookups[0].Version);
end;

procedure TSbomKnownLibrariesTests.ScopeInThePurlIsNoVersion;
var
  mLibrary: TSbomComponent;
begin
  mLibrary := Default(TSbomComponent);
  mLibrary.Kind := TSbomComponentKind.Library_;
  mLibrary.Name := 'core';
  mLibrary.Version := '17.0.1';
  mLibrary.Purl := 'pkg:npm/@angular/core';
  Assert.AreEqual('pkg:npm/@angular/core@17.0.1', PackageOf(mLibrary).Purl);
  mLibrary.Purl := 'pkg:npm/@angular/core@16.0.0?arch=x@y/z';
  Assert.AreEqual('pkg:npm/@angular/core@16.0.0?arch=x@y/z', PackageOf(mLibrary).Purl);
end;

procedure TSbomKnownLibrariesTests.OpenSslPartBeyondTheLettersIsNoVersion;
var
  mPackage: TSbomPackageId;
begin
  Assert.AreEqual('1.0.2zz', PackageOf(RuntimeLibrary('libeay32.dll', '1.0.2.52')).Version);
  Assert.IsFalse(TSbomKnownLibraries.TryIdentify(RuntimeLibrary('libeay32.dll', '1.0.2.53'), nil, mPackage));
  Assert.IsFalse(TSbomKnownLibraries.TryIdentify(RuntimeLibrary('libeay32.dll', '1.0.2.20191220'), nil, mPackage));
  Assert.IsFalse(TSbomKnownLibraries.TryIdentify(RuntimeLibrary('libeay32.dll', '1.0.2.20191220100000'), nil,
    mPackage));
end;

procedure TSbomKnownLibrariesTests.HugePostgresVersionIsNoVersion;
var
  mPackage: TSbomPackageId;
begin
  Assert.IsFalse(TSbomKnownLibraries.TryIdentify(RuntimeLibrary('libpq.dll', '20191220100000.1'), nil, mPackage));
end;

procedure TSbomKnownLibrariesTests.OldAndInterimBranchesAreEndOfLife;
var
  mNow: TDateTime;
begin
  mNow := EncodeDate(2026, 12, 15);
  Assert.AreEqual('MySQL 5.1', EndOfLifeAt('libmysql.dll', '5.1.73.0', mNow).Branch);
  Assert.AreEqual('MySQL 8.2', EndOfLifeAt('libmysql.dll', '8.2.0', mNow).Branch);
  Assert.AreEqual('MySQL 9.1', EndOfLifeAt('libmysql.dll', '9.1.0', mNow).Branch);
  Assert.AreEqual('', EndOfLifeAt('libmysql.dll', '8.4.3', mNow).Branch, 'mit Updates');
  Assert.AreEqual('', EndOfLifeAt('libmysql.dll', '9.7.1', mNow).Branch, 'mit Updates');
  Assert.AreEqual('PostgreSQL 9.2', EndOfLifeAt('libpq.dll', '9.2.24', mNow).Branch);
end;

procedure TSbomKnownLibrariesTests.OlderThanTheTableIsEndOfLife;
var
  mEnd: TSbomEndOfLife;
begin
  mEnd := EndOfLifeAt('libmysql.dll', '4.1.22.0', EncodeDate(2026, 12, 15));
  Assert.AreEqual('MySQL 4.1', mEnd.Branch);
  Assert.AreEqual('2012-01-01', FormatDateTime('yyyy-mm-dd', mEnd.Since));
  Assert.AreEqual('PostgreSQL 7.4', EndOfLifeAt('libpq.dll', '7.4.30', EncodeDate(2026, 12, 15)).Branch);
  Assert.AreEqual('OpenSSL 0.9.7', EndOfLifeAt('libeay32.dll', '0.9.7m', EncodeDate(2026, 12, 15)).Branch);
  Assert.AreEqual('', EndOfLifeAt('libeay32.dll', '0.9.7m', EncodeDate(2015, 1, 1)).Branch,
    'Tag des ältesten Eintrags');
  Assert.AreEqual('', EndOfLifeAt('libmysql.dll', '6.1.11.0', EncodeDate(2026, 12, 15)).Branch, 'nicht älter');
end;

end.
