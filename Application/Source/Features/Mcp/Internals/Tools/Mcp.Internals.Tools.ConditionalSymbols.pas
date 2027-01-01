/// <summary>MCP-Werkzeug get_conditional_symbols.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), get_conditional_symbols (#572): Übersicht über die bedingten Symbole des
/// Projekts. Welche Symbole werden abgefragt, ohne irgendwo gesetzt zu sein (Tippfehler wie {$IFDEF DEBGU}), und welche
/// sind gesetzt, ohne je abgefragt zu werden? Dazu je Symbol, woher es kommt (Compiler, Projektoptionen,
/// {$DEFINE}, conditionals.external) und wo es abgefragt wird. Nur lesend, gelesen wird von der Platte.</remarks>
unit Mcp.Internals.Tools.ConditionalSymbols;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>get_conditional_symbols (#572): bedingte Symbole eines Projekts; nur lesend.</summary>
procedure RegisterConditionalSymbolsTools(const AContext: TMcpToolContext);

implementation

uses
  System.SysUtils,
  System.JSON,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.ConditionalOverview,
  Atlas.Common.Projects.ConditionalReport,
  Atlas.Common.Projects.ConditionalSymbols,
  Atlas.Common.Projects.Contract,
  Atlas.Text.Json,
  Atlas.Common.Projects.Conditionals.Settings,
  Atlas.Common.Testing.TestProjects;

{$SCOPEDENUMS ON}

type
  TMcpConditionalSymbolsText = (Tool, Project, Symbol, All, Limit, Format, NoProject, SeveralProjects, LimitNumber);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpConditionalSymbolsText] of TAtlasText = (
    (De: 'Bedingte Symbole des Projekts (#572): Abfragen von Symbolen, die nirgends gesetzt sind ({$IFDEF DEBGU}: ' +
    'der Zweig ist nie aktiv), und Symbole, die gesetzt, aber nie abgefragt werden. Je Symbol: Befund (ok, unknown, ' +
    'unused), Zahl und Stellen der Abfragen, woher es kommt (Compiler, Projektoptionen je Konfiguration und ' +
    'Plattform, {$DEFINE} in den Dateien und ihren Include-Dateien, conditionals.external). Ohne all nur Symbole ' +
    'mit Befund; mit symbol genau dieses. Nur lesend. Als Markdown oder als JSON-Daten.';
    En: 'Conditional symbols of the project (#572): tests of symbols that are set nowhere ({$IFDEF DEBGU}: the ' +
    'branch is never active) and symbols that are set but never tested. Per symbol: finding (ok, unknown, unused), ' +
    'number and places of the tests, where it comes from (compiler, project options per configuration and ' +
    'platform, {$DEFINE} in the files and their include files, conditionals.external). Without all only symbols ' +
    'with a finding; with symbol exactly that one. Read-only. As Markdown or as JSON data.'),
    (De: 'Projektdatei (.dproj, absolut oder relativ zum Arbeitsordner); leer = das Projekt der Einstellungen bzw. ' +
    'das einzige unter dem Arbeitsordner';
     En: 'Project file (.dproj, absolute or relative to the working folder); empty = the project of the settings or ' +
    'the only one under the working folder'),
    (De: 'Nur dieses Symbol (ohne Groß-/Kleinschreibung), auch ohne Befund';
     En: 'Only this symbol (case-insensitive), also without a finding'),
    (De: 'true: auch Symbole ohne Befund zeigen; Vorgabe false';
     En: 'true: also show symbols without a finding; default false'),
    (De: 'Zahl der Zeilen in der Ausgabe; Vorgabe 50'; En: 'Number of rows in the output; default 50'),
    (De: 'text bzw. markdown (Vorgabe) oder json'; En: 'text or markdown (default) or json'),
    (De: 'Es gibt kein Projekt (.dproj) unter dem Arbeitsordner; project nennt die Datei.';
     En: 'There is no project (.dproj) under the working folder; project names the file.'),
    (De: 'Mehrere Projekte unter dem Arbeitsordner (%s); project nennt das gewünschte.';
     En: 'Several projects under the working folder (%s); project names the one you want.'),
    (De: '%s erwartet eine ganze Zahl ab %d'; En: '%s expects a whole number from %d'));

/// <summary>Dateinamen ohne Ordner, mit Komma getrennt.</summary>
function NamesText(const AFiles: TArray<string>): string;
var
  mFile: string;
begin
  Result := '';
  for mFile in AFiles do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + ExtractFileName(mFile);
  end;
end;

/// <summary>Projektdatei: das Argument project, sonst die der Einstellungen, sonst die einzige unter dem
/// Arbeitsordner; EMcpToolError ohne oder bei mehreren.</summary>
function ProjectOf(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mWanted: string;
  mFiles: TArray<string>;
begin
  mWanted := Trim(TMcpArgs.OptionalString(AArguments, 'project'));
  if mWanted = '' then
  begin
    mWanted := Trim(AContext.Workspace.Settings.Project);
  end;
  if mWanted <> '' then
  begin
    Exit(ChangeFileExt(AContext.Guard.Resolve(mWanted), '.dproj'));
  end;
  mFiles := TTestProjects.FilesUnder(AContext.Root);
  if Length(mFiles) = 0 then
  begin
    raise EMcpToolError.Create(cTexts[TMcpConditionalSymbolsText.NoProject].Text);
  end;
  if Length(mFiles) > 1 then
  begin
    raise EMcpToolError.Create(cTexts[TMcpConditionalSymbolsText.SeveralProjects].Fmt([NamesText(mFiles)]));
  end;
  Result := mFiles[0];
end;

function ToolGetConditionalSymbols(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFormat, mProject: string;
  mOptions: TConditionalReportOptions;
  mOverview: TConditionalOverview;
begin
  mFormat := TextFormatOf(AArguments);
  mOptions := Default(TConditionalReportOptions);
  mOptions.Limit := TJsonRead.IntOr(AArguments, 'limit', 0);
  if mOptions.Limit < 0 then
  begin
    raise EMcpToolError.Create(cTexts[TMcpConditionalSymbolsText.LimitNumber].Fmt(['limit', 1]));
  end;
  mOptions.Symbol := Trim(TMcpArgs.OptionalString(AArguments, 'symbol'));
  mOptions.All := TJsonRead.FlagOr(AArguments, 'all', False);
  mProject := ProjectOf(AContext, AArguments);
  try
    mOverview := TConditionalCollector.Collect(mProject,
      TConditionalSettings.From(AContext.Workspace.SettingsOf(mProject)).External,
      nil, AContext.Reader());
  except
    on E: EProjectError do
    begin
      Exception.RaiseOuterException(EMcpToolError.Create(E.Message));
    end;
  end;
  if mFormat = 'json' then
  begin
    Result := TConditionalReports.Json(mOverview, mOptions);
  end
  else
  begin
    Result := TConditionalReports.Markdown(mOverview, mOptions);
  end;
end;

procedure RegisterConditionalSymbolsTools(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_conditional_symbols', cTexts[TMcpConditionalSymbolsText.Tool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"project":{"type":"string","description":%s},' +
      '"symbol":{"type":"string","description":%s},' +
      '"all":{"type":"boolean","description":%s},' +
      '"limit":{"type":"integer","minimum":1,"description":%s},' +
      '"format":{"type":"string","enum":["text","markdown","json"],"description":%s}}}',
      [cTexts[TMcpConditionalSymbolsText.Project].Text, cTexts[TMcpConditionalSymbolsText.Symbol].Text,
      cTexts[TMcpConditionalSymbolsText.All].Text, cTexts[TMcpConditionalSymbolsText.Limit].Text,
      cTexts[TMcpConditionalSymbolsText.Format].Text]),
    ContextTool(AContext, ToolGetConditionalSymbols));
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.ConditionalSymbols', cTexts);

end.
