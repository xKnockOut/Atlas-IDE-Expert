/// <summary>MCP-Werkzeug get_sbom.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), Werkzeug get_sbom (#3613): Stückliste (SBOM) eines Projekts als
/// CycloneDX 1.6 oder SPDX 3.0.1; derselbe Dienst wie --sbom.</remarks>
unit Mcp.Internals.Tools.Sbom;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>get_sbom (#3613): bildet die Stückliste des Projekts aus der uses-Hülle (ohne Build), schreibt sie neben
/// die exe bzw. nach "output" und berichtet Quelle, Komponenten und Datei; mit dryRun ohne zu schreiben.</summary>
procedure RegisterSbomTool(const AContext: TMcpToolContext);

implementation

uses
  System.SysUtils,
  System.JSON,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments,
  Mcp.Internals.Server,
  Mcp.Contract.Sbom,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TMcpSbomText = (Tool, Project, Config, Platform, Format, Output, Map, DryRun);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpSbomText] of TAtlasText = (
    (De: 'Stückliste (SBOM, #3613) eines Projekts aus der uses-Hülle, ohne Build: die Delphi-Installation je ' +
    'Bibliotheksgruppe, Bibliotheken nach ihrem Ordner, Packages der Projektgruppe und Laufzeitdateien (DLLs, ' +
    'Laufzeit-Packages) mit Version, Lizenz und SHA-256, dazu das Programm mit dem SHA-256 der exe. CycloneDX 1.6 ' +
    '(Vorgabe) oder SPDX 3.0.1 als JSON-Datei neben der exe bzw. nach "output"; bei einer Projektgruppe je ' +
    'Projekt eine Datei. Mit "map" bzw. einer neuen <Projekt>.map neben der exe werden die gelinkten Units ' +
    'abgeglichen. Die Antwort nennt Quelle, Zahl der Komponenten (ohne Lizenz, ohne Version), nicht aufgelöste ' +
    'Units und die Datei; mit dryRun wird nichts geschrieben. Nur mit sbom.vulnerabilities = osv nennt sie auch ' +
    'bekannte Schwachstellen: Dann fragt das Werkzeug OSV.dev im Netz, auch mit dryRun, und sendet Paketkennung ' +
    'und Version. Keine Treffer sind kein Beleg für Sicherheit.';
    En: 'Bill of materials (SBOM, #3613) of a project from the uses hull, without a build: the Delphi installation ' +
    'per library group, libraries by their folder, packages of the project group and runtime files (DLLs, ' +
    'runtime packages) with version, license and SHA-256, plus the program with the SHA-256 of the exe. ' +
    'CycloneDX 1.6 (default) or SPDX 3.0.1 as a JSON file next to the exe or at "output"; for a project group ' +
    'one file per project. With "map" or a fresh <project>.map next to the exe the linked units are reconciled. ' +
    'The answer names the source, the number of components (without license, without version), unresolved ' +
    'units and the file; with dryRun nothing is written. Only with sbom.vulnerabilities = osv it also names known ' +
    'vulnerabilities: the tool then queries OSV.dev over the network, with dryRun too, sending package identifier ' +
    'and version. No hits are no proof of safety.'),
    (De: '.dproj oder .groupproj; leer = die Projektdatei im Arbeitsordner';
    En: '.dproj or .groupproj; empty = the project file in the working folder'),
    (De: 'Konfiguration; Vorgabe Release'; En: 'Configuration; default Release'),
    (De: 'Plattform; Vorgabe Win32'; En: 'Platform; default Win32'),
    (De: 'cyclonedx (Vorgabe) oder spdx'; En: 'cyclonedx (default) or spdx'),
    (De: 'Zieldatei (bei einer Projektgruppe ein Ordner); Vorgabe <Ausgabeordner>\<Projekt>.cdx.json';
    En: 'Target file (a folder for a project group); default <output folder>\<project>.cdx.json'),
    (De: 'detaillierte Map-Datei des Linkers; leer = <Projekt>.map neben der exe, wenn sie neuer ist als die Quellen';
    En: 'detailed linker map file; empty = <project>.map next to the exe if it is newer than the sources'),
    (De: 'nur bilden und berichten, nichts schreiben'; En: 'only build and report, write nothing'));

function QueryOf(const AContext: TMcpToolContext; const AArguments: TJSONObject): TMcpSbomQuery;
begin
  Result := Default(TMcpSbomQuery);
  Result.Root := AContext.Root;
  Result.Project := TMcpArgs.OptionalString(AArguments, 'project');
  Result.Config := TMcpArgs.OptionalString(AArguments, 'config');
  Result.Platform := TMcpArgs.OptionalString(AArguments, 'platform');
  Result.Format := TMcpArgs.OptionalString(AArguments, 'format');
  Result.Output := TMcpArgs.OptionalString(AArguments, 'output');
  Result.Map := TMcpArgs.OptionalString(AArguments, 'map');
  if (AArguments = nil) or not AArguments.TryGetValue<Boolean>('dryRun', Result.DryRun) then
  begin
    Result.DryRun := False;
  end;
end;

function ToolGetSbom(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mError: string;
begin
  if not AContext.Adapters.Sbom.Build(QueryOf(AContext, AArguments), Result, mError) then
  begin
    raise EMcpToolError.Create(mError);
  end;
end;

procedure RegisterSbomTool(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_sbom', cTexts[TMcpSbomText.Tool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"project":{"type":"string","description":%s},' +
      '"config":{"type":"string","description":%s},' +
      '"platform":{"type":"string","description":%s},' +
      '"format":{"type":"string","enum":["cyclonedx","spdx"],"description":%s},' +
      '"output":{"type":"string","description":%s},' +
      '"map":{"type":"string","description":%s},' +
      '"dryRun":{"type":"boolean","default":false,"description":%s}}}',
      [cTexts[TMcpSbomText.Project].Text, cTexts[TMcpSbomText.Config].Text, cTexts[TMcpSbomText.Platform].Text,
      cTexts[TMcpSbomText.Format].Text, cTexts[TMcpSbomText.Output].Text, cTexts[TMcpSbomText.Map].Text,
      cTexts[TMcpSbomText.DryRun].Text]),
    ContextTool(AContext, ToolGetSbom), TMcpToolKind.Write);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.Sbom', cTexts);

end.
