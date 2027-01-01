/// <summary>--check-file-format: prüft und korrigiert UTF-8-BOM, Zeilenenden und UTF-8 der Delphi-Dateien.</summary>
/// <remarks>
/// Host-Rolle Core: --check-file-format[=fix] (#4055). Prüft unter dem Ziel (Ordner oder Datei) UTF-8-BOM,
/// Zeilenenden und UTF-8 der Delphi-Dateien mit TFileFormatScan, demselben Lauf wie das MCP-Werkzeug
/// check_file_format; Ausschlüsse ("exclude") aus der atlas.json, die für das Ziel gilt, relativ zu ihrem Ordner,
/// Zeilenenden der Quelltexte nach format.endOfLine wie bei --format-check. Mit
/// =fix werden BOM und Zeilenenden korrigiert. Ausgabe als Text oder JSON (--format, --output); Exit-Code 1, solange
/// ein Befund bleibt, 3 bei Fehlern, auch wenn sich eine Datei nicht lesen oder schreiben ließ.</remarks>
unit Core.Linter.FileFormat;

interface

uses
  Core.CommandLine;

type
  TLinterFileFormat = class
  public
    /// <summary>Prüft (oder korrigiert mit =fix) das Ziel aus AOptions; Exit-Code.</summary>
    class function Run(const AOptions: TCommandLineOptions): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Formatting.FileFormat,
  Atlas.Common.Findings.Output,
  Core.Linter.Output,
  Core.Linter.Settings,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TLinterFileFormatText = (BadFormat);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterFileFormatText] of TAtlasText = (
    (De: '--check-file-format gibt es mit --format text oder json';
    En: '--check-file-format exists with --format text or json'));

function Execute(const AOptions: TCommandLineOptions; const ATarget: TLinterTarget): Integer;
var
  mScan: TFileFormatScanOptions;
  mSettings: TServerSettings;
  mReport: TFileFormatReport;
begin
  mScan := Default(TFileFormatScanOptions);
  mScan.Root := TLinterSettings.ConfigFolderOf(ATarget.ConfigRoot);
  mSettings := TLinterSettings.Load(ATarget.ConfigRoot);
  mScan.Excluded := TFileFormatScan.ExcludedBy(mSettings);
  mScan.Formatting := mSettings.Formatting;
  mScan.Fix := AOptions.FixFileFormat;
  mReport := TFileFormatScan.Run([ATarget.Target], mScan);
  if AOptions.CheckFormat = TFindingsFormat.Json then
  begin
    TLinterOutput.Write(AOptions, TFileFormatScan.Json(mReport));
  end
  else
  begin
    TLinterOutput.Write(AOptions, TFileFormatScan.Text(mReport) + sLineBreak);
  end;
  Result := TFindingsOutput.cExitClean;
  if mReport.Failed then
  begin
    Result := TFindingsOutput.cExitFailure;
  end
  else if mReport.Remaining > 0 then
  begin
    Result := TFindingsOutput.cExitFindings;
  end;
end;

class function TLinterFileFormat.Run(const AOptions: TCommandLineOptions): Integer;
var
  mTarget: TLinterTarget;
begin
  TLinterOutput.Warnings(AOptions);
  if not (AOptions.CheckFormat in [TFindingsFormat.Text, TFindingsFormat.Json]) then
  begin
    TLinterOutput.Error(cTexts[TLinterFileFormatText.BadFormat].Text);
    Exit(TFindingsOutput.cExitFailure);
  end;
  if not TLinterTarget.Resolve(AOptions.CheckTarget, mTarget) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    Result := Execute(AOptions, mTarget);
  except
    on E: Exception do
    begin
      TLinterOutput.Error(Format('%s: %s', [E.ClassName, E.Message]));
      Result := TFindingsOutput.cExitFailure;
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.FileFormat', cTexts);

end.
