unit Core.Linter.TestCoverage;

// Host-Rolle Core: --coverage <Ausgabeordner> [--area <Bereich>] [--unit <Unit>] (#4054). Dieselbe Antwort wie
// get_test_coverage aus einem Bericht von Tools/Linux/Measure-Coverage.sh: je Bereich gemessen, Untergrenze aus
// Tools/Linux/CoverageBaseline.json und Abstand; mit --area die Units des Bereichs; mit --unit die fehlenden Zeilen je
// Routine (Routinen frisch aus der Datei). Repository ist --root, sonst der aktuelle Ordner. Ausgabe als Markdown
// (--format text, Standard) oder JSON auf stdout bzw. in --output. Exit-Code 0; 3 ohne Bericht (dann der Hinweis, wie
// er entsteht), bei unbekanntem Bereich oder unbekannter Unit und bei Aufruffehlern. Nur lesend.

interface

uses
  Core.CommandLine;

type
  TLinterTestCoverage = class
  public
    /// <summary>Exit-Code 0; 3 ohne Bericht, bei unbekanntem Namen oder unbekanntem Format.</summary>
    class function Run(const AOptions: TCommandLineOptions): Integer; static;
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
  TLinterTestCoverageText = (Formats);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterTestCoverageText] of TAtlasText = (
    (De: '--coverage gibt es mit --format text (Standard) oder json';
     En: '--coverage exists with --format text (default) or json'));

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
  mQuery.Root := AOptions.McpRoot;
  if mQuery.Root = '' then
  begin
    mQuery.Root := GetCurrentDir;
  end;
  mQuery.Root := ExpandFileName(mQuery.Root);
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

initialization
  TAtlasTextTables.Add('Core.Linter.TestCoverage', cTexts);

end.
