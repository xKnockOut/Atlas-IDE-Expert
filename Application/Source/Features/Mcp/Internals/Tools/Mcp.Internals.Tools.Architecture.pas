/// <summary>MCP-Werkzeuge zu Architektur, Pfaden zwischen Symbolen und Aufteilen von Units.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), Architekturübersicht (get_architecture, #1118),
/// Pfadsuche zwischen Symbolen (find_path, #1117), Vorschlag zum Aufteilen einer Unit (split_unit, #2154) und
/// Stapel-Aufteilung aller Units über der Grenze (split_units, #3851).</remarks>
unit Mcp.Internals.Tools.Architecture;

interface

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Architecture.UsesService,
  Atlas.Common.Architecture.UsesLocator,
  Atlas.Common.Architecture.Service,
  Mcp.Contract.Workspace,
  Mcp.Internals.Tools.Context;

/// <summary>find_path über einen eigenen Uses-Graphen samt Bibliotheks-Units. In eigener Routine, damit die
/// anonyme Methode nicht den Rahmen des Aufrufers einfängt (Leck unter Delphi).</summary>
function FindPathOf(const AIndex: ISymbolIndex; AGraphs: TUsesGraphService; ALocator: TUsesLocator;
  const AWorkspace: IMcpWorkspace; const AEnsure: TFunc<string, Boolean>; const ARoot: string): TMcpFindPathFunc;
/// <summary>get_architecture über AArchitecture für den Ordner von AWorkspace.</summary>
function ArchitectureOf(const AWorkspace: IMcpWorkspace; AArchitecture: TArchitectureService;
  const ARoot: string): TMcpArchitectureFunc;
/// <summary>Meldet get_architecture, find_path, split_unit und split_units an.</summary>
procedure RegisterArchitectureTools(const AContext: TMcpToolContext);

implementation

uses
  Mcp.Internals.SymbolPathText,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Configuration.Contract,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments,
  Mcp.Internals.Server,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Architecture.Overview.Model,
  Atlas.Common.Architecture.Grouping,
  Atlas.Common.Architecture.Report,
  Atlas.Common.Architecture.Comparison,
  Atlas.Common.Architecture.SymbolPath.Search,
  Atlas.Common.Architecture.SymbolPath.Request,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Localization.RequestTexts,
  Atlas.Common.Metrics.Contract,
  Atlas.Common.Metrics.Limits,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Architecture.UnitSplit,
  Atlas.Common.Architecture.UnitSplit.Report,
  Mcp.Internals.UnitSplit.Roles,
  Mcp.Internals.UnitSplit.Batch,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Documents.Contract,
  Mcp.Internals.RefactorTools,
  Atlas.Common.Pascal.DeclarationParts,
  Atlas.Text.Names,
  Atlas.Text.PathKeys,
  Atlas.Common.Architecture.Settings,
  Atlas.Common.Architecture.Contract,
  Mcp.Internals.RefactorSession;

type
{$SCOPEDENUMS ON}
  TMcpArchitectureText = (GetArchitectureTool, GetArchitectureSection, GetArchitectureUnit,
    GetArchitectureCompareWith, GetArchitectureResolution, FindPathTool, FindPathFrom, FindPathTo, FindPathVia,
    FindPathMaxSteps, FindPathAll, ArchitectureOff, ResolutionRange, SplitUnitTool, SplitUnitUnit, SplitUnitMaxLines,
    SplitUnitFormat, SplitUnitRoles, SplitUnitNotFound, SplitUnitUnreadable, SplitUnitsTool, SplitUnitsApply,
    SplitUnitsLimit, SplitUnitsFolder, SplitUnitsNoHost, SplitUnitsNotSplittable);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpArchitectureText] of TAtlasText = (
    (De: 'Architekturübersicht (#1118) aus dem uses-Graphen: Teilsysteme (Gruppen eng verbundener Units), ' +
    'zentrale Units, Zyklen und Querverbindungen zwischen Teilsystemen, je mit Datei:Zeile der ' +
    'uses-Einträge. Mit "unit" der Steckbrief einer Unit (Teilsystem, Abhängigkeiten, Zyklen, Ausreißer). ' +
    'Mit "compareWith" der Vergleich mit einem gespeicherten Stand (#1121): neue und entfernte Zyklen, ' +
    'Querverbindungen und uses-Kanten zwischen Teilsystemen, Teilsystemwechsel, gewachsene zentrale Units, ' +
    'neue und entfernte Units. Umfang und Bibliotheks-Units aus architecture.* in atlas.json. "resolution" ' +
    '(0,2–5,0) stellt die Feinheit der Teilsysteme für diesen Aufruf ein (#1366): größer = mehr und kleinere ' +
    'Teilsysteme.';
    En: 'Architecture overview (#1118) from the uses graph: subsystems (groups of closely connected units), ' +
    'central units, cycles and cross links between subsystems, each with file:line of the uses entries. With ' +
    '"unit" the profile of one unit (subsystem, dependencies, cycles, outliers). With "compareWith" the ' +
    'comparison with a saved state (#1121): new and removed cycles, cross links and uses edges between ' +
    'subsystems, subsystem changes, grown central units, new and removed units. Scope and library units from ' +
    'architecture.* in atlas.json. "resolution" (0.2–5.0) sets the granularity of the subsystems for this ' +
    'call (#1366): larger = more and smaller subsystems.'),
    (De: 'Abschnitt; Vorgabe overview'; En: 'Section; default overview'),
    (De: 'Steckbrief dieser Unit statt eines Abschnitts'; En: 'Profile of this unit instead of a section'),
    (De: 'Gespeicherter Stand (JSON aus AtlasServer --architecture <Datei.json>), Pfad relativ zum Projekt: ' +
    'liefert die Abschnitte des Vergleichs';
    En: 'Saved state (JSON from AtlasServer --architecture <file.json>), path relative to the project: returns ' +
    'the sections of the comparison'),
    (De: 'Feinheit der Teilsysteme (Louvain-Auflösung γ); Vorgabe architecture.grouping.resolution, 1 = klassisch';
    En: 'Granularity of the subsystems (Louvain resolution γ); default architecture.grouping.resolution, 1 = ' +
    'classic'),
    (De: 'Kürzester Weg zwischen zwei Symbolen oder Units (#1117), z. B. „Wie hängt TKundenForm mit TDatenbank ' +
    'zusammen?“, in einem Aufruf statt vieler find_references/get_call_hierarchy. Kanten: uses, inherits, ' +
    'implements (auch Interface → Umsetzung), hasField, parameter, result, calls, contains. Liefert die ' +
    'Kette mit Kantenart und Datei:Zeile je Schritt; erschlossene Kanten (mehrere Umsetzungen) tragen ' +
    '[erschlossen]. „Kein Weg“ ist eine verlässliche Antwort; bei mehrdeutigem Namen kommt die Trefferliste.';
    En: 'Shortest path between two symbols or units (#1117), e.g. "How is TCustomerForm connected to ' +
    'TDatabase?", in one call instead of many find_references/get_call_hierarchy calls. Edges: uses, ' +
    'inherits, implements (also interface → implementation), hasField, parameter, result, calls, contains. ' +
    'Returns the chain with edge kind and file:line for each step; inferred edges (several implementations) ' +
    'are marked as inferred. "No path" is a reliable answer; for an ambiguous name the list of matches is ' +
    'returned.'),
    (De: 'Start: Typ, Methode (TFoo.Bar), Routine, Feld, Property oder Unit';
    En: 'Start: type, method (TFoo.Bar), routine, field, property or unit'),
    (De: 'Ziel, Angabe wie bei from; ein Typ zählt samt seinen Mitgliedern';
    En: 'Target, given like from; a type counts together with its members'),
    (De: 'Erlaubte Kantenarten (Vorgabe alle); library erlaubt RTL/VCL als Durchgang';
    En: 'Allowed edge kinds (default all); library allows RTL/VCL as a passage'),
    (De: 'Höchstens so viele Schritte, Vorgabe 8'; En: 'At most this many steps, default 8'),
    (De: 'Alle gleich kurzen Wege (höchstens 5) statt nur des ersten';
    En: 'All equally short paths (at most 5) instead of only the first'),
    (De: 'Architekturübersicht ist ausgeschaltet (architecture.enabled)';
    En: 'Architecture overview is turned off (architecture.enabled)'),
    (De: '"resolution" ist eine Zahl von 0,2 bis 5,0'; En: '"resolution" is a number from 0.2 to 5.0'),
    (De: 'Vorschlag, wie sich eine große Unit nach Zusammenhang in mehrere Units schneiden lässt (#2154): Gruppen ' +
    'aus Typen samt Methoden, Routinen und Konstanten mit Namen, Zeilen und Mitgliedern, uses zwischen den neuen ' +
    'Units (interface oder implementation, ohne Zyklen im interface), Deklarationen, die ins interface müssen, ' +
    'private Mitglieder, die public werden müssten, und Hinweise. Ändert nichts; verschoben wird danach mit ' +
    'refactor (moveClass, moveMember).';
    En: 'Proposal for cutting a large unit into several units by cohesion (#2154): groups of types with their ' +
    'methods, routines and constants with names, lines and members, uses between the new units (interface or ' +
    'implementation, no cycles in the interface), declarations that have to move to the interface, private ' +
    'members that would have to become public, and notes. Changes nothing; moving is done afterwards with ' +
    'refactor (moveClass, moveMember).'),
    (De: 'Unit-Name oder Pfad der .pas-Datei'; En: 'Unit name or path of the .pas file'),
    (De: 'Zielgröße je Unit in Codezeilen (ohne Kommentare, XML-Doku und Leerzeilen); Vorgabe die Grenze der Regel ' +
    'metric-unit-length';
    En: 'Target size per unit in code lines (without comments, XML doc and blank lines); default the limit of the ' +
    'rule metric-unit-length'),
    (De: 'markdown (Vorgabe) oder json'; En: 'markdown (default) or json'),
    (De: 'false lässt den Rollenvorschlag weg (Rolle je Gruppe nach dem Rollenkonzept, Name nach ' +
    'Ausgabeartefakt.Feature.Rolle.Sache, verbotene Importe als Warnung); Vorgabe true';
    En: 'false omits the role proposal (role per group according to the role concept, name following ' +
    'artifact.feature.role.subject, forbidden imports as warnings); default true'),
    (De: 'Unit %s nicht im Index'; En: 'Unit %s not in the index'),
    (De: 'Datei %s nicht lesbar'; En: 'File %s not readable'),
    (De: 'Teilt alle Units über der Grenze (metric-unit-length) nacheinander nach dem Vorschlag von split_unit ' +
    '(#3851): größte zuerst, je Unit mit Begleitdateien, Testunit und Verweisen wie refactor (kind splitUnit). ' +
    'Ohne apply (Vorgabe) nur der Plan; scheitert eine Unit, bleibt sie unberührt und die übrigen laufen weiter. ' +
    'Bericht als Tabelle je Unit mit Summen.';
    En: 'Splits all units over the limit (metric-unit-length) one after the other following the proposal of ' +
    'split_unit (#3851): largest first, each with companion files, test unit and references like refactor ' +
    '(kind splitUnit). Without apply (default) only the plan; a unit that fails stays untouched and the others ' +
    'continue. Report as a table per unit with totals.'),
    (De: 'true teilt und schreibt; Vorgabe false (nur Plan)'; En: 'true splits and writes; default false (plan only)'),
    (De: 'Höchstens so viele Units je Lauf, Vorgabe 10; der Rest wird gezählt'; En: 'At most this many units per run, default 10; the rest is counted'),
    (De: 'Nur Units unter diesem Ordner (relativ zum Projekt)'; En: 'Only units below this folder (relative to the project)'),
    (De: 'Teilen ist hier nicht möglich (kein Editor-Zugang des Servers)'; En: 'Splitting is not available here (no editor access of the server)'),
    (De: 'Der Vorschlag hat nur eine Gruppe'; En: 'The proposal has only one group'));

/// <summary>Argumente von find_path; EMcpToolError bei ungültigen Werten.</summary>
function FindPathRequest(const AArguments: TJSONObject): TSymbolPathRequest;
begin
  try
    Result := TSymbolPathRequests.Read(AArguments);
  except
    on E: EJsonRpcError do
      Exception.RaiseOuterException(EMcpToolError.Create(E.Message));
  end;
end;

/// <summary>Anfrage für die Architekturübersicht des Ordners; AResolution > 0 gilt nur für diesen Aufruf (#1366).
/// </summary>
function ArchitectureRequestOf(const AWorkspace: IMcpWorkspace; const ARoot: string;
  AResolution: Double): TArchitectureRequest;
var
  mSettings: TServerSettings;
begin
  mSettings := AWorkspace.Settings;
  if not TArchitectureSettings.From(mSettings).Enabled then
  begin
    raise EMcpToolError.Create(cTexts[TMcpArchitectureText.ArchitectureOff].Text);
  end;
  Result := TArchitectureRequest.FromSettings(mSettings);
  if AResolution > 0 then
  begin
    Result.Grouping.Resolution := AResolution;
  end;
  Result.Title := ExtractFileName(ARoot);
  Result.Root := ARoot;
  Result.Namespaces := AWorkspace.Namespaces;
  // Projektgruppe (#648): die Dateien aller geladenen Projekte, sonst nur die des Hauptprojekts.
  if Result.Scope = 'project' then
  begin
    Result.Files := AWorkspace.ProjectFiles;
  end
  else
  begin
    Result.Files := AWorkspace.AllFiles;
  end;
  if Length(Result.Files) = 0 then
  begin
    raise EMcpToolError.Create(TRequestTexts.NoProject);
  end;
  // Derselbe zuletzt berechnete Stand wie im LSP-Prozess (#1367).
  Result.PreviousFile := TIndexCacheDirectory.ArchitectureFileFor(TIndexCacheDirectory.DefaultRoot, Result.ScopeKey);
end;

/// <summary>Vergleich von AOverview mit dem gespeicherten Stand ACompareWith (#1121) als Text.</summary>
function ComparisonText(const AOverview: TArchitectureOverview; const ACompareWith: string;
  const AFailOnSetting: TArray<string>): string;
var
  mComparison: TArchitectureComparison;
  mFailOn: TArchitectureFailKinds;
  mError: string;
begin
  if not TArchitectureComparer.CompareWithFile(ACompareWith, AOverview, mComparison, mError) then
  begin
    raise EMcpToolError.Create(mError);
  end;
  if not TArchitectureComparer.ParseKinds(AFailOnSetting, mFailOn, mError) then
  begin
    mFailOn := TArchitectureComparer.DefaultFailOn;
  end;
  Result := TArchitectureComparer.Text(mComparison, mFailOn, TArchitectureReport.cTextLimit);
end;

/// <summary>Text der Architekturübersicht für get_architecture über AArchitecture; in eigener Routine, damit die
/// anonyme Methode nicht den Rahmen des Aufrufers einfängt.</summary>
function ArchitectureOf(const AWorkspace: IMcpWorkspace; AArchitecture: TArchitectureService;
  const ARoot: string): TMcpArchitectureFunc;
var
  mRoot: string;
begin
  mRoot := ARoot;
  Result :=
    function(ASection: TArchitectureSection; const AUnit, ACompareWith: string; AResolution: Double): string
    var
      mOverview: TArchitectureOverview;
    begin
      mOverview := AArchitecture.Overview(ArchitectureRequestOf(AWorkspace, mRoot, AResolution));
      if ACompareWith <> '' then
      begin
        Result := ComparisonText(mOverview, ACompareWith, TArchitectureSettings.From(AWorkspace.Settings).FailOn);
      end
      else if AUnit <> '' then
      begin
        Result := TArchitectureReport.UnitText(mOverview, AUnit);
      end
      else
      begin
        Result := TArchitectureReport.Text(mOverview, ASection, TArchitectureReport.cTextLimit);
      end;
    end;
end;

/// <summary>Quellen für find_path ohne Namensräume; Dateien über ReadSourceText mit den Symbolen ASourceOf, Units
/// über AEnsure.</summary>
function SymbolPathSourcesOf(const AIndex: ISymbolIndex; AGraphs: TUsesGraphService; ALocator: TUsesLocator;
  const ASourceOf: TPascalSourceFunc; const AEnsure: TFunc<string, Boolean>): TSymbolPathSources;
begin
  Result := Default(TSymbolPathSources);
  Result.Index := AIndex;
  Result.Graphs := AGraphs;
  Result.Locator := ALocator;
  Result.SourceOf := ASourceOf;
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := ReadSourceText(AFileName, AText);
    end;
  Result.EnsureUnit :=
    function(const AUnitName: string): Boolean
    begin
      Result := Assigned(AEnsure) and AEnsure(AUnitName);
    end;
end;

/// <summary>find_path über einen eigenen Uses-Graphen samt Bibliotheks-Units. In eigener Routine, damit die
/// anonyme Methode nicht den Rahmen des Aufrufers einfängt (Leck unter Delphi).</summary>
function FindPathOf(const AIndex: ISymbolIndex; AGraphs: TUsesGraphService; ALocator: TUsesLocator;
  const AWorkspace: IMcpWorkspace; const AEnsure: TFunc<string, Boolean>; const ARoot: string): TMcpFindPathFunc;
var
  mSourceOf: TPascalSourceFunc;
begin
  mSourceOf := CheckSourceOf(AWorkspace);
  Result :=
    function(const ARequest: TSymbolPathRequest): string
    var
      Request: TSymbolPathRequest;
      Options: TUsesGraphOptions;
      Namespaces: TArray<string>;
      Token: IJsonRpcCancellationToken;
      Sources: TSymbolPathSources;
    begin
      Request := ARequest;
      // Grenze requestTimeoutMs; Abbruch über notifications/cancelled des MCP-Clients.
      Request.TimeoutMs := AWorkspace.Settings.RequestTimeoutMs;
      Namespaces := AWorkspace.Namespaces;
      if string.Join(',', AGraphs.Options.Namespaces) <> string.Join(',', Namespaces) then
      begin
        Options := AGraphs.Options;
        Options.Namespaces := Namespaces;
        AGraphs.SetOptions(Options);
      end;
      Token := TJsonRpcCurrentRequest.Token;
      Sources := SymbolPathSourcesOf(AIndex, AGraphs, ALocator, mSourceOf, AEnsure);
      Sources.Namespaces := Namespaces;
      Result := TSymbolPathReport.Text(TSymbolPathSearch.Run(Sources, Request,
        function: Boolean
        begin
          Result := (Token <> nil) and Token.IsCancellationRequested;
        end), ARoot);
    end;
end;

function ToolGetArchitecture(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mSection: TArchitectureSection;
  mCompareWith: string;
  mValue: TJSONValue;
  mResolution: Double;
begin
  if not TArchitectureReport.ParseSection(TMcpArgs.OptionalString(AArguments, 'section'), mSection) then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('section',
      ['overview', 'central', 'subsystems', 'cycles', 'crossLinks']));
  end;
  mResolution := 0;
  mValue := nil;
  if AArguments <> nil then
  begin
    mValue := AArguments.GetValue('resolution');
  end;
  if mValue <> nil then
  begin
    if not (mValue is TJSONNumber) or not TArchitectureGrouping.ValidResolution(TJSONNumber(mValue).AsDouble) then
    begin
      raise EMcpToolError.Create(cTexts[TMcpArchitectureText.ResolutionRange].Text);
    end;
    mResolution := TJSONNumber(mValue).AsDouble;
  end;
  mCompareWith := TMcpArgs.OptionalString(AArguments, 'compareWith');
  if mCompareWith <> '' then
  begin
    mCompareWith := AContext.Guard.Resolve(mCompareWith);
  end;
  Result := AContext.Architecture(mSection, TMcpArgs.OptionalString(AArguments, 'unit'), mCompareWith, mResolution);
end;

procedure AddGetArchitecture(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_architecture', cTexts[TMcpArchitectureText.GetArchitectureTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"section":{"type":"string","enum":["overview","central","subsystems","cycles","crossLinks"],' +
      '"description":%s},' +
      '"unit":{"type":"string","description":%s},' +
      '"compareWith":{"type":"string","description":%s},' +
      '"resolution":{"type":"number","minimum":0.2,"maximum":5,"description":%s}}}',
      [cTexts[TMcpArchitectureText.GetArchitectureSection].Text,
      cTexts[TMcpArchitectureText.GetArchitectureUnit].Text,
      cTexts[TMcpArchitectureText.GetArchitectureCompareWith].Text,
      cTexts[TMcpArchitectureText.GetArchitectureResolution].Text]),
    ContextTool(AContext, ToolGetArchitecture));
end;

function ToolFindPath(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
begin
  Result := AContext.FindPath(FindPathRequest(AArguments));
end;

procedure AddFindPath(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('find_path', cTexts[TMcpArchitectureText.FindPathTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"from":{"type":"string","description":%s},' +
      '"to":{"type":"string","description":%s},' +
      '"via":{"type":"array","items":{"type":"string","enum":["uses","inherits","implements","hasField",' +
      '"parameter","result","calls","contains","library"]},' +
      '"description":%s},' +
      '"maxSteps":{"type":"integer","minimum":1,"maximum":16,"description":%s},' +
      '"all":{"type":"boolean","description":%s}},' +
      '"required":["from","to"]}',
      [cTexts[TMcpArchitectureText.FindPathFrom].Text,
      cTexts[TMcpArchitectureText.FindPathTo].Text,
      cTexts[TMcpArchitectureText.FindPathVia].Text,
      cTexts[TMcpArchitectureText.FindPathMaxSteps].Text,
      cTexts[TMcpArchitectureText.FindPathAll].Text]),
    ContextTool(AContext, ToolFindPath));
end;

/// <summary>Datei zu AUnitOrFile: Pfad (mit .pas oder Trennzeichen) über den Wächter, sonst über den Index.
/// </summary>
function SplitUnitFile(const AContext: TMcpToolContext; const AUnitOrFile: string): string;
var
  mUnit: TUnitIndex;
begin
  if TTextNames.IsPascalFile(AUnitOrFile) or (Pos('/', AUnitOrFile) > 0) or (Pos('\', AUnitOrFile) > 0) then
  begin
    Exit(AContext.Guard.Resolve(AUnitOrFile));
  end;
  if (AContext.Index = nil) or not AContext.Index.FindUnit(AUnitOrFile, mUnit) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpArchitectureText.SplitUnitNotFound].Fmt([AUnitOrFile]));
  end;
  Result := mUnit.FileName;
end;

/// <summary>Zielgröße aus "maxLines", sonst die Grenze von metric-unit-length.</summary>
function SplitUnitMaxLines(const AContext: TMcpToolContext; const AArguments: TJSONObject): Integer;
begin
  if (AArguments <> nil) and AArguments.TryGetValue<Integer>('maxLines', Result) and (Result >= 1) then
  begin
    Exit;
  end;
  Result := TMetricSettings.Limits(AContext.Workspace.Settings).Structure[TStructureKind.UnitLength];
end;

/// <summary>Antwort von split_unit: Vorschlag, dahinter (ARoles) der Rollenvorschlag.</summary>
function SplitUnitAnswer(const AProposal: TUnitSplitProposal; const ARoles: TArray<TUnitSplitRoleSuggestion>;
  AWithRoles, AJson: Boolean): string;
var
  mRoot: TJSONObject;
begin
  if AJson then
  begin
    mRoot := TUnitSplitReport.JsonObject(AProposal);
    try
      if AWithRoles then
      begin
        mRoot.AddPair('roles', TUnitSplitRoles.JsonArray(AProposal, ARoles));
      end;
      Result := mRoot.ToJSON([]);
    finally
      mRoot.Free;
    end;
    Exit;
  end;
  Result := TUnitSplitReport.Markdown(AProposal);
  if AWithRoles and (Length(ARoles) > 0) then
  begin
    Result := Result + sLineBreak + TUnitSplitRoles.Markdown(AProposal, ARoles);
  end;
end;

function ToolSplitUnit(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFormat, mFile, mText: string;
  mTree: TSyntaxTree;
  mProposal: TUnitSplitProposal;
  mRoles: TArray<TUnitSplitRoleSuggestion>;
  mWithRoles: Boolean;
begin
  mFormat := TMcpArgs.OptionalString(AArguments, 'format');
  if (mFormat <> '') and (mFormat <> 'markdown') and (mFormat <> 'json') then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('format', ['markdown', 'json']));
  end;
  mWithRoles := TJsonRead.FlagOr(AArguments, 'roles', True);
  mFile := SplitUnitFile(AContext, TMcpArgs.RequiredString(AArguments, 'unit'));
  if not ReadSourceText(mFile, mText) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpArchitectureText.SplitUnitUnreadable].Fmt([mFile]));
  end;
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    mProposal := TUnitSplitter.Propose(mTree, TTextNames.UnitNameOf(mFile), SplitUnitMaxLines(AContext, AArguments));
    if mWithRoles then
    begin
      mRoles := TUnitSplitRoles.Suggest(TDeclarationParts.Collect(mTree), mProposal);
    end;
  finally
    mTree.Free;
  end;
  Result := SplitUnitAnswer(mProposal, mRoles, mWithRoles, mFormat = 'json');
end;

/// <summary>Codezeilen von AText wie bei metric-unit-length (#4158).</summary>
function CountCodeLines(const AText: string): Integer;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := mTree.UnitCodeLines;
  finally
    mTree.Free;
  end;
end;

/// <summary>Alle Units des Projekts (ohne Bibliotheken) mit Codezeilen; AFolder schränkt ein ('' = alle).
/// </summary>
function SplitUnitsOf(const AContext: TMcpToolContext; const AFolder: string): TArray<TUnitSplitBatchUnit>;
var
  mUnit: TUnitIndex;
  mItem: TUnitSplitBatchUnit;
  mText: string;
begin
  Result := nil;
  for mUnit in AContext.Index.Units do
  begin
    if mUnit.Library_ or (mUnit.FileName = '') or not TTextNames.IsPascalFile(mUnit.FileName) or
      ((AFolder <> '') and not TPathKeys.IsInside(mUnit.FileName, AFolder)) or
      not ReadSourceText(mUnit.FileName, mText) then
    begin
      Continue;
    end;
    mItem.UnitName := mUnit.UnitName;
    mItem.FileName := mUnit.FileName;
    mItem.Lines := CountCodeLines(mText);
    Result := Result + [mItem];
  end;
end;

/// <summary>Zeile (ab 0) des Schlüsselworts unit; -1 ohne.</summary>
function UnitKeywordLine(ATree: TSyntaxTree): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  mIndex := ATree.FirstTokenFrom(0);
  while (mIndex >= 0) and (mIndex <= High(ATree.Tokens)) and
    (ATree.Tokens[mIndex].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) do
  begin
    Inc(mIndex);
  end;
  if (mIndex >= 0) and (mIndex <= High(ATree.Tokens)) and ATree.Tokens[mIndex].IsKeyword('unit') then
  begin
    Result := ATree.Tokens[mIndex].StartPos.Line;
  end;
end;

/// <summary>{"groups": [{"unit", "members"}]} aus dem Vorschlag, wie refactor (kind splitUnit) es erwartet.
/// </summary>
function SplitUnitArgs(const AProposal: TUnitSplitProposal): TJSONObject;
var
  mGroups: TJSONArray;
  mGroup: TJSONObject;
  mItem: TUnitSplitGroup;
begin
  Result := TJSONObject.Create;
  mGroups := TJSONArray.Create;
  Result.AddPair('groups', mGroups);
  for mItem in AProposal.Groups do
  begin
    mGroup := TJSONObject.Create;
    mGroups.AddElement(mGroup);
    mGroup.AddPair('unit', mItem.UnitName);
    mGroup.AddPair('members', TJsonBuild.Strings(mItem.Members));
  end;
end;

/// <summary>Ein Schritt des Stapels: Vorschlag rechnen und, mit AApply, über refactor (kind splitUnit) schreiben.
/// Ausnahmen (Zyklus, Datei vorhanden …) gehen an TUnitSplitBatch.Run, die Unit bleibt dann unberührt.</summary>
function SplitUnitsStep(const AContext: TMcpToolContext; const AUnit: TUnitSplitBatchUnit; AMaxLines: Integer;
  AApply: Boolean): TUnitSplitBatchStep;
var
  mText: string;
  mTree: TSyntaxTree;
  mProposal: TUnitSplitProposal;
  mRequest: TMcpRefactorRequest;
  mArgs: TJSONObject;
  mLine: Integer;
begin
  Result := Default(TUnitSplitBatchStep);
  Result.Source := AUnit;
  if not ReadSourceText(AUnit.FileName, mText) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpArchitectureText.SplitUnitUnreadable].Fmt([AUnit.FileName]));
  end;
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    mProposal := TUnitSplitter.Propose(mTree, AUnit.UnitName, AMaxLines);
    mLine := UnitKeywordLine(mTree);
  finally
    mTree.Free;
  end;
  Result.Groups := Length(mProposal.Groups);
  if (Result.Groups < 2) or (mLine < 0) then
  begin
    Result.State := TUnitSplitBatchState.NotSplittable;
    Result.Message := cTexts[TMcpArchitectureText.SplitUnitsNotSplittable].Text;
    Exit;
  end;
  if not AApply then
  begin
    Result.State := TUnitSplitBatchState.Planned;
    Exit;
  end;
  mRequest := Default(TMcpRefactorRequest);
  mRequest.FileName := AUnit.FileName;
  mRequest.Range := TTextRange.Create(mLine, 0, mLine, 0);
  mRequest.Kind := 'splitUnit';
  mRequest.DryRun := False;
  mArgs := SplitUnitArgs(mProposal);
  try
    mRequest.Args := mArgs;
    AContext.Edit.Namespaces := AContext.Workspace.Namespaces;
    TMcpRefactorSession.Run(AContext.Edit, AContext.Adapters.Refactor, mRequest);
  finally
    mArgs.Free;
  end;
  Result.State := TUnitSplitBatchState.Applied;
end;

/// <summary>Schritt als Methodenreferenz; eigene Routine, damit die anonyme Methode nur ihre Argumente einfängt.
/// </summary>
function SplitUnitsStepFunc(const AContext: TMcpToolContext; AMaxLines: Integer; AApply: Boolean)
  : TUnitSplitBatchStepFunc;
begin
  Result :=
    function(const AUnit: TUnitSplitBatchUnit): TUnitSplitBatchStep
    begin
      Result := SplitUnitsStep(AContext, AUnit, AMaxLines, AApply);
    end;
end;

function ToolSplitUnits(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mApply: Boolean;
  mLimit, mMaxLines, mRest: Integer;
  mFolder: string;
  mCandidates: TArray<TUnitSplitBatchUnit>;
  mSteps: TArray<TUnitSplitBatchStep>;
begin
  mApply := TJsonRead.FlagOr(AArguments, 'apply', False);
  if mApply and (AContext.Adapters.Refactor = nil) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpArchitectureText.SplitUnitsNoHost].Text);
  end;
  if (AArguments = nil) or not AArguments.TryGetValue<Integer>('limit', mLimit) or (mLimit < 1) then
  begin
    mLimit := 10;
  end;
  mFolder := '';
  if TMcpArgs.OptionalString(AArguments, 'folder') <> '' then
  begin
    mFolder := AContext.Guard.Resolve(TMcpArgs.OptionalString(AArguments, 'folder'));
  end;
  mMaxLines := SplitUnitMaxLines(AContext, AArguments);
  mCandidates := TUnitSplitBatch.Candidates(SplitUnitsOf(AContext, mFolder), mMaxLines);
  mSteps := TUnitSplitBatch.Run(mCandidates, mLimit,
    SplitUnitsStepFunc(AContext, mMaxLines, mApply), mRest);
  Result := TUnitSplitBatch.Markdown(mSteps, mMaxLines, mRest);
end;

procedure AddSplitUnits(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('split_units', cTexts[TMcpArchitectureText.SplitUnitsTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"maxLines":{"type":"integer","minimum":1,"description":%s},' +
      '"apply":{"type":"boolean","default":false,"description":%s},' +
      '"limit":{"type":"integer","minimum":1,"description":%s},' +
      '"folder":{"type":"string","description":%s}}}',
      [cTexts[TMcpArchitectureText.SplitUnitMaxLines].Text,
      cTexts[TMcpArchitectureText.SplitUnitsApply].Text,
      cTexts[TMcpArchitectureText.SplitUnitsLimit].Text,
      cTexts[TMcpArchitectureText.SplitUnitsFolder].Text]),
    ContextTool(AContext, ToolSplitUnits), TMcpToolKind.Write);
end;

procedure AddSplitUnit(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('split_unit', cTexts[TMcpArchitectureText.SplitUnitTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"unit":{"type":"string","description":%s},' +
      '"maxLines":{"type":"integer","minimum":1,"description":%s},' +
      '"format":{"type":"string","enum":["markdown","json"],"description":%s},' +
      '"roles":{"type":"boolean","description":%s}},' +
      '"required":["unit"]}',
      [cTexts[TMcpArchitectureText.SplitUnitUnit].Text,
      cTexts[TMcpArchitectureText.SplitUnitMaxLines].Text,
      cTexts[TMcpArchitectureText.SplitUnitFormat].Text,
      cTexts[TMcpArchitectureText.SplitUnitRoles].Text]),
    ContextTool(AContext, ToolSplitUnit));
end;

procedure RegisterArchitectureTools(const AContext: TMcpToolContext);
begin
  AddGetArchitecture(AContext);
  AddFindPath(AContext);
  AddSplitUnit(AContext);
  AddSplitUnits(AContext);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.Architecture', cTexts);

end.
