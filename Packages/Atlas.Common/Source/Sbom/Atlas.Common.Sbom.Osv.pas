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
  TSbomOsv = class
  public const
    cQueryUrl = 'https://api.osv.dev/v1/query';
    /// <summary>Höchstlänge der Kurzbeschreibung eines Treffers.</summary>
    cSummaryLength = 100;
  public
    /// <summary>JSON-Rumpf der Anfrage für APackage; APageToken aus next_page_token, '' für die erste Seite.
    /// </summary>
    class function RequestBody(const APackage: TSbomPackageId; const APageToken: string): string; static;
    /// <summary>Treffer der Antwort AJson, nach Schweregrad (höchster zuerst) und Kennung sortiert; ANextPage aus
    /// next_page_token ('' = letzte Seite). False, wenn AJson kein JSON-Objekt ist.</summary>
    class function TryParse(const AJson: string; const APackage: TSbomPackageId;
      out AVulns: TArray<TSbomVulnerability>; out ANextPage: string): Boolean; static;
    /// <summary>Treffer sortieren: höchster Schweregrad zuerst, dann nach Kennung.</summary>
    class procedure Sort(var AVulns: TArray<TSbomVulnerability>); static;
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
    Result := TSbomCvss.Severity(TJsonRead.Text(mScore, 'score'));
    if Result <> TSbomSeverity.Unknown then
    begin
      Exit;
    end;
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
  out AVulns: TArray<TSbomVulnerability>; out ANextPage: string): Boolean;
var
  mRoot, mItem: TJSONObject;
  mVuln: TSbomVulnerability;
begin
  AVulns := nil;
  ANextPage := '';
  mRoot := TJsonRead.ParseObject(AJson);
  Result := mRoot <> nil;
  if not Result then
  begin
    Exit;
  end;
  try
    ANextPage := TJsonRead.TrimmedText(mRoot, 'next_page_token');
    for mItem in TJsonRead.Objects(mRoot, 'vulns') do
    begin
      if Affects(mItem, APackage) then
      begin
        mVuln := Default(TSbomVulnerability);
        mVuln.Id := TJsonRead.TrimmedText(mItem, 'id');
        mVuln.Summary := SummaryOf(mItem);
        mVuln.Severity := SeverityOf(mItem);
        AVulns := AVulns + [mVuln];
      end;
    end;
  finally
    mRoot.Free;
  end;
  Sort(AVulns);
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
