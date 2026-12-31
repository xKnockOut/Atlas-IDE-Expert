/// <summary>MCP-Werkzeug get_merge_risks.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), Werkzeug get_merge_risks (#3637): Fehler finden, die erst beim
/// Zusammenführen zweier Branches entstehen, ohne Textkonflikt. Der Host führt probeweise mit git merge-tree
/// zusammen, ohne Arbeitskopie, Index oder Branches anzufassen; jeder Stand wird über eine Kopie des Index geprüft
/// (Mcp.Internals.MergeRiskCheck).</remarks>
unit Mcp.Internals.Tools.MergeRisks;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>get_merge_risks (#3637).</summary>
procedure RegisterMergeRisksTool(const AContext: TMcpToolContext);

implementation

uses
  Atlas.Text.Json,
  System.SysUtils,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Mcp.Contract.Errors,
  Mcp.Internals.Server,
  Mcp.Internals.RuleScope,
  Mcp.Contract.MergeRisks,
  Mcp.Internals.MergeRiskCheck,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  /// <summary>Beschreibung des Werkzeugs und seiner Parameter, Meldungen.</summary>
  TMcpMergeRisksText = (Tool, Target, Branch, Depth, Format, DepthRange);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpMergeRisksText] of TAtlasText = (
    (De: 'Findet Fehler, die erst beim Zusammenführen zweier Branches entstehen, ohne Textkonflikt (#3637): führt ' +
    'den Branch probeweise mit dem Ziel zusammen (git merge-tree --write-tree, Git ab 2.38; Arbeitskopie, Index und ' +
    'Branches bleiben unberührt) und prüft die Units, die eine der beiden Seiten seit dem Abzweig geändert hat, und ' +
    'ihre Nutzer auf nicht auflösbare Namen und mit den Compiler-Regeln (Aufrufe, Typen, Signaturen), je auf ' +
    'beiden Spitzen und im zusammengeführten Stand. Gemeldet wird nur, was auf keiner Spitze allein auftritt (z. B. ' +
    'auf dem Ziel umbenannt oder mit neuer Signatur, im Branch neu verwendet), mit dem ' +
    'Commit der Gegenseite, der den Namen geändert hat. Textkonflikte werden genannt, ihre Units nicht geprüft. ' +
    'Ohne die RTL im Index nur die Textkonflikte.';
    En: 'Finds errors that only arise when two branches are merged, without a text conflict (#3637): merges the ' +
    'branch into the target on trial (git merge-tree --write-tree, Git 2.38 or later; working copy, index and ' +
    'branches stay untouched) and checks the units changed on either side since the branch point and their users ' +
    'for names that do not resolve and with the compiler rules (calls, types, signatures), on both tips and in the ' +
    'merged state. Only what occurs on neither tip alone is reported (e.g. renamed or given a new signature on the ' +
    'target, newly used in the branch), with the commit of the other side that ' +
    'changed the name. Text conflicts are named, their units are not checked. Without the RTL in the index only ' +
    'the text conflicts.'),
    (De: 'Ziel der Zusammenführung (Branch, Tag, Commit); leer = Hauptbranch des Projekts aus .atlas bzw. ' +
    'vcs.projects, sonst origin/HEAD, origin/main, origin/master, main oder master';
    En: 'Target of the merge (branch, tag, commit); empty = main branch of the project from .atlas or ' +
    'vcs.projects, else origin/HEAD, origin/main, origin/master, main or master'),
    (De: 'Eigener Branch; leer = aktueller Branch'; En: 'Own branch; empty = current branch'),
    (De: 'Ebenen der Nutzer geänderter Units, die mitgeprüft werden (0 bis 3, Vorgabe 1)';
    En: 'Levels of users of changed units that are checked as well (0 to 3, default 1)'),
    (De: 'markdown (Vorgabe) oder json mit denselben Angaben'; En: 'markdown (default) or json with the same fields'),
    (De: '"%s" muss eine Zahl von %d bis %d sein'; En: '"%s" must be a number from %d to %d'));

  cDefaultDepth = 1;
  cMaxDepth = 3;

/// <summary>Anfrage aus den Argumenten; EMcpToolError bei depth außerhalb des Bereichs oder unbekanntem Format.
/// </summary>
function QueryOf(const AContext: TMcpToolContext; const AArguments: TJSONObject): TMcpMergeRiskQuery;
begin
  Result := Default(TMcpMergeRiskQuery);
  Result.Root := AContext.Root;
  Result.Target := TJsonRead.TrimmedText(AArguments, 'target');
  Result.Branch := TJsonRead.TrimmedText(AArguments, 'branch');
  Result.Depth := TJsonRead.IntOr(AArguments, 'depth', cDefaultDepth);
  if (Result.Depth < 0) or (Result.Depth > cMaxDepth) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpMergeRisksText.DepthRange].Fmt(['depth', 0, cMaxDepth]));
  end;
  Result.Json := TextFormatOf(AArguments) = 'json';
  if Assigned(AContext.Workspace) then
  begin
    Result.Projects := AContext.Workspace.Settings.VcsProjects;
  end;
end;

/// <summary>Prüfregeln und Einstellungen für die Compiler-Regeln; ohne Prüfregeln oder Arbeitsbereich nur die
/// Namensprüfung.</summary>
function RuleScopeOf(const AContext: TMcpToolContext): TMcpRuleScope;
begin
  if Assigned(AContext.Adapters.TextChecks) and Assigned(AContext.Workspace) then
  begin
    Result := TMcpRuleScope.Checking(AContext.Adapters.TextChecks, AContext.Workspace.Settings, AContext.Root);
  end
  else
  begin
    Result := TMcpRuleScope.Checking(nil, TServerSettings.Default, AContext.Root);
  end;
end;

/// <summary>get_merge_risks: Bericht, bei einem Fehler des Laufs EMcpToolError.</summary>
function ToolGetMergeRisks(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFailed: Boolean;
begin
  if Assigned(AContext.Workspace) then
  begin
    AContext.Code.Namespaces := AContext.Workspace.Namespaces;
  end;
  Result := AContext.Adapters.MergeRisks.Run(QueryOf(AContext, AArguments),
    TMcpMergeRiskChecks.CheckOf(AContext.Code, AContext.Index, RuleScopeOf(AContext)), mFailed);
  if mFailed then
  begin
    raise EMcpToolError.Create(Result);
  end;
end;

procedure RegisterMergeRisksTool(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_merge_risks', cTexts[TMcpMergeRisksText.Tool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"target":{"type":"string","description":%s},' +
      '"branch":{"type":"string","description":%s},' +
      '"depth":{"type":"integer","minimum":0,"maximum":3,"description":%s},' +
      '"format":{"type":"string","enum":["markdown","json"],"description":%s}}}',
      [cTexts[TMcpMergeRisksText.Target].Text, cTexts[TMcpMergeRisksText.Branch].Text,
      cTexts[TMcpMergeRisksText.Depth].Text, cTexts[TMcpMergeRisksText.Format].Text]),
    ContextTool(AContext, ToolGetMergeRisks), TMcpToolKind.Process);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.MergeRisks', cTexts);

end.
