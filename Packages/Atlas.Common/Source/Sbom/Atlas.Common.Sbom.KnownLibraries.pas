/// <summary>Paketkennungen bekannter Bibliotheken (DLLs nach Name und Version) für den Abgleich mit
/// Schwachstellen-Datenbanken und deren Lebensende (#3616).</summary>
/// <remarks>
/// Paketkennungen der Komponenten einer Stückliste für den Abgleich mit Schwachstellen-Datenbanken (#3616). In
/// Delphi-Programmen stecken die bekannten Lücken meist in mitgelieferten C-Bibliotheken: Die Tabelle ordnet DLLs
/// (OpenSSL, SQLite, MySQL-Client, libpq) nach Dateiname und Dateiversion den Abfragen bei OSV.dev zu; eine Package-URL
/// gibt es für sie dort nicht. Immer gehört das Git-Repository ihres Quelltexts dazu. Dessen Einträge sind aber
/// lückenhaft, deshalb kommt je Produkt eine zweite Quelle hinzu:
///
/// - SQLite und PostgreSQL: Bitnami. Zum Repository führt OSV.dev Patchfassungen fast nie auf (version-3.45.1,
///   REL_16_1: keine Treffer, obwohl es welche gibt).
/// - OpenSSL: das Repository kzalewski/openssl-1.1.1 mit denselben Tags. Zu 3.0.7 und 3.1.7 stehen viele
///   Schwachstellen nur dort.
///
/// Für MySQL gibt es keine zweite (Bitnami führt unter mysql-client die Schwachstellen von MariaDB). MySQL und OpenSSL
/// vor 3.0 sind deshalb als Unreliable gekennzeichnet.
///
/// Bitnami nennt zu einigen Schwachstellen von SQLite keine behobene Fassung: OSV.dev meldet sie dann zu jeder
/// späteren, auch zur neuesten. Zu diesen Einträgen steht die Fassung mit der Korrektur hier (IsFixed).
///
/// Zu Bibliotheken mit Package-URL aus sbom.components bildet Atlas.Common.Sbom.PackageUrl die Abfrage; weitere DLLs
/// nennt sbom.knownLibraries. Dazu das Lebensende bekannter Fassungen ohne öffentliche Updates (OpenSSL 1.0.2), das auch ohne
/// Treffer in der Datenbank zählt.</remarks>
unit Atlas.Common.Sbom.KnownLibraries;

interface

uses
  Atlas.Common.Sbom.Contract;

type
  TSbomKnownLibraries = class
  public
    /// <summary>Paketkennung von AComponent: Package-URL mit Version, sonst eine DLL aus ASettings
    /// (sbom.knownLibraries) oder der mitgelieferten Tabelle mit lesbarer Dateiversion; False ohne (unbekannte Datei,
    /// keine Version).</summary>
    class function TryIdentify(const AComponent: TSbomComponent; const ASettings: TArray<TSbomKnownLibrarySetting>;
      out APackage: TSbomPackageId): Boolean; static;
    /// <summary>Lebensende der Fassung von APackage, wenn es am Tag ANow schon erreicht ist; sonst Branch = ''. Eine
    /// Fassung vor der ältesten bekannten trägt deren Tag: Spätestens seitdem gibt es keine Updates.</summary>
    class function EndOfLife(const APackage: TSbomPackageId; ANow: TDateTime): TSbomEndOfLife; static;
    /// <summary>Ist die Schwachstelle AId (Kennung bei OSV.dev), zu der die Datenbank keine behobene Fassung nennt, in
    /// AVersion behoben? False bei jeder anderen.</summary>
    class function IsFixed(const AId, AVersion: string): Boolean; static;
  end;

implementation

uses
  Atlas.Text.Glob,
  Atlas.Common.Configuration.Contract,
  System.SysUtils,
  Atlas.Common.Sbom.PackageUrl;

{$SCOPEDENUMS ON}

type
  /// <summary>Wie aus der Dateiversion Version und Tag werden: OpenSSL bis 1.1.1 mit Buchstaben (1.0.2.21 =
  /// 1.0.2u), drei Stellen (3.0.7), drei oder vier Stellen (SQLite 3.7.6.3), libpq (12.0.5 = 12.5, 9.6.20).</summary>
  TVersionScheme = (OpenSslLetter, Dotted, Dotted4, Postgres);

  TKnownLibrary = record
    /// <summary>Dateinamen in Kleinbuchstaben, je mit | umschlossen.</summary>
    Files: string;
    Product: string;
    Repository: string;
    /// <summary>Zweites Repository mit denselben Tags; '' ohne.</summary>
    Fork: string;
    /// <summary>Name des Pakets bei Bitnami; '' ohne.</summary>
    Bitnami: string;
    TagPrefix: string;
    Scheme: TVersionScheme;
    /// <summary>Wie TSbomPackageId.Unreliable.</summary>
    Unreliable: Boolean;
    /// <summary>Wie TSbomPackageId.WholeProduct.</summary>
    WholeProduct: Boolean;
  end;

  TKnownEndOfLife = record
    Product: string;
    Branch: string;
    /// <summary>Erster Tag ohne öffentliche Updates, yyyy-mm-dd.</summary>
    Since: string;
  end;

  /// <summary>Eintrag der Datenbank ohne behobene Fassung und die Fassung, in der die Schwachstelle behoben ist.
  /// </summary>
  TKnownFix = record
    Id: string;
    Version: string;
  end;

{$SCOPEDENUMS OFF}

const
  cOpenSsl = 'OpenSSL';
  cOpenSslRepository = 'https://github.com/openssl/openssl';
  cOpenSslFork = 'https://github.com/kzalewski/openssl-1.1.1';
  cMySql = 'MySQL';
  cPostgres = 'PostgreSQL';
  /// <summary>Womit in einer Dateiversion der Teil beginnt, der nicht zur Fassung zählt: "3.45.1 (abc)",
  /// "1.0.2u-fips", "3.0.7+quic".</summary>
  cVersionSuffixes: array[0..2] of Char = (' ', '-', '+');
  cLetters = 'abcdefghijklmnopqrstuvwxyz';
  /// <summary>Letzte Ausgabe, die als Buchstabe zählt (zz). Größere Zahlen in der Dateiversion sind keine Ausgabe,
  /// sondern etwa ein Datum: Die Fassung ist dann unbekannt.</summary>
  cMaxOpenSslRelease = 2 * Length(cLetters);
  cPostgresNewScheme = 10;
  /// <summary>Stellen einer Version ohne Build (Haupt-, Neben- und Fehlerversion).</summary>
  cReleaseParts = 3;

  cLibraries: array[0..5] of TKnownLibrary = (
    (Files: '|libeay32.dll|ssleay32.dll|'; Product: cOpenSsl; Repository: cOpenSslRepository; Fork: cOpenSslFork;
      Bitnami: ''; TagPrefix: 'OpenSSL_'; Scheme: TVersionScheme.OpenSslLetter; Unreliable: True;
      WholeProduct: False),
    (Files: '|libcrypto-1_1.dll|libcrypto-1_1-x64.dll|libssl-1_1.dll|libssl-1_1-x64.dll|'; Product: cOpenSsl;
      Repository: cOpenSslRepository; Fork: cOpenSslFork; Bitnami: ''; TagPrefix: 'OpenSSL_';
      Scheme: TVersionScheme.OpenSslLetter; Unreliable: True; WholeProduct: False),
    (Files: '|libcrypto-3.dll|libcrypto-3-x64.dll|libssl-3.dll|libssl-3-x64.dll|'; Product: cOpenSsl;
      Repository: cOpenSslRepository; Fork: cOpenSslFork; Bitnami: ''; TagPrefix: 'openssl-';
      Scheme: TVersionScheme.Dotted; Unreliable: False; WholeProduct: False),
    (Files: '|sqlite3.dll|'; Product: 'SQLite'; Repository: 'https://github.com/sqlite/sqlite'; Fork: '';
      Bitnami: 'sqlite'; TagPrefix: 'version-'; Scheme: TVersionScheme.Dotted4; Unreliable: False;
      WholeProduct: False),
    (Files: '|libmysql.dll|'; Product: cMySql; Repository: 'https://github.com/mysql/mysql-server'; Fork: '';
      Bitnami: ''; TagPrefix: 'mysql-'; Scheme: TVersionScheme.Dotted; Unreliable: True; WholeProduct: True),
    (Files: '|libpq.dll|'; Product: cPostgres; Repository: 'https://github.com/postgres/postgres'; Fork: '';
      Bitnami: 'postgresql'; TagPrefix: 'REL'; Scheme: TVersionScheme.Postgres; Unreliable: False;
      WholeProduct: True));

  // Lebensende laut Hersteller; bei unsicherem Tag der Erste des Folgemonats (die Aussage bleibt wahr). Je Produkt
  // steht die älteste Fassung vorn: Sie gilt auch für alle davor (OlderBranch).
  cEndOfLife: array[0..45] of TKnownEndOfLife = (
    (Product: cOpenSsl; Branch: '0.9.8'; Since: '2016-01-01'),
    (Product: cOpenSsl; Branch: '1.0.0'; Since: '2016-01-01'),
    (Product: cOpenSsl; Branch: '1.0.1'; Since: '2017-01-01'),
    (Product: cOpenSsl; Branch: '1.0.2'; Since: '2020-01-01'),
    (Product: cOpenSsl; Branch: '1.1.0'; Since: '2019-09-12'),
    (Product: cOpenSsl; Branch: '1.1.1'; Since: '2023-09-12'),
    (Product: cOpenSsl; Branch: '3.0'; Since: '2026-09-08'),
    (Product: cOpenSsl; Branch: '3.1'; Since: '2025-03-15'),
    (Product: cOpenSsl; Branch: '3.2'; Since: '2025-11-24'),
    (Product: cOpenSsl; Branch: '3.3'; Since: '2026-04-10'),
    (Product: cOpenSsl; Branch: '3.4'; Since: '2026-10-23'),
    (Product: cOpenSsl; Branch: '3.6'; Since: '2026-12-01'),
    (Product: cMySql; Branch: '5.0'; Since: '2012-01-01'),
    (Product: cMySql; Branch: '5.1'; Since: '2014-01-01'),
    (Product: cMySql; Branch: '5.5'; Since: '2019-01-01'),
    (Product: cMySql; Branch: '5.6'; Since: '2021-03-01'),
    (Product: cMySql; Branch: '5.7'; Since: '2023-11-01'),
    (Product: cMySql; Branch: '8.0'; Since: '2026-05-01'),
    (Product: cMySql; Branch: '8.1'; Since: '2023-11-01'),
    (Product: cMySql; Branch: '8.2'; Since: '2024-02-01'),
    (Product: cMySql; Branch: '8.3'; Since: '2024-05-01'),
    (Product: cMySql; Branch: '9.0'; Since: '2024-11-01'),
    (Product: cMySql; Branch: '9.1'; Since: '2025-02-01'),
    (Product: cMySql; Branch: '9.2'; Since: '2025-05-01'),
    (Product: cMySql; Branch: '9.3'; Since: '2025-08-01'),
    (Product: cMySql; Branch: '9.4'; Since: '2025-11-01'),
    (Product: cMySql; Branch: '9.5'; Since: '2026-02-01'),
    (Product: cMySql; Branch: '9.6'; Since: '2026-05-01'),
    (Product: cMySql; Branch: '26.7'; Since: '2026-11-01'),
    (Product: cPostgres; Branch: '8.0'; Since: '2010-11-01'),
    (Product: cPostgres; Branch: '8.1'; Since: '2010-12-01'),
    (Product: cPostgres; Branch: '8.2'; Since: '2012-01-01'),
    (Product: cPostgres; Branch: '8.3'; Since: '2013-03-01'),
    (Product: cPostgres; Branch: '8.4'; Since: '2014-08-01'),
    (Product: cPostgres; Branch: '9.0'; Since: '2015-11-01'),
    (Product: cPostgres; Branch: '9.1'; Since: '2016-11-01'),
    (Product: cPostgres; Branch: '9.2'; Since: '2017-12-01'),
    (Product: cPostgres; Branch: '9.3'; Since: '2018-12-01'),
    (Product: cPostgres; Branch: '9.4'; Since: '2020-03-01'),
    (Product: cPostgres; Branch: '9.5'; Since: '2021-03-01'),
    (Product: cPostgres; Branch: '9.6'; Since: '2021-12-01'),
    (Product: cPostgres; Branch: '10'; Since: '2022-12-01'),
    (Product: cPostgres; Branch: '11'; Since: '2023-12-01'),
    (Product: cPostgres; Branch: '12'; Since: '2024-12-01'),
    (Product: cPostgres; Branch: '13'; Since: '2025-12-01'),
    (Product: cPostgres; Branch: '14'; Since: '2026-12-01'));

  // Fassungen laut CVE-Eintrag. Nennt Bitnami sie später selbst, liefert OSV.dev den Eintrag dafür nicht mehr.
  cFixes: array[0..2] of TKnownFix = (
    (Id: 'BIT-sqlite-2024-0232'; Version: '3.43.2'),
    (Id: 'BIT-sqlite-2025-29088'; Version: '3.49.1'),
    (Id: 'BIT-sqlite-2025-6965'; Version: '3.50.2'));

function IsNumber(const AText: string): Boolean;
var
  mChar: Char;
begin
  Result := AText <> '';
  for mChar in AText do
  begin
    if not CharInSet(mChar, ['0'..'9']) then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Teile einer Dateiversion: "1, 0, 2, 21" und "3.45.1 (abc)" werden zu 1|0|2|21 bzw. 3|45|1.</summary>
function VersionParts(const AVersion: string): TArray<string>;
var
  mText: string;
  mEnd: Integer;
begin
  mText := StringReplace(Trim(AVersion), ', ', '.', [rfReplaceAll]);
  mText := StringReplace(mText, ',', '.', [rfReplaceAll]);
  mEnd := mText.IndexOfAny(cVersionSuffixes);
  if mEnd >= 0 then
  begin
    mText := Copy(mText, 1, mEnd);
  end;
  Result := mText.Split(['.']);
end;

function AllNumbers(const AParts: TArray<string>; ACount: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(AParts) >= ACount;
  for mIndex := 0 to ACount - 1 do
  begin
    Result := Result and IsNumber(AParts[mIndex]);
  end;
end;

/// <summary>Buchstaben der OpenSSL-Ausgabe zur Zahl ANumber: 1 = a, 26 = z, 27 = za.</summary>
function OpenSslLetters(ANumber: Integer): string;
begin
  Result := '';
  while ANumber > Length(cLetters) do
  begin
    Result := Result + cLetters[Length(cLetters)];
    Dec(ANumber, Length(cLetters));
  end;
  if ANumber > 0 then
  begin
    Result := Result + cLetters[ANumber];
  end;
end;

/// <summary>1.0.2.21 bzw. 1.0.2u zu 1.0.2u; '' ohne lesbare Version.</summary>
function OpenSslVersion(const AParts: TArray<string>): string;
var
  mDigits: string;
  mRelease: Integer;
begin
  if (Length(AParts) < cReleaseParts) or not AllNumbers(AParts, 2) then
  begin
    Exit('');
  end;
  mDigits := AParts[2];
  while (mDigits <> '') and not CharInSet(mDigits[Length(mDigits)], ['0'..'9']) do
  begin
    Delete(mDigits, Length(mDigits), 1);
  end;
  if not IsNumber(mDigits) then
  begin
    Exit('');
  end;
  Result := AParts[0] + '.' + AParts[1] + '.' + AParts[2];
  if (mDigits = AParts[2]) and (Length(AParts) > cReleaseParts) and IsNumber(AParts[cReleaseParts]) then
  begin
    if not TryStrToInt(AParts[cReleaseParts], mRelease) or (mRelease > cMaxOpenSslRelease) then
    begin
      Exit('');
    end;
    Result := Result + OpenSslLetters(mRelease);
  end;
end;

/// <summary>Version und Tag nach APostgres; False ohne lesbare Version.</summary>
function PostgresVersion(const AParts: TArray<string>; out AVersion, ATag: string): Boolean;
var
  mMinor: string;
  mMajor: Integer;
begin
  Result := AllNumbers(AParts, 2) and TryStrToInt(AParts[0], mMajor);
  if not Result then
  begin
    Exit;
  end;
  if mMajor >= cPostgresNewScheme then
  begin
    mMinor := AParts[1];
    if (Length(AParts) > 2) and (mMinor = '0') and IsNumber(AParts[2]) then
    begin
      mMinor := AParts[2];
    end;
    AVersion := AParts[0] + '.' + mMinor;
    ATag := '_' + AParts[0] + '_' + mMinor;
    Exit;
  end;
  Result := AllNumbers(AParts, cReleaseParts);
  if not Result then
  begin
    Exit;
  end;
  AVersion := AParts[0] + '.' + AParts[1] + '.' + AParts[2];
  ATag := AParts[0] + '_' + AParts[1] + '_' + AParts[2];
end;

/// <summary>Drei Stellen (3.0.7.0 = 3.0.7), eine zweistellige bleibt, wie sie ist (1.3); mit AWithBuild auch eine
/// vierte, wenn sie nicht 0 ist (3.7.6.3).</summary>
function DottedVersion(const AParts: TArray<string>; AWithBuild: Boolean; out AVersion: string): Boolean;
begin
  AVersion := '';
  if (Length(AParts) = cReleaseParts - 1) and AllNumbers(AParts, cReleaseParts - 1) then
  begin
    AVersion := string.Join('.', AParts);
    Exit(True);
  end;
  Result := AllNumbers(AParts, cReleaseParts);
  if not Result then
  begin
    Exit;
  end;
  AVersion := AParts[0] + '.' + AParts[1] + '.' + AParts[2];
  if AWithBuild and AllNumbers(AParts, cReleaseParts + 1) and (AParts[cReleaseParts] <> '0') then
  begin
    AVersion := AVersion + '.' + AParts[cReleaseParts];
  end;
end;

/// <summary>Version (1.0.2u) und Tag ohne Präfix (1_0_2u) nach dem Schema von ALibrary.</summary>
function VersionOf(const ALibrary: TKnownLibrary; const AFileVersion: string; out AVersion, ATag: string): Boolean;
var
  mParts: TArray<string>;
begin
  mParts := VersionParts(AFileVersion);
  case ALibrary.Scheme of
    TVersionScheme.OpenSslLetter:
      begin
        AVersion := OpenSslVersion(mParts);
        ATag := StringReplace(AVersion, '.', '_', [rfReplaceAll]);
        Result := AVersion <> '';
      end;
    TVersionScheme.Postgres:
      begin
        Result := PostgresVersion(mParts, AVersion, ATag);
      end;
  else
    begin
      Result := DottedVersion(mParts, ALibrary.Scheme = TVersionScheme.Dotted4, AVersion);
      ATag := AVersion;
    end;
  end;
end;

/// <summary>Abfragen zu ALibrary in der Fassung AVersion mit dem Tag ATag: jede Quelle eine.</summary>
function LookupsOf(const ALibrary: TKnownLibrary; const AVersion, ATag: string): TArray<TSbomLookup>;
begin
  Result := [TSbomLookup.Git(ALibrary.Repository, [ATag])];
  if ALibrary.Fork <> '' then
  begin
    Result := Result + [TSbomLookup.Git(ALibrary.Fork, [ATag])];
  end;
  if ALibrary.Bitnami <> '' then
  begin
    Result := Result + [TSbomLookup.Bitnami(ALibrary.Bitnami, AVersion)];
  end;
end;

function TryLibrary(const AComponent: TSbomComponent; out APackage: TSbomPackageId): Boolean;
var
  mLibrary: TKnownLibrary;
  mVersion, mTag: string;
begin
  for mLibrary in cLibraries do
  begin
    if Pos('|' + LowerCase(AComponent.Name) + '|', mLibrary.Files) = 0 then
    begin
      Continue;
    end;
    Result := VersionOf(mLibrary, AComponent.Version, mVersion, mTag);
    if Result then
    begin
      APackage.Lookups := LookupsOf(mLibrary, mVersion, mLibrary.TagPrefix + mTag);
      APackage.Product := mLibrary.Product;
      APackage.Version := mVersion;
      APackage.Imprecise := mLibrary.Product = cOpenSsl;
      APackage.Unreliable := mLibrary.Unreliable;
      APackage.WholeProduct := mLibrary.WholeProduct;
    end;
    Exit;
  end;
  Result := False;
end;

/// <summary>Zahl der Stelle AIndex (ab 0) aus AParts; '0', wenn sie fehlt.</summary>
function PartOf(const AParts: TArray<string>; AIndex: Integer): string;
begin
  Result := '0';
  if (AIndex < Length(AParts)) and IsNumber(AParts[AIndex]) then
  begin
    Result := AParts[AIndex];
  end;
end;

/// <summary>Tag aus dem Muster APattern (sbom.knownLibraries) mit AVersion und den Stellen AParts.</summary>
function TagOf(const APattern, AVersion: string; const AParts: TArray<string>): string;
const
  cPlaceholders: array[0..cReleaseParts] of string = (TSbomKnownLibrarySetting.cMajor,
    TSbomKnownLibrarySetting.cMinor, TSbomKnownLibrarySetting.cPatch, TSbomKnownLibrarySetting.cBuild);
var
  mIndex: Integer;
begin
  Result := StringReplace(APattern, TSbomKnownLibrarySetting.cVersion, AVersion, [rfReplaceAll]);
  for mIndex := Low(cPlaceholders) to High(cPlaceholders) do
  begin
    Result := StringReplace(Result, cPlaceholders[mIndex], PartOf(AParts, mIndex), [rfReplaceAll]);
  end;
end;

/// <summary>DLL aus sbom.knownLibraries: der erste Eintrag, dessen Maske auf den Dateinamen passt. AKnown ist True,
/// sobald einer passt, auch wenn die Version fehlt: Die Tabelle gilt für die Datei dann nicht mehr.</summary>
function TrySetting(const AComponent: TSbomComponent; const ASettings: TArray<TSbomKnownLibrarySetting>;
  out AKnown: Boolean; out APackage: TSbomPackageId): Boolean;
var
  mSetting: TSbomKnownLibrarySetting;
  mParts: TArray<string>;
begin
  AKnown := False;
  APackage := Default(TSbomPackageId);
  Result := False;
  for mSetting in ASettings do
  begin
    if not TTextGlob.Matches(mSetting.FileMask, AComponent.Name) then
    begin
      Continue;
    end;
    AKnown := True;
    mParts := VersionParts(AComponent.Version);
    Result := DottedVersion(mParts, True, APackage.Version);
    if Result then
    begin
      APackage.Product := mSetting.Product;
      APackage.Lookups := [TSbomLookup.Git(mSetting.Repository, [TagOf(mSetting.Tag, APackage.Version, mParts)])];
    end;
    Exit;
  end;
end;

function DateOf(const AIso: string): TDateTime;
var
  mParts: TArray<string>;
begin
  mParts := AIso.Split(['-']);
  Result := EncodeDate(StrToInt(mParts[0]), StrToInt(mParts[1]), StrToInt(mParts[2]));
end;

/// <summary>AVersion gehört zur Fassung ABranch: 1.0.2u zu 1.0.2, 12.5 zu 12, aber 1.0.20 nicht zu 1.0.2.</summary>
function InBranch(const AVersion, ABranch: string): Boolean;
begin
  Result := AVersion.StartsWith(ABranch) and ((Length(AVersion) = Length(ABranch)) or
    not CharInSet(AVersion[Length(ABranch) + 1], ['0'..'9']));
end;

/// <summary>Zahl am Anfang von APart (2 zu "2u"); MaxInt, wenn sie nicht hineinpasst.</summary>
function NumberOf(const APart: string): Integer;
var
  mEnd: Integer;
begin
  mEnd := 1;
  while (mEnd <= Length(APart)) and CharInSet(APart[mEnd], ['0'..'9']) do
  begin
    Inc(mEnd);
  end;
  Result := StrToIntDef(Copy(APart, 1, mEnd - 1), MaxInt);
end;

/// <summary>Fassung von AVersion mit so vielen Stellen wie AOldest, wenn sie älter ist (4.1.22 vor 5.0: 4.1);
/// sonst ''.</summary>
function OlderBranch(const AVersion, AOldest: string): string;
var
  mParts, mOldest: TArray<string>;
  mIndex, mNumber, mOrder: Integer;
begin
  Result := '';
  mParts := AVersion.Split(['.']);
  mOldest := AOldest.Split(['.']);
  mOrder := 0;
  for mIndex := 0 to High(mOldest) do
  begin
    mNumber := 0;
    if mIndex < Length(mParts) then
    begin
      mNumber := NumberOf(mParts[mIndex]);
    end;
    if mOrder = 0 then
    begin
      mOrder := mNumber - NumberOf(mOldest[mIndex]);
    end;
    Result := Result + '.' + IntToStr(mNumber);
  end;
  Delete(Result, 1, 1);
  if mOrder >= 0 then
  begin
    Result := '';
  end;
end;

{ TSbomKnownLibraries }

class function TSbomKnownLibraries.TryIdentify(const AComponent: TSbomComponent;
  const ASettings: TArray<TSbomKnownLibrarySetting>; out APackage: TSbomPackageId): Boolean;
var
  mKnown: Boolean;
begin
  APackage := Default(TSbomPackageId);
  if AComponent.Purl <> '' then
  begin
    APackage.Purl := TSbomPackageUrl.WithVersion(Trim(AComponent.Purl), Trim(AComponent.Version));
    Result := APackage.Purl <> '';
    APackage.Lookups := TSbomPackageUrl.Lookups(APackage.Purl);
  end
  else
  begin
    // Bibliotheken aus Quelltext heißen wie ihr Ordner; die Masken gelten nur Dateien.
    mKnown := False;
    Result := (AComponent.Kind = TSbomComponentKind.RuntimeLibrary) and
      TrySetting(AComponent, ASettings, mKnown, APackage);
    if not mKnown then
    begin
      Result := TryLibrary(AComponent, APackage);
    end;
  end;
end;

class function TSbomKnownLibraries.EndOfLife(const APackage: TSbomPackageId; ANow: TDateTime): TSbomEndOfLife;
var
  mEnd: TKnownEndOfLife;
  mBranch: string;
  mOldest: Boolean;
begin
  Result := Default(TSbomEndOfLife);
  mOldest := True;
  for mEnd in cEndOfLife do
  begin
    if mEnd.Product <> APackage.Product then
    begin
      Continue;
    end;
    mBranch := '';
    if InBranch(APackage.Version, mEnd.Branch) then
    begin
      mBranch := mEnd.Branch;
    end
    else if mOldest then
    begin
      mBranch := OlderBranch(APackage.Version, mEnd.Branch);
    end;
    mOldest := False;
    if (mBranch <> '') and (ANow >= DateOf(mEnd.Since)) then
    begin
      Result.Branch := mEnd.Product + ' ' + mBranch;
      Result.Since := DateOf(mEnd.Since);
      Exit;
    end;
  end;
end;

/// <summary>Ist die Fassung AVersion (3.50.4) mindestens AMinimum? Fehlende Stellen zählen als 0.</summary>
function IsAtLeast(const AVersion, AMinimum: string): Boolean;
var
  mVersion, mMinimum: TArray<string>;
  mIndex, mPart: Integer;
begin
  mVersion := VersionParts(AVersion);
  mMinimum := VersionParts(AMinimum);
  for mIndex := 0 to High(mMinimum) do
  begin
    mPart := 0;
    if mIndex <= High(mVersion) then
    begin
      mPart := StrToIntDef(mVersion[mIndex], 0);
    end;
    if mPart <> StrToInt(mMinimum[mIndex]) then
    begin
      Exit(mPart > StrToInt(mMinimum[mIndex]));
    end;
  end;
  Result := True;
end;

class function TSbomKnownLibraries.IsFixed(const AId, AVersion: string): Boolean;
var
  mFix: TKnownFix;
begin
  for mFix in cFixes do
  begin
    if mFix.Id = AId then
    begin
      Exit(IsAtLeast(AVersion, mFix.Version));
    end;
  end;
  Result := False;
end;

end.
