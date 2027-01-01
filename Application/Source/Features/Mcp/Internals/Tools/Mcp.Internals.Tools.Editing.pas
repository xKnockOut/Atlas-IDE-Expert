/// <summary>Schreibende MCP-Werkzeuge.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), schreibende Werkzeuge (rename_symbol, apply_code_action,
/// fix_findings, format_code, extract_method, refactor); mit dryRun nur der Diff. Geschützte Dateien (#2608), Befunde
/// nach dem Schreiben (#2603) und die Ressource atlas://edits/last.</remarks>
unit Mcp.Internals.Tools.Editing;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>Meldet rename_symbol, apply_code_action, fix_findings, format_code, extract_method und refactor an.
/// </summary>
procedure RegisterEditingTools(const AContext: TMcpToolContext);

implementation

uses
  Mcp.Internals.Arguments,
  Mcp.Internals.Settings,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Mcp.Contract.Errors,
  Mcp.Internals.Server,
  Mcp.Internals.RuleScope,
  Mcp.Contract.Formatting,
  Mcp.Contract.TextChecks,
  Mcp.Internals.ExtractTools,
  Mcp.Internals.RefactorTools,
  Mcp.Internals.EditTools,
  Mcp.Internals.Paths,
  Mcp.Internals.ProtectedFiles,
  Mcp.Internals.EditFindings,
  Mcp.Internals.CheckTools,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Localization.RequestTexts,
  Mcp.Contract.Workspace,
  Atlas.Text.Names,
  Atlas.Common.Semantics.Contract,
  Atlas.Common.Semantics.Refactoring.Settings,
  Mcp.Internals.RefactorSession;

type
{$SCOPEDENUMS ON}
  TMcpEditingText = (RenameSymbolTool, RenameSymbolFile, RenameSymbolLine, RenameSymbolColumn, RenameSymbolNewName,
    RenameSymbolDryRun, ApplyCodeActionTool, ApplyCodeActionFile, ApplyCodeActionLine, ApplyCodeActionTitle,
    ApplyCodeActionDryRun, FixFindingsTool, FixFindingsRules, FixFindingsFile, FixFindingsMinConfidence,
    FixFindingsDryRun, FormatCodeTool, FormatCodeFile, FormatCodeText, FormatCodeStartLine, FormatCodeEndLine,
    FormatCodeDryRun, LineRange, ExtractMethodTool, ExtractMethodFile, ExtractMethodStartLine, ExtractMethodEndLine,
    ExtractMethodName, ExtractMethodDuplicates, ExtractMethodDryRun, RefactorTool, RefactorFile, RefactorLine,
    RefactorColumn, RefactorEndLine, RefactorEndColumn, RefactorKind, RefactorTitle, RefactorArgs, RefactorDryRun,
    RefactorFormat, RefactorPosition, RefactorNoHost, EditsLastName,
    EditsLastDescription);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpEditingText] of TAtlasText = (
    (De: 'Benennt ein Symbol projektweit um, samt .dfm/.fmx und automatisch benannter Ereignis-Handler (#61). ' +
    'dryRun (Vorgabe true) zeigt nur den Diff; dryRun=false schreibt alle Dateien atomar.';
    En: 'Renames a symbol across the project, including .dfm/.fmx and automatically named event handlers (#61). ' +
    'dryRun (default true) only shows the diff; dryRun=false writes all files atomically.'),
    (De: 'Datei mit dem Symbol (relativ zum Projekt oder absolut)';
    En: 'File with the symbol (relative to the project or absolute)'),
    (De: 'Zeile (ab 1)'; En: 'Line (from 1)'),
    (De: 'Spalte (ab 1) im Bezeichner'; En: 'Column (from 1) within the identifier'),
    (De: 'Neuer Name'; En: 'New name'),
    (De: 'Nur Vorschau, nichts schreiben'; En: 'Preview only, write nothing'),
    (De: 'Wendet die Korrektur eines Regeltreffers in einer Zeile an (#61). Ohne title listet es die Korrekturen ' +
    'der Zeile. dryRun (Vorgabe true) zeigt nur den Diff; dryRun=false schreibt.';
    En: 'Applies the fix of a rule finding in one line (#61). Without title it lists the fixes of the line. ' +
    'dryRun (default true) only shows the diff; dryRun=false writes.'),
    (De: 'Pfad der Unit (relativ zum Projekt oder absolut)';
    En: 'Path of the unit (relative to the project or absolute)'),
    (De: 'Zeile des Befunds (ab 1)'; En: 'Line of the finding (from 1)'),
    (De: 'Titel der Korrektur oder Regelkennung; leer = Korrekturen auflisten';
    En: 'Title of the fix or rule id; empty = list the fixes'),
    (De: 'Nur Vorschau, nichts schreiben'; En: 'Preview only, write nothing'),
    (De: 'Sammelkorrektur (#1352): wendet die sicheren Korrekturen der genannten Regeln (oder "all") in einer ' +
    'Datei oder im ganzen Projekt an, nur Treffer ab fix.minConfidence (Vorgabe hoch) und nur Regeln mit ' +
    'safeFix im Katalog; bis zu drei Durchgänge, keine neuen Syntaxfehler. dryRun (Vorgabe true) zeigt nur ' +
    'Zusammenfassung und Diff; dryRun=false schreibt alle Dateien oder keine. In der IDE offene Dateien ' +
    'ändert das Plugin als einen Rückgängig-Schritt je Datei, ungespeicherte bleiben unberührt.';
    En: 'Bulk fix (#1352): applies the safe fixes of the given rules (or "all") in one file or in the whole ' +
    'project, only findings from fix.minConfidence on (default high) and only rules with safeFix in the ' +
    'catalog; up to three passes, no new syntax errors. dryRun (default true) only shows the summary and ' +
    'diff; dryRun=false writes all files or none. Files open in the IDE are changed by the plugin as one ' +
    'undo step per file; unsaved ones stay untouched.'),
    (De: 'Regelkennungen, z. B. ["redundant-cast"]; ["all"] = alle';
    En: 'Rule ids, e.g. ["redundant-cast"]; ["all"] = all'),
    (De: 'Pfad einer Unit; leer = alle Projektdateien'; En: 'Path of a unit; empty = all project files'),
    (De: 'Untergrenze der Konfidenz; nicht unter fix.minConfidence';
    En: 'Lower bound of the confidence; not below fix.minConfidence'),
    (De: 'Nur Vorschau, nichts schreiben'; En: 'Preview only, write nothing'),
    (De: 'Formatiert eine Unit nach den Formatregeln des Projekts (#1358; format.* in atlas.json, .editorconfig) ' +
    'wie "Dokument formatieren" in der IDE, ganz oder nur startLine..endLine. Mit text wird geplanter Code ' +
    'statt der Datei formatiert und als Text zurückgegeben, ohne zu schreiben. Ohne text zeigt dryRun ' +
    '(Vorgabe true) den Diff; dryRun=false schreibt wie apply_code_action (offene Dateien als ein ' +
    'Rückgängig-Schritt in der IDE). Dateien mit Syntaxfehlern werden nicht formatiert; // atlas-format: off ' +
    '... on bleibt unverändert.';
    En: 'Formats a unit according to the format rules of the project (#1358; format.* in atlas.json, ' +
    '.editorconfig) like "Format document" in the IDE, completely or only startLine..endLine. With text, ' +
    'planned code is formatted instead of the file and returned as text without writing. Without text, ' +
    'dryRun (default true) shows the diff; dryRun=false writes like apply_code_action (open files as one ' +
    'undo step in the IDE). Files with syntax errors are not formatted; // atlas-format: off ... on stays ' +
    'unchanged.'),
    (De: 'Pfad der Unit (relativ zum Projekt oder absolut)';
    En: 'Path of the unit (relative to the project or absolute)'),
    (De: 'Optional: geplanter Inhalt der ganzen Unit statt der Datei';
    En: 'Optional: planned content of the whole unit instead of the file'),
    (De: 'Erste zu formatierende Zeile (ab 1); ohne Angabe die ganze Unit';
    En: 'First line to format (from 1); without it the whole unit'),
    (De: 'Letzte zu formatierende Zeile; Vorgabe startLine'; En: 'Last line to format; default startLine'),
    (De: 'Nur Vorschau, nichts schreiben'; En: 'Preview only, write nothing'),
    (De: '"startLine" ab 1 und "endLine" nicht davor'; En: '"startLine" from 1 and "endLine" not before it'),
    (De: 'Methode extrahieren (#50, #2054): Die ganzen Anweisungen in startLine..endLine werden eine neue Methode ' +
    'der Klasse bzw. eine Routine davor (Parameter nach Datenfluss), an ihrer Stelle steht der Aufruf. Mit ' +
    'replaceDuplicates (Vorgabe refactoring.extractMethodDuplicates, sonst true) ersetzt derselbe Aufruf auch ' +
    'textgleiche Stellen der Unit, an denen dieselbe Methode entstünde. dryRun (Vorgabe true) zeigt nur den Diff; ' +
    'dryRun=false schreibt wie apply_code_action.';
    En: 'Extract method (#50, #2054): the whole statements in startLine..endLine become a new method of the class ' +
    'or a routine before it (parameters by data flow), the call takes their place. With replaceDuplicates ' +
    '(default refactoring.extractMethodDuplicates, otherwise true) the same call also replaces textually equal ' +
    'places of the unit where the same method would result. dryRun (default true) only shows the diff; ' +
    'dryRun=false writes like apply_code_action.'),
    (De: 'Pfad der Unit (relativ zum Projekt oder absolut)';
    En: 'Path of the unit (relative to the project or absolute)'),
    (De: 'Erste Zeile der Anweisungen (ab 1)'; En: 'First line of the statements (from 1)'),
    (De: 'Letzte Zeile der Anweisungen; Vorgabe startLine'; En: 'Last line of the statements; default startLine'),
    (De: 'Name der neuen Methode; Vorgabe ExtractedMethod'; En: 'Name of the new method; default ExtractedMethod'),
    (De: 'Auch gleiche Stellen der Unit ersetzen'; En: 'Also replace equal places of the unit'),
    (De: 'Nur Vorschau, nichts schreiben'; En: 'Preview only, write nothing'),
    (De: 'Umbauten einer Stelle (#2150): Ohne kind listet es alle Umbauten an file:line:column wie das ' +
    'Kontextmenü im Editor (Schlüssel, Titel, Argumente mit Vorgabe, gesperrte mit Grund). Mit kind (Schlüssel ' +
    'aus der Liste, z. B. changeSignature, moveClass, safeDelete, methodKind, oder der Titel) führt es den Umbau ' +
    'aus; was die IDE per Dialog erfragt (Name, Ziel-Unit, Mitglieder, Signatur), kommt aus args. dryRun ' +
    '(Vorgabe true) zeigt nur den Diff aller Dateien; dryRun=false schreibt wie apply_code_action (offene ' +
    'Dateien als ein Rückgängig-Schritt in der IDE, neue Units werden angelegt, gelöschte entfernt). Hinweise des ' +
    'Umbaus (nicht geänderte Stellen) stehen unter dem Diff.';
    En: 'Refactorings at a position (#2150): without kind it lists all refactorings at file:line:column like the ' +
    'context menu in the editor (key, title, arguments with default, blocked ones with reason). With kind (key ' +
    'from the list, e.g. changeSignature, moveClass, safeDelete, methodKind, or the title) it runs the ' +
    'refactoring; what the IDE asks in a dialog (name, target unit, members, signature) comes from args. dryRun ' +
    '(default true) only shows the diff of all files; dryRun=false writes like apply_code_action (open files as ' +
    'one undo step in the IDE, new units are created, deleted ones removed). Notes of the refactoring (places ' +
    'not changed) follow the diff.'),
    (De: 'Pfad der Unit (relativ zum Projekt oder absolut)';
    En: 'Path of the unit (relative to the project or absolute)'),
    (De: 'Zeile (ab 1)'; En: 'Line (from 1)'),
    (De: 'Spalte (ab 1); nötig, weil in einer Zeile mehrere Symbole stehen können';
    En: 'Column (from 1); needed because a line can contain several symbols'),
    (De: 'Ende der Auswahl, Zeile; Vorgabe line'; En: 'End of the selection, line; default line'),
    (De: 'Ende der Auswahl, Spalte; Vorgabe column'; En: 'End of the selection, column; default column'),
    (De: 'Schlüssel oder Titel des Umbaus; leer = Umbauten auflisten';
    En: 'Key or title of the refactoring; empty = list the refactorings'),
    (De: 'Titel, wenn mehrere Umbauten denselben Schlüssel haben';
    En: 'Title when several refactorings have the same key'),
    (De: 'Argumente des Umbaus, wie die Liste sie nennt (z. B. {"name": "TNeu"})';
    En: 'Arguments of the refactoring as the list names them (e.g. {"name": "TNew"})'),
    (De: 'Nur Vorschau, nichts schreiben'; En: 'Preview only, write nothing'),
    (De: 'markdown oder json'; En: 'markdown or json'),
    (De: '"line" und "column" ab 1, das Ende nicht davor';
    En: '"line" and "column" from 1, the end not before them'),
    (De: 'refactor ist in diesem Lauf nicht verfügbar.'; En: 'refactor is not available in this run.'),
    (De: 'Befunde nach der letzten Änderung'; En: 'Findings after the last change'),
    (De: 'Neue und behobene Befunde nach der letzten Änderung eines schreibenden Werkzeugs dieses MCP-Prozesses ' +
      '(mcp.reportFindingsAfterEdit).';
     En: 'New and fixed findings after the last change by a writing tool of this MCP process ' +
      '(mcp.reportFindingsAfterEdit).'));

function ToolRenameSymbol(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFileName: string;
  mLine, mColumn: Integer;
begin
  mFileName := AContext.Guard.Resolve(TMcpArgs.RequiredString(AArguments, 'file'));
  if not AArguments.TryGetValue<Integer>('line', mLine) or not AArguments.TryGetValue<Integer>('column', mColumn) then
  begin
    raise EMcpToolError.Create(TRequestTexts.Missing(['line', 'column']));
  end;
  AContext.Edit.Namespaces := AContext.Workspace.Namespaces;
  Result := AContext.Edit.RenameSymbol(mFileName, mLine, mColumn, TMcpArgs.RequiredString(AArguments, 'newName'),
    DryRunOf(AArguments));
end;

procedure AddRenameSymbol(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('rename_symbol', cTexts[TMcpEditingText.RenameSymbolTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"file":{"type":"string","description":%s},' +
      '"line":{"type":"integer","minimum":1,"description":%s},' +
      '"column":{"type":"integer","minimum":1,"description":%s},' +
      '"newName":{"type":"string","description":%s},' +
      '"dryRun":{"type":"boolean","default":true,"description":%s}},' +
      '"required":["file","line","column","newName"]}',
      [cTexts[TMcpEditingText.RenameSymbolFile].Text,
      cTexts[TMcpEditingText.RenameSymbolLine].Text,
      cTexts[TMcpEditingText.RenameSymbolColumn].Text,
      cTexts[TMcpEditingText.RenameSymbolNewName].Text,
      cTexts[TMcpEditingText.RenameSymbolDryRun].Text]),
    ContextTool(AContext, ToolRenameSymbol), TMcpToolKind.Write);
end;

function ToolApplyCodeAction(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFileName: string;
  mLine: Integer;
begin
  mFileName := AContext.Guard.Resolve(TMcpArgs.RequiredString(AArguments, 'file'));
  if not AArguments.TryGetValue<Integer>('line', mLine) then
  begin
    raise EMcpToolError.Create(TRequestTexts.Missing(['line']));
  end;
  Result := AContext.Edit.ApplyCodeAction(TMcpRuleScope.Checking(AContext.Adapters.TextChecks,
    AContext.Workspace.Settings, AContext.Root), mFileName, mLine,
    TMcpArgs.OptionalString(AArguments, 'title'), DryRunOf(AArguments));
end;

procedure AddApplyCodeAction(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('apply_code_action', cTexts[TMcpEditingText.ApplyCodeActionTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"file":{"type":"string","description":%s},' +
      '"line":{"type":"integer","minimum":1,"description":%s},' +
      '"title":{"type":"string","description":%s},' +
      '"dryRun":{"type":"boolean","default":true,"description":%s}},' +
      '"required":["file","line"]}',
      [cTexts[TMcpEditingText.ApplyCodeActionFile].Text,
      cTexts[TMcpEditingText.ApplyCodeActionLine].Text,
      cTexts[TMcpEditingText.ApplyCodeActionTitle].Text,
      cTexts[TMcpEditingText.ApplyCodeActionDryRun].Text]),
    ContextTool(AContext, ToolApplyCodeAction), TMcpToolKind.Write);
end;

function ToolFixFindings(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFiles, mRules: TArray<string>;
  mItems: TJSONArray;
  mItem: TJSONValue;
  mFile: string;
begin
  mRules := nil;
  if (AArguments <> nil) and (AArguments.GetValue('rules') is TJSONArray) then
  begin
    mItems := TJSONArray(AArguments.GetValue('rules'));
    for mItem in mItems do
    begin
      if (mItem is TJSONString) and (Trim(mItem.Value) <> '') then
      begin
        mRules := mRules + [Trim(mItem.Value)];
      end;
    end;
  end;
  mFile := TMcpArgs.OptionalString(AArguments, 'file');
  if mFile <> '' then
  begin
    mFiles := TArray<string>.Create(AContext.Guard.Resolve(mFile));
  end
  else
  begin
    mFiles := AContext.Workspace.ProjectFiles;
  end;
  if Length(mFiles) = 0 then
  begin
    raise EMcpToolError.Create(TRequestTexts.NoProjectGiveFile);
  end;
  Result := AContext.Edit.FixFindings(TMcpRuleScope.Checking(AContext.Adapters.TextChecks,
    AContext.Workspace.Settings, AContext.Root), mFiles, mRules,
    TMcpArgs.OptionalString(AArguments, 'minConfidence'), DryRunOf(AArguments));
end;

procedure AddFixFindings(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('fix_findings', cTexts[TMcpEditingText.FixFindingsTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"rules":{"type":"array","items":{"type":"string"},' +
      '"description":%s},' +
      '"file":{"type":"string","description":%s},' +
      '"minConfidence":{"type":"string","enum":["medium","high"],"description":%s},' +
      '"dryRun":{"type":"boolean","default":true,"description":%s}},' +
      '"required":["rules"]}',
      [cTexts[TMcpEditingText.FixFindingsRules].Text,
      cTexts[TMcpEditingText.FixFindingsFile].Text,
      cTexts[TMcpEditingText.FixFindingsMinConfidence].Text,
      cTexts[TMcpEditingText.FixFindingsDryRun].Text]),
    ContextTool(AContext, ToolFixFindings), TMcpToolKind.Write);
end;

/// <summary>Formatregeln wie im Editor: format.* über .editorconfig über den Vorgaben.</summary>
function StyleFor(const AContext: TMcpToolContext; const AFileName: string): TFormatStyle;
begin
  Result := AContext.Edit.Formatting.StyleOf(AFileName, AContext.Workspace.SettingsOf(AFileName).Formatting);
end;

function ToolFormatCode(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFileName, mText: string;
  mStartLine, mEndLine: Integer;
  mLines: TMcpFormatLines;
  mStyle: TFormatStyle;
begin
  mFileName := AContext.Guard.Resolve(TMcpArgs.RequiredString(AArguments, 'file'));
  mLines := TMcpFormatLines.All;
  if AArguments.TryGetValue<Integer>('startLine', mStartLine) then
  begin
    if not AArguments.TryGetValue<Integer>('endLine', mEndLine) then
    begin
      mEndLine := mStartLine;
    end;
    if (mStartLine < 1) or (mEndLine < mStartLine) then
    begin
      raise EMcpToolError.Create(cTexts[TMcpEditingText.LineRange].Text);
    end;
    mLines := TMcpFormatLines.Range(mStartLine - 1, mEndLine - 1);
  end;
  mStyle := StyleFor(AContext, mFileName);
  if AArguments.TryGetValue<string>('text', mText) then
  begin
    Result := AContext.Edit.FormatCode(mStyle, mFileName, mText, mLines);
  end
  else
  begin
    Result := AContext.Edit.FormatCode(mStyle, mFileName, mLines, DryRunOf(AArguments));
  end;
end;

procedure AddFormatCode(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('format_code', cTexts[TMcpEditingText.FormatCodeTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"file":{"type":"string","description":%s},' +
      '"text":{"type":"string","description":%s},' +
      '"startLine":{"type":"integer","minimum":1,"description":%s},' +
      '"endLine":{"type":"integer","minimum":1,"description":%s},' +
      '"dryRun":{"type":"boolean","default":true,"description":%s}},' +
      '"required":["file"]}',
      [cTexts[TMcpEditingText.FormatCodeFile].Text,
      cTexts[TMcpEditingText.FormatCodeText].Text,
      cTexts[TMcpEditingText.FormatCodeStartLine].Text,
      cTexts[TMcpEditingText.FormatCodeEndLine].Text,
      cTexts[TMcpEditingText.FormatCodeDryRun].Text]),
    ContextTool(AContext, ToolFormatCode), TMcpToolKind.Write);
end;

function ToolExtractMethod(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mRequest: TMcpExtractRequest;
  mRefactoring: TRefactoringSettings;
begin
  mRequest := Default(TMcpExtractRequest);
  mRequest.FileName := AContext.Guard.Resolve(TMcpArgs.RequiredString(AArguments, 'file'));
  if not AArguments.TryGetValue<Integer>('startLine', mRequest.StartLine) then
  begin
    raise EMcpToolError.Create(TRequestTexts.Missing(['startLine']));
  end;
  if not AArguments.TryGetValue<Integer>('endLine', mRequest.EndLine) then
  begin
    mRequest.EndLine := mRequest.StartLine;
  end;
  mRefactoring := TRefactoringSection.From(AContext.Workspace.SettingsOf(mRequest.FileName));
  mRequest.Name := TMcpArgs.OptionalString(AArguments, 'name');
  if not AArguments.TryGetValue<Boolean>('replaceDuplicates', mRequest.ReplaceDuplicates) then
  begin
    mRequest.ReplaceDuplicates := mRefactoring.ExtractMethodDuplicates;
  end;
  mRequest.DryRun := DryRunOf(AArguments);
  mRequest.InlineVar := mRefactoring.InlineVar;
  mRequest.Style := StyleFor(AContext, mRequest.FileName);
  Result := TMcpExtractTools.ExtractMethod(AContext.Edit, mRequest);
end;

procedure AddExtractMethod(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('extract_method', cTexts[TMcpEditingText.ExtractMethodTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"file":{"type":"string","description":%s},' +
      '"startLine":{"type":"integer","minimum":1,"description":%s},' +
      '"endLine":{"type":"integer","minimum":1,"description":%s},' +
      '"name":{"type":"string","description":%s},' +
      '"replaceDuplicates":{"type":"boolean","description":%s},' +
      '"dryRun":{"type":"boolean","default":true,"description":%s}},' +
      '"required":["file","startLine"]}',
      [cTexts[TMcpEditingText.ExtractMethodFile].Text,
      cTexts[TMcpEditingText.ExtractMethodStartLine].Text,
      cTexts[TMcpEditingText.ExtractMethodEndLine].Text,
      cTexts[TMcpEditingText.ExtractMethodName].Text,
      cTexts[TMcpEditingText.ExtractMethodDuplicates].Text,
      cTexts[TMcpEditingText.ExtractMethodDryRun].Text]),
    ContextTool(AContext, ToolExtractMethod), TMcpToolKind.Write);
end;

/// <summary>Stelle bzw. Auswahl aus line/column und endLine/endColumn (ab 1), als Bereich ab 0.</summary>
function RangeOf(const AArguments: TJSONObject): TTextRange;
var
  mLine, mColumn, mEndLine, mEndColumn: Integer;
begin
  if not AArguments.TryGetValue<Integer>('line', mLine) or not AArguments.TryGetValue<Integer>('column', mColumn) then
  begin
    raise EMcpToolError.Create(TRequestTexts.Missing(['line', 'column']));
  end;
  if not AArguments.TryGetValue<Integer>('endLine', mEndLine) then
  begin
    mEndLine := mLine;
  end;
  if not AArguments.TryGetValue<Integer>('endColumn', mEndColumn) then
  begin
    mEndColumn := mColumn;
  end;
  if (mLine < 1) or (mColumn < 1) or (mEndLine < mLine) or ((mEndLine = mLine) and (mEndColumn < mColumn)) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpEditingText.RefactorPosition].Text);
  end;
  Result := TTextRange.Create(mLine - 1, mColumn - 1, mEndLine - 1, mEndColumn - 1);
end;

function ToolRefactor(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mRequest: TMcpRefactorRequest;
begin
  if AContext.Adapters.Refactor = nil then
  begin
    raise EMcpToolError.Create(cTexts[TMcpEditingText.RefactorNoHost].Text);
  end;
  mRequest := Default(TMcpRefactorRequest);
  mRequest.FileName := AContext.Guard.Resolve(TMcpArgs.RequiredString(AArguments, 'file'));
  mRequest.Range := RangeOf(AArguments);
  mRequest.Kind := TMcpArgs.OptionalString(AArguments, 'kind');
  mRequest.Title := TMcpArgs.OptionalString(AArguments, 'title');
  if AArguments.GetValue('args') is TJSONObject then
  begin
    mRequest.Args := TJSONObject(AArguments.GetValue('args'));
  end;
  mRequest.DryRun := DryRunOf(AArguments);
  mRequest.Json := SameText(TMcpArgs.OptionalString(AArguments, 'format'), 'json');
  AContext.Edit.Namespaces := AContext.Workspace.Namespaces;
  Result := TMcpRefactorSession.Run(AContext.Edit, AContext.Adapters.Refactor, mRequest);
end;

procedure AddRefactor(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('refactor', cTexts[TMcpEditingText.RefactorTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"file":{"type":"string","description":%s},' +
      '"line":{"type":"integer","minimum":1,"description":%s},' +
      '"column":{"type":"integer","minimum":1,"description":%s},' +
      '"endLine":{"type":"integer","minimum":1,"description":%s},' +
      '"endColumn":{"type":"integer","minimum":1,"description":%s},' +
      '"kind":{"type":"string","description":%s},' +
      '"title":{"type":"string","description":%s},' +
      '"args":{"type":"object","description":%s},' +
      '"dryRun":{"type":"boolean","default":true,"description":%s},' +
      '"format":{"type":"string","enum":["markdown","json"],"default":"markdown","description":%s}},' +
      '"required":["file","line","column"]}',
      [cTexts[TMcpEditingText.RefactorFile].Text,
      cTexts[TMcpEditingText.RefactorLine].Text,
      cTexts[TMcpEditingText.RefactorColumn].Text,
      cTexts[TMcpEditingText.RefactorEndLine].Text,
      cTexts[TMcpEditingText.RefactorEndColumn].Text,
      cTexts[TMcpEditingText.RefactorKind].Text,
      cTexts[TMcpEditingText.RefactorTitle].Text,
      cTexts[TMcpEditingText.RefactorArgs].Text,
      cTexts[TMcpEditingText.RefactorDryRun].Text,
      cTexts[TMcpEditingText.RefactorFormat].Text]),
    ContextTool(AContext, ToolRefactor), TMcpToolKind.Write);
end;

/// <summary>Geschützte Dateien (#2608) für die schreibenden Werkzeuge, bei jedem Aufruf aus den aktuellen
/// Einstellungen; eigene Routine, damit die anonyme Methode nur AWorkspace und AGuard einfängt. Ohne Gruppe (Tests) nichts
/// geschützt.</summary>
function ProtectedReportOf(const AWorkspace: IMcpWorkspace; AGuard: TMcpPathGuard): TMcpProtectedReport;
begin
  Result :=
    function(const AFileNames: TArray<string>; ADryRun: Boolean): string
    var
      mProtection: TMcpProtectedFiles;
    begin
      Result := '';
      if (AWorkspace = nil) or (AGuard = nil) then
      begin
        Exit;
      end;
      mProtection := TMcpProtectedFiles.Create(AGuard.Root, AWorkspace.Settings.AssistantProtected);
      try
        Result := mProtection.Report(AFileNames, ADryRun);
      finally
        mProtection.Free;
      end;
    end;
end;

/// <summary>Befunde wie get_diagnostics (#2603): Regeln und overrides für den Pfad relativ zu ARoot, mit Symbolen,
/// Include-Dateien und Index des Projekts aus AChecks. Ohne Gruppe oder Prüfung (Tests) keine.</summary>
function FindingsOf(const AWorkspace: IMcpWorkspace; const ARoot: string; const AChecks: IMcpTextChecks):
  TMcpFindingsFunc;
begin
  Result :=
    function(const AFileName, AText: string): TArray<TRuleFinding>
    begin
      Result := nil;
      if (AWorkspace = nil) or (AChecks = nil) then
      begin
        Exit;
      end;
      Result := AChecks.Check(AFileName, TTextNames.RelativeTo(ARoot, AFileName), AText,
        AWorkspace.Settings);
    end;
end;

/// <summary>mcp.reportFindingsAfterEdit, bei jedem Aufruf neu gelesen.</summary>
function ReportFindingsOf(const AWorkspace: IMcpWorkspace): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := (AWorkspace <> nil) and TMcpSettings.From(AWorkspace.Settings).ReportFindingsAfterEdit;
    end;
end;

function AfterWriteOf(const AEvaluation: IMcpEditEvaluation): TMcpAfterWrite;
begin
  Result :=
    function(const ATool: string; const ANames, AOldTexts, ANewTexts: TArray<string>): string
    begin
      Result := AEvaluation.Run(ATool, ANames, AOldTexts, ANewTexts);
    end;
end;

function LastEditOf(const AEvaluation: IMcpEditEvaluation): TFunc<string>;
begin
  Result :=
    function: string
    begin
      Result := AEvaluation.Last;
    end;
end;

/// <summary>Befunde nach dem Schreiben (#2603) und Ressource atlas://edits/last; beide halten dieselbe Auswertung.
/// </summary>
procedure AddEditFindings(const AContext: TMcpToolContext);
var
  mEvaluation: IMcpEditEvaluation;
begin
  mEvaluation := TMcpEditEvaluation.Create(AContext.Root, FindingsOf(AContext.Workspace, AContext.Root,
    AContext.Adapters.TextChecks), AContext.Reader(), ReportFindingsOf(AContext.Workspace));
  if AContext.Edit <> nil then
  begin
    AContext.Edit.AfterWrite := AfterWriteOf(mEvaluation);
  end;
  AContext.Server.AddResource('atlas://edits/last', cTexts[TMcpEditingText.EditsLastName].Text,
    cTexts[TMcpEditingText.EditsLastDescription].Text, 'text/plain', LastEditOf(mEvaluation));
end;

procedure RegisterEditingTools(const AContext: TMcpToolContext);
begin
  if AContext.Edit <> nil then
  begin
    AContext.Edit.ProtectedReport := ProtectedReportOf(AContext.Workspace, AContext.Guard);
  end;
  AddEditFindings(AContext);
  AddRenameSymbol(AContext);
  AddApplyCodeAction(AContext);
  AddFixFindings(AContext);
  AddFormatCode(AContext);
  AddExtractMethod(AContext);
  AddRefactor(AContext);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.Editing', cTexts);

end.
