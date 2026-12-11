unit Core.Linter.Sbom;

// Host-Rolle Core: --sbom <Projekt> (#3613). Schreibt die Stückliste (Software Bill of Materials) des Projekts bzw.
// je Projekt einer Projektgruppe als CycloneDX 1.6 (Vorgabe) oder SPDX 3.0.1 (--sbom-format spdx) neben die exe oder
// nach --output; --config, --platform und --map wählen Konfiguration, Plattform und Map-Datei. Auf stdout steht die
// Zusammenfassung (--format text, Vorgabe) bzw. dieselben Angaben als JSON (--format json).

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
  Core.Linter.Settings;

{$SCOPEDENUMS ON}

type
  TLinterSbomText = (SbomFormat, ReportFormat);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterSbomText] of TAtlasText = (
    (De: '--sbom-format kennt cyclonedx (Standard) und spdx, nicht "%s"';
    En: '--sbom-format knows cyclonedx (default) and spdx, not "%s"'),
    (De: '--sbom gibt es mit --format text (Standard) oder json, nicht "%s"';
    En: '--sbom exists with --format text (default) or json, not "%s"'));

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
  mEntries: TArray<TCoreSbomEntry>;
  mError: string;
begin
  TLinterOutput.Warnings(AOptions);
  if not (RequestOf(AOptions, mRequest) and ReportIsJson(AOptions, mJson) and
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
