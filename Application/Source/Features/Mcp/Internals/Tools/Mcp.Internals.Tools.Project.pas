/// <summary>MCP-Werkzeuge über das ganze Projekt.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), Werkzeuge über das ganze Projekt: Status (#1356) samt der
/// Ressource atlas://stats, Code-Abfragen (#1351), toter Code, Unit-Abhängigkeiten und Doku-Abdeckung. Betroffene Tests
/// (#1353) und Hotspots (#1354) siehe Mcp.Internals.Tools.Change.</remarks>
unit Mcp.Internals.Tools.Project;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>get_server_status (#1356): Status des Servers der IDE aus der Statusdatei, sonst dieses Prozesses.
/// </summary>
procedure RegisterStatusTools(const AContext: TMcpToolContext);
/// <summary>query_code (#1351): Code-Abfragen über den Index der Gruppe; nur lesend.</summary>
procedure RegisterQueryTools(const AContext: TMcpToolContext);
/// <summary>Werkzeuge für toten Code und Unit-Abhängigkeiten (#64): Projekte, Index und Uses-Graph der Gruppe wie bei
/// den Prüfregeln (#1112).</summary>
procedure RegisterDeadCodeTools(const AContext: TMcpToolContext);
/// <summary>get_doc_coverage (#2428): Doku-Abdeckung über den Index der Gruppe.</summary>
procedure RegisterDocCoverageTools(const AContext: TMcpToolContext);

implementation

uses
  System.SysUtils,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments,
  Mcp.Internals.DependencyTools,
  Mcp.Internals.Server,
  Atlas.Common.Index.Contract,
  System.DateUtils,
  System.JSON,
  Atlas.Common.Product.Version,
  Atlas.Common.Configuration.Contract,
  Mcp.Internals.RuleScope,
  Mcp.Internals.DeadCodeTools,
  Atlas.Common.Architecture.UsesGraph,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.JsonRpc.ServerStatus,
  Mcp.Internals.StatusTools,
  Mcp.Internals.StatisticsHistory,
  Atlas.Common.Diagnostics.StatusFile,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Projects.PackageLocator,
  Atlas.Common.Diagnostics.ShutdownLeaks,
  Atlas.Common.Query.Contract,
  Atlas.Common.Query.Catalog,
  Atlas.Common.Query.Language,
  Atlas.Common.Query.Output,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Localization.RequestTexts,
  Atlas.Common.Projects.Contract,
  Atlas.Common.DocCoverage.Analysis,
  Atlas.Common.DocCoverage.Report,
  Atlas.Common.Findings.Contract,
  Mcp.Contract.TextChecks,
  Atlas.Text.Names,
  Atlas.Text.Json,
  Atlas.Common.Semantics.Hints.Settings,
  Atlas.Common.Query.Settings,
  Atlas.Common.Query.SavedQueries.Settings,
  Atlas.Common.Testing.TestProjects,
  Atlas.Common.Documents.Contract;

type
{$SCOPEDENUMS ON}
  TMcpProjectText = (StatusTool, StatusFormat, StatsName, StatsDescription, QueryCodeTool, QueryCodeQuery, QueryCodeFormat, QueryCodeLimit,
    FindUnusedCodeTool, FindUnusedCodeFile, FindUnusedCodeFormat, GetUnitDependenciesTool, GetUnitDependenciesUnit,
    GetUnitDependenciesDirection, GetUnitDependenciesTransitive, GetUnitDependenciesFormat, NoSavedQuery, QueriesOff,
    DocCoverageTool, DocCoverageScope, DocCoverageVisibility, DocCoverageMinReferences, DocCoverageLimit,
    DocCoverageFormat, DocCoverageNumber, DocCoverageProject);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpProjectText] of TAtlasText = (
    (De: 'Status des Atlas-Servers (#1356) wie im Fenster „Atlas-Server“ der IDE: Speicher je Bereich gegen das ' +
    'Budget, die langsamsten Units und Regeln des letzten Prüflaufs, Warteschlange, Cache-Treffer und die ' +
    'langsamsten Anfragen. Läuft für den Projektordner kein Server der IDE, der Status dieses MCP-Prozesses. ' +
    'Nur lesend; hilfreich, wenn Atlas oder die IDE langsam ist oder viel Speicher braucht.';
    En: 'Status of the Atlas server (#1356) as in the “Atlas server” window of the IDE: memory per area against ' +
    'the budget, the slowest units and rules of the last check run, queue, cache hits and the slowest ' +
    'requests. If no IDE server runs for the project folder, the status of this MCP process. Read-only; ' +
    'helpful when Atlas or the IDE is slow or uses a lot of memory.'),
    (De: 'markdown (Vorgabe) oder json'; En: 'markdown (default) or json'),
    (De: 'Aufrufstatistik'; En: 'Call statistics'),
    (De: 'Aufrufe der Atlas-Werkzeuge in dieser Sitzung (#2611): je Werkzeug, Ressource und Prompt Aufrufe, ' +
    'Fehler, Dauer und Antwortgröße, auffällige Fehlerquoten mit dem letzten fehlgeschlagenen Aufruf, dazu der ' +
    'Verlauf der letzten 30 Tage (nie aufgerufene Werkzeuge). Abschaltbar mit mcp.statistics.';
    En: 'Calls of the Atlas tools in this session (#2611): per tool, resource and prompt calls, errors, ' +
    'duration and response size, conspicuous error rates with the last failed call, plus the history of the ' +
    'last 30 days (tools never called). Can be switched off with mcp.statistics.'),
    (De: 'Code-Abfragen über den Index (#1351) in einer kleinen Sprache: <Menge> where <Bedingung> [group by ' +
    '<Feld>] [order by <Feld> [asc|desc]] [limit n]. Mengen: units, classes, records, interfaces, methods, ' +
    'routines, fields, properties, forms, usages (Verwendungen, braucht where symbol = <Name>). Felder z. B. name, ' +
    'unit, visibility, methods, lines, complexity, cognitive, params, callers, callees, uses, usedBy, ancestor, ' +
    'components; Prädikate inherits, implements, uses, calls, has attribute; and, or, not, Klammern, like mit * ' +
    'und ?. Beispiel: classes where inherits TForm and methods > 40 order by methods desc. Zahlen wie get_metrics ' +
    'und find_unused_code; erschlossene Aufrufe (#1119) sind als „erschlossen“ markiert. Ohne query die Kurzhilfe ' +
    'mit allen Feldern.';
    En: 'Code queries over the index (#1351) in a small language: <set> where <condition> [group by <field>] ' +
    '[order by <field> [asc|desc]] [limit n]. Sets: units, classes, records, interfaces, methods, routines, ' +
    'fields, properties, forms, usages (needs where symbol = <name>). Fields e.g. name, unit, visibility, methods, ' +
    'lines, complexity, cognitive, params, callers, callees, uses, usedBy, ancestor, components; predicates ' +
    'inherits, implements, uses, calls, has attribute; and, or, not, parentheses, like with * and ?. Example: ' +
    'classes where inherits TForm and methods > 40 order by methods desc. Numbers as in get_metrics and ' +
    'find_unused_code; inferred calls (#1119) are marked as inferred. Without query the short help with all fields.'),
    (De: 'Abfrage, @name einer gespeicherten Abfrage aus atlas.json oder @examples <Symbol> (häufigste ' +
    'Verwendungen mit Beispiel); leer = Kurzhilfe';
    En: 'Query, @name of a saved query from atlas.json or @examples <symbol> (most frequent usages with an ' +
    'example); empty = short help'),
    (De: 'markdown (Vorgabe) oder json'; En: 'markdown (default) or json'),
    (De: 'Höchstzahl der Zeilen; Vorgabe 200'; En: 'Maximum number of rows; default 200'),
    (De: 'Ungenutzter Code (#64): private und öffentliche Member, Deklarationen nur im implementation-Teil und ' +
    'Units, die nur das Programm nennt, mit dem Index aller Projekte der Gruppe wie im Editor. Schweregrad, ' +
    'Optionen und deadCode.keepAttributes/keepPatterns aus atlas.json gelten. Als Markdown-Bericht oder als ' +
    'JSON-Daten.';
    En: 'Unused code (#64): private and public members, declarations only in the implementation section and ' +
    'units only the program names, with the index of all projects of the group as in the editor. Severity, ' +
    'options and deadCode.keepAttributes/keepPatterns from atlas.json apply. As a Markdown report or as JSON ' +
    'data.'),
    (De: 'Pfad einer .pas-Datei; leer = alle Projektdateien'; En: 'Path of a .pas file; empty = all project files'),
    (De: 'markdown (Vorgabe) oder json'; En: 'markdown (default) or json'),
    (De: 'Abhängigkeiten einer Unit (#64): direkte uses und die Units, die sie verwenden, je mit Abschnitt ' +
    '(interface/implementation), auf Wunsch die transitiven Hüllen, dazu die Zyklen durch die Unit mit ' +
    'vollständigem Pfad. Nur Units der Projekte, ohne RTL/VCL. Als Markdown oder als JSON-Daten.';
    En: 'Dependencies of a unit (#64): direct uses and the units that use it, each with its section ' +
    '(interface/implementation), on request the transitive closures, plus the cycles through the unit with ' +
    'the complete path. Only units of the projects, without RTL/VCL. As Markdown or as JSON data.'),
    (De: 'Unit-Name (Ref.Daten) oder Pfad der .pas-Datei'; En: 'Unit name (Ref.Data) or path of the .pas file'),
    (De: 'Richtung; Vorgabe both'; En: 'Direction; default both'),
    (De: 'Auch die transitiven Hüllen; Vorgabe false'; En: 'Also the transitive closures; default false'),
    (De: 'markdown (Vorgabe) oder json'; En: 'markdown (default) or json'),
    (De: 'Keine gespeicherte Abfrage "%s" in atlas.json (queries)';
    En: 'No saved query "%s" in atlas.json (queries)'),
    (De: 'Code-Abfragen sind ausgeschaltet (query.enabled)'; En: 'Code queries are turned off (query.enabled)'),
    (De: 'Doku-Abdeckung (#2428): Anteil der Methoden, Konstruktoren und Properties von Typen im interface-Teil ' +
    '(gewählte Sichtbarkeit und sichtbarere, all = jede), der freien Routinen im interface-Teil und der Units ' +
    '(///-Block über unit, #4023) mit ///-Doku (nichtleeres ' +
    '<summary> oder <inheritdoc/>, mit hints.xmlDocAtBody auch am Rumpf); override und Properties ohne Typ zählen ' +
    'nicht, wie requirePublic von xmldoc-mismatch. Gesamt, je Ordner bzw. Unit und die Lücken nach Verwendungen ' +
    '(Zählung des Index nach Name), bei Gleichstand nach Name. Mit format=json je Lücke Name, Art, Signatur, Datei, ' +
    'Zeile und Verwendungen zum direkten Nachtragen (Gerüst wie nach "///").';
    En: 'Documentation coverage (#2428): share of methods, constructors and properties of types in the interface ' +
    'section (chosen visibility and more visible, all = every one), of free routines in the interface section and ' +
    'of the units (/// block above unit, #4023) with /// ' +
    'documentation (non-empty <summary> or <inheritdoc/>, with hints.xmlDocAtBody also at the body); override and ' +
    'properties without a type do not count, as with requirePublic of xmldoc-mismatch. Total, per folder or unit ' +
    'and the gaps by references (index count by name), on a tie by name. With format=json name, kind, signature, ' +
    'file, line and references per gap, to fill them in directly (skeleton as after "///").'),
    (De: 'Package (.dproj), Ordner oder Unit (.pas); leer = Projekt';
     En: 'Package (.dproj), folder or unit (.pas); empty = project'),
    (De: 'published, public (Vorgabe) oder protected, jeweils mit den sichtbareren; all = jede Sichtbarkeit';
     En: 'published, public (default) or protected, each with the more visible ones; all = every visibility'),
    (De: 'Nur Lücken mit mindestens so vielen Verwendungen; Vorgabe 0';
     En: 'Only gaps with at least this many references; default 0'),
    (De: 'Zahl der Lücken in der Ausgabe; Vorgabe 20'; En: 'Number of gaps in the output; default 20'),
    (De: 'text bzw. markdown (Vorgabe) oder json'; En: 'text or markdown (default) or json'),
    (De: '%s erwartet eine ganze Zahl ab %d'; En: '%s expects a whole number from %d'),
    (De: 'Projekt %s ist nicht lesbar'; En: 'Project %s is not readable'));

/// <summary>Status dieses MCP-Prozesses für get_server_status, wenn kein Server der IDE läuft (#1356).</summary>
function OwnStatus(const AIndex: ISymbolIndex; AProcessId: Cardinal; AStarted: TDateTime): TServerStatus;
var
  mParts: TIndexMemoryParts;
  mTrees: TSyntaxTreeCacheStats;
begin
  Result := Default(TServerStatus);
  Result.ProcessId := AProcessId;
  Result.Version := TProductVersion.cVersion;
  Result.Started := AStarted;
  Result.UptimeMs := MilliSecondsBetween(Now, AStarted);
  Result.State := TServerStatus.cStateReady;
  Result.MemoryBytes := TShutdownLeaks.AllocatedBytes;
  Result.IndexCacheHitPercent := -1;
  mTrees := TSyntaxTreeCache.Stats;
  Result.TreeCacheHitPercent := mTrees.HitPercent;
  Result.TreeCacheTrees := mTrees.Trees;
  Result.Memory.TreeCache := mTrees.Bytes;
  Result.Memory.Packages := TPackageCompiledFiles.Bytes;
  Result.Memory.Total := Result.MemoryBytes;
  if AIndex = nil then
  begin
    Exit;
  end;
  Result.Units := AIndex.UnitCount;
  Result.Symbols := AIndex.SymbolCount;
  Result.IndexBytes := AIndex.MemoryBytes;
  Result.CompactUnits := AIndex.CompactCount;
  Result.OffloadedUnits := AIndex.OffloadedCount;
  Result.BudgetBytes := AIndex.Budget;
  mParts := AIndex.MemoryParts;
  Result.Memory.Symbols := mParts.ProjectBytes;
  Result.Memory.LibraryUnits := mParts.LibraryBytes;
  Result.Memory.Usages := mParts.UsageBytes;
  Result.Memory.Budget := Result.BudgetBytes;
end;
function ToolGetServerStatus(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFormat: string;
begin
  mFormat := TMcpArgs.OptionalString(AArguments, 'format');
  if (mFormat <> '') and not SameText(mFormat, 'markdown') and not SameText(mFormat, 'json') then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('format', ['markdown', 'json']));
  end;
  Result := TMcpStatusTools.ServerStatus(TIndexCacheDirectory.DefaultRoot, AContext.Root, SameText(mFormat, 'json'), Now,
    function: TServerStatus
    begin
      Result := OwnStatus(AContext.Index, AContext.Adapters.Process.CurrentProcessId, AContext.Started);
    end, AContext.Server.Statistics);
end;

/// <summary>atlas://stats (#2611): Sitzung und Verlauf; die Statistik wird erst beim Lesen geholt, weil der Server
/// sie nach dem Registrieren bekommt.</summary>
procedure AddStatisticsResource(const AContext: TMcpToolContext);
var
  mServer: TMcpServer;
begin
  mServer := AContext.Server;
  mServer.AddResource(TMcpStatusTools.cStatisticsUri, cTexts[TMcpProjectText.StatsName].Text,
    cTexts[TMcpProjectText.StatsDescription].Text, 'text/markdown',
    function: string
    begin
      Result := TMcpStatusTools.StatisticsText(mServer.Statistics, TMcpStatisticsHistory.FileIn(
        TServerStatusFile.FolderOf(TIndexCacheDirectory.DefaultRoot)), Now);
    end);
end;

procedure AddGetServerStatus(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool(TMcpStatusTools.cToolName, cTexts[TMcpProjectText.StatusTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"format":{"type":"string","enum":["markdown","json"],"description":%s}}}',
      [cTexts[TMcpProjectText.StatusFormat].Text]),
    ContextTool(AContext, ToolGetServerStatus));
end;


/// <summary>get_server_status (#1356): Status des Servers der IDE aus der Statusdatei, sonst dieses Prozesses.
/// </summary>
procedure RegisterStatusTools(const AContext: TMcpToolContext);
begin
  AddGetServerStatus(AContext);
  AddStatisticsResource(AContext);
end;
/// <summary>Text der Abfrage; "@name" wird zur gespeicherten Abfrage aus atlas.json (queries), mitgelieferte
/// Kurzformen wie "@examples TFoo" (#3924) schreibt die Auswertung aus.</summary>
function QueryTextOf(const ASettings: TServerSettings; const AText: string): string;
begin
  if not TQueryParser.TryResolve(TSavedQuerySettings.From(ASettings).Items, AText, Result) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpProjectText.NoSavedQuery].Fmt([Copy(AText, 2, MaxInt)]));
  end;
end;

/// <summary>Format von query_code: markdown oder json ('' = markdown).</summary>
function QueryFormatOf(const AArguments: TJSONObject): string;
begin
  Result := TMcpArgs.OptionalString(AArguments, 'format');
  if (Result <> '') and not SameText(Result, 'markdown') and not SameText(Result, 'json') then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('format', ['markdown', 'json']));
  end;
end;

/// <summary>Befunde je Datei für das Feld findings der Menge usages (#3924): Zeilen der Befunde wie bei
/// get_diagnostics, geprüft mit AChecks und den Einstellungen ASettings, gelesen über AReadText; Pfade relativ zu
/// ARoot.</summary>
function FindingLines(const AChecks: IMcpTextChecks; const ASettings: TServerSettings;
  const AReadText: TDocumentReadText; const ARoot: string): TQueryFindingsFunc;
begin
  Result :=
    function(const AFileName: string): TArray<Integer>
    var
      mText: string;
      mFinding: TRuleFinding;
    begin
      Result := nil;
      if not AReadText(AFileName, mText) then
      begin
        Exit;
      end;
      for mFinding in AChecks.Check(AFileName, TTextNames.RelativeTo(ARoot, AFileName), mText, ASettings) do
      begin
        Result := Result + [mFinding.Range.StartPos.Line];
      end;
    end;
end;

/// <summary>Führt die Abfrage AText mit höchstens limit Zeilen (Vorgabe 200) aus; Befunde für das Feld findings über
/// die Prüfung von get_diagnostics.</summary>
function RunQuery(const AContext: TMcpToolContext; const AText: string; const AArguments: TJSONObject): TQueryResult;
var
  mLimit: Integer;
  mRequest: TQueryRequest;
begin
  if not AArguments.TryGetValue<Integer>('limit', mLimit) or (mLimit < 1) then
  begin
    mLimit := 200;
  end;
  mRequest := TQueryRequest.Create(AText, mLimit);
  if AContext.Adapters.TextChecks <> nil then
  begin
    mRequest.Findings := FindingLines(AContext.Adapters.TextChecks, AContext.Workspace.Settings, AContext.Reader(),
      AContext.Root);
  end;
  Result := AContext.Workspace.Queries.Execute(mRequest);
  if Result.Failed then
  begin
    raise EMcpToolError.Create(TQueryOutput.ErrorText(Result));
  end;
end;

function ToolQueryCode(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mText, mFormat: string;
  mSettings: TServerSettings;
  mResult: TQueryResult;
begin
  mSettings := AContext.Workspace.Settings;
  if not TQuerySettings.From(mSettings).Enabled then
  begin
    raise EMcpToolError.Create(cTexts[TMcpProjectText.QueriesOff].Text);
  end;
  mFormat := QueryFormatOf(AArguments);
  mText := Trim(TMcpArgs.OptionalString(AArguments, 'query'));
  if mText = '' then
  begin
    Exit(TQueryCatalog.Help);
  end;
  mResult := RunQuery(AContext, QueryTextOf(mSettings, mText), AArguments);
  if SameText(mFormat, 'json') then
  begin
    Result := TQueryOutput.Json(mResult);
  end
  else
  begin
    Result := TQueryOutput.Markdown(mResult);
  end;
end;

procedure AddQueryCode(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('query_code', cTexts[TMcpProjectText.QueryCodeTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"query":{"type":"string","description":%s},' +
      '"format":{"type":"string","enum":["markdown","json"],"description":%s},' +
      '"limit":{"type":"integer","minimum":1,"default":200,"description":%s}}}',
      [cTexts[TMcpProjectText.QueryCodeQuery].Text,
      cTexts[TMcpProjectText.QueryCodeFormat].Text,
      cTexts[TMcpProjectText.QueryCodeLimit].Text]),
    ContextTool(AContext, ToolQueryCode));
end;


/// <summary>query_code (#1351): Code-Abfragen über den Index der Gruppe; nur lesend.</summary>
procedure RegisterQueryTools(const AContext: TMcpToolContext);
begin
  AddQueryCode(AContext);
end;
function ToolFindUnusedCode(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFileName, mFormat: string;
  mFiles: TArray<string>;
begin
  mFileName := TMcpArgs.OptionalString(AArguments, 'file');
  mFormat := TMcpArgs.OptionalString(AArguments, 'format');
  if (mFormat <> '') and not SameText(mFormat, 'markdown') and not SameText(mFormat, 'json') then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('format', ['markdown', 'json']));
  end;
  if mFileName <> '' then
  begin
    mFiles := [AContext.Guard.Resolve(mFileName)];
  end
  else
  begin
    mFiles := AContext.Workspace.ProjectFiles;
  end;
  if Length(mFiles) = 0 then
  begin
    raise EMcpToolError.Create(TRequestTexts.NoProjectGiveFile);
  end;
  Result := TMcpDeadCodeTools.FindUnused(TMcpRuleScope.Checking(nil, AContext.Workspace.Settings,
    AContext.Root), mFiles, AContext.Adapters.DeadCode(), SameText(mFormat, 'json'));
end;

procedure AddFindUnusedCode(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('find_unused_code', cTexts[TMcpProjectText.FindUnusedCodeTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"file":{"type":"string","description":%s},' +
      '"format":{"type":"string","enum":["markdown","json"],"description":%s}}}',
      [cTexts[TMcpProjectText.FindUnusedCodeFile].Text,
      cTexts[TMcpProjectText.FindUnusedCodeFormat].Text]),
    ContextTool(AContext, ToolFindUnusedCode));
end;

function ToolGetUnitDependencies(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mUnitName, mFormat, mText: string;
  mDirection: TMcpUsesDirection;
  mTransitive: Boolean;
begin
  mUnitName := TMcpArgs.RequiredString(AArguments, 'unit');
  if (Pos('\', mUnitName) > 0) or (Pos('/', mUnitName) > 0) or SameText(ExtractFileExt(mUnitName), '.pas') then
  begin
    mUnitName := AContext.Guard.Resolve(mUnitName);
  end;
  if not TMcpDependencyTools.ParseDirection(TMcpArgs.OptionalString(AArguments, 'direction'), mDirection) then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('direction', ['uses', 'usedBy', 'both']));
  end;
  if not AArguments.TryGetValue<Boolean>('transitive', mTransitive) then
  begin
    mTransitive := False;
  end;
  mFormat := TMcpArgs.OptionalString(AArguments, 'format');
  if (mFormat <> '') and not SameText(mFormat, 'markdown') and not SameText(mFormat, 'json') then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('format', ['markdown', 'json']));
  end;
  mText := '';
  AContext.UsesGraph.Read(
    procedure(const AUses: TUsesGraph)
    begin
      mText := TMcpDependencyTools.UnitDependencies(AUses, mUnitName, AContext.Root, mDirection, mTransitive,
        SameText(mFormat, 'json'));
    end);
  Result := mText;
end;

procedure AddGetUnitDependencies(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_unit_dependencies', cTexts[TMcpProjectText.GetUnitDependenciesTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"unit":{"type":"string","description":%s},' +
      '"direction":{"type":"string","enum":["uses","usedBy","both"],"description":%s},' +
      '"transitive":{"type":"boolean","description":%s},' +
      '"format":{"type":"string","enum":["markdown","json"],"description":%s}},' +
      '"required":["unit"]}',
      [cTexts[TMcpProjectText.GetUnitDependenciesUnit].Text,
      cTexts[TMcpProjectText.GetUnitDependenciesDirection].Text,
      cTexts[TMcpProjectText.GetUnitDependenciesTransitive].Text,
      cTexts[TMcpProjectText.GetUnitDependenciesFormat].Text]),
    ContextTool(AContext, ToolGetUnitDependencies));
end;


/// <summary>Werkzeuge für toten Code und Unit-Abhängigkeiten (#64): Projekte, Index und Uses-Graph der Gruppe wie bei
/// den Prüfregeln (#1112).</summary>
procedure RegisterDeadCodeTools(const AContext: TMcpToolContext);
begin
  AddFindUnusedCode(AContext);
  AddGetUnitDependencies(AContext);
end;

/// <summary>Units des Projekts AFileName (.dproj/.dpk).</summary>
function ProjectUnitFiles(const AFileName: string; const AEncodings: IFileEncodings): TArray<string>;
var
  mInfo: TProjectInfo;
  mUnit: TProjectUnit;
begin
  if not TTestProjects.Load(AFileName, '', '', AEncodings, mInfo) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpProjectText.DocCoverageProject].Fmt([ExtractFileName(AFileName)]));
  end;
  Result := nil;
  for mUnit in mInfo.Units do
  begin
    Result := Result + [mUnit.FileName];
  end;
end;

function DocCoverageOptions(const AContext: TMcpToolContext; const AArguments: TJSONObject;
  out AFormat: string): TDocCoverageOptions;
begin
  AFormat := TMcpArgs.OptionalString(AArguments, 'format');
  if (AFormat <> '') and not SameText(AFormat, 'text') and not SameText(AFormat, 'markdown') and
    not SameText(AFormat, 'json') then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('format', ['text', 'markdown', 'json']));
  end;
  Result := TDocCoverageOptions.Default;
  if not TDocCoverageOptions.TryParseVisibility(TMcpArgs.OptionalString(AArguments, 'visibility'),
    Result.Visibility) then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('visibility', ['published', 'public', 'protected', 'all']));
  end;
  Result.MinReferences := TJsonRead.IntOr(AArguments, 'minReferences', 0);
  Result.Limit := TJsonRead.IntOr(AArguments, 'limit', Result.Limit);
  if Result.MinReferences < 0 then
  begin
    raise EMcpToolError.Create(cTexts[TMcpProjectText.DocCoverageNumber].Fmt(['minReferences', 0]));
  end;
  if Result.Limit < 1 then
  begin
    raise EMcpToolError.Create(cTexts[TMcpProjectText.DocCoverageNumber].Fmt(['limit', 1]));
  end;
  Result.BodyDocs := THintSettings.From(AContext.Workspace.Settings).XmlDocAtBody;
end;

function DocCoverageFiles(const AContext: TMcpToolContext; const AArguments: TJSONObject;
  out AFolder, ATitle: string): TArray<string>;
var
  mScope, mExt: string;
begin
  mScope := TMcpArgs.OptionalString(AArguments, 'scope');
  AFolder := '';
  ATitle := '';
  if mScope = '' then
  begin
    Result := AContext.Workspace.ProjectFiles;
    Exit;
  end;
  Result := nil;
  mScope := AContext.Guard.Resolve(mScope);
  mExt := LowerCase(ExtractFileExt(mScope));
  ATitle := ChangeFileExt(ExtractFileName(ExcludeTrailingPathDelimiter(mScope)), '');
  if (mExt = '.dproj') or (mExt = '.dpk') then
  begin
    Result := ProjectUnitFiles(mScope, AContext.Encodings);
  end
  else if mExt = '.pas' then
  begin
    Result := [mScope];
  end
  else
  begin
    AFolder := mScope;
  end;
end;

function ToolGetDocCoverage(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFormat, mFolder, mTitle: string;
  mFiles: TArray<string>;
  mOptions: TDocCoverageOptions;
  mResult: TDocCoverageResult;
begin
  mOptions := DocCoverageOptions(AContext, AArguments, mFormat);
  mFiles := DocCoverageFiles(AContext, AArguments, mFolder, mTitle);
  mResult := TDocCoverage.FromIndex(AContext.Workspace.Index, mFolder, mFiles, AContext.Root, AContext.Reader(),
    mOptions);
  if SameText(mFormat, 'json') then
  begin
    Result := TDocCoverageReport.Json(mResult, mOptions.Visibility);
  end
  else
  begin
    Result := TDocCoverageReport.Markdown(mResult, mTitle, mOptions.Visibility);
  end;
end;

procedure RegisterDocCoverageTools(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_doc_coverage', cTexts[TMcpProjectText.DocCoverageTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"scope":{"type":"string","description":%s},' +
      '"visibility":{"type":"string","enum":["published","public","protected","all"],"description":%s},' +
      '"minReferences":{"type":"integer","minimum":0,"description":%s},' +
      '"limit":{"type":"integer","minimum":1,"description":%s},' +
      '"format":{"type":"string","enum":["text","markdown","json"],"description":%s}}}',
      [cTexts[TMcpProjectText.DocCoverageScope].Text, cTexts[TMcpProjectText.DocCoverageVisibility].Text,
      cTexts[TMcpProjectText.DocCoverageMinReferences].Text, cTexts[TMcpProjectText.DocCoverageLimit].Text,
      cTexts[TMcpProjectText.DocCoverageFormat].Text]),
    ContextTool(AContext, ToolGetDocCoverage));
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.Project', cTexts);

end.
