/// <summary>Gleicht die Komponenten einer Stückliste mit OSV.dev ab (#3616) und schreibt den Bericht für die
/// Kommandozeile.</summary>
/// <remarks>
/// Abgleich der Komponenten einer Stückliste mit OSV.dev (#3616, opt-in über --vulnerabilities osv) und Bericht für
/// die Kommandozeile:
///
///   libeay32.dll 1.0.2.21 (OpenSSL 1.0.2u)
///     CVE-2023-0286  hoch  X.400 address type confusion
///     OpenSSL 1.0.2 seit 2020-01-01 ohne öffentliche Updates
///   sqlite3.dll 3.45.1.0 (SQLite 3.45.1): keine bekannten Lücken
///   Geprüft: 2 von 9 Komponenten (7 ohne Paketkennung)
///
/// Abgefragt werden nur Komponenten mit Paketkennung (Atlas.Common.Sbom.KnownLibraries); hinaus gehen nur Paketkennung
/// und Version. Der Netzzugriff kommt vom Host (ISbomHttp). Ohne Netz bleibt es bei einer Anfrage: Die übrigen
/// Komponenten tragen denselben Grund, das Lebensende bekannter Fassungen steht trotzdem im Bericht.</remarks>
unit Atlas.Common.Sbom.Vulnerabilities;

interface

uses
  Atlas.Common.Sbom.Contract;

type
  TSbomVulnerabilities = class
  public
    /// <summary>Gleicht die Komponenten von ADocument über AHttp (nil = kein Netzzugriff) ab; ANow für das
    /// Lebensende. Wirft nicht: Fehlschläge stehen je Komponente im Ergebnis.</summary>
    class function Check(const ADocument: TSbomDocument; const AHttp: ISbomHttp;
      ANow: TDateTime): TSbomVulnerabilityReport; static;
    /// <summary>Bericht für den Menschen, ohne Zeilenende am Schluss.</summary>
    class function Text(const AReport: TSbomVulnerabilityReport): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Sbom.KnownLibraries,
  Atlas.Common.Sbom.Osv;

{$SCOPEDENUMS ON}

type
  TVulnerabilityText = (Unreachable, NoNetwork, Unreadable, NotChecked, NoneKnown, EndOfLife, Counts);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TVulnerabilityText] of TAtlasText = (
    (De: 'OSV.dev nicht erreichbar: %s'; En: 'OSV.dev not reachable: %s'),
    (De: 'kein Netzzugriff'; En: 'no network access'),
    (De: 'Antwort von OSV.dev nicht lesbar'; En: 'answer from OSV.dev not readable'),
    (De: '%s: nicht geprüft (%s)'; En: '%s: not checked (%s)'),
    (De: '%s: keine bekannten Lücken'; En: '%s: no known vulnerabilities'),
    (De: '%s seit %s ohne öffentliche Updates'; En: '%s without public updates since %s'),
    (De: 'Geprüft: %d von %d Komponenten (%d ohne Paketkennung)';
      En: 'Checked: %d of %d components (%d without package id)'));

  cSeverityTexts: array[TSbomSeverity] of TAtlasText = (
    (De: 'unbekannt'; En: 'unknown'),
    (De: 'niedrig'; En: 'low'),
    (De: 'mittel'; En: 'medium'),
    (De: 'hoch'; En: 'high'),
    (De: 'kritisch'; En: 'critical'));

  /// <summary>Höchstzahl der Seiten je Komponente (OSV teilt große Antworten mit next_page_token).</summary>
  cMaxPages = 10;
  cIndent = '  ';

/// <summary>Fragt OSV.dev nach ACheck.Package, Seite für Seite. Kommt keine Antwort, steht der Grund in
/// AUnreachable (dann fragt Check nicht weiter).</summary>
procedure Query(const AHttp: ISbomHttp; var ACheck: TSbomComponentCheck; var AUnreachable: string);
var
  mPage, mResponse, mError: string;
  mVulns: TArray<TSbomVulnerability>;
  mIndex: Integer;
begin
  ACheck.State := TSbomCheckState.Failed;
  mPage := '';
  for mIndex := 1 to cMaxPages do
  begin
    if not AHttp.Post(TSbomOsv.cQueryUrl, TSbomOsv.RequestBody(ACheck.Package, mPage), mResponse, mError) then
    begin
      AUnreachable := cTexts[TVulnerabilityText.Unreachable].Fmt([mError]);
      ACheck.Error := AUnreachable;
      Exit;
    end;
    if not TSbomOsv.TryParse(mResponse, ACheck.Package, mVulns, mPage) then
    begin
      ACheck.Error := cTexts[TVulnerabilityText.Unreadable].Text;
      Exit;
    end;
    ACheck.Vulnerabilities := ACheck.Vulnerabilities + mVulns;
    if mPage = '' then
    begin
      Break;
    end;
  end;
  TSbomOsv.Sort(ACheck.Vulnerabilities);
  ACheck.State := TSbomCheckState.Checked;
end;

/// <summary>"libeay32.dll 1.0.2.21 (OpenSSL 1.0.2u)" bzw. mit der Package-URL in Klammern.</summary>
function HeadOf(const ACheck: TSbomComponentCheck): string;
var
  mPackage: string;
begin
  mPackage := ACheck.Package.Purl;
  if mPackage = '' then
  begin
    mPackage := ACheck.Package.Product + ' ' + ACheck.Package.Version;
  end;
  Result := Trim(ACheck.Component + ' ' + ACheck.ComponentVersion) + ' (' + mPackage + ')';
end;

function VulnerabilityLine(const AVuln: TSbomVulnerability): string;
begin
  Result := TrimRight(cIndent + AVuln.Id + cIndent + cSeverityTexts[AVuln.Severity].Text + cIndent + AVuln.Summary);
end;

function CheckText(const ACheck: TSbomComponentCheck): string;
var
  mVuln: TSbomVulnerability;
begin
  if ACheck.State = TSbomCheckState.Failed then
  begin
    Result := cTexts[TVulnerabilityText.NotChecked].Fmt([HeadOf(ACheck), ACheck.Error]);
  end
  else if Length(ACheck.Vulnerabilities) = 0 then
  begin
    Result := cTexts[TVulnerabilityText.NoneKnown].Fmt([HeadOf(ACheck)]);
  end
  else
  begin
    Result := HeadOf(ACheck);
    for mVuln in ACheck.Vulnerabilities do
    begin
      Result := Result + sLineBreak + VulnerabilityLine(mVuln);
    end;
  end;
  if ACheck.EndOfLife.Branch <> '' then
  begin
    Result := Result + sLineBreak + cIndent + cTexts[TVulnerabilityText.EndOfLife].Fmt([ACheck.EndOfLife.Branch,
      FormatDateTime('yyyy-mm-dd', ACheck.EndOfLife.Since)]);
  end;
end;

{ TSbomVulnerabilities }

class function TSbomVulnerabilities.Check(const ADocument: TSbomDocument; const AHttp: ISbomHttp;
  ANow: TDateTime): TSbomVulnerabilityReport;
var
  mComponent: TSbomComponent;
  mCheck: TSbomComponentCheck;
  mPackage: TSbomPackageId;
  mUnreachable: string;
begin
  Result := Default(TSbomVulnerabilityReport);
  Result.Components := Length(ADocument.Components);
  mUnreachable := '';
  if AHttp = nil then
  begin
    mUnreachable := cTexts[TVulnerabilityText.Unreachable].Fmt([cTexts[TVulnerabilityText.NoNetwork].Text]);
  end;
  for mComponent in ADocument.Components do
  begin
    if not TSbomKnownLibraries.TryIdentify(mComponent, mPackage) then
    begin
      Continue;
    end;
    mCheck := Default(TSbomComponentCheck);
    mCheck.Component := mComponent.Name;
    mCheck.ComponentVersion := mComponent.Version;
    mCheck.Package := mPackage;
    mCheck.EndOfLife := TSbomKnownLibraries.EndOfLife(mPackage, ANow);
    if mUnreachable = '' then
    begin
      Query(AHttp, mCheck, mUnreachable);
    end
    else
    begin
      mCheck.State := TSbomCheckState.Failed;
      mCheck.Error := mUnreachable;
    end;
    Result.Checks := Result.Checks + [mCheck];
  end;
end;

class function TSbomVulnerabilities.Text(const AReport: TSbomVulnerabilityReport): string;
var
  mCheck: TSbomComponentCheck;
begin
  Result := '';
  for mCheck in AReport.Checks do
  begin
    Result := Result + CheckText(mCheck) + sLineBreak;
  end;
  Result := Result + cTexts[TVulnerabilityText.Counts].Fmt([Length(AReport.Checks), AReport.Components,
    AReport.Components - Length(AReport.Checks)]);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Sbom.Vulnerabilities', cTexts);
  TAtlasTextTables.Add('Atlas.Common.Sbom.Vulnerabilities.Severity', cSeverityTexts);

end.
