unit Mcp.Tools.TestCoverage;

// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), get_test_coverage (#4054): Testabdeckung aus einem Bericht von
// Tools/Linux/Measure-Coverage.sh (coverage-lines.json im Ausgabeordner, Standard Output/Linux64/Coverage): je
// Bereich gemessen, Untergrenze aus Tools/Linux/CoverageBaseline.json und Abstand; mit area die Units des Bereichs;
// mit unit die fehlenden Zeilen je Routine (Routinen aus dem Symbolindex, sonst frisch aus der Datei). Ohne Bericht
// sagt die Antwort, wie er entsteht. Nur lesend; dieselbe Antwort wie --coverage.

interface

uses
  Mcp.Tools.Context;

/// <summary>get_test_coverage (#4054): Testabdeckung aus einem vorhandenen Bericht; nur lesend.</summary>
procedure RegisterTestCoverageTool(const AContext: TMcpToolContext);

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Mcp.Server,
  Atlas.Common.Index.Contract,
  Atlas.Common.Testing.Coverage,
  Atlas.Common.Testing.Coverage.Report,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TMcpTestCoverageText = (Tool, Folder, Area, UnitName, Format);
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
    (De: 'text bzw. markdown (Vorgabe) oder json'; En: 'text or markdown (default) or json'));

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
function SymbolsFrom(const AIndex: ISymbolIndex): TTestCoverageSymbols;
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
      Result := TTestCoverageReport.SymbolsOfFile(AFileName);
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
  mQuery.Symbols := SymbolsFrom(AContext.Index);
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

initialization
  TAtlasTextTables.Add('Mcp.Tools.TestCoverage', cTexts);

end.
