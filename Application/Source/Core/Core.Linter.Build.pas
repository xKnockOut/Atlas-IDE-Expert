/// <summary>--build: ein Projekt oder eine Projektgruppe im Hintergrund bauen.</summary>
/// <remarks>
/// Host-Rolle Core: --build &lt;Projekt&gt; (#2303). Baut mit MSBuild und dem Kommandozeilen-Compiler oder, wo die
/// Ausgabe von Delphi das nicht erlaubt, über Tools/Build-Ide.ps1 in einer zweiten IDE (Core.BackgroundBuild).
/// Fortschritt und Gründe stehen auf stderr, das Ergebnis auf stdout bzw. in --output: als Text oder mit --format
/// json in der Form, die das Plugin von Tools/Build-Ide.ps1 kennt. Bricht der Bau ab, bleibt stdout leer.</remarks>
unit Core.Linter.Build;

interface

uses
  Atlas.Common.Compiler.TwinReport,
  Core.BackgroundBuild,
  Core.CommandLine;

type
  /// <summary>Befehl --build.</summary>
  TLinterBuild = class
  public
    /// <summary>Exit-Code 0, wenn alles gebaut ist; 1, wenn mindestens ein Projekt nicht gebaut wurde; 3 bei
    /// Aufruffehlern, ohne möglichen Weg, bei einem Abbruch und wenn sich --output nicht schreiben lässt.</summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCoreBuildHost): Integer; static;
    /// <summary>Führt den Auftrag aus AOptions mit AHost aus und füllt AReport; auch was gar nicht erst geht, steht
    /// dort als Grund.</summary>
    class procedure Build(const AOptions: TCommandLineOptions; const AHost: TCoreBuildHost;
      AReport: TTwinReport); static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  Atlas.Common.Compiler.TwinPlan,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Core.Linter.Output,
  Core.Linter.Settings;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLinterBuildText = (Format, Mode, Way, Missing, NoOutputFolder, NotWritten);

{$SCOPEDENUMS OFF}

const
  /// <summary>Meldungen zu falschen Angaben.</summary>
  cTexts: array[TLinterBuildText] of TAtlasText = (
    (De: '--build gibt es mit --format text (Standard) oder json, nicht "%s"';
    En: '--build exists with --format text (default) or json, not "%s"'),
    (De: '--build-mode kennt build (Standard) und make, nicht "%s"';
    En: '--build-mode knows build (default) and make, not "%s"'),
    (De: '--build-way kennt auto (Standard), compiler und ide, nicht "%s"';
    En: '--build-way knows auto (default), compiler and ide, not "%s"'),
    (De: '--build: Datei "%s" nicht gefunden'; En: '--build: file "%s" not found'),
    (De: '--build: Ordner "%s" für --output nicht gefunden'; En: '--build: folder "%s" for --output not found'),
    (De: 'Ergebnis nicht in "%s" geschrieben: %s'; En: 'Result not written to "%s": %s'));

  /// <summary>--build-mode: alles neu übersetzen.</summary>
  cModeBuild = 'build';
  /// <summary>--build-mode: nur Geändertes übersetzen.</summary>
  cModeMake = 'make';

/// <summary>Ordner der Datei aus --output, wenn es ihn nicht gibt; '' sonst. Vor dem Bau geprüft: Sein Ergebnis ginge
/// nach Minuten sonst verloren.</summary>
function MissingOutputFolder(const AOptions: TCommandLineOptions): string;
begin
  Result := '';
  if AOptions.OutputFile <> '' then
  begin
    Result := ExtractFileDir(ExpandFileName(AOptions.OutputFile));
    if DirectoryExists(Result) then
    begin
      Result := '';
    end;
  end;
end;

/// <summary>Auftrag aus der Befehlszeile; False mit Grund in AReason bei einem Wert, den es nicht gibt, ohne die
/// Datei des Ziels und ohne den Ordner für --output.</summary>
function RequestOf(const AOptions: TCommandLineOptions; out ARequest: TCoreBuildRequest; out AReason: string): Boolean;
begin
  AReason := '';
  ARequest := Default(TCoreBuildRequest);
  ARequest.Target := AOptions.BuildTarget;
  ARequest.Config := AOptions.ProjectConfig;
  ARequest.Platform := AOptions.ProjectPlatform;
  ARequest.Script := AOptions.BuildScript;
  ARequest.Rebuild := not SameText(AOptions.BuildModeText, cModeMake);
  if (AOptions.BuildModeText <> '') and not MatchText(AOptions.BuildModeText, [cModeBuild, cModeMake]) then
  begin
    AReason := cTexts[TLinterBuildText.Mode].Fmt([AOptions.BuildModeText]);
  end
  else if not TTwinWays.TryParseWish(AOptions.BuildWayText, ARequest.Wish) then
  begin
    AReason := cTexts[TLinterBuildText.Way].Fmt([AOptions.BuildWayText]);
  end
  else if not FileExists(ARequest.Target) then
  begin
    AReason := cTexts[TLinterBuildText.Missing].Fmt([ARequest.Target]);
  end
  else if MissingOutputFolder(AOptions) <> '' then
  begin
    AReason := cTexts[TLinterBuildText.NoOutputFolder].Fmt([MissingOutputFolder(AOptions)]);
  end;
  Result := AReason = '';
end;

/// <summary>Form aus --format; False mit Meldung auf stderr bei einer anderen als text und json.</summary>
function FormatOf(const AOptions: TCommandLineOptions; out AFormat: TTwinReportFormat): Boolean;
begin
  AFormat := TTwinReportFormat.Text;
  if SameText(AOptions.FormatText, 'json') then
  begin
    AFormat := TTwinReportFormat.Json;
  end;
  Result := (AOptions.FormatText = '') or MatchText(AOptions.FormatText, ['text', 'json']);
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterBuildText.Format].Fmt([AOptions.FormatText]));
  end;
end;

/// <summary>Ergebnis von AReport auf stdout bzw. in --output. Lässt es sich nicht schreiben, bricht der Bericht mit dem
/// Grund ab: Exit-Code 1 hieße, ein Projekt sei nicht gebaut.</summary>
procedure WriteResult(const AOptions: TCommandLineOptions; AFormat: TTwinReportFormat; AReport: TTwinReport);
begin
  try
    if AFormat = TTwinReportFormat.Json then
    begin
      TLinterOutput.Write(AOptions, AReport.Json + sLineBreak);
    end
    else
    begin
      TLinterOutput.Write(AOptions, AReport.Text + sLineBreak);
    end;
  except
    on E: Exception do
    begin
      AReport.Fail(cTexts[TLinterBuildText.NotWritten].Fmt([AOptions.OutputFile, E.Message]));
    end;
  end;
end;

/// <summary>Gibt das Ergebnis von AReport aus und liefert den Exit-Code; der Grund eines Abbruchs steht nur auf
/// stderr.</summary>
function Finish(const AOptions: TCommandLineOptions; AFormat: TTwinReportFormat; AReport: TTwinReport): Integer;
begin
  if AReport.Error = '' then
  begin
    WriteResult(AOptions, AFormat, AReport);
  end;
  Result := TFindingsOutput.cExitClean;
  if AReport.Error <> '' then
  begin
    // Im Format json ging der Grund schon als Zeile hinaus.
    if AFormat = TTwinReportFormat.Text then
    begin
      TLinterOutput.Error(AReport.Error);
    end;
    Result := TFindingsOutput.cExitFailure;
  end
  else if not AReport.Ok then
  begin
    Result := TFindingsOutput.cExitFindings;
  end;
end;

{ TLinterBuild }

class procedure TLinterBuild.Build(const AOptions: TCommandLineOptions; const AHost: TCoreBuildHost;
  AReport: TTwinReport);
var
  mRequest: TCoreBuildRequest;
  mReason: string;
begin
  if not RequestOf(AOptions, mRequest, mReason) then
  begin
    AReport.Fail(mReason);
    Exit;
  end;
  try
    TCoreBackgroundBuild.Run(mRequest, TLinterSettings.Load(ExtractFileDir(TPath.GetFullPath(mRequest.Target))),
      AHost, AReport);
  except
    on E: Exception do
      AReport.Fail(E.Message);
  end;
end;

class function TLinterBuild.Run(const AOptions: TCommandLineOptions; const AHost: TCoreBuildHost): Integer;
var
  mFormat: TTwinReportFormat;
  mReport: TTwinReport;
begin
  TLinterOutput.Warnings(AOptions);
  if not FormatOf(AOptions, mFormat) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  mReport := TTwinReport.Create(mFormat,
    procedure(const ALine: string)
    begin
      TLinterOutput.Error(ALine);
    end);
  try
    Build(AOptions, AHost, mReport);
    Result := Finish(AOptions, mFormat, mReport);
  finally
    mReport.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.Build', cTexts);

end.
