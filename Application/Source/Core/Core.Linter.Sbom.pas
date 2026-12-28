/// <summary>--sbom: Stückliste eines Projekts als CycloneDX oder SPDX.</summary>
/// <remarks>
/// Host-Rolle Core: --sbom &lt;Projekt&gt; (#3613). Schreibt die Stückliste (Software Bill of Materials) des Projekts
/// bzw.
/// je Projekt einer Projektgruppe als CycloneDX 1.6 (Vorgabe) oder SPDX 3.0.1 (--sbom-format spdx) neben die exe oder
/// nach --output; --config, --platform und --map wählen Konfiguration, Plattform und Map-Datei. Auf stdout steht die
/// Zusammenfassung (--format text, Vorgabe) bzw. dieselben Angaben als JSON (--format json). Mit sbom.vulnerabilities
/// osv oder --vulnerabilities osv (#3616) folgt der Abgleich der Komponenten mit Paketkennung mit OSV.dev;
/// --vulnerabilities off schaltet ihn für einen Lauf ab.</remarks>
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
    /// Block, durch eine Leerzeile getrennt. Nach einem Abgleich mit OSV.dev steht dessen Ergebnis dabei.</summary>
    class function ReportText(const AEntries: TArray<TCoreSbomEntry>; AFormat: TSbomFormat; AJson: Boolean): string;
      static;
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
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Sbom.Vulnerabilities,
  Atlas.Common.Sbom.Settings;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLinterSbomText = (SbomFormat, ReportFormat, Vulnerabilities);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterSbomText] of TAtlasText = (
    (De: '--sbom-format kennt cyclonedx (Standard) und spdx, nicht "%s"';
    En: '--sbom-format knows cyclonedx (default) and spdx, not "%s"'),
    (De: '--sbom gibt es mit --format text (Standard) oder json, nicht "%s"';
    En: '--sbom exists with --format text (default) or json, not "%s"'),
    (De: '--vulnerabilities kennt osv und off, nicht "%s"'; En: '--vulnerabilities knows osv and off, not "%s"'));

  cOsv = 'osv';
  cOff = 'off';

/// <summary>Auftrag aus der Befehlszeile; False mit Meldung auf stderr bei einem Format, das es nicht gibt.
/// </summary>
function RequestOf(const AOptions: TCommandLineOptions; out ARequest: TCoreSbomRequest): Boolean;
begin
  ARequest := Default(TCoreSbomRequest);
  ARequest.Target := AOptions.SbomTarget;
  ARequest.Config := AOptions.ProjectConfig;
  ARequest.Platform := AOptions.ProjectPlatform;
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

/// <summary>False mit Meldung auf stderr, wenn --vulnerabilities weder osv noch off nennt.</summary>
function VulnerabilitiesValid(const AOptions: TCommandLineOptions): Boolean;
begin
  Result := (AOptions.SbomVulnerabilities = '') or SameText(AOptions.SbomVulnerabilities, cOsv) or
    SameText(AOptions.SbomVulnerabilities, cOff);
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterSbomText.Vulnerabilities].Fmt([AOptions.SbomVulnerabilities]));
  end;
end;

/// <summary>Einstellungen des Ordners ARoot; --vulnerabilities geht sbom.vulnerabilities vor.</summary>
function SettingsOf(const AOptions: TCommandLineOptions; const ARoot: string): TServerSettings;
var
  mSbom: TSbomSettings;
begin
  Result := TLinterSettings.Load(ARoot);
  if AOptions.SbomVulnerabilities = '' then
  begin
    Exit;
  end;
  mSbom := TSbomSettings.From(Result);
  mSbom.Vulnerabilities := TSbomVulnerabilitySource.Off;
  if SameText(AOptions.SbomVulnerabilities, cOsv) then
  begin
    mSbom.Vulnerabilities := TSbomVulnerabilitySource.Osv;
  end;
  mSbom.StoreIn(Result);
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
      Result := Result + mEntry.Json(AFormat);
    end
    else
    begin
      Result := Result + mEntry.Summary(AFormat) + sLineBreak;
    end;
  end;
end;

/// <summary>Zusammenfassungen aller Projekte auf stdout (nicht in --output: Dort liegt die Stückliste).</summary>
procedure Report(const AOptions: TCommandLineOptions; const AEntries: TArray<TCoreSbomEntry>;
  const ARequest: TCoreSbomRequest; AJson: Boolean);
var
  mOptions: TCommandLineOptions;
begin
  mOptions := AOptions;
  mOptions.OutputFile := '';
  TLinterOutput.Write(mOptions, TLinterSbom.ReportText(AEntries, ARequest.Format, AJson));
end;

class function TLinterSbom.Run(const AOptions: TCommandLineOptions; const AHost: TCoreSbomHost): Integer;
var
  mRequest: TCoreSbomRequest;
  mJson: Boolean;
  mTarget: TLinterTarget;
  mSettings: TServerSettings;
  mEntries: TArray<TCoreSbomEntry>;
  mError: string;
begin
  TLinterOutput.Warnings(AOptions);
  if not (RequestOf(AOptions, mRequest) and ReportIsJson(AOptions, mJson) and
    VulnerabilitiesValid(AOptions) and TLinterTarget.Resolve(AOptions.SbomTarget, mTarget)) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    mSettings := SettingsOf(AOptions, mTarget.ConfigRoot);
    TFileEncodingDefaults.SetFolder(mTarget.ConfigRoot, mSettings.DefaultEncoding);
    if not TCoreSbom.Run(mRequest, mSettings, AHost, mEntries, mError) then
    begin
      TFileEncodingDefaults.RemoveFolder(mTarget.ConfigRoot);
      TLinterOutput.Error(mError);
      Exit(TFindingsOutput.cExitFailure);
    end;
    TCoreSbomVulnerabilities.Apply(mSettings, AHost, mEntries);
    Report(AOptions, mEntries, mRequest, mJson);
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
