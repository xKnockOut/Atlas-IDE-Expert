/// <summary>--build: ein Projekt oder eine Projektgruppe im Hintergrund bauen.</summary>
/// <remarks>
/// Host-Rolle Core: --build &lt;Projekt&gt; (#2303). Baut mit MSBuild und dem Kommandozeilen-Compiler oder, wo die Ausgabe von
/// Delphi das nicht erlaubt, über Tools/Build-Ide.ps1 in einer zweiten IDE (Core.BackgroundBuild). Fortschritt und
/// Gründe stehen auf stderr, das Ergebnis auf stdout bzw. in --output: als Text oder mit --format json in der Form, die
/// das Plugin von Tools/Build-Ide.ps1 kennt. Bricht der Bau ab, bleibt stdout leer.</remarks>
unit Core.Linter.Build;

interface

uses
  Core.BackgroundBuild,
  Core.CommandLine;

type
  /// <summary>Befehl --build.</summary>
  TLinterBuild = class
  public
    /// <summary>Exit-Code 0, wenn alles gebaut ist; 1, wenn mindestens ein Projekt nicht gebaut wurde; 3 bei
    /// Aufruffehlern, ohne möglichen Weg und bei einem Abbruch.</summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCoreBuildHost): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Compiler.TwinPlan,
  Atlas.Common.Compiler.TwinReport,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Core.Linter.Output,
  Core.Linter.Settings;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLinterBuildText = (Format, Mode, Way);

{$SCOPEDENUMS OFF}

const
  /// <summary>Meldungen zu falschen Angaben.</summary>
  cTexts: array[TLinterBuildText] of TAtlasText = (
    (De: '--build gibt es mit --format text (Standard) oder json, nicht "%s"';
    En: '--build exists with --format text (default) or json, not "%s"'),
    (De: '--build-mode kennt build (Standard) und make, nicht "%s"';
    En: '--build-mode knows build (default) and make, not "%s"'),
    (De: '--build-way kennt auto (Standard), compiler und ide, nicht "%s"';
    En: '--build-way knows auto (default), compiler and ide, not "%s"'));

  /// <summary>--build-mode: alles neu übersetzen.</summary>
  cModeBuild = 'build';
  /// <summary>--build-mode: nur Geändertes übersetzen.</summary>
  cModeMake = 'make';

/// <summary>Meldet AText zu AValue auf stderr, wenn AValid False ist; liefert AValid.</summary>
function Checked(AValid: Boolean; AText: TLinterBuildText; const AValue: string): Boolean;
begin
  Result := AValid;
  if not AValid then
  begin
    TLinterOutput.Error(cTexts[AText].Fmt([AValue]));
  end;
end;

/// <summary>Auftrag aus der Befehlszeile; False mit Meldung auf stderr bei einem Wert, den es nicht gibt.</summary>
function RequestOf(const AOptions: TCommandLineOptions; out ARequest: TCoreBuildRequest): Boolean;
begin
  ARequest := Default(TCoreBuildRequest);
  ARequest.Target := AOptions.BuildTarget;
  ARequest.Config := AOptions.ProjectConfig;
  ARequest.Platform := AOptions.ProjectPlatform;
  ARequest.Script := AOptions.BuildScript;
  ARequest.Rebuild := not SameText(AOptions.BuildModeText, cModeMake);
  Result := Checked((AOptions.BuildModeText = '') or MatchText(AOptions.BuildModeText, [cModeBuild, cModeMake]),
    TLinterBuildText.Mode, AOptions.BuildModeText) and
    Checked(TTwinWays.TryParseWish(AOptions.BuildWayText, ARequest.Wish), TLinterBuildText.Way, AOptions.BuildWayText);
end;

/// <summary>Form aus --format; False mit Meldung auf stderr bei einer anderen als text und json.</summary>
function FormatOf(const AOptions: TCommandLineOptions; out AFormat: TTwinReportFormat): Boolean;
begin
  AFormat := TTwinReportFormat.Text;
  if SameText(AOptions.FormatText, 'json') then
  begin
    AFormat := TTwinReportFormat.Json;
  end;
  Result := Checked((AOptions.FormatText = '') or MatchText(AOptions.FormatText, ['text', 'json']),
    TLinterBuildText.Format, AOptions.FormatText);
end;

/// <summary>Ergebnis von AReport auf stdout bzw. in --output und der Exit-Code dazu; der Grund eines Abbruchs steht nur
/// auf stderr.</summary>
function Finish(const AOptions: TCommandLineOptions; AFormat: TTwinReportFormat; AReport: TTwinReport): Integer;
begin
  if AReport.Error <> '' then
  begin
    // Im Format json ging der Grund schon als Zeile hinaus.
    if AFormat = TTwinReportFormat.Text then
    begin
      TLinterOutput.Error(AReport.Error);
    end;
    Exit(TFindingsOutput.cExitFailure);
  end;
  if AFormat = TTwinReportFormat.Json then
  begin
    TLinterOutput.Write(AOptions, AReport.Json + sLineBreak);
  end
  else
  begin
    TLinterOutput.Write(AOptions, AReport.Text);
  end;
  Result := TFindingsOutput.cExitClean;
  if not AReport.Ok then
  begin
    Result := TFindingsOutput.cExitFindings;
  end;
end;

{ TLinterBuild }

class function TLinterBuild.Run(const AOptions: TCommandLineOptions; const AHost: TCoreBuildHost): Integer;
var
  mRequest: TCoreBuildRequest;
  mFormat: TTwinReportFormat;
  mTarget: TLinterTarget;
  mReport: TTwinReport;
begin
  TLinterOutput.Warnings(AOptions);
  if not (RequestOf(AOptions, mRequest) and FormatOf(AOptions, mFormat) and
    TLinterTarget.Resolve(AOptions.BuildTarget, mTarget)) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  mReport := TTwinReport.Create(mFormat,
    procedure(const ALine: string)
    begin
      TLinterOutput.Error(ALine);
    end);
  try
    try
      TCoreBackgroundBuild.Run(mRequest, TLinterSettings.Load(mTarget.ConfigRoot), AHost, mReport);
    except
      on E: Exception do
        mReport.Fail(E.Message);
    end;
    Result := Finish(AOptions, mFormat, mReport);
  finally
    mReport.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.Build', cTexts);

end.
