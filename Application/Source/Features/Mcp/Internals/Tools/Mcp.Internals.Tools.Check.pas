/// <summary>MCP-Werkzeuge der Prüfregeln, Metriken und TODOs.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), Werkzeuge der Prüfregeln, Metriken und TODOs
/// (get_diagnostics, hook_check, get_metrics, get_todos, check_code, check_changes, get_dfm_info, explain_finding,
/// search_atlas_docs).</remarks>
unit Mcp.Internals.Tools.Check;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>Meldet die Werkzeuge der Prüfregeln, Metriken, TODOs und Formulare an.</summary>
procedure RegisterCheckTools(const AContext: TMcpToolContext);

implementation

uses
  Mcp.Internals.Arguments,
  Mcp.Internals.Settings,
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  Atlas.Common.Dfm.FormInfo,
  Atlas.Common.Documents.ConflictFiles,
  Atlas.Common.Dfm.Parser,
  Mcp.Contract.Errors,
  Mcp.Internals.CodeTools,
  Mcp.Internals.CheckTools,
  Mcp.Internals.ProtectedFiles,
  Mcp.Internals.DocsTools,
  Mcp.Internals.RuleScope,
  Mcp.Internals.Tools.IndexCoverage,
  Mcp.Internals.ChangeCheck,
  Mcp.Internals.Paths,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.Todos.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Output,
  Mcp.Internals.CoChange,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Localization.RequestTexts,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Documents.FileEncoding;

type
{$SCOPEDENUMS ON}
  TMcpCheckText = (GetDiagnosticsTool, GetDiagnosticsFile, GetDiagnosticsBase, HookCheckTool, HookCheckFile, HookCheckSeverity,
    HookCheckMode, GetMetricsTool, GetMetricsFile, GetMetricsFormat, GetTodosTool, GetTodosFile, GetTodosUnit,
    GetTodosCategory, GetTodosOwner, GetTodosKeyword, GetTodosIncludeDone, GetTodosFormat, CheckCodeTool, CheckCodeFile,
    CheckCodeText, CheckCodeStartLine, CheckCodeEndLine, GetDfmInfoTool, GetDfmInfoFile, ExplainFindingTool,
    ExplainFindingFile, ExplainFindingLine, ExplainFindingRule, IndexLoading, FormNotFound, Unreadable, NoFinding,
    SearchDocsTool, SearchDocsQuery, SearchDocsKind, SearchDocsLanguage, SearchDocsLimit, SearchDocsFormat,
    CheckChangesTool, CheckChangesFiles, CheckChangesDependents);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpCheckText] of TAtlasText = (
    (De: 'Syntaxfehler und Befunde der Prüfregeln (wie --check) für eine Datei oder das ganze Projekt.';
    En: 'Syntax errors and rule findings (like --check) for one file or the whole project.'),
    (De: 'Pfad einer .pas-Datei; leer = alle Projektdateien'; En: 'Path of a .pas file; empty = all project files'),
    (De: 'Basis für co-change-missing aus coChange (#3921), z. B. main; leer = nicht eingecheckte Änderungen';
    En: 'Base for co-change-missing from coChange (#3921), e.g. main; empty = uncommitted changes'),
    (De: 'Für Hooks von Claude Code (PostToolUse nach Edit/Write, siehe Plugin atlas): Befunde ab severity ' +
    '(Vorgabe warning) der gerade bearbeiteten Datei als Hook-Ausgabe mit additionalContext. Leer bei ' +
    'Dateien, die kein Pascal-Quelltext sind, außerhalb des Arbeitsbereichs liegen oder keine Befunde haben. ' +
    'Geschützte Dateien (assistants.protected) meldet es als Fehler, mit mode=pre (PreToolUse) lehnt es die ' +
    'Bearbeitung ab. Abschalten über mcp.disabledTools.';
    En: 'For Claude Code hooks (PostToolUse after Edit/Write, see plugin atlas): findings from severity on ' +
    '(default warning) of the file just edited as hook output with additionalContext. Empty for files that ' +
    'are not Pascal source, lie outside the workspace or have no findings. Protected files ' +
    '(assistants.protected) are reported as an error, with mode=pre (PreToolUse) the edit is refused. Turn off ' +
    'via mcp.disabledTools.'),
    (De: 'Pfad der bearbeiteten Datei (tool_input.file_path)'; En: 'Path of the edited file (tool_input.file_path)'),
    (De: 'error, warning (Vorgabe), information oder hint'; En: 'error, warning (default), information or hint'),
    (De: 'post (nach dem Schreiben, Vorgabe) oder pre (vor dem Schreiben: nur geschützte Dateien ablehnen)';
    En: 'post (after writing, default) or pre (before writing: only refuse protected files)'),
    (De: 'Code-Metriken (#66) je Methode: Länge in Codezeilen, Verschachtelungstiefe, zyklomatische und kognitive ' +
    'Komplexität, Parameteranzahl; Grenzwerte aus atlas.json (Regeln metric-*, Option "max"). Als ' +
    'Markdown-Bericht mit den Methoden über einem Grenzwert oder als JSON-Daten.';
    En: 'Code metrics (#66) per method: length in lines of code, nesting depth, cyclomatic and cognitive ' +
    'complexity, parameter count; thresholds from atlas.json (rules metric-*, option "max"). As a Markdown ' +
    'report with the methods above a threshold or as JSON data.'),
    (De: 'Pfad einer .pas-Datei; leer = alle Projektdateien'; En: 'Path of a .pas file; empty = all project files'),
    (De: 'markdown (Vorgabe) oder json'; En: 'markdown (default) or json'),
    (De: 'TODO-Übersicht (#68): Kommentare // TODO, // FIXME und das Format der IDE-To-Do-Liste { TODO 1 -oPerson ' +
    '-cKategorie : Text } aus allen Dateien des Projekts, mit Priorität, Person und Kategorie. Erledigte ' +
    'Einträge ({ DONE … }) nur mit includeDone. Weitere Marken über die Option "keywords" der Regel ' +
    'todo-comment in atlas.json. Als Markdown-Übersicht oder als JSON-Daten.';
    En: 'TODO overview (#68): comments // TODO, // FIXME and the format of the IDE to-do list { TODO 1 -oPerson ' +
    '-cCategory : Text } from all files of the project, with priority, person and category. Done entries ({ ' +
    'DONE … }) only with includeDone. More markers via the option "keywords" of the rule todo-comment in ' +
    'atlas.json. As a Markdown overview or as JSON data.'),
    (De: 'Pfad einer .pas-Datei; leer = alle Projektdateien'; En: 'Path of a .pas file; empty = all project files'),
    (De: 'Nur diese Unit (Name oder Pfad relativ zum Projekt)';
    En: 'Only this unit (name or path relative to the project)'),
    (De: 'Nur diese Kategorie (-c)'; En: 'Only this category (-c)'),
    (De: 'Nur diese Person (-o)'; En: 'Only this person (-o)'),
    (De: 'Nur diese Marke, z. B. FIXME'; En: 'Only this marker, e.g. FIXME'),
    (De: 'Auch erledigte Einträge (DONE); Vorgabe false'; En: 'Also done entries (DONE); default false'),
    (De: 'markdown (Vorgabe) oder json'; En: 'markdown (default) or json'),
    (De: 'Prüft geplanten Code ohne zu schreiben (#178): Syntaxfehler, Regeltreffer und nicht auflösbare ' +
    'Bezeichner. Entweder den ganzen neuen Text der Unit angeben oder mit startLine/endLine nur einen ' +
    'Zeilenbereich ersetzen.';
    En: 'Checks planned code without writing (#178): syntax errors, rule findings and unresolvable identifiers. ' +
    'Either give the whole new text of the unit or replace only a line range with startLine/endLine.'),
    (De: 'Pfad der Unit (relativ zum Projekt oder absolut)';
    En: 'Path of the unit (relative to the project or absolute)'),
    (De: 'Neuer Text: die ganze Unit oder der Ersatz für startLine..endLine';
    En: 'New text: the whole unit or the replacement for startLine..endLine'),
    (De: 'Erste ersetzte Zeile (ab 1); ohne Angabe ist text die ganze Unit';
    En: 'First replaced line (from 1); without it, text is the whole unit'),
    (De: 'Letzte ersetzte Zeile; startLine - 1 fügt nur ein'; En: 'Last replaced line; startLine - 1 only inserts'),
    (De: 'Komponenten eines Formulars (.dfm/.fmx in Textform) mit Typen, Eigenschaften und Ereignisbehandlern.';
    En: 'Components of a form (.dfm/.fmx in text form) with types, properties and event handlers.'),
    (De: 'Pfad der .dfm/.fmx-Datei oder der zugehörigen .pas-Datei';
    En: 'Path of the .dfm/.fmx file or of the matching .pas file'),
    (De: 'Erklärt Befunde der Prüfregeln in einer Zeile (#158): Regel, Beschreibung, Codeausschnitt mit ' +
    'markierter Zeile und Vorher/Nachher-Beispiel als Markdown.';
    En: 'Explains the rule findings in one line (#158): rule, description, code excerpt with the line marked and ' +
    'a before/after example as Markdown.'),
    (De: 'Pfad der Unit (relativ zum Projekt oder absolut)';
    En: 'Path of the unit (relative to the project or absolute)'),
    (De: 'Zeile des Befunds (ab 1)'; En: 'Line of the finding (from 1)'),
    (De: 'Optional: nur diese Regel'; En: 'Optional: only this rule'),
    (De: 'Hinweis: %s; Befunde, die den Symbolindex brauchen, können noch fehlen.';
    En: 'Note: %s; findings that need the symbol index may still be missing.'),
    (De: 'Formulardatei "%s" nicht gefunden'; En: 'Form file "%s" not found'),
    (De: '%s ist nicht lesbar'; En: '%s is not readable'),
    (De: 'Kein Befund in Zeile %d von %s.'; En: 'No finding in line %d of %s.'),
    (De: 'Durchsucht die Doku von Atlas: Prüfregeln (mit Schweregrad im Projekt), Einstellungen (mit aktuellem Wert ' +
      'und Herkunft), Fenster, Abschnitte der Funktionsseiten und Tastenkürzel. Eine genaue Kennung ' +
      '(method-order, editor.breadcrumbs) liefert den ganzen Abschnitt. Auch ohne Repository.';
     En: 'Searches the Atlas documentation: check rules (with severity in the project), settings (with current ' +
      'value and origin), windows, sections of the feature pages and shortcuts. An exact id (method-order, ' +
      'editor.breadcrumbs) returns the whole section. Works without the repository.'),
    (De: 'Frage oder Stichwort, auch eine Kennung'; En: 'Question or keyword, also an id'),
    (De: 'rule, setting, window, feature, command oder all (Vorgabe)';
     En: 'rule, setting, window, feature, command or all (default)'),
    (De: 'de (Vorgabe) oder en'; En: 'de (default) or en'),
    (De: 'Höchstzahl der Treffer, 1 bis 20 (Vorgabe 5)'; En: 'Maximum number of hits, 1 to 20 (default 5)'),
    (De: 'text (Vorgabe) oder json'; En: 'text (default) or json'),
    (De: 'Prüft geplante Änderungen an mehreren Dateien zusammen, ohne zu schreiben (#3923): Die geplanten Texte ' +
      'liegen als Überlagerung über dem Index (der Index bleibt unverändert); jede Datei prüft es wie check_code ' +
      'gegen die anderen geplanten Dateien. Dazu die geänderten Deklarationen im interface und mit dependents die ' +
      'nicht geänderten Verwender, die nicht mehr passen: entfernte oder umbenannte Deklarationen, Aufrufe mit der ' +
      'alten Argumentzahl, Overrides und Interface-Umsetzungen mit den alten Parametern; Verwendungen geänderter ' +
      'Typen und Überladungen zum Prüfen.';
     En: 'Checks planned changes to several files together without writing (#3923): the planned texts lie as an ' +
      'overlay over the index (the index stays unchanged); each file is checked like check_code against the other ' +
      'planned files. Plus the changed declarations in the interface and, with dependents, the unchanged users ' +
      'that no longer fit: removed or renamed declarations, calls with the old argument count, overrides and ' +
      'interface implementations with the old parameters; uses of changed types and overloads to check.'),
    (De: 'Geplante Texte, höchstens 20: je Datei file und text, wahlweise startLine/endLine wie bei check_code';
     En: 'Planned texts, at most 20: per file file and text, optionally startLine/endLine as for check_code'),
    (De: 'Nicht geänderte Verwender geänderter Deklarationen prüfen (Vorgabe true)';
     En: 'Check unchanged users of changed declarations (default true)'));

/// <summary>Befunde co-change-missing (#3921) der Änderungen gegenüber dem Argument base, mit AFileName nur für
/// AFiles; ohne Versionsverwaltung der Hinweis in ANote.</summary>
function CoChangeOf(const AContext: TMcpToolContext; const AArguments: TJSONObject; const AFileName: string;
  const AFiles: TArray<string>; out ANote: string): TArray<TCheckedFile>;
begin
  Result := TMcpCoChange.Findings(AContext.Adapters.Vcs, AContext.Workspace.Settings, AContext.Root,
    TMcpCoChange.ConfigRootOf(AContext.Workspace.SettingsFile, AContext.Root),
    TMcpArgs.OptionalString(AArguments, 'base'), ANote);
  if AFileName <> '' then
  begin
    Result := TMcpCoChange.OfFiles(Result, AFiles);
  end;
end;

/// <summary>Hinweis mit Zeilenwechsel über dem Bericht, solange der Index lädt: Regeln und Prüfungen, die andere
/// Units brauchen, sehen bis dahin noch nicht alles (#1112); '' danach.</summary>
function LoadingHint(const AContext: TMcpToolContext): string;
var
  mReason: string;
begin
  Result := '';
  if not AContext.Workspace.Ready(mReason) then
  begin
    Result := cTexts[TMcpCheckText.IndexLoading].Fmt([mReason]) + sLineBreak;
  end;
end;

function ToolGetDiagnostics(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFileName, mNote: string;
  mFiles: TArray<string>;
  mCoChange: TArray<TCheckedFile>;
  mScope: TMcpRuleScope;
begin
  mFileName := TMcpArgs.OptionalString(AArguments, 'file');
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
  mCoChange := CoChangeOf(AContext, AArguments, mFileName, mFiles, mNote);
  mScope := TMcpRuleScope.Checking(AContext.Adapters.TextChecks, AContext.Workspace.Settings, AContext.Root);
  if mFileName = '' then
  begin
    // Projektdateien sind nur Quelltexte; Merge-Konflikte stehen auch in Formularen daneben (#1892).
    mFiles := mFiles + TConflictFiles.Beside(mFiles, AContext.Encodings);
    Result := TMcpCheckTools.ProjectDiagnostics(mScope, mFiles, AContext.Reader(), mCoChange);
  end
  else
  begin
    Result := TMcpCheckTools.Diagnostics(mScope, mFiles, AContext.Reader(), mCoChange);
  end;
  if mNote <> '' then
  begin
    Result := mNote + sLineBreak + Result;
  end;
  Result := LoadingHint(AContext) + Result;
  if mFileName = '' then
  begin
    Result := WithCoverageHint(Result, IndexCoverageHint(AContext, ''));
  end
  else
  begin
    Result := WithCoverageHint(Result, IndexCoverageHint(AContext, mFiles[0]));
  end;
end;

procedure AddGetDiagnostics(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_diagnostics', cTexts[TMcpCheckText.GetDiagnosticsTool].Text,
    TMcpArgs.StringSchema(['file', 'base'],
      [cTexts[TMcpCheckText.GetDiagnosticsFile].Text,
      cTexts[TMcpCheckText.GetDiagnosticsBase].Text], 0),
    ContextTool(AContext, ToolGetDiagnostics));
end;

function ToolHookCheck(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFileName: string;
  mSeverity: TRuleSeverity;
  mMoment: TMcpHookMoment;
  mProtection: TMcpProtectedFiles;
begin
  mSeverity := TMcpCheckTools.ParseHookSeverity(TMcpArgs.OptionalString(AArguments, 'severity'));
  mMoment := TMcpProtectedFiles.ParseHookMoment(TMcpArgs.OptionalString(AArguments, 'mode'));
  try
    mFileName := AContext.Guard.Resolve(TMcpArgs.RequiredString(AArguments, 'file'));
  except
    // Dateien außerhalb des Projekts gehen Atlas nichts an; eine Fehlermeldung je Bearbeitung wäre Rauschen.
    on EMcpToolError do
      Exit('');
  end;
  // Geschützte Dateien (#2608) vor den Befunden: vor dem Schreiben ablehnen, danach als Fehler melden.
  mProtection := TMcpProtectedFiles.Create(AContext.Guard.Root,
    AContext.Workspace.Settings.AssistantProtected);
  try
    Result := mProtection.HookOutput(mFileName, mMoment);
  finally
    mProtection.Free;
  end;
  if (Result <> '') or (mMoment = TMcpHookMoment.Before) then
  begin
    Exit;
  end;
  Result := TMcpCheckTools.HookDiagnostics(TMcpRuleScope.Checking(AContext.Adapters.TextChecks,
    AContext.Workspace.Settings, AContext.Root), mFileName, AContext.Reader(), mSeverity);
end;

procedure AddHookCheck(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('hook_check', cTexts[TMcpCheckText.HookCheckTool].Text,
    TMcpArgs.StringSchema(['file', 'severity', 'mode'],
      [cTexts[TMcpCheckText.HookCheckFile].Text,
      cTexts[TMcpCheckText.HookCheckSeverity].Text,
      cTexts[TMcpCheckText.HookCheckMode].Text], 1),
    ContextTool(AContext, ToolHookCheck));
end;

function ToolGetMetrics(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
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
  Result := TMcpCheckTools.Metrics(AContext.Workspace.Settings, AContext.Root, mFiles, AContext.Reader(),
    SameText(mFormat, 'json'));
end;

procedure AddGetMetrics(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_metrics', cTexts[TMcpCheckText.GetMetricsTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"file":{"type":"string","description":%s},' +
      '"format":{"type":"string","enum":["markdown","json"],"description":%s}}}',
      [cTexts[TMcpCheckText.GetMetricsFile].Text,
      cTexts[TMcpCheckText.GetMetricsFormat].Text]),
    ContextTool(AContext, ToolGetMetrics));
end;

function ToolGetTodos(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFileName, mFormat: string;
  mFiles: TArray<string>;
  mFilter: TTodoFilter;
  mIncludeDone: Boolean;
begin
  mFileName := TMcpArgs.OptionalString(AArguments, 'file');
  mFormat := TMcpArgs.OptionalString(AArguments, 'format');
  if (mFormat <> '') and not SameText(mFormat, 'markdown') and not SameText(mFormat, 'json') then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('format', ['markdown', 'json']));
  end;
  mFilter := TTodoFilter.Default;
  mFilter.UnitName := TMcpArgs.OptionalString(AArguments, 'unit');
  mFilter.Category := TMcpArgs.OptionalString(AArguments, 'category');
  mFilter.Owner := TMcpArgs.OptionalString(AArguments, 'owner');
  mFilter.Keyword := TMcpArgs.OptionalString(AArguments, 'keyword');
  if (AArguments <> nil) and AArguments.TryGetValue<Boolean>('includeDone', mIncludeDone) then
  begin
    mFilter.IncludeDone := mIncludeDone;
  end;
  // Projektweit heißt: die Dateien, die das Projektmodell (#14) dem Projekt zuordnet.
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
  Result := TMcpCheckTools.Todos(AContext.Workspace.Settings, AContext.Root, mFiles, AContext.Reader(),
    mFilter,
    SameText(mFormat, 'json'));
end;

procedure AddGetTodos(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_todos', cTexts[TMcpCheckText.GetTodosTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"file":{"type":"string","description":%s},' +
      '"unit":{"type":"string","description":%s},' +
      '"category":{"type":"string","description":%s},' +
      '"owner":{"type":"string","description":%s},' +
      '"keyword":{"type":"string","description":%s},' +
      '"includeDone":{"type":"boolean","description":%s},' +
      '"format":{"type":"string","enum":["markdown","json"],"description":%s}}}',
      [cTexts[TMcpCheckText.GetTodosFile].Text,
      cTexts[TMcpCheckText.GetTodosUnit].Text,
      cTexts[TMcpCheckText.GetTodosCategory].Text,
      cTexts[TMcpCheckText.GetTodosOwner].Text,
      cTexts[TMcpCheckText.GetTodosKeyword].Text,
      cTexts[TMcpCheckText.GetTodosIncludeDone].Text,
      cTexts[TMcpCheckText.GetTodosFormat].Text]),
    ContextTool(AContext, ToolGetTodos));
end;

function ToolCheckCode(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFileName, mText: string;
  mStartLine, mEndLine: Integer;
begin
  mFileName := AContext.Guard.Resolve(TMcpArgs.RequiredString(AArguments, 'file'));
  if not AArguments.TryGetValue<string>('text', mText) then
  begin
    raise EMcpToolError.Create(TRequestTexts.Missing(['text']));
  end;
  if not AArguments.TryGetValue<Integer>('startLine', mStartLine) then
  begin
    mStartLine := 0;
  end;
  if not AArguments.TryGetValue<Integer>('endLine', mEndLine) then
  begin
    mEndLine := mStartLine;
  end;
  Result := AContext.Code.CheckCode(TMcpRuleScope.Checking(AContext.Adapters.TextChecks,
    AContext.Workspace.Settings, AContext.Root), mFileName, mText, mStartLine, mEndLine);
  Result := WithCoverageHint(Result, IndexCoverageHint(AContext, mFileName));
end;

procedure AddCheckCode(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('check_code', cTexts[TMcpCheckText.CheckCodeTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"file":{"type":"string","description":%s},' +
      '"text":{"type":"string","description":%s},' +
      '"startLine":{"type":"integer","minimum":1,"description":%s},' +
      '"endLine":{"type":"integer","minimum":0,"description":%s}},' +
      '"required":["file","text"]}',
      [cTexts[TMcpCheckText.CheckCodeFile].Text,
      cTexts[TMcpCheckText.CheckCodeText].Text,
      cTexts[TMcpCheckText.CheckCodeStartLine].Text,
      cTexts[TMcpCheckText.CheckCodeEndLine].Text]),
    ContextTool(AContext, ToolCheckCode));
end;

function ToolCheckChanges(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mGuard: TMcpPathGuard;
  mToken: IJsonRpcCancellationToken;
  mRequest: TMcpChangeCheckRequest;
  mCheck: TMcpChangeCheck;
  mHint: string;
begin
  mGuard := AContext.Guard;
  mRequest := TMcpChangeCheckRequest.Parse(AArguments,
    function(AFileName: string): string
    begin
      Result := mGuard.Resolve(AFileName);
    end);
  mRequest.TimeoutMs := AContext.Workspace.Settings.RequestTimeoutMs;
  mToken := TJsonRpcCurrentRequest.Token;
  mRequest.Cancelled :=
    function: Boolean
    begin
      Result := (mToken <> nil) and mToken.IsCancellationRequested;
    end;
  // Vorher fragen: Wird der Index während der Prüfung fertig, hat sie trotzdem nur den Anfang gesehen.
  mHint := LoadingHint(AContext);
  mCheck := TMcpChangeCheck.Create(AContext.Code, AContext.Index, AContext.Reader());
  try
    Result := mHint + mCheck.Run(TMcpRuleScope.Checking(AContext.Adapters.TextChecks,
      AContext.Workspace.Settings, AContext.Root), mRequest);
  finally
    mCheck.Free;
  end;
end;

procedure AddCheckChanges(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('check_changes', cTexts[TMcpCheckText.CheckChangesTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"files":{"type":"array","minItems":1,"maxItems":20,"description":%s,"items":{"type":"object","properties":{' +
      '"file":{"type":"string","description":%s},' +
      '"text":{"type":"string","description":%s},' +
      '"startLine":{"type":"integer","minimum":1,"description":%s},' +
      '"endLine":{"type":"integer","minimum":0,"description":%s}},' +
      '"required":["file","text"]}},' +
      '"dependents":{"type":"boolean","description":%s}},' +
      '"required":["files"]}',
      [cTexts[TMcpCheckText.CheckChangesFiles].Text,
      cTexts[TMcpCheckText.CheckCodeFile].Text,
      cTexts[TMcpCheckText.CheckCodeText].Text,
      cTexts[TMcpCheckText.CheckCodeStartLine].Text,
      cTexts[TMcpCheckText.CheckCodeEndLine].Text,
      cTexts[TMcpCheckText.CheckChangesDependents].Text]),
    ContextTool(AContext, ToolCheckChanges));
end;

function ToolGetDfmInfo(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFileName, mText: string;
begin
  mFileName := AContext.Guard.Resolve(TMcpArgs.RequiredString(AArguments, 'file'));
  if SameText(ExtractFileExt(mFileName), '.pas') then
  begin
    if FileExists(ChangeFileExt(mFileName, '.dfm')) then
    begin
      mFileName := ChangeFileExt(mFileName, '.dfm');
    end
    else
    begin
      mFileName := ChangeFileExt(mFileName, '.fmx');
    end;
  end;
  if not TDfmParser.IsFormFile(mFileName) or not AContext.ReadText(mFileName, mText) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpCheckText.FormNotFound].Fmt([mFileName]));
  end;
  Result := TFormInfo.Describe(mText);
end;

procedure AddGetDfmInfo(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_dfm_info', cTexts[TMcpCheckText.GetDfmInfoTool].Text,
    TMcpArgs.StringSchema(['file'],
      [cTexts[TMcpCheckText.GetDfmInfoFile].Text]),
    ContextTool(AContext, ToolGetDfmInfo));
end;

function ToolExplainFinding(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFileName, mText, mRuleId, mRelativePath: string;
  mLine: Integer;
  mFinding: TRuleFinding;
begin
  mFileName := AContext.Guard.Resolve(TMcpArgs.RequiredString(AArguments, 'file'));
  if not AArguments.TryGetValue<Integer>('line', mLine) then
  begin
    raise EMcpToolError.Create(TRequestTexts.Missing(['line']));
  end;
  mRuleId := TMcpArgs.OptionalString(AArguments, 'rule');
  if not AContext.ReadText(mFileName, mText) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpCheckText.Unreadable].Fmt([mFileName]));
  end;
  mRelativePath := mFileName;
  if StartsText(IncludeTrailingPathDelimiter(AContext.Root), mFileName) then
  begin
    mRelativePath := Copy(mFileName, Length(IncludeTrailingPathDelimiter(AContext.Root)) + 1, MaxInt);
  end;
  Result := '';
  for mFinding in AContext.Adapters.TextChecks.Check(mFileName, mRelativePath, mText,
    AContext.Workspace.Settings) do
  begin
    if (mFinding.Range.StartPos.Line = mLine - 1) and ((mRuleId = '') or SameText(mRuleId, mFinding.RuleId)) then
    begin
      if Result <> '' then
      begin
        Result := Result + sLineBreak + sLineBreak;
      end;
      Result := Result + AContext.Adapters.FindingPrompts.Markdown(mFinding, mFileName, mText);
    end;
  end;
  if Result = '' then
  begin
    raise EMcpToolError.Create(cTexts[TMcpCheckText.NoFinding].Fmt([mLine, ExtractFileName(mFileName)]));
  end;
end;

procedure AddExplainFinding(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('explain_finding', cTexts[TMcpCheckText.ExplainFindingTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"file":{"type":"string","description":%s},' +
      '"line":{"type":"integer","minimum":1,"description":%s},' +
      '"rule":{"type":"string","description":%s}},' +
      '"required":["file","line"]}',
      [cTexts[TMcpCheckText.ExplainFindingFile].Text,
      cTexts[TMcpCheckText.ExplainFindingLine].Text,
      cTexts[TMcpCheckText.ExplainFindingRule].Text]),
    ContextTool(AContext, ToolExplainFinding));
end;

/// <summary>Inhalt der Einstellungsdatei AFileName (JSON, immer UTF-8); '' ohne Datei oder unlesbar.</summary>
function SettingsText(const AFileName: string): string;
begin
  if (AFileName = '') or not FileExists(AFileName) or
    not TFileEncoding.TryLoadText(AFileName, nil, Result) then
  begin
    Result := '';
  end;
end;

function ToolSearchAtlasDocs(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mRequest: TMcpDocsRequest;
begin
  mRequest := TMcpDocsTools.RequestOf(AArguments);
  mRequest.Settings := AContext.Workspace.Settings;
  mRequest.ProjectText := SettingsText(AContext.Workspace.SettingsFile);
  mRequest.RuleDocs := AContext.Adapters.RuleDocs;
  if TMcpSettings.From(mRequest.Settings).GlobalSettings then
  begin
    mRequest.GlobalText := SettingsText(AContext.Workspace.GlobalSettingsFile);
  end;
  Result := TMcpDocsTools.Search(mRequest);
end;

procedure AddSearchAtlasDocs(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('search_atlas_docs', cTexts[TMcpCheckText.SearchDocsTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"query":{"type":"string","description":%s},' +
      '"kind":{"type":"string","enum":["all","rule","setting","window","feature","command"],"description":%s},' +
      '"language":{"type":"string","enum":["de","en"],"description":%s},' +
      '"limit":{"type":"integer","minimum":1,"maximum":20,"description":%s},' +
      '"format":{"type":"string","enum":["text","json"],"description":%s}},' +
      '"required":["query"]}',
      [cTexts[TMcpCheckText.SearchDocsQuery].Text,
      cTexts[TMcpCheckText.SearchDocsKind].Text,
      cTexts[TMcpCheckText.SearchDocsLanguage].Text,
      cTexts[TMcpCheckText.SearchDocsLimit].Text,
      cTexts[TMcpCheckText.SearchDocsFormat].Text]),
    ContextTool(AContext, ToolSearchAtlasDocs));
end;

procedure RegisterCheckTools(const AContext: TMcpToolContext);
begin
  AddGetDiagnostics(AContext);
  AddHookCheck(AContext);
  AddGetMetrics(AContext);
  AddGetTodos(AContext);
  AddCheckCode(AContext);
  AddCheckChanges(AContext);
  AddGetDfmInfo(AContext);
  AddExplainFinding(AContext);
  AddSearchAtlasDocs(AContext);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.Check', cTexts);

end.
