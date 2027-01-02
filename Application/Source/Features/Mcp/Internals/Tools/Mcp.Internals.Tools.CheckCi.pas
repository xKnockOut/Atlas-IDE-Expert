/// <summary>MCP-Werkzeug check_ci.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), Werkzeug check_ci (#3854): was die CI-Jobs "pruefen (k/3)" melden
/// würden, lokal in einem Aufruf; derselbe Dienst wie --check-ci. Dazu get_generated_files (#3855): erzeugte Dateien
/// samt Skript und Änderungsstand gegenüber dem Integrationsbranch.</remarks>
unit Mcp.Internals.Tools.CheckCi;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>check_ci (#3854): je betroffenem Plugin-Package die neuen Treffer außerhalb der Package-Baseline, nach
/// Regel gruppiert, und die noch auszuführenden Prüfskripte. Dazu get_generated_files (#3855).</summary>
procedure RegisterCheckCiTool(const AContext: TMcpToolContext);

implementation

uses
  Atlas.Text.Json,
  System.SysUtils,
  System.JSON,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments,
  Mcp.Internals.Server,
  Mcp.Contract.CheckCi,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TMcpCheckCiText = (Tool, Packages, Since, Format, Generated);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpCheckCiText] of TAtlasText = (
    (De: 'Was die CI-Jobs "pruefen (k/3)" melden würden, lokal in einem Aufruf (#3854; wie AtlasServer ' +
    '--check-ci): prüft jedes von den Änderungen betroffene Plugin-Package (Packages/Atlas.IDE.*) mit seiner ' +
    'atlas.json und Baseline wie Tools/Linux/Check-PluginPackages.sh und nennt nur Treffer außerhalb der ' +
    'Baseline in geänderten Dateien, nach Regel gruppiert mit Datei:Zeile und Lösungshinweis. Dazu die ' +
    'Prüfskripte (Tools/Check-*), die für die Art der Änderungen (uses, neue Unit, Einstellung, Test …) noch ' +
    'auszuführen sind, laut Tools/CI/check-ci.json; ausführen muss sie der Aufrufer. Dazu geänderte erzeugte ' +
    'Dateien samt Skript (Tools/CI/generated-files.json, #3855), an denen die CI auf Prepare/** scheitert. Startet ' +
    'je Package einen Prüflauf (rund 1 bis 2 Minuten).';
    En: 'What the CI jobs "pruefen (k/3)" would report, locally in one call (#3854; like AtlasServer ' +
    '--check-ci): checks every plugin package (Packages/Atlas.IDE.*) affected by the changes with its atlas.json ' +
    'and baseline like Tools/Linux/Check-PluginPackages.sh and reports only findings outside the baseline in ' +
    'changed files, grouped by rule with file:line and a hint for the fix. Also the check scripts ' +
    '(Tools/Check-*) still to run for the kind of changes (uses, new unit, setting, test ...), from ' +
    'Tools/CI/check-ci.json; the caller runs them. Plus changed generated files with their script ' +
    '(Tools/CI/generated-files.json, #3855), which fail the CI on Prepare/**. Starts one check run per package ' +
    '(about 1 to 2 minutes).'),
    (De: 'nur diese Plugin-Packages (ganzer Name, z. B. Atlas.IDE.Designer); leer = alle geänderten';
    En: 'only these plugin packages (full name, e.g. Atlas.IDE.Designer); empty = all changed ones'),
    (De: 'Branch, Tag oder Commit, dessen Abzweig der Vergleichsstand ist; leer = nächster Abzweig von Prepare/v* ' +
    '(bei gleichem Abstand die höchste Version), main-merging oder main';
    En: 'Branch, tag or commit whose branch point is the base; empty = nearest branch point from Prepare/v* ' +
    '(at the same distance the highest version), main-merging or main'),
    (De: 'text (Vorgabe) oder json mit denselben Feldern'; En: 'text (default) or json with the same fields'),
    (De: 'Erzeugte Dateien (#3855): jede Datei, die die CI selbst schreibt (Regelkatalog, Einstellungs- und ' +
    'Konfigurationsdoku, Schema-Units; Liste Tools/CI/generated-files.json, dieselbe wie ' +
    'Tools/Check-GeneratedUntouched.ps1), mit dem erzeugenden Skript und ob der aktuelle Branch sie gegenüber dem ' +
    'Integrationsbranch geändert hat (samt Arbeitsverzeichnis). Pull Requests nach Prepare/** ändern sie nicht: ' +
    'geänderte mit git checkout <Stand> -- <Datei> zurücksetzen und mit dem Skript neu erzeugen.';
    En: 'Generated files (#3855): every file the CI writes itself (rule catalog, settings and configuration ' +
    'docs, schema units; list Tools/CI/generated-files.json, the same as Tools/Check-GeneratedUntouched.ps1), ' +
    'with the generating script and whether the current branch changed it against the integration branch ' +
    '(including the working tree). Pull requests to Prepare/** do not change them: reset changed ones with git ' +
    'checkout <base> -- <file> and regenerate them with the script.'));

/// <summary>Anfrage aus den Argumenten (since, packages, format).</summary>
function QueryOf(const AContext: TMcpToolContext; const AArguments: TJSONObject): TMcpCheckCiQuery;
begin
  Result := Default(TMcpCheckCiQuery);
  Result.Root := AContext.Root;
  Result.Since := TMcpArgs.OptionalString(AArguments, 'since');
  Result.Packages := TJsonRead.TrimmedStrings(AArguments, 'packages');
  Result.Json := SameText(TMcpArgs.OptionalString(AArguments, 'format'), 'json');
end;

/// <summary>AText als Ergebnis; bei AFailed als Fehler des Werkzeugs.</summary>
function Answer(const AText: string; AFailed: Boolean): string;
begin
  if AFailed then
  begin
    raise EMcpToolError.Create(AText);
  end;
  Result := AText;
end;

function ToolCheckCi(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFailed: Boolean;
  mText: string;
begin
  mText := AContext.Adapters.CheckCi.Run(QueryOf(AContext, AArguments), mFailed);
  Result := Answer(mText, mFailed);
end;

function ToolGeneratedFiles(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFailed: Boolean;
  mText: string;
begin
  mText := AContext.Adapters.CheckCi.GeneratedFiles(QueryOf(AContext, AArguments), mFailed);
  Result := Answer(mText, mFailed);
end;

procedure RegisterCheckCiTool(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('check_ci', cTexts[TMcpCheckCiText.Tool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"packages":{"type":"array","items":{"type":"string"},"description":%s},' +
      '"since":{"type":"string","description":%s},' +
      '"format":{"type":"string","enum":["text","json"],"description":%s}}}',
      [cTexts[TMcpCheckCiText.Packages].Text, cTexts[TMcpCheckCiText.Since].Text,
      cTexts[TMcpCheckCiText.Format].Text]),
    ContextTool(AContext, ToolCheckCi), TMcpToolKind.Process);
  AContext.Server.AddTool('get_generated_files', cTexts[TMcpCheckCiText.Generated].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"since":{"type":"string","description":%s},' +
      '"format":{"type":"string","enum":["text","json"],"description":%s}}}',
      [cTexts[TMcpCheckCiText.Since].Text, cTexts[TMcpCheckCiText.Format].Text]),
    ContextTool(AContext, ToolGeneratedFiles), TMcpToolKind.Process);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.CheckCi', cTexts);

end.
