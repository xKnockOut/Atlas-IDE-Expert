/// <summary>Anfrage an OSV.dev und Lesen der Antwort (#3616); ein Treffer zählt nur, wenn er die gefragte Fassung
/// betrifft.</summary>
/// <remarks>
/// Abfrage bei OSV.dev (#3616, https://osv.dev, POST /v1/query): Rumpf der Anfrage und Lesen der Antwort. Hinaus gehen
/// nur die Angaben einer Abfrage (Package-URL, Git-Repository mit Tag bzw. Paket von Bitnami mit Fassung) und, bei
/// Folgeseiten, page_token.
///
/// Machbarkeit (#3616): Bei Git-Repositorys meldet OSV.dev auch Lücken, die im Zweig der Fassung längst behoben sind
/// (OpenSSL 1.0.2u: 46 Treffer, 42 davon vor der Veröffentlichung von 1.0.2u bekannt). Ein Treffer zählt deshalb nur,
/// wenn OSV den Tag selbst unter affected[].versions nennt. In den übrigen Ökosystemen vergleicht OSV.dev die Fassung
/// selbst.
///
/// Dieselbe Lücke kommt aus mehreren Quellen unter eigenen Kennungen (CVE-…, BIT-…, GHSA-…), die sich über aliases
/// nennen. Distinct führt sie zusammen.</remarks>
unit Atlas.Common.Sbom.Internals.Osv;

interface

uses
  Atlas.Common.Sbom.Contract;

type
  /// <summary>Eine Seite der Antwort von OSV.dev.</summary>
  TSbomOsvPage = record
    /// <summary>Treffer, nach Schweregrad (höchster zuerst) und Kennung sortiert.</summary>
    Vulnerabilities: TArray<TSbomVulnerability>;
    /// <summary>Kennungen der Treffer, die den Tag der Fassung nicht aufführen; sie fehlen in Vulnerabilities.
    /// </summary>
    Unlisted: TArray<string>;
    /// <summary>next_page_token; '' = letzte Seite.</summary>
    NextToken: string;
  end;

  TSbomOsv = class
  public const
    cQueryUrl = 'https://api.osv.dev/v1/query';
    /// <summary>Höchstlänge der Kurzbeschreibung eines Treffers.</summary>
    cSummaryLength = 100;
  public
    /// <summary>JSON-Rumpf der Anfrage für ALookup; APageToken aus next_page_token, '' für die erste Seite.
    /// </summary>
    class function RequestBody(const ALookup: TSbomLookup; const APageToken: string): string; static;
    /// <summary>Liest die Antwort AJson auf ALookup. Nennt sie eine Schwachstelle unter zwei Kennungen, steht sie wie
    /// bei Distinct einmal darin. False, wenn AJson kein JSON-Objekt ist.</summary>
    class function TryParse(const AJson: string; const ALookup: TSbomLookup; out APage: TSbomOsvPage): Boolean;
      static;
    /// <summary>Jede Schwachstelle von AVulns einmal, auch wenn sie unter mehreren Kennungen darin steht (id und
    /// aliases, in beiden Richtungen): mit der CVE-Kennung, wenn es eine gibt, dem höchsten Schweregrad und allen
    /// Kennungen in Aliases. Zwei verschiedene CVE-Kennungen bleiben immer zwei Schwachstellen.</summary>
    class function Distinct(const AVulns: TArray<TSbomVulnerability>): TArray<TSbomVulnerability>; static;
    /// <summary>Zahl verschiedener Kennungen in AUnlisted, die weder als Id noch als Alias in AVulns stehen.</summary>
    class function UnlistedCount(const AUnlisted: TArray<string>; const AVulns: TArray<TSbomVulnerability>): Integer;
      static;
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
  Atlas.Common.Sbom.Internals.Cvss,
  Atlas.Common.Sbom.Internals.KnownLibraries;

const
  cEllipsis = '…';
  /// <summary>Beginn der Kennungen, die alle Quellen gemeinsam haben.</summary>
  cCvePrefix = 'CVE-';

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

/// <summary>Bei einem Git-Repository nennt OSV den Tag unter affected[].versions; sonst zählt jeder Treffer (OSV
/// vergleicht dort selbst die Version), außer die Datenbank verschweigt, dass die Fassung behoben ist.</summary>
function Affects(AVuln: TJSONObject; const ALookup: TSbomLookup): Boolean;
var
  mAffected: TJSONObject;
  mVersion: string;
begin
  if ALookup.Ecosystem <> TSbomLookup.cGit then
  begin
    Exit(not TSbomKnownLibraries.IsFixed(TJsonRead.Text(AVuln, 'id'), ALookup.Version));
  end;
  for mAffected in TJsonRead.Objects(AVuln, 'affected') do
  begin
    for mVersion in TJsonRead.Strings(mAffected, 'versions') do
    begin
      if MatchStr(mVersion, ALookup.Tags) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

/// <summary>AVuln trägt selbst eine CVE-Kennung.</summary>
function HasCveId(const AVuln: TSbomVulnerability): Boolean;
begin
  Result := StartsText(cCvePrefix, AVuln.Id);
end;

/// <summary>ALeft und ARight haben eine Kennung gemeinsam (id oder aliases); zwei mit eigener CVE-Kennung nur, wenn es
/// dieselbe ist.</summary>
function IsSame(const ALeft, ARight: TSbomVulnerability): Boolean;
var
  mAlias: string;
begin
  Result := ALeft.Id = ARight.Id;
  if Result or (HasCveId(ALeft) and HasCveId(ARight)) then
  begin
    Exit;
  end;
  // Oft nennt nur einer der beiden Einträge den anderen, oder beide nennen nur einen dritten.
  Result := MatchStr(ALeft.Id, ARight.Aliases) or MatchStr(ARight.Id, ALeft.Aliases);
  for mAlias in ALeft.Aliases do
  begin
    Result := Result or MatchStr(mAlias, ARight.Aliases);
  end;
end;

/// <summary>Ergänzt AVuln um die Kennungen, den Schweregrad und die Kurzbeschreibung von AOther.</summary>
procedure Merge(var AVuln: TSbomVulnerability; const AOther: TSbomVulnerability);
var
  mNames: TArray<string>;
  mName: string;
begin
  mNames := AOther.Aliases + [AOther.Id];
  for mName in mNames do
  begin
    if (mName <> AVuln.Id) and not MatchStr(mName, AVuln.Aliases) then
    begin
      AVuln.Aliases := AVuln.Aliases + [mName];
    end;
  end;
  AVuln.Severity := HigherSeverity(AVuln.Severity, AOther.Severity);
  if AVuln.Summary = '' then
  begin
    AVuln.Summary := AOther.Summary;
  end;
end;

/// <summary>AVuln unter der CVE-Kennung aus seinen Aliassen; die bisherige Kennung wird zum Alias. Ohne CVE-Alias
/// bleibt AVuln, wie es ist.</summary>
function WithCveId(const AVuln: TSbomVulnerability): TSbomVulnerability;
var
  mAlias: string;
begin
  Result := AVuln;
  if HasCveId(AVuln) then
  begin
    Exit;
  end;
  for mAlias in AVuln.Aliases do
  begin
    if StartsText(cCvePrefix, mAlias) then
    begin
      Result := Default(TSbomVulnerability);
      Result.Id := mAlias;
      Merge(Result, AVuln);
      Exit;
    end;
  end;
end;

/// <summary>Führt die Einträge von AVulns mit (ACve) bzw. ohne eigene CVE-Kennung in AInto zusammen.</summary>
procedure MergeInto(var AInto: TArray<TSbomVulnerability>; const AVulns: TArray<TSbomVulnerability>; ACve: Boolean);
var
  mVuln: TSbomVulnerability;
  mIndex: Integer;
begin
  for mVuln in AVulns do
  begin
    if HasCveId(mVuln) <> ACve then
    begin
      Continue;
    end;
    mIndex := 0;
    while (mIndex < Length(AInto)) and not IsSame(AInto[mIndex], mVuln) do
    begin
      Inc(mIndex);
    end;
    if mIndex < Length(AInto) then
    begin
      Merge(AInto[mIndex], mVuln);
    end
    else
    begin
      AInto := AInto + [WithCveId(mVuln)];
    end;
  end;
end;

/// <summary>Erster Eintrag nach AIndex mit einer gemeinsamen Kennung; -1 ohne.</summary>
function NextSame(const AVulns: TArray<TSbomVulnerability>; AIndex: Integer): Integer;
var
  mOther: Integer;
begin
  for mOther := AIndex + 1 to High(AVulns) do
  begin
    if IsSame(AVulns[AIndex], AVulns[mOther]) then
    begin
      Exit(mOther);
    end;
  end;
  Result := -1;
end;

/// <summary>Führt Einträge zusammen, die erst ein späterer Treffer mit seinen Kennungen verbunden hat.</summary>
procedure JoinLinked(var AVulns: TArray<TSbomVulnerability>);
var
  mIndex, mOther: Integer;
begin
  mIndex := 0;
  while mIndex <= High(AVulns) do
  begin
    mOther := NextSame(AVulns, mIndex);
    if mOther < 0 then
    begin
      Inc(mIndex);
      Continue;
    end;
    Merge(AVulns[mIndex], AVulns[mOther]);
    AVulns[mIndex] := WithCveId(AVulns[mIndex]);
    Delete(AVulns, mOther, 1);
    // Die neuen Kennungen können auch einen früheren Eintrag treffen.
    mIndex := 0;
  end;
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

class function TSbomOsv.RequestBody(const ALookup: TSbomLookup; const APageToken: string): string;
begin
  if ALookup.Ecosystem = '' then
  begin
    Result := '{"package":{"purl":' + TJsonText.Quote(ALookup.Name) + '}';
  end
  else
  begin
    Result := '{"package":{"name":' + TJsonText.Quote(ALookup.Name) + ',"ecosystem":' +
      TJsonText.Quote(ALookup.Ecosystem) + '},"version":' + TJsonText.Quote(ALookup.Version);
  end;
  if APageToken <> '' then
  begin
    Result := Result + ',"page_token":' + TJsonText.Quote(APageToken);
  end;
  Result := Result + '}';
end;

class function TSbomOsv.TryParse(const AJson: string; const ALookup: TSbomLookup;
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
      if not Affects(mItem, ALookup) then
      begin
        // Behobene ohne Angabe der Datenbank sind keine offene Frage.
        if ALookup.Ecosystem = TSbomLookup.cGit then
        begin
          APage.Unlisted := APage.Unlisted + [WithCveId(VulnerabilityOf(mItem)).Id];
        end;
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
begin
  // Zuerst die CVE-Einträge: Sie stehen für sich, die übrigen ordnen sich ihnen zu.
  Result := nil;
  MergeInto(Result, AVulns, True);
  MergeInto(Result, AVulns, False);
  JoinLinked(Result);
end;

class function TSbomOsv.UnlistedCount(const AUnlisted: TArray<string>;
  const AVulns: TArray<TSbomVulnerability>): Integer;
var
  mSeen: TArray<string>;
  mVuln: TSbomVulnerability;
  mId: string;
begin
  mSeen := nil;
  for mVuln in AVulns do
  begin
    mSeen := mSeen + [mVuln.Id] + mVuln.Aliases;
  end;
  Result := 0;
  for mId in AUnlisted do
  begin
    if not MatchStr(mId, mSeen) then
    begin
      mSeen := mSeen + [mId];
      Inc(Result);
    end;
  end;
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
