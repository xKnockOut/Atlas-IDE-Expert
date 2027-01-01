/// <summary>--coverage: Testabdeckung aus einem Bericht der Abdeckungsmessung wie get_test_coverage.</summary>
/// <remarks>
/// Host-Rolle Core: --coverage &lt;Ausgabeordner&gt; [--area &lt;Bereich&gt;] [--unit &lt;Unit&gt;] (#4054). Dieselbe
/// Antwort wie
/// get_test_coverage aus einem Bericht von Tools/Linux/Measure-Coverage.sh: je Bereich gemessen, Untergrenze aus
/// Tools/Linux/CoverageBaseline.json und Abstand; mit --area die Units des Bereichs; mit --unit die fehlenden Zeilen je
/// Routine (Routinen frisch aus der Datei). Repository ist --root, sonst der aktuelle Ordner. Ausgabe als Markdown
/// (--format text, Standard) oder JSON auf stdout bzw. in --output. Exit-Code 0; 3 ohne Bericht (dann der Hinweis, wie
/// er entsteht), bei unbekanntem Bereich oder unbekannter Unit und bei Aufruffehlern. Nur lesend.
/// --measure-coverage --area &lt;Bereich&gt; (#4052): misst den Bereich mit Tools/Linux/Measure-Coverage.sh im
/// Vordergrund
/// (Ausgabeordner Output/Linux64/Coverage-Teil, Fortschritt auf stderr) und gibt danach die Units des Bereichs aus wie
/// --coverage. Exit-Code 0; 1, wenn der Bereich unter seiner Untergrenze liegt; 3 ohne --area oder wenn die Messung
/// scheitert (dann der Exit-Code des Skripts auf stderr).</remarks>
unit Core.Linter.TestCoverage;

interface

uses
  Core.CommandLine,
  Core.CoverageMeasure;

type
  TLinterTestCoverage = class
  public
    /// <summary>Exit-Code 0; 3 ohne Bericht, bei unbekanntem Namen oder unbekanntem Format.</summary>
    class function Run(const AOptions: TCommandLineOptions): Integer; static;
    /// <summary>--measure-coverage (#4052) mit AHost; Exit-Code 0, 1 unter der Untergrenze, 3 bei Fehlern.</summary>
    class function Measure(const AOptions: TCommandLineOptions; const AHost: TCoverageMeasureHost): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Testing.Coverage,
  Atlas.Common.Testing.Coverage.Report,
  Core.Linter.Output;

{$SCOPEDENUMS ON}

type
  TLinterTestCoverageText = (Formats, AreaMissing, MeasureFailed);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterTestCoverageText] of TAtlasText = (
    (De: '--coverage gibt es mit --format text (Standard) oder json';
     En: '--coverage exists with --format text (default) or json'),
    (De: '--measure-coverage braucht --area <Bereich>'; En: '--measure-coverage needs --area <area>'),
    (De: 'Messung gescheitert: Measure-Coverage.sh endete mit Exit-Code %d';
     En: 'Measurement failed: Measure-Coverage.sh ended with exit code %d'));

  /// <summary>Exit-Code von Measure-Coverage.sh, wenn ein Bereich unter seiner Untergrenze liegt.</summary>
  cScriptBelowFloor = 4;

function RootOf(const AOptions: TCommandLineOptions): string;
begin
  Result := AOptions.McpRoot;
  if Result = '' then
  begin
    Result := GetCurrentDir;
  end;
  Result := ExpandFileName(Result);
end;

{ TLinterTestCoverage }

class function TLinterTestCoverage.Run(const AOptions: TCommandLineOptions): Integer;
var
  mQuery: TTestCoverageQuery;
  mHasReport: Boolean;
  mText: string;
begin
  TLinterOutput.Warnings(AOptions);
  mQuery := Default(TTestCoverageQuery);
  mQuery.Json := SameText(AOptions.FormatText, 'json');
  if not mQuery.Json and (AOptions.FormatText <> '') and not SameText(AOptions.FormatText, 'text') then
  begin
    TLinterOutput.Error(cTexts[TLinterTestCoverageText.Formats].Text);
    Exit(TFindingsOutput.cExitFailure);
  end;
  mQuery.Root := RootOf(AOptions);
  mQuery.Folder := ExpandFileName(AOptions.CoverageFolder);
  mQuery.Area := AOptions.CoverageArea;
  mQuery.UnitName := AOptions.CoverageUnit;
  try
    mText := TTestCoverageReport.Answer(mQuery, mHasReport);
  except
    on E: ETestCoverageError do
    begin
      TLinterOutput.Error(E.Message);
      Exit(TFindingsOutput.cExitFailure);
    end;
  end;
  if not mText.EndsWith(sLineBreak) then
  begin
    mText := mText + sLineBreak;
  end;
  TLinterOutput.Write(AOptions, mText);
  Result := TFindingsOutput.cExitClean;
  if not mHasReport then
  begin
    Result := TFindingsOutput.cExitFailure;
  end;
end;

class function TLinterTestCoverage.Measure(const AOptions: TCommandLineOptions;
  const AHost: TCoverageMeasureHost): Integer;
var
  mRequest: TCoverageMeasureRequest;
  mExit: Integer;
begin
  TLinterOutput.Warnings(AOptions);
  if AOptions.CoverageArea = '' then
  begin
    TLinterOutput.Error(cTexts[TLinterTestCoverageText.AreaMissing].Text);
    Exit(TFindingsOutput.cExitFailure);
  end;
  mRequest := Default(TCoverageMeasureRequest);
  mRequest.Root := RootOf(AOptions);
  mRequest.Area := AOptions.CoverageArea;
  mExit := TCoverageMeasure.Foreground(mRequest, AHost.Run,
    procedure(const ALine: string)
    begin
      TLinterOutput.Error(ALine);
    end);
  if (mExit <> 0) and (mExit <> cScriptBelowFloor) then
  begin
    TLinterOutput.Error(cTexts[TLinterTestCoverageText.MeasureFailed].Fmt([mExit]));
    Exit(TFindingsOutput.cExitFailure);
  end;
  TLinterOutput.Write(AOptions, TCoverageMeasure.Coverage(mRequest.Root, mRequest.Area,
    SameText(AOptions.FormatText, 'json'), AHost.Encodings) + sLineBreak);
  Result := TFindingsOutput.cExitClean;
  if mExit = cScriptBelowFloor then
  begin
    Result := TFindingsOutput.cExitFindings;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.TestCoverage', cTexts);

end.
