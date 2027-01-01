/// <summary>MCP-Werkzeug get_index_coverage.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), get_index_coverage (#2993): Welche Units aus uses im Index fehlen, aus
/// welchem Grund, wer sie einbindet und welche Prüfregeln deshalb schweigen. Dazu der Hinweis, den get_diagnostics und
/// check_code anhängen, wenn für die geprüfte Unit etwas fehlt. Mit section=resolution (#3958) die Auflösungsgüte je
/// Unit: wie viele Verwendungen der Namensauflöser eindeutig, unsicher oder gar nicht auflöst, und warum.</remarks>
unit Mcp.Internals.Tools.IndexCoverage;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>get_index_coverage (#2993): Lücken im Symbolindex der Gruppe; nur lesend.</summary>
procedure RegisterIndexCoverageTools(const AContext: TMcpToolContext);
/// <summary>Hinweis unter den Befunden von get_diagnostics und check_code: Units aus uses fehlen im Index, Regeln
/// prüfen deshalb nur teilweise. AFileName = '' meint alle Projekt-Units. '' ohne Index und wenn nichts fehlt.
/// </summary>
function IndexCoverageHint(const AContext: TMcpToolContext; const AFileName: string): string;
/// <summary>AResult mit dem Hinweis AHint in einer eigenen Zeile darunter; AResult selbst ohne Hinweis.</summary>
function WithCoverageHint(const AResult, AHint: string): string;

implementation

uses
  System.SysUtils,
  System.JSON,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Coverage,
  Atlas.Common.Index.Coverage.Report,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.Semantics.ResolutionCoverage,
  Atlas.Common.Semantics.ResolutionCoverage.Report,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Localization.RequestTexts,
  Atlas.Text.Json;

type
{$SCOPEDENUMS ON}
  TMcpIndexCoverageText = (Tool, UnitName, Scope, Rules, Limit, Format, UnitUnknown, NoIndex, LimitNumber, Section);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpIndexCoverageText] of TAtlasText = (
    (De: 'Index-Lücken (#2993): Welche Units aus den uses-Listen im Symbolindex fehlen, aus welchem Grund ' +
    '(nicht auf den Such- und Bibliothekspfaden, nur kompiliert vorhanden, durch index.exclude ausgeschlossen, ' +
    'Parserfehler mit Zeile, nur in einem inaktiven {$IFDEF}-Zweig, Aufbau läuft noch), welche Units sie ' +
    'einbinden und welche Prüfregeln deshalb schweigen oder nur teilweise prüfen. Ein Lauf mit „0 Befunde“ sagt ' +
    'das nicht. Dazu ein Hinweis auf die wahrscheinliche Ursache (index.libraryPaths aus, keine RTL-Quellen) ' +
    'und der Stand des Namensindex der Bibliothek (#4020), aus dem nur Vorschläge mit uses-Eintrag kommen. ' +
    'Mit section "resolution" (#3958) stattdessen die Auflösungsgüte je Unit: Zahl der Verwendungen, Anteil ' +
    'eindeutig aufgelöst, unsicher und unaufgelöst mit Gründen (unbekannter Ausdruckstyp, with, unklare ' +
    'Überladung, Generika, inaktiver Zweig, fehlende Unit), schlechteste Units zuerst. ' +
    'Nur lesend. Als Markdown oder als JSON-Daten.';
    En: 'Index gaps (#2993): which units from the uses lists are missing in the symbol index, for what reason ' +
    '(not on the search and library paths, only available compiled, excluded by index.exclude, parser error ' +
    'with line, only in an inactive {$IFDEF} branch, build still running), which units use them and which check ' +
    'rules therefore stay quiet or check only in part. A run with "0 findings" does not say that. Plus a hint ' +
    'on the likely cause (index.libraryPaths off, no RTL sources) and the state of the library name index ' +
    '(#4020), which only feeds suggestions with a uses entry. With section "resolution" (#3958) instead ' +
    'the resolution quality per unit: number of usages, share resolved uniquely, uncertain and unresolved with ' +
    'reasons (unknown expression type, with, ambiguous overload, generics, inactive branch, missing unit), worst ' +
    'units first. Read-only. As Markdown or as JSON data.'),
    (De: 'Nur Lücken, die diese Unit betreffen (Unit-Name oder Pfad der .pas-Datei); leer = alle';
     En: 'Only gaps that affect this unit (unit name or path of the .pas file); empty = all'),
    (De: 'project (Vorgabe): Units des Projekts, library: Bibliotheks-Units (RTL, VCL, Komponenten), all: beide';
     En: 'project (default): units of the project, library: library units (RTL, VCL, components), all: both'),
    (De: 'Die Regeln nennen, die deshalb schweigen; Vorgabe true';
     En: 'Name the rules that therefore stay quiet; default true'),
    (De: 'Zahl der Lücken in der Ausgabe; Vorgabe 50'; En: 'Number of gaps in the output; default 50'),
    (De: 'text bzw. markdown (Vorgabe) oder json'; En: 'text or markdown (default) or json'),
    (De: 'Unit "%s" ist nicht im Index'; En: 'Unit "%s" is not in the index'),
    (De: 'Der Symbolindex ist noch nicht verfügbar'; En: 'The symbol index is not available yet'),
    (De: '%s erwartet eine ganze Zahl ab %d'; En: '%s expects a whole number from %d'),
    (De: 'gaps (Vorgabe): Units, die im Index fehlen; resolution: Auflösungsgüte je Unit';
     En: 'gaps (default): units missing in the index; resolution: resolution quality per unit'));

function RulesOf(const AContext: TMcpToolContext): TArray<TIndexDependentRule>;
begin
  Result := nil;
  if Assigned(AContext.Adapters.IndexRules) then
  begin
    Result := AContext.Adapters.IndexRules();
  end;
end;

function ScopeOf(const AArguments: TJSONObject): TIndexCoverageScope;
var
  mScope: string;
begin
  mScope := LowerCase(Trim(TMcpArgs.OptionalString(AArguments, 'scope')));
  if (mScope = '') or (mScope = 'project') then
  begin
    Exit(TIndexCoverageScope.Project);
  end;
  if mScope = 'library' then
  begin
    Exit(TIndexCoverageScope.Library_);
  end;
  if mScope <> 'all' then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('scope', ['project', 'library', 'all']));
  end;
  Result := TIndexCoverageScope.All;
end;

function UnitFilterOf(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mUnit: TUnitIndex;
begin
  Result := Trim(TMcpArgs.OptionalString(AArguments, 'unit'));
  if Result = '' then
  begin
    Exit;
  end;
  if SameText(ExtractFileExt(Result), '.pas') then
  begin
    Result := AContext.Guard.Resolve(Result);
  end;
  if not TIndexCoverageAnalysis.FindByNameOrFile(AContext.Workspace.Index, Result, mUnit) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpIndexCoverageText.UnitUnknown].Fmt([Result]));
  end;
end;

function OptionsOf(const AContext: TMcpToolContext; const AArguments: TJSONObject): TIndexCoverageOptions;
begin
  Result := TIndexCoverageOptions.Default;
  Result.Scope := ScopeOf(AArguments);
  Result.UnitFilter := UnitFilterOf(AContext, AArguments);
  Result.Namespaces := AContext.Workspace.Namespaces;
  if TJsonRead.FlagOr(AArguments, 'rules', True) then
  begin
    Result.Rules := RulesOf(AContext);
  end;
  Result.LibraryPathsIndexed := AContext.Workspace.Settings.IndexLibraryPaths;
  Result.LibraryNames := AContext.Workspace.LibraryNames;
end;

/// <summary>True bei section "resolution", False bei "gaps" (Vorgabe); sonst EMcpToolError.</summary>
function ResolutionSection(const AArguments: TJSONObject): Boolean;
var
  mSection: string;
begin
  mSection := LowerCase(Trim(TMcpArgs.OptionalString(AArguments, 'section')));
  if (mSection <> '') and (mSection <> 'gaps') and (mSection <> 'resolution') then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('section', ['gaps', 'resolution']));
  end;
  Result := mSection = 'resolution';
end;

/// <summary>section=resolution (#3958): Auflösungsgüte je Unit.</summary>
function ResolutionReport(const AContext: TMcpToolContext; const AArguments: TJSONObject; const AFormat: string;
  ALimit: Integer): string;
var
  mOptions: TResolutionCoverageOptions;
  mResult: TResolutionCoverage;
begin
  mOptions := TResolutionCoverageOptions.Default;
  mOptions.Scope := ScopeOf(AArguments);
  mOptions.UnitFilter := UnitFilterOf(AContext, AArguments);
  mOptions.Namespaces := AContext.Workspace.Namespaces;
  mOptions.ReadText := AContext.Reader();
  mOptions.SourceOf := AContext.CheckSource;
  mOptions.EnsureUnit := AContext.Workspace.UnitLoader();
  mOptions.Cancelled := TJsonRpcCurrentRequest.Cancelled();
  mResult := TResolutionCoverageAnalysis.Analyze(AContext.Workspace.Index, mOptions);
  if mResult.Cancelled then
  begin
    // Eine Zählung über einen Teil der Units wäre als Ergebnis falsch.
    TJsonRpcCurrentRequest.ThrowIfCancellationRequested;
  end;
  if AFormat = 'json' then
  begin
    Result := TResolutionCoverageReport.Json(mResult, ALimit);
  end
  else
  begin
    Result := TResolutionCoverageReport.Markdown(mResult, ALimit);
  end;
end;

function ToolGetIndexCoverage(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFormat: string;
  mLimit: Integer;
  mOptions: TIndexCoverageOptions;
  mResult: TIndexCoverage;
begin
  if AContext.Workspace.Index = nil then
  begin
    raise EMcpToolError.Create(cTexts[TMcpIndexCoverageText.NoIndex].Text);
  end;
  mFormat := TextFormatOf(AArguments);
  mLimit := TJsonRead.IntOr(AArguments, 'limit', 0);
  if mLimit < 0 then
  begin
    raise EMcpToolError.Create(cTexts[TMcpIndexCoverageText.LimitNumber].Fmt(['limit', 1]));
  end;
  if ResolutionSection(AArguments) then
  begin
    Exit(ResolutionReport(AContext, AArguments, mFormat, mLimit));
  end;
  mOptions := OptionsOf(AContext, AArguments);
  mResult := TIndexCoverageAnalysis.Analyze(AContext.Workspace.Index, mOptions);
  if mFormat = 'json' then
  begin
    Result := TIndexCoverageReport.Json(mResult, mLimit);
  end
  else
  begin
    Result := TIndexCoverageReport.Markdown(mResult, mLimit);
  end;
end;

procedure RegisterIndexCoverageTools(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_index_coverage', cTexts[TMcpIndexCoverageText.Tool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"section":{"type":"string","enum":["gaps","resolution"],"description":%s},' +
      '"unit":{"type":"string","description":%s},' +
      '"scope":{"type":"string","enum":["project","library","all"],"description":%s},' +
      '"rules":{"type":"boolean","description":%s},' +
      '"limit":{"type":"integer","minimum":1,"description":%s},' +
      '"format":{"type":"string","enum":["text","markdown","json"],"description":%s}}}',
      [cTexts[TMcpIndexCoverageText.Section].Text, cTexts[TMcpIndexCoverageText.UnitName].Text,
      cTexts[TMcpIndexCoverageText.Scope].Text,
      cTexts[TMcpIndexCoverageText.Rules].Text, cTexts[TMcpIndexCoverageText.Limit].Text,
      cTexts[TMcpIndexCoverageText.Format].Text]),
    ContextTool(AContext, ToolGetIndexCoverage));
end;

function WholeProjectNote(const AContext: TMcpToolContext;
  const ARules: TArray<TIndexDependentRule>): TIndexCoverageNote;
var
  mOptions: TIndexCoverageOptions;
  mCoverage: TIndexCoverage;
begin
  mOptions := TIndexCoverageOptions.Default;
  mOptions.Namespaces := AContext.Workspace.Namespaces;
  mOptions.Rules := ARules;
  mOptions.MaxExamples := 1;
  mCoverage := TIndexCoverageAnalysis.Analyze(AContext.Workspace.Index, mOptions);
  Result := Default(TIndexCoverageNote);
  Result.WholeProject := True;
  Result.MissingUnits := mCoverage.Missing;
  Result.Rules := Length(mCoverage.Rules);
end;

function IndexCoverageHint(const AContext: TMcpToolContext; const AFileName: string): string;
var
  mRules: TArray<TIndexDependentRule>;
  mNote: TIndexCoverageNote;
begin
  Result := '';
  if (AContext.Workspace = nil) or (AContext.Workspace.Index = nil) or
    not AContext.Workspace.Settings.IndexCoverage then
  begin
    Exit;
  end;
  mRules := RulesOf(AContext);
  if AFileName = '' then
  begin
    mNote := WholeProjectNote(AContext, mRules);
  end
  else
  begin
    mNote := TIndexCoverageAnalysis.NoteFor(AContext.Workspace.Index, AFileName, AContext.Workspace.Namespaces,
      Length(mRules));
  end;
  Result := TIndexCoverageReport.NoteText(mNote);
end;

function WithCoverageHint(const AResult, AHint: string): string;
begin
  Result := AResult;
  if AHint <> '' then
  begin
    Result := AResult + sLineBreak + sLineBreak + AHint;
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.IndexCoverage', cTexts);

end.
