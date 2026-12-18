/// <summary>--sbom: Stückliste eines Projekts als CycloneDX oder SPDX.</summary>
/// <remarks>
/// Host-Rolle Core: --sbom &lt;Projekt&gt; (#3613). Schreibt die Stückliste (Software Bill of Materials) des Projekts
/// bzw.
/// je Projekt einer Projektgruppe als CycloneDX 1.6 (Vorgabe) oder SPDX 3.0.1 (--sbom-format spdx) neben die exe oder
/// nach --output; --config, --platform und --map wählen Konfiguration, Plattform und Map-Datei. Auf stdout steht die
/// Zusammenfassung (--format text, Vorgabe) bzw. dieselben Angaben als JSON (--format json). --vulnerabilities osv
/// (#3616) gleicht die Komponenten mit Paketkennung danach mit OSV.dev ab, nur als Text.</remarks>
unit Core.Linter.Sbom;

interface

uses
  Atlas.Common.Sbom.Contract,
  Core.CommandLine,
  Core.Sbom;

type
  TLinterSbom = class
  public
    /// <summary>Zusammenfassungen aller Projekte als Text oder, mit AJson, deren Angaben als JSON; je Projekt ein
    /// Block, durch eine Leerzeile getrennt.</summary>
    class function ReportText(const AEntries: TArray<TCoreSbomEntry>; AFormat: TSbomFormat; AJson: Boolean): string;
      static;
    /// <summary>Zusammenfassungen wie ReportText als Text, je Projekt gefolgt vom Abgleich seiner Komponenten mit
    /// OSV.dev (#3616) über AHttp (nil = kein Netzzugriff); ANow für das Lebensende bekannter Fassungen.</summary>
    class function VulnerabilityReportText(const AEntries: TArray<TCoreSbomEntry>; AFormat: TSbomFormat;
      const AHttp: ISbomHttp; ANow: TDateTime): string; static;
    /// <summary>Exit-Code 0; 3 bei Aufruffehlern, unlesbarem Projekt oder nicht schreibbarem Ziel.</summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCoreSbomHost): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Sbom.Root,
  Atlas.Common.Sbom.Vulnerabilities,
  Core.Linter.Output,
  Core.Linter.Settings;

{$SCOPEDENUMS ON}

type
  TLinterSbomText = (SbomFormat, ReportFormat, Vulnerabilities, VulnerabilitiesJson);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterSbomText] of TAtlasText = (
    (De: '--sbom-format kennt cyclonedx (Standard) und spdx, nicht "%s"';
    En: '--sbom-format knows cyclonedx (default) and spdx, not "%s"'),
    (De: '--sbom gibt es mit --format text (Standard) oder json, nicht "%s"';
    En: '--sbom exists with --format text (default) or json, not "%s"'),
    (De: '--vulnerabilities kennt osv, nicht "%s"'; En: '--vulnerabilities knows osv, not "%s"'),
    (De: '--vulnerabilities gibt es nur mit --format text'; En: '--vulnerabilities exists only with --format text'));

  cOsv = 'osv';

/// <summary>Auftrag aus der Befehlszeile; False mit Meldung auf stderr bei einem Format, das es nicht gibt.
/// </summary>
function RequestOf(const AOptions: TCommandLineOptions; out ARequest: TCoreSbomRequest): Boolean;
begin
  ARequest := Default(TCoreSbomRequest);
  ARequest.Target := AOptions.SbomTarget;
  ARequest.Config := AOptions.SbomConfig;
  ARequest.Platform := AOptions.SbomPlatform;
  ARequest.MapFile := AOptions.SbomMap;
  ARequest.OutputFile := AOptions.OutputFile;
  Result := TSbom.TryParseFormat(AOptions.SbomFormatText, ARequest.Format);
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterSbomText.SbomFormat].Fmt([AOptions.SbomFormatText]));
  end;
end;

function ReportIsJson(const AOptions: TCommandLineOptions; out AJson: Boolean): Boolean;
begin
  AJson := SameText(AOptions.FormatText, 'json');
  Result := AJson or (AOptions.FormatText = '') or SameText(AOptions.FormatText, 'text');
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterSbomText.ReportFormat].Fmt([AOptions.FormatText]));
  end;
end;

/// <summary>AWanted bei --vulnerabilities osv; False mit Meldung auf stderr bei einer anderen Datenbank oder mit
/// --format json.</summary>
function VulnerabilitiesWanted(const AOptions: TCommandLineOptions; AJson: Boolean; out AWanted: Boolean): Boolean;
begin
  AWanted := AOptions.SbomVulnerabilities <> '';
  Result := not AWanted or SameText(AOptions.SbomVulnerabilities, cOsv);
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterSbomText.Vulnerabilities].Fmt([AOptions.SbomVulnerabilities]));
  end
  else if AWanted and AJson then
  begin
    TLinterOutput.Error(cTexts[TLinterSbomText.VulnerabilitiesJson].Text);
    Result := False;
  end;
end;

{ TLinterSbom }

class function TLinterSbom.ReportText(const AEntries: TArray<TCoreSbomEntry>; AFormat: TSbomFormat;
  AJson: Boolean): string;
var
  mEntry: TCoreSbomEntry;
begin
  Result := '';
  for mEntry in AEntries do
  begin
    if Result <> '' then
    begin
      Result := Result + sLineBreak;
    end;
    if AJson then
    begin
      Result := Result + TSbom.Json(mEntry.Document, AFormat, mEntry.FileName, mEntry.Written);
    end
    else
    begin
      Result := Result + TSbom.Summary(mEntry.Document, AFormat, mEntry.FileName, mEntry.Written) + sLineBreak;
    end;
  end;
end;

/// <summary>Netzzugriff des Hosts für den Abgleich; nil ohne.</summary>
function HttpOf(const AHost: TCoreSbomHost): ISbomHttp;
begin
  Result := nil;
  if Assigned(AHost.Http) then
  begin
    Result := AHost.Http();
  end;
end;

function NowOf(const AHost: TCoreSbomHost): TDateTime;
begin
  if Assigned(AHost.Clock) then
  begin
    Result := AHost.Clock();
  end
  else
  begin
    Result := Now;
  end;
end;

/// <summary>Zusammenfassungen aller Projekte auf stdout (nicht in --output: Dort liegt die Stückliste), mit
/// AVulnerabilities je Projekt gefolgt vom Abgleich mit OSV.dev.</summary>
procedure Report(const AOptions: TCommandLineOptions; const AEntries: TArray<TCoreSbomEntry>;
  const ARequest: TCoreSbomRequest; AJson, AVulnerabilities: Boolean; const AHost: TCoreSbomHost);
var
  mOptions: TCommandLineOptions;
begin
  mOptions := AOptions;
  mOptions.OutputFile := '';
  if AVulnerabilities then
  begin
    TLinterOutput.Write(mOptions, TLinterSbom.VulnerabilityReportText(AEntries, ARequest.Format, HttpOf(AHost),
      NowOf(AHost)));
  end
  else
  begin
    TLinterOutput.Write(mOptions, TLinterSbom.ReportText(AEntries, ARequest.Format, AJson));
  end;
end;

class function TLinterSbom.VulnerabilityReportText(const AEntries: TArray<TCoreSbomEntry>; AFormat: TSbomFormat;
  const AHttp: ISbomHttp; ANow: TDateTime): string;
var
  mEntry: TCoreSbomEntry;
begin
  Result := '';
  for mEntry in AEntries do
  begin
    if Result <> '' then
    begin
      Result := Result + sLineBreak;
    end;
    Result := Result + TSbom.Summary(mEntry.Document, AFormat, mEntry.FileName, mEntry.Written) + sLineBreak +
      TSbomVulnerabilities.Text(TSbomVulnerabilities.Check(mEntry.Document, AHttp, ANow)) + sLineBreak;
  end;
end;

class function TLinterSbom.Run(const AOptions: TCommandLineOptions; const AHost: TCoreSbomHost): Integer;
var
  mRequest: TCoreSbomRequest;
  mJson, mVulnerabilities: Boolean;
  mTarget: TLinterTarget;
  mEntries: TArray<TCoreSbomEntry>;
  mError: string;
begin
  TLinterOutput.Warnings(AOptions);
  if not (RequestOf(AOptions, mRequest) and ReportIsJson(AOptions, mJson) and
    VulnerabilitiesWanted(AOptions, mJson, mVulnerabilities) and
    TLinterTarget.Resolve(AOptions.SbomTarget, mTarget)) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    TFileEncodingDefaults.SetFolder(mTarget.ConfigRoot, TLinterSettings.Load(mTarget.ConfigRoot).DefaultEncoding);
    if not TCoreSbom.Run(mRequest, TLinterSettings.Load(mTarget.ConfigRoot), AHost, mEntries, mError) then
    begin
      TFileEncodingDefaults.RemoveFolder(mTarget.ConfigRoot);
      TLinterOutput.Error(mError);
      Exit(TFindingsOutput.cExitFailure);
    end;
    Report(AOptions, mEntries, mRequest, mJson, mVulnerabilities, AHost);
    Result := TFindingsOutput.cExitClean;
    // Die Vorgabe gilt nur für diesen Lauf; ein Lauf nach dem anderen im selben Prozess lässt keine Einträge liegen.
    TFileEncodingDefaults.RemoveFolder(mTarget.ConfigRoot);
  except
    on E: Exception do
    begin
      TFileEncodingDefaults.RemoveFolder(mTarget.ConfigRoot);
      TLinterOutput.Error(E.Message);
      Result := TFindingsOutput.cExitFailure;
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.Sbom', cTexts);

end.
