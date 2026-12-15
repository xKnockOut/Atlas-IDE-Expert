unit Mcp.Tools.CheckCi;

// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), Werkzeug check_ci (#3854): was die CI-Jobs "pruefen (k/3)" melden
// würden, lokal in einem Aufruf; derselbe Dienst wie --check-ci.

interface

uses
  Mcp.Tools.Context;

/// <summary>check_ci (#3854): je betroffenem Plugin-Package die neuen Treffer außerhalb der Package-Baseline, nach
/// Regel gruppiert, und die noch auszuführenden Prüfskripte.</summary>
procedure RegisterCheckCiTool(const AContext: TMcpToolContext);

implementation

uses
  System.SysUtils,
  System.JSON,
  Mcp.Server,
  Mcp.Contract.CheckCi,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TMcpCheckCiText = (Tool, Packages, Since, Format);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpCheckCiText] of TAtlasText = (
    (De: 'Was die CI-Jobs "pruefen (k/3)" melden würden, lokal in einem Aufruf (#3854; wie AtlasServer ' +
    '--check-ci): prüft jedes von den Änderungen betroffene Plugin-Package (Packages/Atlas.IDE.*) mit seiner ' +
    'atlas.json und Baseline wie Tools/Linux/Check-PluginPackages.sh und nennt nur Treffer außerhalb der ' +
    'Baseline in geänderten Dateien, nach Regel gruppiert mit Datei:Zeile und Lösungshinweis. Dazu die ' +
    'Prüfskripte (Tools/Check-*.ps1), die für die Art der Änderungen (uses, neue Unit, Einstellung, Test …) noch ' +
    'auszuführen sind, laut Tools/CI/check-ci.json; ausführen muss sie der Aufrufer. Startet je Package einen ' +
    'Prüflauf (rund 1 bis 2 Minuten).';
    En: 'What the CI jobs "pruefen (k/3)" would report, locally in one call (#3854; like AtlasServer ' +
    '--check-ci): checks every plugin package (Packages/Atlas.IDE.*) affected by the changes with its atlas.json ' +
    'and baseline like Tools/Linux/Check-PluginPackages.sh and reports only findings outside the baseline in ' +
    'changed files, grouped by rule with file:line and a hint for the fix. Also the check scripts ' +
    '(Tools/Check-*.ps1) still to run for the kind of changes (uses, new unit, setting, test ...), from ' +
    'Tools/CI/check-ci.json; the caller runs them. Starts one check run per package (about 1 to 2 minutes).'),
    (De: 'nur diese Plugin-Packages, z. B. Atlas.IDE.Designer; leer = alle geänderten';
    En: 'only these plugin packages, e.g. Atlas.IDE.Designer; empty = all changed ones'),
    (De: 'Vergleichsstand (Branch, Tag, Commit); leer = Abzweig von origin/main-merging';
    En: 'Base to compare with (branch, tag, commit); empty = branch point from origin/main-merging'),
    (De: 'text (Vorgabe) oder json mit denselben Feldern'; En: 'text (default) or json with the same fields'));

function PackagesOf(const AArguments: TJSONObject): TArray<string>;
var
  mItem: TJSONValue;
begin
  Result := nil;
  if (AArguments = nil) or not (AArguments.GetValue('packages') is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(AArguments.GetValue('packages')) do
  begin
    if (mItem is TJSONString) and (Trim(mItem.Value) <> '') then
    begin
      Result := Result + [Trim(mItem.Value)];
    end;
  end;
end;

function ToolCheckCi(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mQuery: TMcpCheckCiQuery;
  mFailed: Boolean;
begin
  mQuery := Default(TMcpCheckCiQuery);
  mQuery.Root := AContext.Root;
  mQuery.Since := TMcpArgs.OptionalString(AArguments, 'since');
  mQuery.Packages := PackagesOf(AArguments);
  mQuery.Json := SameText(TMcpArgs.OptionalString(AArguments, 'format'), 'json');
  Result := AContext.Adapters.CheckCi.Run(mQuery, mFailed);
  if mFailed then
  begin
    raise EMcpToolError.Create(Result);
  end;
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
end;

initialization
  TAtlasTextTables.Add('Mcp.Tools.CheckCi', cTexts);

end.
