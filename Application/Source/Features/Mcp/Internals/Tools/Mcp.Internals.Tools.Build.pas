/// <summary>MCP-Werkzeuge für Builds in der IDE und das Profil.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), Werkzeuge für Builds in der IDE (get_last_build, build_project),
/// das Profil aus „Mit Profil ausführen“ (get_profile, #2057), die Erklärung von Compilermeldungen an ihrer
/// Stelle (explain_compiler_message, #2621) und die Regellücken eines Baus (find_rule_gaps, #3933).</remarks>
unit Mcp.Internals.Tools.Build;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>Meldet get_last_build an.</summary>
procedure AddGetLastBuild(const AContext: TMcpToolContext);
/// <summary>Meldet build_project an.</summary>
procedure AddBuildProject(const AContext: TMcpToolContext);
/// <summary>Meldet get_profile an.</summary>
procedure AddGetProfile(const AContext: TMcpToolContext);
/// <summary>Meldet explain_compiler_message an.</summary>
procedure AddExplainCompilerMessage(const AContext: TMcpToolContext);
/// <summary>Meldet find_rule_gaps an.</summary>
procedure AddFindRuleGaps(const AContext: TMcpToolContext);

implementation

uses
  System.SysUtils,
  System.DateUtils,
  // Inline-Funktionen von TJSONArray (H2443).
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments,
  Mcp.Internals.Server,
  Mcp.Internals.BuildTools,
  Mcp.Internals.ProfileTools,
  Atlas.Text.Json,
  Atlas.Text.Profile,
  Atlas.Common.Compiler.Contract.IdeBuild,
  Atlas.Common.Index.CacheDirectory,
  Mcp.Internals.CompilerMessageTools,
  Mcp.Internals.RuleGapTools,
  Mcp.Internals.RuleScope,
  Atlas.Common.Compiler.ExplainJson,
  Atlas.Common.Compiler.RuleGapReport,
  Mcp.Internals.IndexTools,
  Mcp.Internals.Paths,
  Atlas.Common.Compiler.TrapCatalog,
  Mcp.Internals.IdeConnection,
  Mcp.Internals.Tools.Question,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Compiler.Settings,
  Atlas.Common.DelphiVersions.BdsVersions,
  Atlas.Common.Documents.Contract;

type
{$SCOPEDENUMS ON}
  TMcpBuildText = (GetLastBuildTool, GetLastBuildProject, BuildProjectTool, BuildProjectProject, BuildProjectMode,
    BuildProjectConfiguration, BuildProjectPlatform, GetProfileTool, GetProfileTop, GetProfileUnit, GetProfileRun,
    GetProfileCompareWith, GetProfileFormat, GetProfileOwnCode, ExplainTool, ExplainCode, ExplainMessage, ExplainFile,
    ExplainLine, ExplainColumn, ExplainMessages, ExplainDelphiVersion, ExplainFormat, RuleGapsTool, RuleGapsMessages,
    RuleGapsStore, RuleGapsDelphiVersion, RuleGapsFormat, RuleGapsStoreUnreadable);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpBuildText] of TAtlasText = (
    (De: 'Ergebnis des letzten Builds, den der Benutzer in der IDE gestartet hat: Erfolg, Art, Zeitpunkt, Dauer, ' +
    'Projekt, Konfiguration, Plattform und alle Compilermeldungen mit Datei, Zeile, Spalte, Code und Text. ' +
    'steps nennt den Ablauf (Programm beenden, Aufgaben, Prüfung vor dem Compile, Release-Wächter, Compile) mit ' +
    'Ergebnis und Dauer je Schritt; result cancelled mit reason heißt: Ein Schritt hat den Build vor dem Compile ' +
    'abgebrochen.';
    En: 'Result of the last build the user started in the IDE: success, kind, time, duration, project, ' +
    'configuration, platform and all compiler messages with file, line, column, code and text. steps lists the ' +
    'run (stop program, tasks, check before compile, release guard, compile) with result and duration per step; ' +
    'result cancelled with reason means a step cancelled the build before the compile.'),
    (De: 'Projekt (Name oder .dproj) zum Filtern; leer = letzter Build';
    En: 'Project (name or .dproj) to filter by; empty = last build'),
    (De: 'Baut ein Projekt in der laufenden RAD-Studio-IDE über das Atlas-Plugin (#261), auch ohne ' +
    'Kommandozeilen-Compiler (Starter Edition), und liefert Ergebnis und alle Compilermeldungen wie ' +
    'get_last_build. Das gebaute Projekt wird das aktive der Projektgruppe; ist es in keiner IDE offen, öffnet ' +
    'die IDE es nach mcp.openProjects (Vorgabe: Rückfrage). Ohne project baut es das aktive Projekt, wenn es ' +
    'unter dem Arbeitsordner liegt. Wartet bis zum Ende des Builds.';
    En: 'Builds a project in the running RAD Studio IDE through the Atlas plugin (#261), also without a ' +
    'command-line compiler (Starter Edition), and returns the result and all compiler messages like ' +
    'get_last_build. The built project becomes the active project of the group; if no IDE has it open, the IDE ' +
    'opens it according to mcp.openProjects (default: ask). Without project it builds the active project if it ' +
    'lies below the working folder. Waits until the build has finished.'),
    (De: 'Projekt (.dproj mit Pfad, Dateiname oder Name); leer = aktives Projekt der IDE';
    En: 'Project (.dproj with path, file name or name); empty = active project of the IDE'),
    (De: 'make: geänderte Units, build: alles neu, check: nur Syntax';
    En: 'make: changed units, build: everything, check: syntax only'),
    (De: 'z. B. Debug oder Release; leer = aktive Konfiguration';
    En: 'e.g. Debug or Release; empty = active configuration'),
    (De: 'z. B. Win32 oder Win64; leer = aktive Plattform'; En: 'e.g. Win32 or Win64; empty = active platform'),
    (De: 'Profil eines Laufs mit „Mit Profil ausführen“ in der IDE (#2057): die teuersten Methoden nach ' +
    'Eigenanteil (Proben, in denen sie gerade rechnete) und Gesamtanteil (irgendwo im Aufrufstapel) mit Datei ' +
    'und heißester Zeile; RTL und VCL zusammengefasst, solange ownCode an ist. Mit compareWith der Vergleich ' +
    'zweier Läufe. Gespeichert bleiben die letzten fünf Läufe. Lesend.';
    En: 'Profile of a run with "Run with profile" in the IDE (#2057): the most expensive methods by self share ' +
    '(samples in which they were computing) and total share (anywhere in the call stack) with file and hottest ' +
    'line; RTL and VCL summarized while ownCode is on. With compareWith the comparison of two runs. The last ' +
    'five runs are kept. Read-only.'),
    (De: 'Anzahl Methoden; Vorgabe 10, höchstens 100'; En: 'Number of methods; default 10, at most 100'),
    (De: 'Nur Methoden dieser Unit bzw. Datei (Teil des Namens)'; En: 'Only methods of this unit or file (part ' +
    'of the name)'),
    (De: 'Lauf: leer = neuester, 2 = zweitneuester, oder Dateiname'; En: 'Run: empty = newest, 2 = second newest, ' +
    'or file name'),
    (De: 'Zweiter Lauf zum Vergleich (wie run)'; En: 'Second run to compare with (like run)'),
    (De: 'text (Vorgabe) oder json'; En: 'text (default) or json'),
    (De: 'RTL, VCL und andere Bibliotheken zu ihrem Aufruf aus eigenem Code zusammenfassen; Vorgabe true';
    En: 'Summarize RTL, VCL and other libraries into their call from own code; default true'),
    (De: 'Erklärt Compilermeldungen an ihrer Stelle (#2621): je Meldung die allgemeine Erklärung (Name, Ursache, ' +
    'Beispiel), die passende bekannte Delphi-Falle mit dem Merkmal im Code (z. B. zwei gleich gebaute ' +
    'Methodenreferenztypen unter Delphi 12, TMonitor aus Vcl.Forms, Exit([...]), Units, die Free Pascal nicht ' +
    'verlangt), die Atlas-Regel, die das schon beim Tippen meldet, und eine Korrektur: als Diff, wenn sie sicher ' +
    'ist, sonst als Text. Mehrere Meldungen auf einmal über messages (z. B. aus build_project oder ' +
    'get_last_build); Folgefehler sind markiert. Ohne file und line nur die allgemeine Erklärung. Lesend.';
    En: 'Explains compiler messages at their place (#2621): for each message the general explanation (name, ' +
    'cause, example), the matching known Delphi pitfall with its mark in the code (e.g. two method reference ' +
    'types of the same shape under Delphi 12, TMonitor from Vcl.Forms, Exit([...]), units Free Pascal does not ' +
    'require), the Atlas rule that reports it while typing, and a fix: as a diff when it is safe, otherwise as ' +
    'text. Several messages at once via messages (e.g. from build_project or get_last_build); follow-up errors ' +
    'are marked. Without file and line only the general explanation. Read-only.'),
    (De: 'Meldungsnummer, z. B. E2010; leer = aus message'; En: 'Message number, e.g. E2010; empty = from message'),
    (De: 'Meldungstext, deutsch oder englisch'; En: 'Message text, German or English'),
    (De: 'Datei der Meldung (relativ zum Projekt oder absolut)';
    En: 'File of the message (relative to the project or absolute)'),
    (De: 'Zeile der Meldung (ab 1)'; En: 'Line of the message (from 1)'),
    (De: 'Spalte der Meldung (ab 1), optional'; En: 'Column of the message (from 1), optional'),
    (De: 'Mehrere Meldungen statt der Einzelfelder, je mit code, message, file, line, column';
    En: 'Several messages instead of the single fields, each with code, message, file, line, column'),
    (De: 'Delphi-Version für die DocWiki-Links, z. B. 12 oder 37.0; leer = delphiVersion aus atlas.json';
    En: 'Delphi version for the DocWiki links, e.g. 12 or 37.0; empty = delphiVersion from atlas.json'),
    (De: 'text (Vorgabe) oder json'; En: 'text (default) or json'),
    (De: 'Regellücken (#3933): vergleicht die Meldungen eines Delphi-Baus (messages, z. B. aus build_project oder ' +
    'get_last_build) mit den Befunden der Atlas-Prüfregeln an derselben Stelle und nennt die Meldungen ohne ' +
    'passenden Befund, je Code gruppiert. Zuordnung über Datei, Zeile (±2, auch die seit dem Build verschobene) ' +
    'und Code → Regel wie bei explain_compiler_message. Nicht als Lücke zählen Folgefehler, Meldungen ohne Datei ' +
    'oder außerhalb des Arbeitsordners und fehlende Units, Dateien oder Packages. Mit store kommen die gesammelten ' +
    'Lücken aus der Datei von --rule-gaps-store dazu (90 Tage); geschrieben wird nichts. format markdown liefert ' +
    'je Code einen Issue-Entwurf für eine neue Prüfregel. Lesend.';
    En: 'Rule gaps (#3933): compares the messages of a Delphi build (messages, e.g. from build_project or ' +
    'get_last_build) with the findings of the Atlas check rules at the same place and lists the messages ' +
    'without a matching finding, grouped by code. Matched by file, line (±2, also the line shifted since the ' +
    'build) and code → rule as in explain_compiler_message. Not counted as gaps: follow-up errors, messages ' +
    'without a file or outside the working folder and missing units, files or packages. With store the gaps ' +
    'collected in the file of --rule-gaps-store are added (90 days); nothing is written. format markdown gives ' +
    'an issue draft for a new check rule per code. Read-only.'),
    (De: 'Meldungen des Baus, je mit code, message, file (relativ zum Projekt oder absolut), line, column';
    En: 'Messages of the build, each with code, message, file (relative to the project or absolute), line, column'),
    (De: 'Speicher der Regellücken (Datei von --rule-gaps-store), relativ zum Projekt oder absolut';
    En: 'Store of the rule gaps (file of --rule-gaps-store), relative to the project or absolute'),
    (De: 'Delphi-Version des Baus für die neuen Lücken, z. B. 12; leer = delphiVersion aus atlas.json';
    En: 'Delphi version of the build for the new gaps, e.g. 12; empty = delphiVersion from atlas.json'),
    (De: 'text (Vorgabe), json (Format des Speichers) oder markdown (Issue-Entwurf je Code)';
    En: 'text (default), json (format of the store) or markdown (issue draft per code)'),
    (De: '%s ist kein lesbarer Speicher der Regellücken'; En: '%s is not a readable store of rule gaps'));

function ToolGetLastBuild(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mBuild: TIdeBuild;
begin
  if not TMcpBuildTools.LastBuild(AContext.Root, mBuild) then
  begin
    Exit(TMcpBuildTools.NoBuild(AContext.Root));
  end;
  Result := TMcpBuildTools.Report(mBuild, AContext.Root, TMcpArgs.OptionalString(AArguments, 'project'));
end;

procedure AddGetLastBuild(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_last_build', cTexts[TMcpBuildText.GetLastBuildTool].Text,
    TMcpArgs.StringSchema(['project'],
      [cTexts[TMcpBuildText.GetLastBuildProject].Text], 0),
    ContextTool(AContext, ToolGetLastBuild));
end;

function ToolBuildProject(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
begin
  Result := TMcpBuildTools.Report(TMcpIde.ForWorkspace(AContext.Adapters.Process,
    AContext.Workspace).BuildInIde(AContext.Root, TMcpArgs.OptionalString(AArguments, 'project'),
    TMcpArgs.OptionalString(AArguments, 'mode'), TMcpArgs.OptionalString(AArguments, 'configuration'),
    TMcpArgs.OptionalString(AArguments, 'platform'), IdeOpenOf(AContext)), AContext.Root, '');
end;

procedure AddBuildProject(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('build_project', cTexts[TMcpBuildText.BuildProjectTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"project":{"type":"string","description":%s},' +
      '"mode":{"type":"string","enum":["make","build","check"],"default":"make","description":%s},' +
      '"configuration":{"type":"string","description":%s},' +
      '"platform":{"type":"string","description":%s}}}',
      [cTexts[TMcpBuildText.BuildProjectProject].Text,
      cTexts[TMcpBuildText.BuildProjectMode].Text,
      cTexts[TMcpBuildText.BuildProjectConfiguration].Text,
      cTexts[TMcpBuildText.BuildProjectPlatform].Text]),
    ContextTool(AContext, ToolBuildProject), TMcpToolKind.Process);
end;

/// <summary>Gespeicherte Läufe unter AFolder, neueste zuerst; unlesbare Dateien bleiben weg.</summary>
function LoadProfileRuns(const AFolder: string): TArray<TMcpProfileRun>;
var
  mFile: string;
  mRun: TMcpProfileRun;
begin
  Result := nil;
  if not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;
  for mFile in TAtlasProfileStore.Newest(TDirectory.GetFiles(AFolder, TAtlasProfileStore.cPrefix + '*.json')) do
  begin
    mRun := Default(TMcpProfileRun);
    mRun.Name := ExtractFileName(mFile);
    if TAtlasProfileJson.TryParse(TFile.ReadAllText(mFile, TEncoding.UTF8), mRun.Profile) then
    begin
      Result := Result + [mRun];
    end;
  end;
end;

function ToolGetProfile(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFolder: string;
  mRuns: TArray<TMcpProfileRun>;
begin
  mFolder := TAtlasProfileStore.Folder(TIndexCacheDirectory.DefaultRoot);
  mRuns := LoadProfileRuns(mFolder);
  if Length(mRuns) = 0 then
  begin
    Exit(TMcpProfileTools.NoRuns(mFolder));
  end;
  Result := TMcpProfileTools.Report(mRuns, TMcpProfileRequest.FromArguments(AArguments));
end;

procedure AddGetProfile(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_profile', cTexts[TMcpBuildText.GetProfileTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"top":{"type":"integer","default":10,"description":%s},' +
      '"unit":{"type":"string","description":%s},' +
      '"run":{"type":"string","description":%s},' +
      '"compareWith":{"type":"string","description":%s},' +
      '"format":{"type":"string","enum":["text","json"],"default":"text","description":%s},' +
      '"ownCode":{"type":"boolean","default":true,"description":%s}}}',
      [cTexts[TMcpBuildText.GetProfileTop].Text,
      cTexts[TMcpBuildText.GetProfileUnit].Text,
      cTexts[TMcpBuildText.GetProfileRun].Text,
      cTexts[TMcpBuildText.GetProfileCompareWith].Text,
      cTexts[TMcpBuildText.GetProfileFormat].Text,
      cTexts[TMcpBuildText.GetProfileOwnCode].Text]),
    ContextTool(AContext, ToolGetProfile));
end;

/// <summary>Liest Dateien unter der Wurzel (relativ oder absolut); False für Dateien außerhalb, z. B. Meldungen zur
/// RTL.</summary>
function WorkspaceReader(const AContext: TMcpToolContext): TMcpReadText;
var
  mRoot: string;
  mReader: TDocumentReadText;
begin
  mRoot := AContext.Root;
  mReader := AContext.Reader();
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    var
      mPath: string;
    begin
      AText := '';
      mPath := AFileName;
      if not TPath.IsPathRooted(mPath) then
      begin
        mPath := TPath.Combine(mRoot, mPath);
      end;
      Result := TMcpPathGuard.Contains(mRoot, mPath) and mReader(TPath.GetFullPath(mPath), AText);
    end;
end;

/// <summary>Fallen des Projekts (compiler.trapCatalog, #2618) zu den Meldungen: Einstellung des Projekts der ersten
/// Datei, Pfad relativ zum Ordner der atlas.json (sonst zum Arbeitsordner).</summary>
function ProjectTrapsOf(const AContext: TMcpToolContext; const AMessages: TArray<TMcpCompilerMessage>):
  TProjectTrapCatalog;
var
  mFile: string;
  mMessage: TMcpCompilerMessage;
  mFolder: string;
begin
  mFile := '';
  for mMessage in AMessages do
  begin
    if mMessage.FileName <> '' then
    begin
      mFile := mMessage.FileName;
      Break;
    end;
  end;
  mFolder := ExtractFilePath(AContext.Workspace.SettingsFile);
  if mFolder = '' then
  begin
    mFolder := AContext.Root;
  end;
  Result :=
    TMcpCompilerMessageTools.ProjectTraps(TCompilerSettings.From(AContext.Workspace.SettingsOf(mFile)).TrapCatalog,
    mFolder, WorkspaceReader(AContext));
end;

function ToolExplainCompilerMessage(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mRequest: TMcpExplainRequest;
begin
  mRequest := Default(TMcpExplainRequest);
  mRequest.Messages := TMcpCompilerMessageTools.MessagesOf(AArguments);
  mRequest.DelphiVersion := BdsVersionOf(TMcpArgs.OptionalString(AArguments, 'delphiVersion'));
  if mRequest.DelphiVersion = '' then
  begin
    mRequest.DelphiVersion := AContext.Workspace.Settings.DelphiVersion;
  end;
  mRequest.Json := SameText(TMcpArgs.OptionalString(AArguments, 'format'), 'json');
  mRequest.ReadText := WorkspaceReader(AContext);
  mRequest.CompilerFixes := AContext.Adapters.CompilerFixes;
  mRequest.RuleDocs := AContext.Adapters.RuleDocs;
  mRequest.ProjectTraps := ProjectTrapsOf(AContext, mRequest.Messages);
  Result := TMcpCompilerMessageTools.Explain(mRequest);
end;

procedure AddExplainCompilerMessage(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('explain_compiler_message', cTexts[TMcpBuildText.ExplainTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"code":{"type":"string","description":%s},' +
      '"message":{"type":"string","description":%s},' +
      '"file":{"type":"string","description":%s},' +
      '"line":{"type":"integer","minimum":1,"description":%s},' +
      '"column":{"type":"integer","minimum":1,"description":%s},' +
      '"messages":{"type":"array","items":{"type":"object","properties":{"code":{"type":"string"},' +
      '"message":{"type":"string"},"file":{"type":"string"},"line":{"type":"integer"},' +
      '"column":{"type":"integer"}}},"description":%s},' +
      '"delphiVersion":{"type":"string","description":%s},' +
      '"format":{"type":"string","enum":["text","json"],"description":%s}}}',
      [cTexts[TMcpBuildText.ExplainCode].Text,
      cTexts[TMcpBuildText.ExplainMessage].Text,
      cTexts[TMcpBuildText.ExplainFile].Text,
      cTexts[TMcpBuildText.ExplainLine].Text,
      cTexts[TMcpBuildText.ExplainColumn].Text,
      cTexts[TMcpBuildText.ExplainMessages].Text,
      cTexts[TMcpBuildText.ExplainDelphiVersion].Text,
      cTexts[TMcpBuildText.ExplainFormat].Text]),
    ContextTool(AContext, ToolExplainCompilerMessage));
end;

/// <summary>Inhalt des Speichers aus dem Argument store; '' ohne Argument. EMcpToolError außerhalb der erlaubten
/// Ordner, wenn er sich nicht lesen lässt oder die Datei kein Speicher der Regellücken ist: Sonst hieße die Antwort
/// zu einer falschen Datei „keine Regellücken“.</summary>
function RuleGapStoreText(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFileName: string;
begin
  Result := '';
  mFileName := TMcpArgs.OptionalString(AArguments, 'store');
  if mFileName = '' then
  begin
    Exit;
  end;
  mFileName := AContext.Guard.Resolve(mFileName);
  if not AContext.ReadText(mFileName, Result) or (TJsonRead.FormatOf(Result) <> TRuleGapReport.cFormat) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpBuildText.RuleGapsStoreUnreadable].Fmt([mFileName]));
  end;
end;

function ToolFindRuleGaps(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mRequest: TMcpRuleGapRequest;
begin
  mRequest := Default(TMcpRuleGapRequest);
  mRequest.Messages := TCompilerExplainJson.MessagesOf(AArguments);
  mRequest.StoreText := RuleGapStoreText(AContext, AArguments);
  mRequest.Scope := TMcpRuleScope.Checking(AContext.Adapters.TextChecks, AContext.Workspace.Settings, AContext.Root);
  mRequest.ReadText := WorkspaceReader(AContext);
  mRequest.Rules := TMcpCompilerMessageTools.RulesPort(AContext.Adapters.RuleDocs);
  mRequest.ProjectTraps := ProjectTrapsOf(AContext, mRequest.Messages).Traps;
  mRequest.RuleDocs := AContext.Adapters.RuleDocs;
  mRequest.DelphiVersion := TMcpArgs.OptionalString(AArguments, 'delphiVersion');
  if mRequest.DelphiVersion = '' then
  begin
    mRequest.DelphiVersion := AContext.Workspace.Settings.DelphiVersion;
  end;
  mRequest.Format := TMcpArgs.OptionalString(AArguments, 'format');
  mRequest.Now := TTimeZone.Local.ToUniversalTime(Now);
  Result := TMcpRuleGapTools.Answer(mRequest);
end;

procedure AddFindRuleGaps(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('find_rule_gaps', cTexts[TMcpBuildText.RuleGapsTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"messages":{"type":"array","items":{"type":"object","properties":{"code":{"type":"string"},' +
      '"message":{"type":"string"},"file":{"type":"string"},"line":{"type":"integer"},' +
      '"column":{"type":"integer"}}},"description":%s},' +
      '"store":{"type":"string","description":%s},' +
      '"delphiVersion":{"type":"string","description":%s},' +
      '"format":{"type":"string","enum":["text","json","markdown"],"description":%s}}}',
      [cTexts[TMcpBuildText.RuleGapsMessages].Text,
      cTexts[TMcpBuildText.RuleGapsStore].Text,
      cTexts[TMcpBuildText.RuleGapsDelphiVersion].Text,
      cTexts[TMcpBuildText.RuleGapsFormat].Text]),
    ContextTool(AContext, ToolFindRuleGaps));
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.Build', cTexts);

end.
