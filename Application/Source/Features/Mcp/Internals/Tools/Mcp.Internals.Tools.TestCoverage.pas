/// <summary>MCP-Werkzeug get_test_coverage.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), get_test_coverage (#4054): Testabdeckung aus einem Bericht von
/// Tools/Linux/Measure-Coverage.sh (coverage-lines.json im Ausgabeordner, Standard Output/Linux64/Coverage): je
/// Bereich gemessen, Untergrenze aus Tools/Linux/CoverageBaseline.json und Abstand; mit area die Units des Bereichs;
/// mit unit die fehlenden Zeilen je Routine (Routinen aus dem Symbolindex, sonst frisch aus der Datei). Ohne Bericht
/// sagt die Antwort, wie er entsteht. Nur lesend; dieselbe Antwort wie --coverage.
/// measure_test_coverage (#4052): startet die Teilmessung für einen Bereich oder eine Liste von Testunits im
/// Hintergrund (Measure-Coverage.sh --background mit Zeitgrenze, der Host über IMcpCoverageMeasure) und nennt ihren
/// Stand, nach dem Ende mit der Abdeckung wie get_test_coverage. Nur unter Linux mit Valgrind angeboten (Shell).
/// </remarks>
unit Mcp.Internals.Tools.TestCoverage;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>get_test_coverage (#4054): Testabdeckung aus einem vorhandenen Bericht; nur lesend.</summary>
procedure RegisterTestCoverageTool(const AContext: TMcpToolContext);
/// <summary>measure_test_coverage (#4052): Teilmessung im Hintergrund starten und ihren Stand nennen.</summary>
procedure RegisterMeasureCoverageTool(const AContext: TMcpToolContext);

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Text.Json,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments,
  Mcp.Internals.Server,
  Mcp.Contract.CoverageMeasure,
  Atlas.Common.Index.Contract,
  Atlas.Common.Testing.Coverage,
  Atlas.Common.Testing.Coverage.Report,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Documents.Contract;

type
{$SCOPEDENUMS ON}
  TMcpTestCoverageText = (Tool, Folder, Area, UnitName, Format, MeasureTool, MeasureArea, MeasureTests,
    MeasureTimeout, MeasureStatus, MeasureFormat, TimeoutRange, AreaOrTests, Unavailable);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpTestCoverageText] of TAtlasText = (
    (De: 'Testabdeckung (#4054) aus einem Bericht von Tools/Linux/Measure-Coverage.sh (FPC-Testprogramm unter ' +
    'Callgrind, Datei coverage-lines.json im Ausgabeordner): je Bereich gemessen, Untergrenze aus ' +
    'Tools/Linux/CoverageBaseline.json und Abstand, kleinster Abstand zuerst. Mit area die Units des Bereichs, ' +
    'schwächste zuerst. Mit unit Prozent und fehlende Zeilen, gruppiert nach Routine (Name und Zeilenbereich aus ' +
    'dem Index), damit gezielt Tests für eine Routine entstehen können. Fehlt der Bericht, sagt die Antwort, wie ' +
    'er entsteht. Nur lesend; misst nichts selbst. Als Markdown oder als JSON-Daten.';
    En: 'Test coverage (#4054) from a report of Tools/Linux/Measure-Coverage.sh (FPC test program under ' +
    'Callgrind, file coverage-lines.json in the output folder): per area measured, floor from ' +
    'Tools/Linux/CoverageBaseline.json and gap, smallest gap first. With area the units of the area, weakest ' +
    'first. With unit percentage and missing lines, grouped by routine (name and line range from the index), so ' +
    'that tests for one routine can be written. If the report is missing, the answer says how it is created. ' +
    'Read-only; measures nothing itself. As Markdown or as JSON data.'),
    (De: 'Ausgabeordner von Measure-Coverage.sh, relativ zum Arbeitsordner oder absolut; Vorgabe ' +
    'Output/Linux64/Coverage';
     En: 'Output folder of Measure-Coverage.sh, relative to the working folder or absolute; default ' +
    'Output/Linux64/Coverage'),
    (De: 'Bereich wie in CoverageBaseline.json, z. B. "Atlas.Text" oder "Atlas.IDE.Editor (Hosting)": seine Units';
     En: 'Area as in CoverageBaseline.json, e.g. "Atlas.Text" or "Atlas.IDE.Editor (Hosting)": its units'),
    (De: 'Unit-Name oder Pfad der .pas-Datei: fehlende Zeilen je Routine; hat Vorrang vor area';
     En: 'Unit name or path of the .pas file: missing lines per routine; takes precedence over area'),
    (De: 'text bzw. markdown (Vorgabe) oder json'; En: 'text or markdown (default) or json'),
    (De: 'Teilmessung der Testabdeckung (#4052, nur Linux mit FPC und Valgrind): misst mit ' +
    'Tools/Linux/Measure-Coverage.sh nur die Testunits eines Bereichs (area) oder eine Liste von Testunits (tests) ' +
    'unter Callgrind. Die Messung dauert Minuten bis Stunden; das Werkzeug wartet nicht, sondern startet sie im ' +
    'Hintergrund mit einer Zeitgrenze und kehrt sofort mit Prozess, Zahl der Testunits und Ausgabeordner ' +
    '(Output/Linux64/Coverage-Teil) zurück. Ein weiterer Aufruf (oder status true) nennt den Stand: läuft (mit den ' +
    'letzten Zeilen des Protokolls), beendet (Exit-Code und Abdeckung des Bereichs wie get_test_coverage) oder ' +
    'abgebrochen. Es läuft immer nur eine Messung; solange eine läuft, startet kein Aufruf eine zweite.';
    En: 'Partial test coverage measurement (#4052, Linux only with FPC and Valgrind): measures with ' +
    'Tools/Linux/Measure-Coverage.sh only the test units of an area (area) or a list of test units (tests) under ' +
    'Callgrind. The measurement takes minutes to hours; the tool does not wait but starts it in the background ' +
    'with a time limit and returns at once with process, number of test units and output folder ' +
    '(Output/Linux64/Coverage-Teil). A further call (or status true) reports the state: running (with the last ' +
    'lines of the log), finished (exit code and coverage of the area like get_test_coverage) or aborted. Only ' +
    'one measurement runs at a time; while one runs, no call starts a second one.'),
    (De: 'Bereich wie in CoverageBaseline.json, z. B. "Atlas.Text": misst die Testunits, die seine Units einbinden';
     En: 'Area as in CoverageBaseline.json, e.g. "Atlas.Text": measures the test units that use its units'),
    (De: 'Testunits wie in Tools/Linux/FpcTests.txt (statt area)';
     En: 'Test units as in Tools/Linux/FpcTests.txt (instead of area)'),
    (De: 'Zeitgrenze des Laufs unter Callgrind in Minuten (Vorgabe 60, 1 bis 240); danach bricht die Messung ab';
     En: 'Time limit of the run under Callgrind in minutes (default 60, 1 to 240); after it the measurement stops'),
    (De: 'Nur den Stand der letzten Teilmessung nennen, nichts starten (Vorgabe false)';
     En: 'Only report the state of the last partial measurement, start nothing (default false)'),
    (De: 'text bzw. markdown (Vorgabe) oder json'; En: 'text or markdown (default) or json'),
    (De: '"%s" muss eine Zahl von %d bis %d sein'; En: '"%s" must be a number from %d to %d'),
    (De: 'area oder tests, nicht beides'; En: 'area or tests, not both'),
    (De: 'Die Teilmessung ist hier nicht verfügbar (nur Linux mit Valgrind)';
     En: 'The partial measurement is not available here (Linux with Valgrind only)'));

  cDefaultTimeoutMinutes = 60;
  cMaxTimeoutMinutes = 240;

function FolderOf(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
begin
  Result := Trim(TMcpArgs.OptionalString(AArguments, 'folder'));
  if Result = '' then
  begin
    Exit;
  end;
  if not TPath.IsPathRooted(Result) then
  begin
    Result := TPath.Combine(AContext.Root, Result);
  end;
  if Assigned(AContext.Guard) then
  begin
    Result := AContext.Guard.Resolve(Result);
  end;
end;

/// <summary>Hat der Index für die Unit Routinen der implementation? Kompakt gehaltene Units haben nur die
/// interface-Symbole.</summary>
function HasBodies(const AUnit: TUnitIndex): Boolean;
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in AUnit.Symbols do
  begin
    if not mSymbol.InInterface and
      (mSymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine]) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Routinen aus dem Index des Servers; fehlt die Unit dort oder ohne Rümpfe, frisch aus der Datei.</summary>
function SymbolsFrom(const AIndex: ISymbolIndex; const AEncodings: IFileEncodings): TTestCoverageSymbols;
begin
  Result :=
    function(const AFileName: string): TArray<TIndexSymbol>
    var
      mUnit: TUnitIndex;
    begin
      if (AIndex <> nil) and AIndex.FindFile(AFileName, mUnit) and HasBodies(mUnit) then
      begin
        Exit(mUnit.Symbols);
      end;
      Result := TTestCoverageReport.SymbolsOfFile(AFileName, AEncodings);
    end;
end;

function ToolGetTestCoverage(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mQuery: TTestCoverageQuery;
  mHasReport: Boolean;
begin
  mQuery := Default(TTestCoverageQuery);
  mQuery.Root := AContext.Root;
  mQuery.Folder := FolderOf(AContext, AArguments);
  mQuery.Area := TMcpArgs.OptionalString(AArguments, 'area');
  mQuery.UnitName := TMcpArgs.OptionalString(AArguments, 'unit');
  mQuery.Json := TextFormatOf(AArguments) = 'json';
  mQuery.Symbols := SymbolsFrom(AContext.Index, AContext.Encodings);
  mQuery.Encodings := AContext.Encodings;
  try
    Result := TTestCoverageReport.Answer(mQuery, mHasReport);
  except
    on E: ETestCoverageError do
    begin
      Exception.RaiseOuterException(EMcpToolError.Create(E.Message));
    end;
  end;
end;

procedure RegisterTestCoverageTool(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_test_coverage', cTexts[TMcpTestCoverageText.Tool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"folder":{"type":"string","description":%s},' +
      '"area":{"type":"string","description":%s},' +
      '"unit":{"type":"string","description":%s},' +
      '"format":{"type":"string","enum":["text","markdown","json"],"description":%s}}}',
      [cTexts[TMcpTestCoverageText.Folder].Text, cTexts[TMcpTestCoverageText.Area].Text,
      cTexts[TMcpTestCoverageText.UnitName].Text, cTexts[TMcpTestCoverageText.Format].Text]),
    ContextTool(AContext, ToolGetTestCoverage));
end;

/// <summary>Anfrage aus den Argumenten; EMcpToolError bei Zeitgrenze außerhalb des Bereichs oder area mit tests.
/// </summary>
function MeasureQueryOf(const AContext: TMcpToolContext; const AArguments: TJSONObject): TMcpCoverageMeasureQuery;
begin
  Result := Default(TMcpCoverageMeasureQuery);
  Result.Root := AContext.Root;
  Result.Area := TJsonRead.TrimmedText(AArguments, 'area');
  Result.Tests := TJsonRead.TrimmedStrings(AArguments, 'tests');
  if (Result.Tests = nil) and (TJsonRead.TrimmedText(AArguments, 'tests') <> '') then
  begin
    Result.Tests := [TJsonRead.TrimmedText(AArguments, 'tests')];
  end;
  if (Result.Area <> '') and (Result.Tests <> nil) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpTestCoverageText.AreaOrTests].Text);
  end;
  Result.TimeoutMinutes := TJsonRead.IntOr(AArguments, 'timeoutMinutes', cDefaultTimeoutMinutes);
  if (Result.TimeoutMinutes < 1) or (Result.TimeoutMinutes > cMaxTimeoutMinutes) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpTestCoverageText.TimeoutRange].Fmt(['timeoutMinutes', 1,
      cMaxTimeoutMinutes]));
  end;
  Result.StatusOnly := TJsonRead.FlagOr(AArguments, 'status', False);
  Result.Json := TextFormatOf(AArguments) = 'json';
end;

function ToolMeasureTestCoverage(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFailed: Boolean;
begin
  if AContext.Adapters.CoverageMeasure = nil then
  begin
    raise EMcpToolError.Create(cTexts[TMcpTestCoverageText.Unavailable].Text);
  end;
  Result := AContext.Adapters.CoverageMeasure.Run(MeasureQueryOf(AContext, AArguments), mFailed);
  if mFailed then
  begin
    raise EMcpToolError.Create(Result);
  end;
end;

procedure RegisterMeasureCoverageTool(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('measure_test_coverage', cTexts[TMcpTestCoverageText.MeasureTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"area":{"type":"string","description":%s},' +
      '"tests":{"type":"array","items":{"type":"string"},"description":%s},' +
      '"timeoutMinutes":{"type":"integer","description":%s},' +
      '"status":{"type":"boolean","description":%s},' +
      '"format":{"type":"string","enum":["text","markdown","json"],"description":%s}}}',
      [cTexts[TMcpTestCoverageText.MeasureArea].Text, cTexts[TMcpTestCoverageText.MeasureTests].Text,
      cTexts[TMcpTestCoverageText.MeasureTimeout].Text, cTexts[TMcpTestCoverageText.MeasureStatus].Text,
      cTexts[TMcpTestCoverageText.MeasureFormat].Text]),
    ContextTool(AContext, ToolMeasureTestCoverage), TMcpToolKind.Process);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.TestCoverage', cTexts);

end.
