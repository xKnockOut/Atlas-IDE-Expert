/// <summary>Macht aus der Package-URL einer Komponente die Abfragen bei OSV.dev (#3616).</summary>
/// <remarks>
/// Package-URL (https://github.com/package-url/purl-spec): pkg:Art/Namensraum/Name@Fassung?Qualifier#Unterpfad. OSV.dev
/// beantwortet nur Arten mit eigenem Ökosystem, vor allem die Paketregister; auf alle übrigen antwortet es mit einem
/// leeren Objekt, auch bei bekannten Schwachstellen. Deshalb:
///
/// - Paketregister (pkg:nuget, pkg:npm …) gehen als Package-URL hinaus, ohne Unterpfad und Qualifier: Die sagen nichts
///   über die Schwachstellen und können Adressen im eigenen Netz enthalten (repository_url). Nur distro bleibt, davon
///   hängt bei pkg:deb die Antwort ab, und bei pkg:julia uuid: Ohne sie lehnt OSV.dev die Anfrage ab, sie wird dann
///   nicht gefragt.
/// - pkg:apk/alpine wird nicht gefragt (#4353): Auf die Package-URL mit Fassung antwortet OSV.dev immer leer, und im
///   Ökosystem Alpine:v3.18 kennt es nur die Quellpakete. Zu libcrypto3 käme auch dort nichts, obwohl openssl betroffen
///   ist; das sähe wie „keine Schwachstellen“ aus. Andere Distributionen mit apk (Wolfi, Chainguard) beantwortet es.
/// - pkg:github, pkg:gitlab und pkg:bitbucket werden zur Abfrage des Git-Repositorys. Aus der Package-URL geht nicht
///   hervor, ob dessen Tags mit v beginnen; ein Treffer zählt deshalb mit beiden Schreibweisen. Eine Anfrage genügt:
///   OSV.dev vergleicht bei der Suche nur die Zahlen der Fassung.
/// - Alles andere ist nicht zu beantworten und wird nicht gefragt. Dazu gehört ein Commit als Fassung: Zu ihm führt
///   OSV.dev keine Tags auf.</remarks>
unit Atlas.Common.Sbom.Internals.PackageUrl;

interface

uses
  Atlas.Common.Sbom.Contract;

type
  /// <summary>Package-URLs für den Abgleich mit OSV.dev.</summary>
  TSbomPackageUrl = class
  public
    /// <summary>APurl mit der Fassung AVersion vor Qualifiern (?…) und Unterpfad (#…), wenn sie noch keine hat; ''
    /// ohne jede Fassung.</summary>
    class function WithVersion(const APurl, AVersion: string): string; static;
    /// <summary>Art von APurl in Kleinbuchstaben: pkg:nuget.</summary>
    class function KindOf(const APurl: string): string; static;
    /// <summary>Host der Repositorys zur Art AKind (github.com); '' bei allen anderen Arten.</summary>
    class function RepositoryHost(const AKind: string): string; static;
    /// <summary>Fehlt APurl die uuid, ohne die OSV.dev zu Paketen für Julia nicht antwortet?</summary>
    class function LacksUuid(const APurl: string): Boolean; static;
    /// <summary>Was OSV.dev an APurl nicht beantwortet: die Art wie KindOf, bei Alpine mit der Distribution
    /// (pkg:apk/alpine), denn andere mit apk beantwortet es.</summary>
    class function UnansweredKind(const APurl: string): string; static;
    /// <summary>Abfragen zu APurl; nil, wenn OSV.dev sie nicht beantworten kann.</summary>
    class function Lookups(const APurl: string): TArray<TSbomLookup>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Uris;

type
  /// <summary>Teile einer Package-URL, noch mit %XX.</summary>
  TPurlParts = record
    /// <summary>pkg:nuget.</summary>
    Kind: string;
    /// <summary>Namensraum und Name, mit / getrennt.</summary>
    Path: string;
    /// <summary>Fassung; '' ohne.</summary>
    Version: string;
    /// <summary>Qualifier (name=wert) in ihrer Reihenfolge.</summary>
    Qualifiers: TArray<string>;
  end;

  /// <summary>Art von Package-URLs, die ein Git-Repository nennt.</summary>
  TRepositoryKind = record
    Kind: string;
    Host: string;
  end;

const
  cScheme = 'pkg:';
  cGitLab = 'pkg:gitlab';
  cRepositoryKinds: array[0..2] of TRepositoryKind = (
    (Kind: 'pkg:github'; Host: 'github.com'),
    (Kind: cGitLab; Host: 'gitlab.com'),
    (Kind: 'pkg:bitbucket'; Host: 'bitbucket.org'));
  /// <summary>Arten, zu denen OSV.dev ein Ökosystem mit Einträgen führt (Stand 2026-12).</summary>
  cRegistryKinds: array[0..20] of string = ('pkg:apk', 'pkg:bitnami', 'pkg:cargo', 'pkg:composer', 'pkg:cran',
    'pkg:deb', 'pkg:dhi', 'pkg:gem', 'pkg:golang', 'pkg:gradle', 'pkg:hackage', 'pkg:hex', 'pkg:julia', 'pkg:maven',
    'pkg:npm', 'pkg:nuget', 'pkg:opam', 'pkg:pub', 'pkg:pypi', 'pkg:rpm', 'pkg:swift');
  cDistro = 'distro=';
  cUuid = 'uuid=';
  cRepositoryUrl = 'repository_url=';
  /// <summary>Art der Pakete für Julia; ohne uuid nicht zu beantworten.</summary>
  cJulia = 'pkg:julia';
  /// <summary>Art der Pakete mit apk und die Distribution, die OSV.dev so nicht beantwortet.</summary>
  cApk = 'pkg:apk';
  cAlpine = 'alpine/';
  cAlpineKind = 'pkg:apk/alpine';
  cGitSuffix = '.git';
  /// <summary>Besitzer und Name; nur GitLab kennt weitere Ebenen (Untergruppen).</summary>
  cRepositoryLevels = 2;
  /// <summary>So lang ist ein Commit: abgekürzt mindestens 7 Stellen, ganz 40 (SHA-1) oder 64 (SHA-256).</summary>
  cMinCommit = 7;
  cMaxCommit = 64;

/// <summary>AText bis vor das erste ADelimiter; ganz, wenn es fehlt.</summary>
function UpTo(const AText, ADelimiter: string): string;
begin
  Result := Copy(AText, 1, Pos(ADelimiter, AText + ADelimiter) - 1);
end;

/// <summary>Stelle des @ vor der Fassung in APath (ab 1); 0 ohne. Ein @ hinter / gehört zum Namen
/// (pkg:npm/@angular/core).</summary>
function VersionMark(const APath: string): Integer;
begin
  Result := APath.LastIndexOf('@') + 1;
  if (Result > 1) and (APath[Result - 1] = '/') then
  begin
    Result := 0;
  end;
end;

/// <summary>APurl ohne Qualifier und Unterpfad.</summary>
function PathOf(const APurl: string): string;
begin
  Result := UpTo(UpTo(APurl, '#'), '?');
end;

/// <summary>APurl in ihre Teile zerlegt.</summary>
function PartsOf(const APurl: string): TPurlParts;
var
  mPath, mRest: string;
  mMark: Integer;
begin
  Result := Default(TPurlParts);
  Result.Kind := TSbomPackageUrl.KindOf(APurl);
  mPath := PathOf(APurl);
  mRest := Copy(APurl, Length(mPath) + 1, MaxInt);
  if StartsStr('?', mRest) then
  begin
    Result.Qualifiers := UpTo(Copy(mRest, 2, MaxInt), '#').Split(['&']);
  end;
  mMark := VersionMark(mPath);
  if mMark > 0 then
  begin
    Result.Version := Copy(mPath, mMark + 1, MaxInt);
    mPath := Copy(mPath, 1, mMark - 1);
  end;
  mPath := Copy(mPath, Length(cScheme) + 1, MaxInt).Trim(['/']);
  Result.Path := Copy(mPath, Pos('/', mPath + '/') + 1, MaxInt);
end;

/// <summary>Wert des Qualifiers AName (mit =) aus AParts; '' ohne ihn.</summary>
function QualifierOf(const AParts: TPurlParts; const AName: string): string;
var
  mQualifier: string;
begin
  Result := '';
  for mQualifier in AParts.Qualifiers do
  begin
    if StartsText(AName, mQualifier) then
    begin
      Result := Copy(mQualifier, Length(AName) + 1, MaxInt);
    end;
  end;
end;

/// <summary>AText ohne %XX in AValue; False bei Zeichen, die in Adressen und Tags nicht vorkommen (Leerzeichen,
/// Steuerzeichen, alles außer ASCII).</summary>
function TryDecode(const AText: string; out AValue: string): Boolean;
const
  cFirstPrintable = '!';
  cLastPrintable = '~';
var
  mIndex: Integer;
  mChar: Char;
begin
  AValue := '';
  Result := True;
  for mIndex := 1 to Length(AText) - 1 do
  begin
    // %80 und höher ist kein ASCII; einzeln wäre es nicht einmal gültiges UTF-8.
    Result := Result and not ((AText[mIndex] = '%') and CharInSet(AText[mIndex + 1], ['8', '9', 'a'..'f', 'A'..'F']));
  end;
  if not Result then
  begin
    Exit;
  end;
  AValue := TTextUris.PercentDecode(AText);
  for mChar in AValue do
  begin
    Result := Result and (mChar >= cFirstPrintable) and (mChar <= cLastPrintable);
  end;
end;

/// <summary>AName kann Besitzer, Gruppe oder Name eines Repositorys sein.</summary>
function IsRepositoryName(const AName: string): Boolean;
var
  mChar: Char;
begin
  Result := (AName <> '') and (AName <> '.') and (AName <> '..');
  for mChar in AName do
  begin
    Result := Result and CharInSet(mChar, ['A'..'Z', 'a'..'z', '0'..'9', '-', '_', '.']);
  end;
end;

/// <summary>Adresse des Repositorys zu AParts bei AHost; False, wenn der Pfad keins nennt oder repository_url auf einen
/// anderen Host zeigt (eigener Server: nichts davon geht hinaus).</summary>
function TryRepository(const AParts: TPurlParts; const AHost: string; out ARepository: string): Boolean;
var
  mPath, mOther: string;
  mNames: TArray<string>;
  mName: string;
begin
  ARepository := '';
  Result := TryDecode(AParts.Path, mPath) and TryDecode(QualifierOf(AParts, cRepositoryUrl), mOther) and
    ((mOther = '') or ContainsText(mOther + '/', '//' + AHost + '/'));
  if not Result then
  begin
    Exit;
  end;
  if EndsText(cGitSuffix, mPath) then
  begin
    mPath := Copy(mPath, 1, Length(mPath) - Length(cGitSuffix));
  end;
  mNames := mPath.Split(['/']);
  Result := (Length(mNames) = cRepositoryLevels) or
    ((Length(mNames) > cRepositoryLevels) and (AParts.Kind = cGitLab));
  for mName in mNames do
  begin
    Result := Result and IsRepositoryName(mName);
  end;
  ARepository := 'https://' + AHost + '/' + mPath;
end;

/// <summary>AVersion sieht wie ein Commit aus: nur Hexadezimalziffern, darunter ein Buchstabe.</summary>
function IsCommit(const AVersion: string): Boolean;
var
  mChar: Char;
  mLetter: Boolean;
begin
  Result := (Length(AVersion) >= cMinCommit) and (Length(AVersion) <= cMaxCommit);
  mLetter := False;
  for mChar in AVersion do
  begin
    Result := Result and CharInSet(mChar, ['0'..'9', 'a'..'f', 'A'..'F']);
    mLetter := mLetter or not CharInSet(mChar, ['0'..'9']);
  end;
  Result := Result and mLetter;
end;

/// <summary>AVersion beginnt an der Stelle AIndex mit einer Ziffer.</summary>
function IsDigitAt(const AVersion: string; AIndex: Integer): Boolean;
begin
  Result := (Length(AVersion) >= AIndex) and CharInSet(AVersion[AIndex], ['0'..'9']);
end;

/// <summary>Schreibweisen des Tags zur Fassung AVersion: 1.3.1 und v1.3.1; andere Tags nur, wie sie sind.</summary>
function TagsOf(const AVersion: string): TArray<string>;
begin
  Result := [AVersion];
  if IsDigitAt(AVersion, 1) then
  begin
    Result := Result + ['v' + AVersion];
  end
  else if StartsStr('v', AVersion) and IsDigitAt(AVersion, 2) then
  begin
    Result := Result + [Copy(AVersion, 2, MaxInt)];
  end;
end;

/// <summary>AName (mit =) samt Wert aus AParts als einziger Qualifier einer Package-URL: ?distro=debian-11; '' ohne
/// Wert.</summary>
function OnlyQualifier(const AParts: TPurlParts; const AName: string): string;
begin
  Result := QualifierOf(AParts, AName);
  if Result <> '' then
  begin
    Result := '?' + AName + Result;
  end;
end;

/// <summary>Ist AParts ein Paket von Alpine?</summary>
function IsAlpine(const AParts: TPurlParts): Boolean;
begin
  Result := (AParts.Kind = cApk) and StartsText(cAlpine, AParts.Path);
end;

/// <summary>Abfrage des Paketregisters zu APurl mit den Teilen AParts; nil, wenn OSV.dev sie nicht beantworten
/// kann.</summary>
function RegistryLookups(const APurl: string; const AParts: TPurlParts): TArray<TSbomLookup>;
var
  mQualifier: string;
begin
  Result := nil;
  if TSbomPackageUrl.LacksUuid(APurl) or IsAlpine(AParts) then
  begin
    Exit;
  end;
  mQualifier := OnlyQualifier(AParts, cDistro);
  if AParts.Kind = cJulia then
  begin
    mQualifier := OnlyQualifier(AParts, cUuid);
  end;
  Result := [TSbomLookup.PackageUrl(PathOf(APurl) + mQualifier)];
end;

{ TSbomPackageUrl }

class function TSbomPackageUrl.WithVersion(const APurl, AVersion: string): string;
var
  mPath: string;
begin
  mPath := PathOf(APurl);
  if VersionMark(mPath) > 0 then
  begin
    Exit(APurl);
  end;
  if AVersion = '' then
  begin
    Exit('');
  end;
  Result := mPath + '@' + TTextUris.PercentEncode(AVersion).Replace('/', '%2F') +
    Copy(APurl, Length(mPath) + 1, MaxInt);
end;

class function TSbomPackageUrl.KindOf(const APurl: string): string;
var
  mPath: string;
begin
  mPath := PathOf(APurl);
  if not StartsText(cScheme, mPath) then
  begin
    Exit(LowerCase(mPath));
  end;
  Result := cScheme + LowerCase(UpTo(Copy(mPath, Length(cScheme) + 1, MaxInt).Trim(['/']), '/'));
end;

class function TSbomPackageUrl.RepositoryHost(const AKind: string): string;
var
  mKind: TRepositoryKind;
begin
  Result := '';
  for mKind in cRepositoryKinds do
  begin
    if mKind.Kind = AKind then
    begin
      Result := mKind.Host;
    end;
  end;
end;

class function TSbomPackageUrl.LacksUuid(const APurl: string): Boolean;
var
  mParts: TPurlParts;
begin
  mParts := PartsOf(APurl);
  Result := (mParts.Kind = cJulia) and (QualifierOf(mParts, cUuid) = '');
end;

class function TSbomPackageUrl.UnansweredKind(const APurl: string): string;
var
  mParts: TPurlParts;
begin
  mParts := PartsOf(APurl);
  Result := mParts.Kind;
  if IsAlpine(mParts) then
  begin
    Result := cAlpineKind;
  end;
end;

class function TSbomPackageUrl.Lookups(const APurl: string): TArray<TSbomLookup>;
var
  mParts: TPurlParts;
  mHost, mRepository, mVersion: string;
begin
  Result := nil;
  mParts := PartsOf(APurl);
  mHost := RepositoryHost(mParts.Kind);
  if mHost <> '' then
  begin
    if TryRepository(mParts, mHost, mRepository) and TryDecode(mParts.Version, mVersion) and (mVersion <> '') and
      not IsCommit(mVersion) then
    begin
      Result := [TSbomLookup.Git(mRepository, TagsOf(mVersion))];
    end;
  end
  else if MatchStr(mParts.Kind, cRegistryKinds) then
  begin
    Result := RegistryLookups(APurl, mParts);
  end;
end;

end.
