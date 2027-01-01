/// <summary>Baut die Antwort von get_test_coverage und --coverage als Text oder JSON: Bereiche, Units eines Bereichs
/// oder fehlende Zeilen einer Unit.</summary>
/// <remarks>
/// Antwort von get_test_coverage und --coverage (#4054) aus einem Ausgabeordner von Tools/Linux/Measure-Coverage.sh.
///
/// Ohne Bereich und Unit: je Bereich gemessen, Untergrenze aus Tools/Linux/CoverageBaseline.json und Abstand,
/// kleinster Abstand zuerst, dazu die Toleranz (so weit unter der Untergrenze besteht Check-Coverage.py noch). Mit
/// Bereich: seine Units, schwächste zuerst. Mit Unit: Prozent und fehlende Zeilen, gruppiert nach Routine (Name und
/// Zeilenbereich aus dem Symbolindex). Fehlt der Bericht, sagt die Antwort, wie er entsteht.
///
/// JSON (Format 1, Zeilen ab 1, Prozent mit einer Nachkommastelle):
///   ohne Bericht: {"format": 1, "report": false, "folder": "…", "hint": "…"}
///   Bereiche:     {"format": 1, "report": true, "folder": "…", "tolerance": 0.3,
///                  "total": {"percent": 91.2, "floor": 90.5},
///                  "areas": [{"area": "Atlas.Text", "percent": 96.5, "floor": 96.3, "gap": 0.2, "units": 12,
///                             "lines": 3400, "executed": 3281}]}       (floor, gap, tolerance nur mit Untergrenze)
///   Bereich:      {"format": 1, "report": true, "folder": "…", "area": "Atlas.Text", "percent": 96.5, "floor": 96.3,
///                  "tolerance": 0.3,
///                  "units": [{"unit": "…", "file": "…", "lines": 50, "executed": 40, "percent": 80.0, "missing": 10}]}
///   Unit:         {"format": 1, "report": true, "folder": "…", "unit": "…", "area": "…", "file": "…", "lines": 50,
///                  "executed": 40, "percent": 80.0, "missing": [4, 5, 7], "spans": "4-5, 7",
///                  "routines": [{"name": "TFoo.Bar", "startLine": 3, "endLine": 9, "lines": 5, "executed": 2,
///                                "missing": [4, 5, 7], "spans": "4-5, 7"}]}     (name "" = außerhalb von
///                                Routinen)</remarks>
unit Atlas.Common.Testing.Coverage.Report;

interface

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Testing.Coverage,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Symbole der Datei AFileName (absolut) für die Zuordnung zu Routinen.</summary>
  TTestCoverageSymbols = reference to function(const AFileName: string): TArray<TIndexSymbol>;

  TTestCoverageQuery = record
    /// <summary>Wurzel des Repositorys: Basis der Pfade aus coverage-lines.json und der Untergrenzen.</summary>
    Root: string;
    /// <summary>Ausgabeordner von Measure-Coverage.sh (absolut); '' = Root mit cDefaultFolder.</summary>
    Folder: string;
    /// <summary>Bereich, dessen Units gefragt sind; '' = alle Bereiche.</summary>
    Area: string;
    /// <summary>Unit (Name oder Datei), deren fehlende Zeilen gefragt sind; '' = keine.</summary>
    UnitName: string;
    /// <summary>Untergrenzen weglassen: Eine Messung mit einzelnen Testunits erfasst keinen Bereich vollständig und
    /// läge immer weit darunter.</summary>
    WithoutFloors: Boolean;
    Json: Boolean;
    /// <summary>Vorgabe-Codepage je Ordner beim Lesen der Units; nil = UTF-8.</summary>
    Encodings: IFileEncodings;
    /// <summary>Symbole einer Datei; nil = aus der Datei gelesen (SymbolsOfFile).</summary>
    Symbols: TTestCoverageSymbols;
  end;

  TTestCoverageReport = class
  public const
    cDefaultFolder = 'Output' + PathDelim + 'Linux64' + PathDelim + 'Coverage';
    cBaselineFile = 'Tools' + PathDelim + 'Linux' + PathDelim + 'CoverageBaseline.json';
  public
    /// <summary>Antwort wie im Kopf der Unit; AHasReport False, wenn coverage-lines.json fehlt (dann der Hinweis,
    /// wie der Bericht entsteht). ETestCoverageError bei unbekanntem Bereich, unbekannter Unit oder unlesbaren
    /// Dateien.</summary>
    class function Answer(const AQuery: TTestCoverageQuery; out AHasReport: Boolean): string; static;
    /// <summary>Symbole der Unit in AFileName, frisch gelesen; nil, wenn die Datei fehlt.</summary>
    class function SymbolsOfFile(const AFileName: string; const AEncodings: IFileEncodings): TArray<TIndexSymbol>;
      static;
    /// <summary>Prozent mit einer Nachkommastelle und Punkt, unabhängig von der Spracheinstellung ("96.5").</summary>
    class function PercentText(AValue: Double): string; static;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TTestCoverageReportText = (NoReport, UnknownArea, UnknownUnit, AreasHeading, AreaHeading, UnitHeading, Area,
    Measured, Floor, Gap, Units, UnitName, Lines, Executed, Coverage, Missing, Routine, Outside, Total, None,
    UnitInfo, NoGaps, Folder, Tolerance);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TTestCoverageReportText] of TAtlasText = (
    (De: 'Kein Abdeckungsbericht in %s. Er entsteht unter Linux mit Tools/Linux/Measure-Coverage.sh [<Ausgabeordner>] ' +
     '(FPC-Testprogramm unter Callgrind, Ergebnis coverage-lines.json); der Nachtlauf coverage.yml legt ihn als ' +
     'Artefakt "coverage" ab.';
     En: 'No coverage report in %s. It is created on Linux with Tools/Linux/Measure-Coverage.sh [<output folder>] ' +
     '(FPC test program under Callgrind, result coverage-lines.json); the nightly run coverage.yml stores it as ' +
     'artifact "coverage".'),
    (De: 'Bereich "%s" kommt in der Messung nicht vor'; En: 'Area "%s" does not occur in the measurement'),
    (De: 'Unit "%s" kommt in der Messung nicht vor (nur Units, die das FPC-Testprogramm einbindet)';
     En: 'Unit "%s" does not occur in the measurement (only units the FPC test program includes)'),
    (De: 'Testabdeckung je Bereich'; En: 'Test coverage per area'),
    (De: 'Testabdeckung im Bereich %s: %s %%'; En: 'Test coverage in area %s: %s %%'),
    (De: 'Testabdeckung von %s: %s %% (%d von %d Zeilen)'; En: 'Test coverage of %s: %s %% (%d of %d lines)'),
    (De: 'Bereich'; En: 'Area'),
    (De: 'Gemessen'; En: 'Measured'),
    (De: 'Untergrenze'; En: 'Floor'),
    (De: 'Abstand'; En: 'Gap'),
    (De: 'Units'; En: 'Units'),
    (De: 'Unit'; En: 'Unit'),
    (De: 'Zeilen'; En: 'Lines'),
    (De: 'Ausgeführt'; En: 'Executed'),
    (De: 'Abdeckung'; En: 'Coverage'),
    (De: 'Fehlend'; En: 'Missing'),
    (De: 'Routine'; En: 'Routine'),
    (De: '(außerhalb von Routinen)'; En: '(outside routines)'),
    (De: 'Gesamt (erreichte Units)'; En: 'Total (reached units)'),
    (De: 'keine'; En: 'none'),
    (De: 'Bereich %s, Datei %s. Fehlende Zeilen: %s'; En: 'Area %s, file %s. Missing lines: %s'),
    (De: 'Keine fehlenden Zeilen.'; En: 'No missing lines.'),
    (De: 'Bericht: %s'; En: 'Report: %s'),
    (De: 'Toleranz: %s Punkte unter der Untergrenze'; En: 'Tolerance: %s points below the floor'));

class function TTestCoverageReport.PercentText(AValue: Double): string;
var
  mTenths: Int64;
begin
  mTenths := Round(AValue * 10);
  Result := IntToStr(Abs(mTenths) div 10) + '.' + IntToStr(Abs(mTenths) mod 10);
  if mTenths < 0 then
  begin
    Result := '-' + Result;
  end;
end;

function GapText(AValue: Double): string;
begin
  Result := TTestCoverageReport.PercentText(AValue);
  if Round(AValue * 10) > 0 then
  begin
    Result := '+' + Result;
  end;
end;

function OneDecimal(AValue: Double): Double;
begin
  Result := Round(AValue * 10) / 10;
end;

function Txt(AText: TTestCoverageReportText): string;
begin
  Result := cTexts[AText].Text;
end;

function Row(const ACells: array of string): string;
begin
  Result := '| ' + string.Join(' | ', ACells) + ' |' + sLineBreak;
end;

{ Laden }

type
  TCoverageInput = record
    Folder: string;
    Units: TArray<TTestCoverageUnit>;
    Baseline: TTestCoverageBaseline;
  end;

function LoadInput(const AQuery: TTestCoverageQuery; out AInput: TCoverageInput): Boolean;
var
  mText: string;
begin
  AInput := Default(TCoverageInput);
  AInput.Folder := AQuery.Folder;
  if AInput.Folder = '' then
  begin
    AInput.Folder := TPath.Combine(AQuery.Root, TTestCoverageReport.cDefaultFolder);
  end;
  Result := TFileEncoding.TryLoadText(TPath.Combine(AInput.Folder, TTestCoverage.cLinesFile), nil, mText);
  if not Result then
  begin
    Exit;
  end;
  AInput.Units := TTestCoverage.ParseUnits(mText);
  if not AQuery.WithoutFloors and
    TFileEncoding.TryLoadText(TPath.Combine(AQuery.Root, TTestCoverageReport.cBaselineFile), nil, mText) then
  begin
    AInput.Baseline := TTestCoverage.ParseBaseline(mText);
  end;
end;

/// <summary>Zahl auch bei 0 (TJsonBuild.AddNumber lässt 0 weg; hier ist 0 eine Aussage).</summary>
procedure AddInt(AObject: TJSONObject; const AName: string; AValue: Integer);
begin
  AObject.AddPair(AName, TJSONNumber.Create(AValue));
end;

function NoReport(const AFolder: string; AJson: Boolean): string;
var
  mObject: TJSONObject;
begin
  if not AJson then
  begin
    Exit(cTexts[TTestCoverageReportText.NoReport].Fmt([AFolder]) + sLineBreak);
  end;
  mObject := TJSONObject.Create;
  AddInt(mObject, 'format', TTestCoverage.cFormat);
  mObject.AddPair('report', TJSONBool.Create(False));
  TJsonBuild.AddText(mObject, 'folder', AFolder);
  TJsonBuild.AddText(mObject, 'hint', cTexts[TTestCoverageReportText.NoReport].Fmt([AFolder]));
  Result := TJsonBuild.TextAndFree(mObject);
end;

function ReportObject(const AInput: TCoverageInput): TJSONObject;
begin
  Result := TJSONObject.Create;
  AddInt(Result, 'format', TTestCoverage.cFormat);
  Result.AddPair('report', TJSONBool.Create(True));
  TJsonBuild.AddText(Result, 'folder', AInput.Folder);
end;

procedure AddPercent(AObject: TJSONObject; const AName: string; AValue: Double);
begin
  AObject.AddPair(AName, TJSONNumber.Create(OneDecimal(AValue)));
end;

{ Bereiche }

function TotalOf(const AUnits: TArray<TTestCoverageUnit>): Double;
var
  mUnit: TTestCoverageUnit;
  mLines, mExecuted: Integer;
begin
  mLines := 0;
  mExecuted := 0;
  for mUnit in AUnits do
  begin
    Inc(mLines, Length(mUnit.Lines));
    Inc(mExecuted, Length(mUnit.Executed));
  end;
  Result := 0;
  if mLines > 0 then
  begin
    Result := 100.0 * mExecuted / mLines;
  end;
end;

function FloorText(const AArea: TTestCoverageArea): string;
begin
  Result := '–';
  if AArea.HasFloor then
  begin
    Result := TTestCoverageReport.PercentText(AArea.Floor) + ' %';
  end;
end;

function GapCell(const AArea: TTestCoverageArea): string;
begin
  Result := '–';
  if AArea.HasFloor then
  begin
    Result := GapText(AArea.Gap);
  end;
end;

/// <summary>Toleranz der Untergrenzen als Satz, davor APrefix; '' ohne Toleranz (keine Untergrenzen).</summary>
function ToleranceText(const APrefix: string; const AInput: TCoverageInput): string;
begin
  Result := '';
  if AInput.Baseline.Tolerance > 0 then
  begin
    Result := APrefix + cTexts[TTestCoverageReportText.Tolerance].Fmt([
      TTestCoverageReport.PercentText(AInput.Baseline.Tolerance)]);
  end;
end;

function AreasMarkdown(const AInput: TCoverageInput): string;
var
  mArea: TTestCoverageArea;
  mTotal: string;
begin
  Result := '## ' + Txt(TTestCoverageReportText.AreasHeading) + sLineBreak + sLineBreak +
    cTexts[TTestCoverageReportText.Folder].Fmt([AInput.Folder]) +
    ToleranceText(sLineBreak + sLineBreak, AInput) + sLineBreak + sLineBreak +
    Row([Txt(TTestCoverageReportText.Area), Txt(TTestCoverageReportText.Measured), Txt(TTestCoverageReportText.Floor),
    Txt(TTestCoverageReportText.Gap), Txt(TTestCoverageReportText.Units)]) + '|---|---:|---:|---:|---:|' + sLineBreak;
  for mArea in TTestCoverage.Areas(AInput.Units, AInput.Baseline) do
  begin
    Result := Result + Row([mArea.Name, TTestCoverageReport.PercentText(mArea.Percent) + ' %', FloorText(mArea),
      GapCell(mArea), IntToStr(mArea.Units)]);
  end;
  mTotal := '–';
  if AInput.Baseline.HasTotal then
  begin
    mTotal := TTestCoverageReport.PercentText(AInput.Baseline.Total) + ' %';
  end;
  Result := Result + Row(['**' + Txt(TTestCoverageReportText.Total) + '**',
    '**' + TTestCoverageReport.PercentText(TotalOf(AInput.Units)) + ' %**', mTotal, '', IntToStr(Length(AInput.Units))]);
end;

function AreaJson(const AArea: TTestCoverageArea): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'area', AArea.Name);
  AddPercent(Result, 'percent', AArea.Percent);
  if AArea.HasFloor then
  begin
    AddPercent(Result, 'floor', AArea.Floor);
    AddPercent(Result, 'gap', AArea.Gap);
  end;
  AddInt(Result, 'units', AArea.Units);
  AddInt(Result, 'lines', AArea.Lines);
  AddInt(Result, 'executed', AArea.Executed);
end;

procedure AddTolerance(AObject: TJSONObject; const AInput: TCoverageInput);
begin
  if AInput.Baseline.Tolerance > 0 then
  begin
    AObject.AddPair('tolerance', TJSONNumber.Create(AInput.Baseline.Tolerance));
  end;
end;

function AreasJson(const AInput: TCoverageInput): string;
var
  mRoot, mTotal: TJSONObject;
  mAreas: TJSONArray;
  mArea: TTestCoverageArea;
begin
  mRoot := ReportObject(AInput);
  AddTolerance(mRoot, AInput);
  mTotal := TJSONObject.Create;
  AddPercent(mTotal, 'percent', TotalOf(AInput.Units));
  if AInput.Baseline.HasTotal then
  begin
    AddPercent(mTotal, 'floor', AInput.Baseline.Total);
  end;
  mRoot.AddPair('total', mTotal);
  mAreas := TJSONArray.Create;
  for mArea in TTestCoverage.Areas(AInput.Units, AInput.Baseline) do
  begin
    mAreas.AddElement(AreaJson(mArea));
  end;
  mRoot.AddPair('areas', mAreas);
  Result := TJsonBuild.TextAndFree(mRoot);
end;

{ Bereich }

function FindArea(const AInput: TCoverageInput; const AName: string): TTestCoverageArea;
var
  mArea: TTestCoverageArea;
begin
  for mArea in TTestCoverage.Areas(AInput.Units, AInput.Baseline) do
  begin
    if SameText(mArea.Name, Trim(AName)) then
    begin
      Exit(mArea);
    end;
  end;
  raise ETestCoverageError.Create(cTexts[TTestCoverageReportText.UnknownArea].Fmt([Trim(AName)]));
end;

/// <summary>Zeile mit Untergrenze, Abstand und Toleranz von AArea.</summary>
function FloorLine(const AInput: TCoverageInput; const AArea: TTestCoverageArea): string;
begin
  Result := Txt(TTestCoverageReportText.Floor) + ': ' + FloorText(AArea) + ', ' + Txt(TTestCoverageReportText.Gap) +
    ': ' + GapCell(AArea);
  if AArea.HasFloor then
  begin
    Result := Result + ToleranceText(', ', AInput);
  end;
end;

function AreaMarkdown(const AInput: TCoverageInput; const AArea: TTestCoverageArea): string;
var
  mUnit: TTestCoverageUnit;
begin
  Result := '## ' + cTexts[TTestCoverageReportText.AreaHeading].Fmt([AArea.Name,
    TTestCoverageReport.PercentText(AArea.Percent)]) + sLineBreak + sLineBreak + FloorLine(AInput, AArea) +
    sLineBreak + sLineBreak +
    Row([Txt(TTestCoverageReportText.UnitName), Txt(TTestCoverageReportText.Coverage),
    Txt(TTestCoverageReportText.Executed), Txt(TTestCoverageReportText.Lines), Txt(TTestCoverageReportText.Missing)]) +
    '|---|---:|---:|---:|---:|' + sLineBreak;
  for mUnit in TTestCoverage.UnitsOfArea(AInput.Units, AArea.Name) do
  begin
    Result := Result + Row([mUnit.UnitName, TTestCoverageReport.PercentText(mUnit.Percent) + ' %',
      IntToStr(Length(mUnit.Executed)), IntToStr(Length(mUnit.Lines)),
      IntToStr(Length(mUnit.Lines) - Length(mUnit.Executed))]);
  end;
end;

function AreaUnitsJson(const AInput: TCoverageInput; const AArea: TTestCoverageArea): string;
var
  mRoot, mItem: TJSONObject;
  mUnits: TJSONArray;
  mUnit: TTestCoverageUnit;
begin
  mRoot := ReportObject(AInput);
  TJsonBuild.AddText(mRoot, 'area', AArea.Name);
  AddPercent(mRoot, 'percent', AArea.Percent);
  if AArea.HasFloor then
  begin
    AddPercent(mRoot, 'floor', AArea.Floor);
    AddTolerance(mRoot, AInput);
  end;
  mUnits := TJSONArray.Create;
  for mUnit in TTestCoverage.UnitsOfArea(AInput.Units, AArea.Name) do
  begin
    mItem := TJSONObject.Create;
    TJsonBuild.AddText(mItem, 'unit', mUnit.UnitName);
    TJsonBuild.AddText(mItem, 'file', mUnit.FileName);
    AddInt(mItem, 'lines', Length(mUnit.Lines));
    AddInt(mItem, 'executed', Length(mUnit.Executed));
    AddPercent(mItem, 'percent', mUnit.Percent);
    AddInt(mItem, 'missing', Length(mUnit.Lines) - Length(mUnit.Executed));
    mUnits.AddElement(mItem);
  end;
  mRoot.AddPair('units', mUnits);
  Result := TJsonBuild.TextAndFree(mRoot);
end;

{ Unit }

function RoutinesOf(const AQuery: TTestCoverageQuery; const AUnit: TTestCoverageUnit): TArray<TTestCoverageRoutine>;
var
  mFileName: string;
  mSymbols: TArray<TIndexSymbol>;
begin
  mFileName := TPath.Combine(AQuery.Root, AUnit.FileName.Replace('/', PathDelim));
  if Assigned(AQuery.Symbols) then
  begin
    mSymbols := AQuery.Symbols(mFileName);
  end
  else
  begin
    mSymbols := TTestCoverageReport.SymbolsOfFile(mFileName, AQuery.Encodings);
  end;
  Result := TTestCoverage.Routines(AUnit, mSymbols);
end;

function RoutineName(const ARoutine: TTestCoverageRoutine): string;
begin
  Result := Txt(TTestCoverageReportText.Outside);
  if ARoutine.Name <> '' then
  begin
    Result := Format('`%s` (%d-%d)', [ARoutine.Name, ARoutine.StartLine, ARoutine.EndLine]);
  end;
end;

function UnitMarkdown(const AUnit: TTestCoverageUnit; const ARoutines: TArray<TTestCoverageRoutine>): string;
var
  mRoutine: TTestCoverageRoutine;
  mSpans: string;
begin
  mSpans := TTestCoverage.Spans(AUnit.Missing);
  if mSpans = '' then
  begin
    mSpans := Txt(TTestCoverageReportText.None);
  end;
  Result := '## ' + cTexts[TTestCoverageReportText.UnitHeading].Fmt([AUnit.UnitName,
    TTestCoverageReport.PercentText(AUnit.Percent), Length(AUnit.Executed), Length(AUnit.Lines)]) + sLineBreak +
    sLineBreak + cTexts[TTestCoverageReportText.UnitInfo].Fmt([AUnit.Area, AUnit.FileName, mSpans]) + sLineBreak +
    sLineBreak;
  if ARoutines = nil then
  begin
    Exit(Result + Txt(TTestCoverageReportText.NoGaps) + sLineBreak);
  end;
  Result := Result + Row([Txt(TTestCoverageReportText.Routine), Txt(TTestCoverageReportText.Coverage),
    Txt(TTestCoverageReportText.Lines), Txt(TTestCoverageReportText.Missing)]) + '|---|---:|---:|---|' + sLineBreak;
  for mRoutine in ARoutines do
  begin
    Result := Result + Row([RoutineName(mRoutine), TTestCoverageReport.PercentText(100.0 * mRoutine.Executed /
      mRoutine.Lines) + ' %', IntToStr(mRoutine.Lines), TTestCoverage.Spans(mRoutine.Missing)]);
  end;
end;

function LinesJson(const ALines: TArray<Integer>): TJSONArray;
var
  mLine: Integer;
begin
  Result := TJSONArray.Create;
  for mLine in ALines do
  begin
    Result.AddElement(TJSONNumber.Create(mLine));
  end;
end;

function RoutineJson(const ARoutine: TTestCoverageRoutine): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', ARoutine.Name);
  AddInt(Result, 'startLine', ARoutine.StartLine);
  AddInt(Result, 'endLine', ARoutine.EndLine);
  AddInt(Result, 'lines', ARoutine.Lines);
  AddInt(Result, 'executed', ARoutine.Executed);
  Result.AddPair('missing', LinesJson(ARoutine.Missing));
  Result.AddPair('spans', TTestCoverage.Spans(ARoutine.Missing));
end;

function UnitJson(const AInput: TCoverageInput; const AUnit: TTestCoverageUnit;
  const ARoutines: TArray<TTestCoverageRoutine>): string;
var
  mRoot: TJSONObject;
  mRoutines: TJSONArray;
  mRoutine: TTestCoverageRoutine;
begin
  mRoot := ReportObject(AInput);
  TJsonBuild.AddText(mRoot, 'unit', AUnit.UnitName);
  TJsonBuild.AddText(mRoot, 'area', AUnit.Area);
  TJsonBuild.AddText(mRoot, 'file', AUnit.FileName);
  AddInt(mRoot, 'lines', Length(AUnit.Lines));
  AddInt(mRoot, 'executed', Length(AUnit.Executed));
  AddPercent(mRoot, 'percent', AUnit.Percent);
  mRoot.AddPair('missing', LinesJson(AUnit.Missing));
  mRoot.AddPair('spans', TTestCoverage.Spans(AUnit.Missing));
  mRoutines := TJSONArray.Create;
  for mRoutine in ARoutines do
  begin
    mRoutines.AddElement(RoutineJson(mRoutine));
  end;
  mRoot.AddPair('routines', mRoutines);
  Result := TJsonBuild.TextAndFree(mRoot);
end;

function UnitAnswer(const AQuery: TTestCoverageQuery; const AInput: TCoverageInput): string;
var
  mUnit: TTestCoverageUnit;
  mRoutines: TArray<TTestCoverageRoutine>;
begin
  if not TTestCoverage.FindUnit(AInput.Units, AQuery.UnitName, mUnit) then
  begin
    raise ETestCoverageError.Create(cTexts[TTestCoverageReportText.UnknownUnit].Fmt([Trim(AQuery.UnitName)]));
  end;
  mRoutines := RoutinesOf(AQuery, mUnit);
  if AQuery.Json then
  begin
    Result := UnitJson(AInput, mUnit, mRoutines);
  end
  else
  begin
    Result := UnitMarkdown(mUnit, mRoutines);
  end;
end;

{ TTestCoverageReport }

class function TTestCoverageReport.Answer(const AQuery: TTestCoverageQuery; out AHasReport: Boolean): string;
var
  mInput: TCoverageInput;
  mArea: TTestCoverageArea;
begin
  AHasReport := LoadInput(AQuery, mInput);
  if not AHasReport then
  begin
    Exit(NoReport(mInput.Folder, AQuery.Json));
  end;
  if Trim(AQuery.UnitName) <> '' then
  begin
    Exit(UnitAnswer(AQuery, mInput));
  end;
  if Trim(AQuery.Area) = '' then
  begin
    if AQuery.Json then
    begin
      Exit(AreasJson(mInput));
    end;
    Exit(AreasMarkdown(mInput));
  end;
  mArea := FindArea(mInput, AQuery.Area);
  if AQuery.Json then
  begin
    Result := AreaUnitsJson(mInput, mArea);
  end
  else
  begin
    Result := AreaMarkdown(mInput, mArea);
  end;
end;

class function TTestCoverageReport.SymbolsOfFile(const AFileName: string;
  const AEncodings: IFileEncodings): TArray<TIndexSymbol>;
var
  mText: string;
begin
  Result := nil;
  if TFileEncoding.TryLoadText(AFileName, AEncodings, mText) then
  begin
    Result := TIndexExtractor.ExtractText(mText, AFileName, nil).Symbols;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Testing.Coverage.Report', cTexts);

end.
