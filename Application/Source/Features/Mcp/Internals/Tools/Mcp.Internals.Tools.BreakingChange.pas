/// <summary>MCP-Werkzeug find_breaking_change.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), Werkzeug find_breaking_change (#4003): unter den lokalen Änderungen die
/// kleinste Menge suchen, die einen Test rot macht, in einer eigenen Arbeitskopie; mit dryRun nur zählen und
/// schätzen.</remarks>
unit Mcp.Internals.Tools.BreakingChange;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>find_breaking_change (#4003).</summary>
procedure RegisterBreakingChangeTool(const AContext: TMcpToolContext);

implementation

uses
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Localization.Texts,
  Mcp.Contract.BreakingChange,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments,
  Mcp.Internals.Server,
  Mcp.Internals.Tools.TestStates;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Unit.</summary>
  TMcpBreakingChangeText = (Tool, Test, Base, Project, MaxRuns, DryRun, Format);
{$SCOPEDENUMS OFF}

const
  /// <summary>Beschreibung des Werkzeugs und seiner Argumente.</summary>
  cTexts: array[TMcpBreakingChangeText] of TAtlasText = (
    (De: 'Sucht unter den lokalen, noch nicht eingecheckten Änderungen die kleinste Menge, die einen Test rot macht ' +
    '(#4003, Delta-Debugging nach Zeller). Für Commits gibt es find_breaking_commit. Die Änderungen seit base werden ' +
    'in Blöcke zerlegt; Blöcke, die nur zusammen übersetzen, bleiben zusammen, und was der Test laut Aufrufgraph ' +
    'nicht erreicht, bleibt stehen. In einer eigenen Arbeitskopie werden Blöcke zurückgenommen, das Testprojekt ' +
    'gebaut und nur dieser Test ausgeführt; die Dateien des Benutzers bleiben unberührt, die Arbeitskopie wird am ' +
    'Ende entfernt. Es zählen gespeicherte Dateien. Zuerst läuft der Test zweimal auf dem jetzigen Stand; ist er ' +
    'nicht stabil rot oder auch auf base rot, endet die Suche mit diesem Befund. Ergebnis: Datei, Zeile und ' +
    'Vergleich je Block, Läufe und Dauer. Mit dryRun nur Zahl der Blöcke und Bauten. Jeder Lauf baut einmal ' +
    '(Minuten).';
    En: 'Finds the smallest set of local, uncommitted changes that turns a test red (#4003, delta debugging by ' +
    'Zeller). For commits use find_breaking_commit. The changes since base are split into blocks; blocks that only ' +
    'compile together stay together, and what the test cannot reach in the call graph stays in place. In a separate ' +
    'working copy blocks are reverted, the test project is built and only this test runs; the files of the user ' +
    'stay untouched, the working copy is removed at the end. Saved files count. First the test runs twice in the ' +
    'current state; if it is not reliably red or also red on base, the search ends with that finding. Result: file, ' +
    'line and comparison for each block, runs and duration. With dryRun only the number of blocks and builds. Each ' +
    'run builds once (minutes).'),
    (De: 'Roter Test: Unit.Fixture.Methode oder Unit.Fixture'; En: 'Red test: Unit.Fixture.Method or Unit.Fixture'),
    (De: 'Ausgangsstand (Tag, Branch, Commit), auf dem der Test grün ist; leer = HEAD';
    En: 'Base (tag, branch, commit) where the test is green; empty = HEAD'),
    (De: 'Testprojekt (.dproj); leer = das Testprojekt des Arbeitsordners';
    En: 'Test project (.dproj); empty = the test project of the working folder'),
    (De: 'Höchstens so viele Läufe (Vorgabe 30, 1 bis 100)'; En: 'At most this many runs (default 30, 1 to 100)'),
    (De: 'Nur Blöcke zählen und die Zahl der Bauten schätzen, nichts bauen (Vorgabe false)';
    En: 'Only count the blocks and estimate the number of builds, build nothing (default false)'),
    (De: 'text (Vorgabe) oder json mit denselben Angaben'; En: 'text (default) or json with the same fields'));

  /// <summary>Vorgabe von maxRuns.</summary>
  cDefaultMaxRuns = 30;
  /// <summary>Größter Wert von maxRuns.</summary>
  cMaxMaxRuns = 100;

/// <summary>Anfrage aus den Argumenten; EMcpToolError bei fehlendem Test, maxRuns außerhalb des Bereichs, unbekanntem
/// Format oder (ohne dryRun) fehlendem Testprojekt.</summary>
function QueryOf(const AContext: TMcpToolContext; const AArguments: TJSONObject): TMcpBreakingChangeQuery;
var
  mCall: TMcpTestStateCall;
begin
  Result := Default(TMcpBreakingChangeQuery);
  Result.Root := AContext.Root;
  Result.Tests := TMcpTestStateCalls.TestsOf(AArguments, 'test');
  Result.Base := TMcpArgs.OptionalString(AArguments, 'base');
  Result.MaxRuns := TMcpTestStateCalls.CountOf(AArguments, 'maxRuns', cDefaultMaxRuns, cMaxMaxRuns);
  Result.DryRun := TJsonRead.FlagOr(AArguments, 'dryRun', False);
  Result.Json := TextFormatOf(AArguments) = 'json';
  mCall := TMcpTestStateCalls.Make(AContext, TMcpArgs.OptionalString(AArguments, 'project'), Result.DryRun);
  Result.Probe := mCall.Probe;
  Result.Cancelled := mCall.Cancelled;
  Result.Progress := mCall.Progress;
  Result.StepSeconds := mCall.StepSeconds;
end;

/// <summary>Führt find_breaking_change aus; EMcpToolError mit dem Text des Hosts bei einem Fehler des Laufs.</summary>
function ToolFindBreakingChange(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFailed: Boolean;
begin
  Result := AContext.Adapters.BreakingChanges.Run(QueryOf(AContext, AArguments), mFailed);
  if mFailed then
  begin
    raise EMcpToolError.Create(Result);
  end;
end;

procedure RegisterBreakingChangeTool(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('find_breaking_change', cTexts[TMcpBreakingChangeText.Tool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"test":{"type":"string","description":%s},' +
      '"base":{"type":"string","description":%s},' +
      '"project":{"type":"string","description":%s},' +
      '"maxRuns":{"type":"integer","description":%s},' +
      '"dryRun":{"type":"boolean","description":%s},' +
      '"format":{"type":"string","enum":["text","json"],"description":%s}},"required":["test"]}',
      [cTexts[TMcpBreakingChangeText.Test].Text, cTexts[TMcpBreakingChangeText.Base].Text,
      cTexts[TMcpBreakingChangeText.Project].Text, cTexts[TMcpBreakingChangeText.MaxRuns].Text,
      cTexts[TMcpBreakingChangeText.DryRun].Text, cTexts[TMcpBreakingChangeText.Format].Text]),
    ContextTool(AContext, ToolFindBreakingChange), TMcpToolKind.Process);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.BreakingChange', cTexts);

end.
