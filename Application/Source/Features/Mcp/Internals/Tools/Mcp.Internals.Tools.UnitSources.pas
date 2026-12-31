/// <summary>MCP-Werkzeug get_unit_sources (Suchpfad-Doktor).</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), get_unit_sources (#2624): Suchpfad-Doktor. Wo liegt eine Unit überall
/// auf den Such- und Bibliothekspfaden des Projekts, in der Reihenfolge des Compilers, mit Datum und Größe von .pas und
/// .dcu, und welche Fassung gewinnt? Für ein ganzes Projekt oder eine Unit; damit sieht ein KI-Assistent bei
/// rätselhaften Build-Fehlern nach (alte Kopie einer Bibliothek, .dcu aus einem früheren Ausgabeordner).</remarks>
unit Mcp.Internals.Tools.UnitSources;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>get_unit_sources (#2624): Fundorte der Units des Projekts; nur lesend.</summary>
procedure RegisterUnitSourcesTools(const AContext: TMcpToolContext);

implementation

uses
  System.SysUtils,
  System.JSON,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments,
  Atlas.Common.Index.UnitSources,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.Contract.UnitSources,
  Atlas.Common.Projects.UnitSources.Report,
  Atlas.Text.Json;

type
{$SCOPEDENUMS ON}
  TMcpUnitSourcesText = (Tool, UnitName, All, Limit, Format, NoLookup, LimitNumber);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpUnitSourcesText] of TAtlasText = (
    (De: 'Suchpfad-Doktor (#2624): Wo liegt eine Unit überall auf den Such- und Bibliothekspfaden des Projekts? ' +
    'Alle Fundorte in der Reihenfolge des Compilers (Projektordner, Suchpfade, DCU-Ausgabe, Bibliothekspfade, ' +
    'auch mit Namespace und Unit-Alias), je Fundort .pas und .dcu mit Änderungszeit (UTC) und Größe; der erste ' +
    'Fund gewinnt. Auffälligkeiten: mehrfach gefunden, nur .dcu ohne .pas im Pfad (Unit des Projekts oder der ' +
    'Projektgruppe), .dcu älter als eine später gefundene .pas. Ohne Unit: alle Units, die das Projekt in uses ' +
    'nennt. Ordner mit offenem Makro werden nicht gelesen (Bericht „unsicher“). Nur lesend. Als Markdown oder ' +
    'als JSON-Daten.';
    En: 'Search path doctor (#2624): where does a unit lie on the search and library paths of the project? All ' +
    'finds in the order of the compiler (project folder, search paths, DCU output, library paths, also with ' +
    'namespace and unit alias), per find .pas and .dcu with modification time (UTC) and size; the first find ' +
    'wins. Findings: found more than once, only .dcu without .pas on the path (unit of the project or the project ' +
    'group), .dcu older than a .pas found later. Without a unit: all units the project names in uses. Folders ' +
    'with an open macro are not read (report "uncertain"). Read-only. As Markdown or as JSON data.'),
    (De: 'Nur diese Unit (Name wie in uses); leer = alle Units, die das Projekt verwendet';
     En: 'Only this unit (name as in uses); empty = all units the project uses'),
    (De: 'true: auch Units ohne Auffälligkeit zeigen; Vorgabe false (bei einer genannten Unit true)';
     En: 'true: also show units without findings; default false (true for a named unit)'),
    (De: 'Zahl der Zeilen in der Ausgabe; Vorgabe 50'; En: 'Number of rows in the output; default 50'),
    (De: 'text bzw. markdown (Vorgabe) oder json'; En: 'text or markdown (default) or json'),
    (De: 'Die Unit-Suche des Projekts ist noch nicht verfügbar (Projekt wird geladen)';
     En: 'The unit search of the project is not available yet (the project is being loaded)'),
    (De: '%s erwartet eine ganze Zahl ab %d'; En: '%s expects a whole number from %d'));

function ToolGetUnitSources(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFormat, mUnit: string;
  mLimit: Integer;
  mUnits: TArray<string>;
  mReport: TUnitSourceReport;
begin
  if (AContext.Workspace.UnitLookup = nil) or (AContext.Workspace.Index = nil) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpUnitSourcesText.NoLookup].Text);
  end;
  mFormat := TextFormatOf(AArguments);
  mLimit := TJsonRead.IntOr(AArguments, 'limit', 0);
  if mLimit < 0 then
  begin
    raise EMcpToolError.Create(cTexts[TMcpUnitSourcesText.LimitNumber].Fmt(['limit', 1]));
  end;
  mUnit := Trim(TMcpArgs.OptionalString(AArguments, 'unit'));
  if mUnit <> '' then
  begin
    mUnits := [mUnit];
  end;
  mReport := TIndexUnitSources.Report(AContext.Workspace.UnitLookup, AContext.Workspace.Index, mUnits,
    TJsonRead.FlagOr(AArguments, 'all', mUnit <> ''));
  if mFormat = 'json' then
  begin
    Result := TUnitSourceReports.Json(mReport);
  end
  else
  begin
    Result := TUnitSourceReports.Markdown(mReport, mLimit);
  end;
end;

procedure RegisterUnitSourcesTools(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_unit_sources', cTexts[TMcpUnitSourcesText.Tool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"unit":{"type":"string","description":%s},' +
      '"all":{"type":"boolean","description":%s},' +
      '"limit":{"type":"integer","minimum":1,"description":%s},' +
      '"format":{"type":"string","enum":["text","markdown","json"],"description":%s}}}',
      [cTexts[TMcpUnitSourcesText.UnitName].Text, cTexts[TMcpUnitSourcesText.All].Text,
      cTexts[TMcpUnitSourcesText.Limit].Text, cTexts[TMcpUnitSourcesText.Format].Text]),
    ContextTool(AContext, ToolGetUnitSources));
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.UnitSources', cTexts);

end.
