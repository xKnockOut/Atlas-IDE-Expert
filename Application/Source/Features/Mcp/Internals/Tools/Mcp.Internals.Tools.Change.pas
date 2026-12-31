/// <summary>MCP-Werkzeuge rund um Änderungen: betroffene Tests, Commit-Nachricht, Hotspots und weitere.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), Werkzeuge rund um Änderungen: betroffene Tests (#1353), auch zu
/// genannten Units (#4053), Vorschlag einer Commit-Nachricht (#2587), Hotspots aus Änderungshäufigkeit (#1354).
/// </remarks>
unit Mcp.Internals.Tools.Change;

interface

uses
  System.SysUtils,
  Mcp.Internals.Paths,
  Mcp.Internals.Tools.Context;

/// <summary>get_affected_tests (#1353): betroffene Tests der Änderungen gegenüber einer Basis oder (#4053) die
/// Testunits zu Units; das Ergebnis im Format json passt mit "run" direkt in run_tests.tests.</summary>
procedure RegisterAffectedTestsTool(const AContext: TMcpToolContext);
/// <summary>suggest_commit_message (#2587): Vorschlag einer Commit-Nachricht aus den nicht übertragenen
/// Änderungen.</summary>
procedure RegisterCommitMessageTool(const AContext: TMcpToolContext);
/// <summary>get_hotspots (#1354): derselbe Dienst wie atlas/hotspots und --hotspots.</summary>
procedure RegisterHotspotTools(const AContext: TMcpToolContext);

implementation

uses
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments,
  Mcp.Internals.Server,
  Mcp.Contract.AffectedTests,
  Mcp.Contract.CommitMessage,
  Atlas.Common.Hotspots.Service,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.Hotspots.Analysis,
  Atlas.Common.Hotspots.Report,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Localization.RequestTexts,
  Atlas.Text.Json,
  Atlas.Common.Architecture.Settings,
  Atlas.Common.Hotspots.Settings;

type
{$SCOPEDENUMS ON}
  TMcpChangeText = (GetAffectedTestsTool, GetAffectedTestsBase, GetAffectedTestsIncludeUncommitted,
    GetAffectedTestsDepth, GetAffectedTestsFormat, GetAffectedTestsUnits, UnitsOrBase, GetHotspotsTool,
    GetHotspotsLevel, GetHotspotsLimit,
    GetHotspotsMonths, GetHotspotsSection, GetHotspotsFormat, LimitInvalid, HotspotsOff,
    NoHotspots, SuggestCommitMessageTool, SuggestCommitMessageTitle, SuggestCommitMessageSplit);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpChangeText] of TAtlasText = (
    (De: 'Betroffene Tests einer Änderung (#1353): aus dem Unterschied zur Basis (Git oder SVN wie --changed) die ' +
    'geänderten Routinen, Typen und Konstanten bestimmen, ihre Auswirkungen bis zur Tiefe verfolgen (wie ' +
    'get_impact) und die DUnitX-Testmethoden nennen, die sie erreichen, je mit Grund. Sind mehr als 80 % ' +
    'einer Fixture betroffen, die ganze Fixture. "run" im Format json passt direkt in run_tests.tests; "all" ' +
    'heißt, dass alle Tests nötig sind (Grund in "reason"). Mit "units" statt einer Änderung (#4053) die ' +
    'Testunits, die diese Units direkt oder über uses einbinden (Uses-Graph wie get_unit_dependencies, ohne ' +
    'Versionsverwaltung); "fpclist" gibt sie als Zeilen für Tools/Linux/FpcTests.txt aus.';
    En: 'Affected tests of a change (#1353): from the difference to the base (Git or SVN like --changed) ' +
    'determine the changed routines, types and constants, follow their impact up to the depth (like ' +
    'get_impact) and name the DUnitX test methods that reach them, each with a reason. If more than 80 % of ' +
    'a fixture is affected, the whole fixture. "run" in format json fits directly into run_tests.tests; ' +
    '"all" means that all tests are needed (reason in "reason"). With "units" instead of a change (#4053) the ' +
    'test units that use these units directly or via uses (uses graph like get_unit_dependencies, without ' +
    'version control); "fpclist" outputs them as lines for Tools/Linux/FpcTests.txt.'),
    (De: 'Git-Ref (Merge-Base mit HEAD) bzw. SVN-Revision; leer = main bzw. BASE';
    En: 'Git ref (merge base with HEAD) or SVN revision; empty = main or BASE'),
    (De: 'Index, Arbeitsverzeichnis und neue Dateien mitzählen'; En: 'Count the index, working tree and new files'),
    (De: 'Ebenen; leer = tests.affectedDepth, mit units alle Ebenen der uses';
    En: 'Levels; empty = tests.affectedDepth, with units all levels of the uses'),
    (De: 'text (Vorgabe), json, dunitx (Argument --run:… für die Test-EXE) oder fpclist (Testunits je Zeile wie in ' +
    'Tools/Linux/FpcTests.txt, solche aus FpcTestsOffen.txt und ohne Eintrag in FpcTests.txt als Kommentar)';
    En: 'text (default), json, dunitx (argument --run:… for the test EXE) or fpclist (one test unit per line ' +
    'like Tools/Linux/FpcTests.txt, those from FpcTestsOffen.txt and without an entry in FpcTests.txt as comments)'),
    (De: 'Unit-Namen oder Pfade (relativ zum Arbeitsordner) statt base: Testunits, die sie einbinden';
    En: 'Unit names or paths (relative to the working folder) instead of base: test units that use them'),
    (De: '"units" und "base" schließen sich aus'; En: '"units" and "base" exclude each other'),
    (De: 'Hotspots (#1354): Units bzw. Methoden, die im Zeitraum oft geändert wurden und zugleich komplex sind ' +
    '(Wert = normierte Änderungen × normierte kognitive Komplexität), mit Änderungen, Autoren, Zeilen, Trend ' +
    'der Komplexität und letzter Änderung aus Git bzw. SVN (vcs.provider). Mit section "coupling" die ' +
    'Änderungskopplung: Dateien, die fast immer zusammen geändert werden, ohne uses-Kante zwischen ihnen. ' +
    'Zeitraum und Mindestzahl gemeinsamer Commits aus hotspots.* in atlas.json. Lesend.';
    En: 'Hotspots (#1354): units or methods that changed often in the period and are complex at the same time ' +
    '(score = normalized changes × normalized cognitive complexity), with changes, authors, lines, ' +
    'complexity trend and last change from Git or SVN (vcs.provider). With section "coupling" the change ' +
    'coupling: files that are almost always changed together without a uses edge between them. Period and ' +
    'minimum number of shared commits from hotspots.* in atlas.json. Read-only.'),
    (De: 'Ebene; Vorgabe unit'; En: 'Level; default unit'),
    (De: 'Länge der Liste; Vorgabe 20'; En: 'Length of the list; default 20'),
    (De: 'Zeitraum in Monaten; Vorgabe hotspots.months (12)'; En: 'Period in months; default hotspots.months (12)'),
    (De: 'Abschnitt; Vorgabe hotspots'; En: 'Section; default hotspots'),
    (De: 'text (Vorgabe), markdown oder json'; En: 'text (default), markdown or json'),
    (De: '"limit" ist eine ganze Zahl ab 1'; En: '"limit" is a whole number from 1'),
    (De: 'Hotspots sind ausgeschaltet (hotspots.enabled)'; En: 'Hotspots are turned off (hotspots.enabled)'),
    (De: 'Keine Hotspots: %s. Hotspots brauchen ein Git-Repository oder eine SVN-Arbeitskopie.';
    En: 'No hotspots: %s. Hotspots need a Git repository or an SVN working copy.'),
    (De: 'Vorschlag einer Commit-Nachricht (#2587) aus den nicht übertragenen Änderungen laut Git oder SVN ' +
    '(Index, Arbeitsverzeichnis und neue Dateien gegenüber dem letzten Commit bzw. BASE), ohne KI: erste ' +
    'Zeile der Titel (leer ohne "title"), darunter je Unit die neuen, geänderten und entfernten Klassen, ' +
    'Methoden und Routinen (Felder und Konstanten gezählt; Leerzeilen und reine Kommentaränderungen zählen ' +
    'nicht), eigene Zeilen für neue Einstellungen (x-key in *.schema.json), neue Tests und ' +
    'Changelog-Fragmente (changelog.d). Lesend.';
    En: 'Suggests a commit message (#2587) from the uncommitted changes according to Git or SVN (index, ' +
    'working tree and new files compared with the last commit or BASE), without AI: first line the title ' +
    '(empty without "title"), below it per unit the new, changed and removed classes, methods and routines ' +
    '(fields and constants counted; blank lines and comment-only changes do not count), own lines for new ' +
    'settings (x-key in *.schema.json), new tests and changelog fragments (changelog.d). Read-only.'),
    (De: 'Erste Zeile, z. B. Titel des aktuellen Issues samt Kennung; leer = zum Ausfüllen';
    En: 'First line, e.g. title of the current issue with its key; empty = to be filled in'),
    (De: 'true: statt einer Nachricht eine Aufteilung in Commits vorschlagen (#2589): Umbenennungen über ' +
    'Dateien, gekoppelte Änderungen samt Tests, Doku und Changelog, reine Formatierung; je Commit Grund, ' +
    'Blöcke und Nachricht. Übernommen wird nichts; title gilt dann nicht';
    En: 'true: suggest a split into commits instead of one message (#2589): renames across files, coupled ' +
    'changes with their tests, docs and changelog, formatting only; per commit reason, blocks and message. ' +
    'Nothing is committed; title does not apply then'));

/// <summary>Basis, includeUncommitted (Vorgabe True), Tiefe, Format und Units aus den Argumenten von
/// get_affected_tests; units und base zusammen sind ein Fehler.</summary>
function AffectedQueryOf(const ARoot: string; const AArguments: TJSONObject): TMcpAffectedQuery;
begin
  Result := Default(TMcpAffectedQuery);
  Result.Root := ARoot;
  Result.Base := TMcpArgs.OptionalString(AArguments, 'base');
  if (AArguments = nil) or not AArguments.TryGetValue<Boolean>('includeUncommitted', Result.IncludeUncommitted) then
  begin
    Result.IncludeUncommitted := True;
  end;
  if (AArguments = nil) or not AArguments.TryGetValue<Integer>('depth', Result.Depth) then
  begin
    Result.Depth := 0;
  end;
  Result.Format := TMcpArgs.OptionalString(AArguments, 'format');
  if AArguments <> nil then
  begin
    Result.Units := TJsonRead.Strings(AArguments, 'units');
  end;
  if (Result.Units <> nil) and (Result.Base <> '') then
  begin
    raise EMcpToolError.Create(cTexts[TMcpChangeText.UnitsOrBase].Text);
  end;
end;

function ToolGetAffectedTests(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mError: string;
begin
  if not AContext.Adapters.AffectedTests.Report(AffectedQueryOf(AContext.Root, AArguments), Result, mError) then
  begin
    raise EMcpToolError.Create(mError);
  end;
end;

procedure AddGetAffectedTests(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_affected_tests', cTexts[TMcpChangeText.GetAffectedTestsTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"base":{"type":"string","description":%s},' +
      '"units":{"type":"array","items":{"type":"string"},"description":%s},' +
      '"includeUncommitted":{"type":"boolean","default":true,"description":%s},' +
      '"depth":{"type":"integer","minimum":1,"maximum":5,"description":%s},' +
      '"format":{"type":"string","enum":["text","json","dunitx","fpclist"],"description":%s}}}',
      [cTexts[TMcpChangeText.GetAffectedTestsBase].Text,
      cTexts[TMcpChangeText.GetAffectedTestsUnits].Text,
      cTexts[TMcpChangeText.GetAffectedTestsIncludeUncommitted].Text,
      cTexts[TMcpChangeText.GetAffectedTestsDepth].Text,
      cTexts[TMcpChangeText.GetAffectedTestsFormat].Text]),
    ContextTool(AContext, ToolGetAffectedTests), TMcpToolKind.Process);
end;


/// <summary>get_affected_tests (#1353): betroffene Tests der Änderungen gegenüber einer Basis oder (#4053) die
/// Testunits zu Units; das Ergebnis im Format json passt mit "run" direkt in run_tests.tests.</summary>
procedure RegisterAffectedTestsTool(const AContext: TMcpToolContext);
begin
  AddGetAffectedTests(AContext);
end;

function ToolSuggestCommitMessage(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mQuery: TMcpCommitMessageQuery;
  mError: string;
begin
  mQuery := Default(TMcpCommitMessageQuery);
  mQuery.Root := AContext.Root;
  mQuery.Title := TMcpArgs.OptionalString(AArguments, 'title');
  if (AArguments = nil) or not AArguments.TryGetValue<Boolean>('split', mQuery.Split) then
  begin
    mQuery.Split := False;
  end;
  if not AContext.Adapters.CommitMessage.Suggest(mQuery, Result, mError) then
  begin
    raise EMcpToolError.Create(mError);
  end;
end;

/// <summary>suggest_commit_message (#2587): Vorschlag einer Commit-Nachricht aus den nicht übertragenen
/// Änderungen.</summary>
procedure RegisterCommitMessageTool(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('suggest_commit_message', cTexts[TMcpChangeText.SuggestCommitMessageTool].Text,
    SchemaWith('{"type":"object","properties":{"title":{"type":"string","description":%s},' +
      '"split":{"type":"boolean","description":%s}}}', [cTexts[TMcpChangeText.SuggestCommitMessageTitle].Text,
      cTexts[TMcpChangeText.SuggestCommitMessageSplit].Text]),
    ContextTool(AContext, ToolSuggestCommitMessage), TMcpToolKind.Process);
end;
/// <summary>Format von get_hotspots: text, markdown oder json ('' = text).</summary>
function HotspotFormatOf(const AArguments: TJSONObject): string;
begin
  Result := TMcpArgs.OptionalString(AArguments, 'format');
  if (Result <> '') and not SameText(Result, 'text') and not SameText(Result, 'markdown') and
    not SameText(Result, 'json') then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('format', ['text', 'markdown', 'json']));
  end;
end;

/// <summary>Höchstzahl der Einträge aus limit (Vorgabe THotspotReport.cTextLimit).</summary>
function HotspotLimitOf(const AArguments: TJSONObject): Integer;
begin
  if not AArguments.TryGetValue<Integer>('limit', Result) then
  begin
    Result := THotspotReport.cTextLimit;
  end;
  if Result < 1 then
  begin
    raise EMcpToolError.Create(cTexts[TMcpChangeText.LimitInvalid].Text);
  end;
end;

/// <summary>Anfrage aus Einstellungen und Argumenten; Umfang wie get_architecture (architecture.scope).</summary>
function HotspotRequestOf(const AContext: TMcpToolContext; const ASettings: TServerSettings;
  const AArguments: TJSONObject): THotspotRequest;
var
  mError: string;
begin
  Result := THotspotRequest.FromSettings(ASettings);
  if not THotspotReport.ApplyOptions(AArguments, Result, mError) then
  begin
    raise EMcpToolError.Create(mError);
  end;
  Result.Title := ExtractFileName(AContext.Root);
  Result.Root := AContext.Root;
  Result.Namespaces := AContext.Workspace.Namespaces;
  if TArchitectureSettings.From(ASettings).Scope = 'project' then
  begin
    Result.Files := AContext.Workspace.ProjectFiles;
  end
  else
  begin
    Result.Files := AContext.Workspace.AllFiles;
  end;
  if Length(Result.Files) = 0 then
  begin
    raise EMcpToolError.Create(TRequestTexts.NoProject);
  end;
end;

/// <summary>Bericht im gewünschten Format; der Text kürzt selbst und nennt die Gesamtzahl ("20 von 431").</summary>
function HotspotText(const AResult: THotspotResult; const AFormat: string; ASection: THotspotSection;
  ALimit: Integer): string;
begin
  if SameText(AFormat, 'json') then
  begin
    Result := THotspotReport.Json(THotspotReport.Limited(AResult, ALimit));
  end
  else if SameText(AFormat, 'markdown') then
  begin
    Result := THotspotReport.Markdown(THotspotReport.Limited(AResult, ALimit));
  end
  else
  begin
    Result := THotspotReport.Text(AResult, ASection, ALimit);
  end;
end;

function ToolGetHotspots(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mSettings: TServerSettings;
  mRequest: THotspotRequest;
  mResult: THotspotResult;
  mSection: THotspotSection;
  mVcs: IHotspotVcs;
  mFormat, mError: string;
  mLimit: Integer;
begin
  mSettings := AContext.Workspace.Settings;
  if not THotspotSettings.From(mSettings).Enabled then
  begin
    raise EMcpToolError.Create(cTexts[TMcpChangeText.HotspotsOff].Text);
  end;
  if not THotspotReport.ParseSection(TMcpArgs.OptionalString(AArguments, 'section'), mSection) then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('section', ['hotspots', 'coupling']));
  end;
  mFormat := HotspotFormatOf(AArguments);
  mLimit := HotspotLimitOf(AArguments);
  mRequest := HotspotRequestOf(AContext, mSettings, AArguments);
  // Ohne Versionsverwaltung ein Hinweis statt einer leeren Liste.
  if not AContext.Adapters.Vcs.Hotspots(AContext.Root, mSettings, mVcs, mError) then
  begin
    Exit(cTexts[TMcpChangeText.NoHotspots].Fmt([mError]));
  end;
  try
    mResult := AContext.Hotspots.Analyze(mRequest, mVcs);
  except
    on E: EHotspots do
      Exception.RaiseOuterException(EMcpToolError.Create(E.Message));
  end;
  Result := HotspotText(mResult, mFormat, mSection, mLimit);
end;

procedure AddGetHotspots(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_hotspots', cTexts[TMcpChangeText.GetHotspotsTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"level":{"type":"string","enum":["unit","method"],"description":%s},' +
      '"limit":{"type":"integer","minimum":1,"description":%s},' +
      '"months":{"type":"integer","minimum":1,"maximum":60,"description":%s},' +
      '"section":{"type":"string","enum":["hotspots","coupling"],"description":%s},' +
      '"format":{"type":"string","enum":["text","markdown","json"],"description":%s}}}',
      [cTexts[TMcpChangeText.GetHotspotsLevel].Text,
      cTexts[TMcpChangeText.GetHotspotsLimit].Text,
      cTexts[TMcpChangeText.GetHotspotsMonths].Text,
      cTexts[TMcpChangeText.GetHotspotsSection].Text,
      cTexts[TMcpChangeText.GetHotspotsFormat].Text]),
    ContextTool(AContext, ToolGetHotspots));
end;


/// <summary>get_hotspots (#1354): derselbe Dienst wie atlas/hotspots und --hotspots.</summary>
procedure RegisterHotspotTools(const AContext: TMcpToolContext);
begin
  AddGetHotspots(AContext);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.Change', cTexts);

end.
