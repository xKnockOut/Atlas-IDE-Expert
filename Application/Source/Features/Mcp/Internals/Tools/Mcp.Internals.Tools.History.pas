/// <summary>MCP-Werkzeug get_symbol_history.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), Werkzeug get_symbol_history (#2641): Geschichte einer Routine oder
/// eines Typs aus Git bzw. SVN (vcs.provider), über Umbenennen und Verschieben (nur Git); statt eines Namens die
/// Zeilen einer Datei mit Pull Requests und Issues aus den Commit-Nachrichten (#2588). Zeitlimit
/// requestTimeoutMs und Abbruch über notifications/cancelled; ohne Versionsverwaltung ein Hinweis.
/// Werkzeug search_history (#2289): Commits, in denen ein Text dazukam oder verschwand (git log -S/-G), über die
/// Versionsverwaltung der Symbolgeschichte (ITextHistoryVcs); am Zeitlimit vcs.timeoutSeconds und nach einem Abbruch
/// das bisherige Ergebnis, ohne Git ein Hinweis.
/// </remarks>
unit Mcp.Internals.Tools.History;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>get_symbol_history (#2641).</summary>
procedure RegisterSymbolHistoryTool(const AContext: TMcpToolContext);
/// <summary>search_history (#2289).</summary>
procedure RegisterTextHistoryTool(const AContext: TMcpToolContext);

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments,
  Mcp.Internals.Server,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.History.Contract,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.History.Service,
  Atlas.Common.History.TextSearch,
  Atlas.Common.History.TextReport,
  Atlas.Common.Hotspots.Keys,
  Mcp.Internals.HistoryTools,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Localization.RequestTexts;

type
{$SCOPEDENUMS ON}
  TMcpHistoryText = (Tool, Name, Limit, FollowMoves, Format, NameMissing, LimitInvalid, TextTool, Text, Path, Mode,
    IgnoreCase, FirstParent, TextLimit, TextMissing, Outside, LinePath, Line, EndLine, LineInvalid);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpHistoryText] of TAtlasText = (
    (De: 'Geschichte einer Routine, Methode oder eines Typs (#2641): die Commits, die ihre Zeilen geändert haben ' +
    '(git log -L bzw. svn log --diff), je mit Datum, Kennung, Autor, Zeilen +n −m, erster Zeile der Nachricht ' +
    'und Issue-Kennungen. Mit Git folgt die Suche Umbenennungen und Verschiebungen in andere Units: Legt ein ' +
    'Commit das Symbol an, sucht Atlas im Stand davor einen fast gleichen Rumpf in den Dateien desselben Commits ' +
    'und geht dort weiter. Grenzen: limit, requestTimeoutMs und Abbruch; die Antwort nennt eine erreichte ' +
    'Grenze. Ergebnis je Stand gemerkt. Statt eines Namens: path mit line (und endLine) liefert die Commits ' +
    'dieser Zeilen (#2588) mit dem Pull Request aus der Nachricht (Merge-Commit oder "(#418)" am Ende des ' +
    'Titels) und den Issues, schließende (Closes/Fixes/Resolves) unter "closes".';
    En: 'History of a routine, method or type (#2641): the commits that changed its lines (git log -L or svn log ' +
    '--diff), each with date, id, author, lines +n −m, first line of the message and issue ids. With Git the ' +
    'search follows renames and moves into other units: if a commit introduces the symbol, Atlas looks for an ' +
    'almost identical body in the files of the same commit in the state before and continues there. Limits: ' +
    'limit, requestTimeoutMs and cancellation; the answer names a limit that was reached. Result remembered ' +
    'per state.' + ' Instead of a name: path with line (and endLine) gives the commits of these lines (#2588) with ' +
    'the pull request from the message (merge commit or "(#418)" at the end of the title) and the issues, ' +
    'closing ones (Closes/Fixes/Resolves) in "closes".'),
    (De: 'Routine, Methode oder Typ, z. B. TFoo.Bar, Bar oder Unit.TFoo'; En: 'Routine, method or type, e.g. ' +
    'TFoo.Bar, Bar or Unit.TFoo'),
    (De: 'Höchstzahl der Einträge; Vorgabe 20, höchstens 200'; En: 'Maximum number of entries; default 20, ' +
    'at most 200'),
    (De: 'Umbenennen und Verschieben folgen (nur Git); Vorgabe true'; En: 'Follow renames and moves (Git only); ' +
    'default true'),
    (De: 'markdown (Vorgabe) oder json'; En: 'markdown (default) or json'),
    (De: '"name" fehlt (oder "path" mit "line")'; En: '"name" is missing (or "path" with "line")'),
    (De: '"limit" ist eine ganze Zahl von 1 bis 200'; En: '"limit" is a whole number from 1 to 200'),
    (De: 'Suche im Verlauf (#2289): die Commits, in denen ein Text dazukam oder verschwand, neueste zuerst ' +
    '(git log -S, ganzes Wort über --pickaxe-regex, Regex über git log -G), je mit den Vorkommen +n / −m, ' +
    'Kennung, Datum, Autor und erster Zeile der Nachricht; über das ganze Repository auch die Dateien und ' +
    '"verschoben", wenn Vorkommen nur zwischen Dateien wandern. Dazu der jüngste Commit, der Vorkommen entfernt ' +
    'hat ("Zuletzt entfernt"). Endet die Suche vorher (limit, Zeitlimit vcs.timeoutSeconds, Abbruch), kommen die ' +
    'bisherigen Treffer mit der Zahl der geprüften Commits; ein flacher Klon wird genannt. Mit "path" folgt die ' +
    'Suche Umbenennungen der Datei. Nur Git.';
    En: 'Search in the history (#2289): the commits in which a text was added or disappeared, newest first ' +
    '(git log -S, whole word via --pickaxe-regex, regex via git log -G), each with the occurrences +n / −m, ' +
    'id, date, author and first line of the message; across the whole repository also the files and "moved" ' +
    'when occurrences only move between files. Plus the newest commit that removed occurrences ("Last ' +
    'removed"). If the search ends early (limit, time limit vcs.timeoutSeconds, cancellation), the answer has the ' +
    'hits so far and the number of commits checked; a shallow clone is named. With "path" the search follows ' +
    'renames of the file. Git only.'),
    (De: 'Suchtext (eine Zeile)'; En: 'Search text (one line)'),
    (De: 'Datei relativ zum Arbeitsordner oder absolut; leer = ganzes Repository'; En: 'File relative to the ' +
    'working folder or absolute; empty = whole repository'),
    (De: 'text (Vorgabe), word (ganzes Wort) oder regex (PCRE, je Zeile; ohne Vorausschau, benannte Gruppen, \p, ' +
    '\x und Schalter wie (?i))'; En: 'text (default), word (whole word) or regex (PCRE, per line; without ' +
    'lookaround, named groups, \p, \x and switches such as (?i))'),
    (De: 'Groß/klein nicht unterscheiden; Vorgabe false'; En: 'Ignore case; default false'),
    (De: 'Nur die erste Elternlinie: Merges zählen mit ihrem Unterschied zum Hauptzweig ("seit welchem Pull ' +
    'Request"), die Commits des Branchs fehlen; Vorgabe false'; En: 'First parent only: merges count with their ' +
    'diff to the main line ("since which pull request"), the commits of the branch are missing; default false'),
    (De: 'Höchstzahl der Commits; Vorgabe 50, höchstens 200'; En: 'Maximum number of commits; default 50, at ' +
    'most 200'),
    (De: '"text" fehlt oder hat mehr als eine Zeile'; En: '"text" is missing or has more than one line'),
    (De: '%s liegt nicht in der Arbeitskopie %s.'; En: '%s is not in the working copy %s.'),
    (De: 'Statt "name": Datei relativ zum Arbeitsordner oder absolut, mit "line"'; En: 'Instead of "name": file ' +
    'relative to the working folder or absolute, with "line"'),
    (De: 'Mit "path": Zeile (1-basiert, übernommener Stand: Git HEAD, SVN BASE)'; En: 'With "path": line ' +
    '(1-based, committed state: Git HEAD, SVN BASE)'),
    (De: 'Mit "path": letzte Zeile des Bereichs; Vorgabe "line"'; En: 'With "path": last line of the range; ' +
    'default "line"'),
    (De: '"line" ist eine Zeilennummer ab 1, "endLine" nicht kleiner als "line"'; En: '"line" is a line number ' +
    'from 1, "endLine" not less than "line"'));

/// <summary>"limit" aus AArguments (1 bis AMax), sonst ALimit unverändert; EMcpToolError mit AError außerhalb.
/// </summary>
procedure ReadLimit(const AArguments: TJSONObject; AMax: Integer; const AError: string; var ALimit: Integer);
begin
  if (AArguments <> nil) and (AArguments.GetValue('limit') <> nil) and
    (not AArguments.TryGetValue<Integer>('limit', ALimit) or (ALimit < 1) or (ALimit > AMax)) then
  begin
    raise EMcpToolError.Create(AError);
  end;
end;

/// <summary>"format": markdown (Vorgabe) oder json; EMcpToolError bei anderem Wert.</summary>
function JsonFormat(const AArguments: TJSONObject): Boolean;
var
  mFormat: string;
begin
  mFormat := TMcpArgs.OptionalString(AArguments, 'format');
  if (mFormat <> '') and not SameText(mFormat, 'markdown') and not SameText(mFormat, 'json') then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('format', ['markdown', 'json']));
  end;
  Result := SameText(mFormat, 'json');
end;

/// <summary>"line" und "endLine" (Vorgabe "line") aus AArguments; EMcpToolError ohne gültige Zeilen.</summary>
procedure ReadLines(const AArguments: TJSONObject; out AFirstLine, ALastLine: Integer);
begin
  if not AArguments.TryGetValue<Integer>('line', AFirstLine) or (AFirstLine < 1) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpHistoryText.LineInvalid].Text);
  end;
  ALastLine := AFirstLine;
  if (AArguments.GetValue('endLine') <> nil) and
    (not AArguments.TryGetValue<Integer>('endLine', ALastLine) or (ALastLine < AFirstLine)) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpHistoryText.LineInvalid].Text);
  end;
end;

/// <summary>Argumente von get_symbol_history: "name" oder "path" mit "line" (#2588); EMcpToolError bei
/// ungültigen.</summary>
function HistoryArgsOf(const AArguments: TJSONObject): TMcpHistoryArgs;
begin
  Result := TMcpHistoryArgs.Default;
  Result.Name := Trim(TMcpArgs.OptionalString(AArguments, 'name'));
  if Result.Name = '' then
  begin
    Result.Path := Trim(TMcpArgs.OptionalString(AArguments, 'path'));
    if Result.Path = '' then
    begin
      raise EMcpToolError.Create(cTexts[TMcpHistoryText.NameMissing].Text);
    end;
    ReadLines(AArguments, Result.FirstLine, Result.LastLine);
  end;
  ReadLimit(AArguments, TSymbolHistoryService.cMaxLimit, cTexts[TMcpHistoryText.LimitInvalid].Text, Result.Limit);
  if (AArguments <> nil) and not AArguments.TryGetValue<Boolean>('followMoves', Result.FollowMoves) then
  begin
    Result.FollowMoves := True;
  end;
  Result.Json := JsonFormat(AArguments);
end;

/// <summary>"mode": text (Vorgabe), word oder regex; EMcpToolError bei anderem Wert.</summary>
function TextModeOf(const AArguments: TJSONObject): TTextHistoryMode;
var
  mText: string;
  mMode: TTextHistoryMode;
begin
  mText := TMcpArgs.OptionalString(AArguments, 'mode');
  if mText = '' then
  begin
    Exit(TTextHistoryMode.Text);
  end;
  for mMode := Low(TTextHistoryMode) to High(TTextHistoryMode) do
  begin
    if SameText(mText, TTextHistoryReport.ModeKey(mMode)) then
    begin
      Exit(mMode);
    end;
  end;
  raise EMcpToolError.Create(TRequestTexts.Choice('mode', ['text', 'word', 'regex']));
end;

/// <summary>Anfrage von search_history ohne Pfad; AJson aus "format". EMcpToolError bei ungültigen Argumenten.
/// </summary>
function TextQueryOf(const AArguments: TJSONObject; out AJson: Boolean): TTextHistoryQuery;
var
  mRejection: string;
begin
  Result := Default(TTextHistoryQuery);
  Result.Text := TMcpArgs.OptionalString(AArguments, 'text');
  Result.Limit := TTextHistory.cDefaultLimit;
  ReadLimit(AArguments, TTextHistory.cMaxLimit, cTexts[TMcpHistoryText.LimitInvalid].Text, Result.Limit);
  if not TTextHistory.Valid(Result) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpHistoryText.TextMissing].Text);
  end;
  Result.Mode := TextModeOf(AArguments);
  mRejection := TTextHistory.Rejection(Result);
  if mRejection <> '' then
  begin
    raise EMcpToolError.Create(mRejection);
  end;
  Result.IgnoreCase := TJsonRead.Flag(AArguments, 'ignoreCase');
  Result.FirstParent := TJsonRead.Flag(AArguments, 'firstParent');
  AJson := JsonFormat(AArguments);
end;

function GetSymbolHistory(const AContext: TMcpToolContext; const AService: ISymbolHistoryService;
  const AArguments: TJSONObject): string;
var
  mSettings: TServerSettings;
  mArgs: TMcpHistoryArgs;
  mVcs: ISymbolHistoryVcs;
  mTools: TMcpHistoryTools;
  mError, mPath: string;
begin
  // Argumente zuerst: Ungültige Aufrufe enden, bevor Einstellungen oder Versionsverwaltung gelesen werden.
  mArgs := HistoryArgsOf(AArguments);
  mSettings := AContext.Workspace.Settings;
  mArgs.TimeoutMs := mSettings.RequestTimeoutMs;
  mArgs.Cancelled := TJsonRpcCurrentRequest.Cancelled();
  // Ohne Versionsverwaltung ein Hinweis statt eines Fehlers.
  if not AContext.Adapters.Vcs.SymbolHistory(AContext.Root, mSettings, mVcs, mError) then
  begin
    Exit(TMcpHistoryTools.NoVcs(mError));
  end;
  mPath := mArgs.Path;
  if (mPath <> '') and not TTextHistory.RepositoryPath(mVcs.Root, AContext.Root, mPath, mArgs.Path) then
  begin
    Exit(cTexts[TMcpHistoryText.Outside].Fmt([mPath, mVcs.Root]));
  end;
  mTools := TMcpHistoryTools.Create(AContext.Index, AService, AContext.Reader());
  try
    Result := mTools.Run(mVcs, mArgs);
  finally
    mTools.Free;
  end;
end;

/// <summary>Handler mit eigenem Dienst: Der Dienst merkt Ergebnisse je Stand und lebt so lange wie der Handler.
/// In eigener Routine, damit die anonyme Methode nur Kontext und Dienst einfängt.</summary>
function SymbolHistoryHandler(const AContext: TMcpToolContext): TMcpToolHandler;
var
  mContext: TMcpToolContext;
  mService: ISymbolHistoryService;
begin
  mContext := AContext;
  mService := TSymbolHistoryService.Create;
  Result :=
    function(const AArguments: TJSONObject): string
    begin
      Result := GetSymbolHistory(mContext, mService, AArguments);
    end;
end;

procedure RegisterSymbolHistoryTool(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_symbol_history', cTexts[TMcpHistoryText.Tool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"name":{"type":"string","description":%s},' +
      '"path":{"type":"string","description":%s},' +
      '"line":{"type":"integer","minimum":1,"description":%s},' +
      '"endLine":{"type":"integer","minimum":1,"description":%s},' +
      '"limit":{"type":"integer","minimum":1,"maximum":200,"description":%s},' +
      '"followMoves":{"type":"boolean","default":true,"description":%s},' +
      '"format":{"type":"string","enum":["markdown","json"],"description":%s}}}',
      [cTexts[TMcpHistoryText.Name].Text,
      cTexts[TMcpHistoryText.LinePath].Text,
      cTexts[TMcpHistoryText.Line].Text,
      cTexts[TMcpHistoryText.EndLine].Text,
      cTexts[TMcpHistoryText.Limit].Text,
      cTexts[TMcpHistoryText.FollowMoves].Text,
      cTexts[TMcpHistoryText.Format].Text]),
    SymbolHistoryHandler(AContext), TMcpToolKind.Process);
end;

function SearchHistory(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mQuery: TTextHistoryQuery;
  mJson: Boolean;
  mPath, mError: string;
  mVcs: ISymbolHistoryVcs;
  mTexts: ITextHistoryVcs;
begin
  // Argumente zuerst: Ungültige Aufrufe enden, bevor Einstellungen oder Versionsverwaltung gelesen werden.
  mQuery := TextQueryOf(AArguments, mJson);
  mQuery.Cancelled := TJsonRpcCurrentRequest.Cancelled();
  mPath := TMcpArgs.OptionalString(AArguments, 'path');
  if not AContext.Adapters.Vcs.SymbolHistory(AContext.Root, AContext.Workspace.Settings, mVcs, mError) then
  begin
    Exit(TTextHistoryReport.NoVcs(mQuery.Text, mError));
  end;
  if not Supports(mVcs, ITextHistoryVcs, mTexts) or (mVcs.Kind <> THotspotVcsKind.Git) then
  begin
    Exit(TTextHistoryReport.NoVcs(mQuery.Text, THotspots.KindName(mVcs.Kind)));
  end;
  if not TTextHistory.RepositoryPath(mVcs.Root, AContext.Root, mPath, mQuery.Path) then
  begin
    Exit(cTexts[TMcpHistoryText.Outside].Fmt([mPath, mVcs.Root]));
  end;
  Result := TTextHistoryReport.Answer(mTexts, mQuery, mJson);
end;

/// <summary>Handler von search_history; in eigener Routine, damit die anonyme Methode nur den Kontext einfängt.
/// </summary>
function TextHistoryHandler(const AContext: TMcpToolContext): TMcpToolHandler;
var
  mContext: TMcpToolContext;
begin
  mContext := AContext;
  Result :=
    function(const AArguments: TJSONObject): string
    begin
      Result := SearchHistory(mContext, AArguments);
    end;
end;

procedure RegisterTextHistoryTool(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('search_history', cTexts[TMcpHistoryText.TextTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"text":{"type":"string","description":%s},' +
      '"path":{"type":"string","description":%s},' +
      '"mode":{"type":"string","enum":["text","word","regex"],"description":%s},' +
      '"ignoreCase":{"type":"boolean","default":false,"description":%s},' +
      '"firstParent":{"type":"boolean","default":false,"description":%s},' +
      '"limit":{"type":"integer","minimum":1,"maximum":200,"description":%s},' +
      '"format":{"type":"string","enum":["markdown","json"],"description":%s}},' +
      '"required":["text"]}',
      [cTexts[TMcpHistoryText.Text].Text,
      cTexts[TMcpHistoryText.Path].Text,
      cTexts[TMcpHistoryText.Mode].Text,
      cTexts[TMcpHistoryText.IgnoreCase].Text,
      cTexts[TMcpHistoryText.FirstParent].Text,
      cTexts[TMcpHistoryText.TextLimit].Text,
      cTexts[TMcpHistoryText.Format].Text]),
    TextHistoryHandler(AContext), TMcpToolKind.Process);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.History', cTexts);

end.
