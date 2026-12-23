/// <summary>Anfrage an OSV.dev und Lesen der Antwort (#3616); ein Treffer zählt nur, wenn OSV die Fassung selbst
/// nennt.</summary>
/// <remarks>
/// Abfrage bei OSV.dev (#3616, https://osv.dev, POST /v1/query): Rumpf der Anfrage und Lesen der Antwort. Hinaus gehen
/// nur die Paketkennung (Package-URL bzw. Git-Repository mit Tag) und, bei Folgeseiten, page_token.
///
/// Machbarkeit (#3616): Bei Git-Repositorys meldet OSV.dev auch Lücken, die im Zweig der Fassung längst behoben sind
/// (OpenSSL 1.0.2u: 46 Treffer, 42 davon vor der Veröffentlichung von 1.0.2u bekannt). Ein Treffer zählt deshalb nur,
/// wenn OSV den Tag selbst unter affected[].versions nennt.</remarks>
unit Atlas.Common.Sbom.Osv;

interface

uses
  Atlas.Common.Sbom.Contract;

type
  /// <summary>Eine Seite der Antwort von OSV.dev.</summary>
  TSbomOsvPage = record
    /// <summary>Treffer, nach Schweregrad (höchster zuerst) und Kennung sortiert.</summary>
    Vulnerabilities: TArray<TSbomVulnerability>;
    /// <summary>Zahl der Treffer, die den Tag der Fassung nicht aufführen; sie fehlen in Vulnerabilities.</summary>
    Unlisted: Integer;
    /// <summary>next_page_token; '' = letzte Seite.</summary>
    NextToken: string;
  end;

  TSbomOsv = class
  public const
    cQueryUrl = 'https://api.osv.dev/v1/query';
    /// <summary>Höchstlänge der Kurzbeschreibung eines Treffers.</summary>
    cSummaryLength = 100;
  public
    /// <summary>JSON-Rumpf der Anfrage für APackage; APageToken aus next_page_token, '' für die erste Seite.
    /// </summary>
    class function RequestBody(const APackage: TSbomPackageId; const APageToken: string): string; static;
    /// <summary>Liest die Antwort AJson zu APackage. Nennt sie eine Schwachstelle unter zwei Kennungen (aliases),
    /// zählt die erste. False, wenn AJson kein JSON-Objekt ist.</summary>
    class function TryParse(const AJson: string; const APackage: TSbomPackageId; out APage: TSbomOsvPage): Boolean;
      static;
    /// <summary>AVulns ohne die, die unter anderer Kennung (aliases, in beiden Richtungen) schon davor stehen.
    /// </summary>
    class function Distinct(const AVulns: TArray<TSbomVulnerability>): TArray<TSbomVulnerability>; static;
    /// <summary>Treffer sortieren: höchster Schweregrad zuerst, dann nach Kennung.</summary>
    class procedure Sort(var AVulns: TArray<TSbomVulnerability>); static;
    /// <summary>Art der Package-URL (pkg:github), wenn OSV.dev sie nicht führt: Die Antwort wäre immer leer, auch bei
    /// bekannten Schwachstellen. '' = OSV.dev kann APackage beantworten.</summary>
    class function UnansweredType(const APackage: TSbomPackageId): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  System.Generics.Defaults,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.Sbom.Cvss;

const
  cEllipsis = '…';
  /// <summary>Arten von Package-URLs ohne Ökosystem bei OSV.dev: Quelltextablagen statt Paketregister.</summary>
  cUnansweredTypes: array[0..2] of string = ('pkg:github', 'pkg:gitlab', 'pkg:bitbucket');

/// <summary>Der höhere von zwei Schweregraden; ein bekannter geht Unknown vor.</summary>
function HigherSeverity(ALeft, ARight: TSbomSeverity): TSbomSeverity;
begin
  Result := ALeft;
  if ARight > ALeft then
  begin
    Result := ARight;
  end;
end;

/// <summary>Stufe aus database_specific.severity (GitHub: LOW, MODERATE, HIGH, CRITICAL); Unknown sonst.</summary>
function DatabaseSeverity(const AText: string): TSbomSeverity;
const
  cNames: array[0..4] of string = ('LOW', 'MODERATE', 'MEDIUM', 'HIGH', 'CRITICAL');
  cSeverities: array[0..4] of TSbomSeverity = (TSbomSeverity.Low, TSbomSeverity.Medium, TSbomSeverity.Medium,
    TSbomSeverity.High, TSbomSeverity.Critical);
var
  mIndex: Integer;
begin
  mIndex := IndexStr(UpperCase(Trim(AText)), cNames);
  if mIndex < 0 then
  begin
    Result := TSbomSeverity.Unknown;
  end
  else
  begin
    Result := cSeverities[mIndex];
  end;
end;

/// <summary>Schweregrad nach der Datenbank, sonst der höchste aus den CVSS-Vektoren; Unknown ohne beides.</summary>
function SeverityOf(AVuln: TJSONObject): TSbomSeverity;
var
  mScore: TJSONObject;
begin
  Result := DatabaseSeverity(TJsonRead.Text(TJsonRead.Obj(AVuln, 'database_specific'), 'severity'));
  if Result <> TSbomSeverity.Unknown then
  begin
    Exit;
  end;
  for mScore in TJsonRead.Objects(AVuln, 'severity') do
  begin
    Result := HigherSeverity(Result, TSbomCvss.Severity(TJsonRead.Text(mScore, 'score')));
  end;
end;

/// <summary>summary, sonst die erste Zeile von details; höchstens cSummaryLength Zeichen.</summary>
function SummaryOf(AVuln: TJSONObject): string;
var
  mEnd: Integer;
begin
  Result := TJsonRead.TrimmedText(AVuln, 'summary');
  if Result = '' then
  begin
    Result := TJsonRead.TrimmedText(AVuln, 'details');
    mEnd := Pos(#10, Result);
    if mEnd > 0 then
    begin
      Result := Trim(Copy(Result, 1, mEnd - 1));
    end;
  end;
  if Length(Result) > TSbomOsv.cSummaryLength then
  begin
    Result := TrimRight(Copy(Result, 1, TSbomOsv.cSummaryLength - Length(cEllipsis))) + cEllipsis;
  end;
end;

/// <summary>Bei einem Git-Repository nennt OSV den Tag unter affected[].versions; bei einer Package-URL zählt jeder
/// Treffer (OSV vergleicht dort selbst die Version).</summary>
function Affects(AVuln: TJSONObject; const APackage: TSbomPackageId): Boolean;
var
  mAffected: TJSONObject;
  mVersion: string;
begin
  if APackage.Tag = '' then
  begin
    Exit(True);
  end;
  for mAffected in TJsonRead.Objects(AVuln, 'affected') do
  begin
    for mVersion in TJsonRead.Strings(mAffected, 'versions') do
    begin
      if mVersion = APackage.Tag then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

/// <summary>True, wenn AVuln unter seiner oder einer anderen Kennung (aliases) schon in AKnown steht.</summary>
function IsKnown(const AVuln: TSbomVulnerability; const AKnown: TArray<TSbomVulnerability>): Boolean;
var
  mKnown: TSbomVulnerability;
begin
  for mKnown in AKnown do
  begin
    // Oft nennt nur einer der beiden Einträge den anderen.
    if (mKnown.Id = AVuln.Id) or MatchStr(mKnown.Id, AVuln.Aliases) or MatchStr(AVuln.Id, mKnown.Aliases) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Kennungen, Kurzbeschreibung und Schweregrad des Treffers AItem.</summary>
function VulnerabilityOf(AItem: TJSONObject): TSbomVulnerability;
begin
  Result := Default(TSbomVulnerability);
  Result.Id := TJsonRead.TrimmedText(AItem, 'id');
  Result.Aliases := TJsonRead.Strings(AItem, 'aliases');
  Result.Summary := SummaryOf(AItem);
  Result.Severity := SeverityOf(AItem);
end;

{ TSbomOsv }

class function TSbomOsv.RequestBody(const APackage: TSbomPackageId; const APageToken: string): string;
begin
  if APackage.Purl <> '' then
  begin
    Result := '{"package":{"purl":' + TJsonText.Quote(APackage.Purl) + '}';
  end
  else
  begin
    Result := '{"package":{"name":' + TJsonText.Quote(APackage.Repository) + ',"ecosystem":"GIT"},"version":' +
      TJsonText.Quote(APackage.Tag);
  end;
  if APageToken <> '' then
  begin
    Result := Result + ',"page_token":' + TJsonText.Quote(APageToken);
  end;
  Result := Result + '}';
end;

class function TSbomOsv.TryParse(const AJson: string; const APackage: TSbomPackageId;
  out APage: TSbomOsvPage): Boolean;
var
  mRoot, mItem: TJSONObject;
begin
  APage := Default(TSbomOsvPage);
  mRoot := TJsonRead.ParseObject(AJson);
  Result := mRoot <> nil;
  if not Result then
  begin
    Exit;
  end;
  try
    APage.NextToken := TJsonRead.TrimmedText(mRoot, 'next_page_token');
    for mItem in TJsonRead.Objects(mRoot, 'vulns') do
    begin
      if not Affects(mItem, APackage) then
      begin
        Inc(APage.Unlisted);
      end
      else
      begin
        APage.Vulnerabilities := APage.Vulnerabilities + [VulnerabilityOf(mItem)];
      end;
    end;
  finally
    mRoot.Free;
  end;
  APage.Vulnerabilities := Distinct(APage.Vulnerabilities);
  Sort(APage.Vulnerabilities);
end;

class function TSbomOsv.Distinct(const AVulns: TArray<TSbomVulnerability>): TArray<TSbomVulnerability>;
var
  mVuln: TSbomVulnerability;
begin
  Result := nil;
  for mVuln in AVulns do
  begin
    if not IsKnown(mVuln, Result) then
    begin
      Result := Result + [mVuln];
    end;
  end;
end;

class function TSbomOsv.UnansweredType(const APackage: TSbomPackageId): string;
var
  mType: string;
begin
  for mType in cUnansweredTypes do
  begin
    if StartsText(mType + '/', APackage.Purl) then
    begin
      Exit(mType);
    end;
  end;
  Result := '';
end;

class procedure TSbomOsv.Sort(var AVulns: TArray<TSbomVulnerability>);
begin
  TArray.Sort<TSbomVulnerability>(AVulns, TComparer<TSbomVulnerability>.Construct(
    function(const ALeft, ARight: TSbomVulnerability): Integer
    begin
      Result := Ord(ARight.Severity) - Ord(ALeft.Severity);
      if Result = 0 then
      begin
        Result := CompareStr(ALeft.Id, ARight.Id);
      end;
    end));
end;

end.
