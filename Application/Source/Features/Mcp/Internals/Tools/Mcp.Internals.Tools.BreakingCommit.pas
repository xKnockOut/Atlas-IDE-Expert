/// <summary>MCP-Werkzeug find_breaking_commit.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), Werkzeug find_breaking_commit (#3932): den Commit suchen, der einen
/// Test rot gemacht hat, durch Halbierung über die Commits zwischen einem guten und einem schlechten Stand in einem
/// eigenen Worktree; mit dryRun nur zählen und schätzen.</remarks>
unit Mcp.Internals.Tools.BreakingCommit;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>find_breaking_commit (#3932).</summary>
procedure RegisterBreakingCommitTool(const AContext: TMcpToolContext);

implementation

uses
  Atlas.Text.Json,
  System.SysUtils,
  System.JSON,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments,
  Mcp.Internals.Server,
  Mcp.Contract.BreakingCommit,
  Mcp.Internals.Tools.TestStates,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Unit.</summary>
  TMcpBreakingCommitText = (Tool, Tests, Good, Bad, Project, MaxSteps, DryRun, Format);
{$SCOPEDENUMS OFF}

const
  /// <summary>Beschreibung des Werkzeugs und seiner Argumente.</summary>
  cTexts: array[TMcpBreakingCommitText] of TAtlasText = (
    (De: 'Sucht den Commit, der einen Test rot gemacht hat (#3932): Halbierung wie git bisect über die Commits ' +
    'zwischen einem guten und einem schlechten Stand, in einem eigenen Worktree (der Arbeitsstand bleibt ' +
    'unberührt, der Worktree wird am Ende entfernt). Zuerst kommen nur Commits in Frage, die Quelltext ändern; ' +
    'die übrigen prüft die Suche nur, soweit sie zwischen dem letzten guten und dem ersten roten liegen. ' +
    'Je Stand wird das Testprojekt gebaut und nur die gewählten Tests laufen; baut ' +
    'ein Stand nicht, gilt er als übersprungen. Ist der Test schon auf good rot, bricht die Suche mit „nicht ' +
    'nachstellbar“ ab. Ergebnis: Commit, Titel, PR-Nummer, Schritte mit Ergebnis und Dauer. Mit dryRun nur ' +
    'Anzahl der Commits und geschätzte Zahl der Bauten. Jeder Schritt baut einmal (Minuten).';
    En: 'Finds the commit that turned a test red (#3932): bisection like git bisect over the commits between a ' +
    'good and a bad state, in a separate worktree (the working copy stays untouched, the worktree is removed at ' +
    'the end). At first only commits that change source code are candidates; the others are only checked if they ' +
    'lie between the last good and the first red one. For each state the ' +
    'test project is built and only the chosen tests run; a state that does not build counts as skipped. If the ' +
    'test is already red on good, the search stops as "not reproducible". Result: commit, title, PR number, ' +
    'steps with outcome and duration. With dryRun only the number of commits and the estimated number of ' +
    'builds. Each step builds once (minutes).'),
    (De: 'Testnamen: Unit.Fixture.Methode oder Unit.Fixture, einer oder mehrere';
    En: 'Test names: Unit.Fixture.Method or Unit.Fixture, one or more'),
    (De: 'Guter Stand (Tag, Branch, Commit), auf dem der Test grün ist; leer = letztes Tag vor bad';
    En: 'Good state (tag, branch, commit) where the test is green; empty = last tag before bad'),
    (De: 'Schlechter Stand, auf dem der Test rot ist; leer = HEAD'; En: 'Bad state where the test is red; empty = HEAD'),
    (De: 'Testprojekt (.dproj); leer = das Testprojekt des Arbeitsordners';
    En: 'Test project (.dproj); empty = the test project of the working folder'),
    (De: 'Höchstens so viele Halbierungsschritte (Vorgabe 20, 1 bis 50)';
    En: 'At most this many bisection steps (default 20, 1 to 50)'),
    (De: 'Nur Commits zählen und die Zahl der Bauten schätzen, nichts bauen (Vorgabe false)';
    En: 'Only count the commits and estimate the number of builds, build nothing (default false)'),
    (De: 'text (Vorgabe) oder json mit denselben Angaben'; En: 'text (default) or json with the same fields'));

  /// <summary>Vorgabe für maxSteps.</summary>
  cDefaultMaxSteps = 20;
  /// <summary>Größter Wert für maxSteps.</summary>
  cMaxMaxSteps = 50;

/// <summary>Anfrage aus den Argumenten; EMcpToolError bei fehlenden Tests, maxSteps außerhalb des Bereichs,
/// unbekanntem Format oder (ohne dryRun) fehlendem Testprojekt.</summary>
function QueryOf(const AContext: TMcpToolContext; const AArguments: TJSONObject): TMcpBreakingCommitQuery;
var
  mCall: TMcpTestStateCall;
begin
  Result := Default(TMcpBreakingCommitQuery);
  Result.Root := AContext.Root;
  Result.Tests := TMcpTestStateCalls.TestsOf(AArguments, 'tests');
  Result.Good := TMcpArgs.OptionalString(AArguments, 'good');
  Result.Bad := TMcpArgs.OptionalString(AArguments, 'bad');
  Result.Project := TMcpArgs.OptionalString(AArguments, 'project');
  Result.MaxSteps := TMcpTestStateCalls.CountOf(AArguments, 'maxSteps', cDefaultMaxSteps, cMaxMaxSteps);
  Result.DryRun := TJsonRead.FlagOr(AArguments, 'dryRun', False);
  Result.Json := TextFormatOf(AArguments) = 'json';
  mCall := TMcpTestStateCalls.Make(AContext, Result.Project, Result.DryRun);
  Result.Probe := mCall.Probe;
  Result.Cancelled := mCall.Cancelled;
  Result.Progress := mCall.Progress;
  Result.StepSeconds := mCall.StepSeconds;
end;

/// <summary>Führt find_breaking_commit aus.</summary>
function ToolFindBreakingCommit(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFailed: Boolean;
begin
  Result := AContext.Adapters.BreakingCommits.Run(QueryOf(AContext, AArguments), mFailed);
  if mFailed then
  begin
    raise EMcpToolError.Create(Result);
  end;
end;

procedure RegisterBreakingCommitTool(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('find_breaking_commit', cTexts[TMcpBreakingCommitText.Tool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"tests":{"type":"array","items":{"type":"string"},"description":%s},' +
      '"good":{"type":"string","description":%s},' +
      '"bad":{"type":"string","description":%s},' +
      '"project":{"type":"string","description":%s},' +
      '"maxSteps":{"type":"integer","description":%s},' +
      '"dryRun":{"type":"boolean","description":%s},' +
      '"format":{"type":"string","enum":["text","json"],"description":%s}},"required":["tests"]}',
      [cTexts[TMcpBreakingCommitText.Tests].Text, cTexts[TMcpBreakingCommitText.Good].Text,
      cTexts[TMcpBreakingCommitText.Bad].Text, cTexts[TMcpBreakingCommitText.Project].Text,
      cTexts[TMcpBreakingCommitText.MaxSteps].Text, cTexts[TMcpBreakingCommitText.DryRun].Text,
      cTexts[TMcpBreakingCommitText.Format].Text]),
    ContextTool(AContext, ToolFindBreakingCommit), TMcpToolKind.Process);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.BreakingCommit', cTexts);

end.
