/// <summary>Gemeinsamer Kontext der MCP-Werkzeuge und Hilfen für ihre Argumente und das Lesen von Quelltext.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), gemeinsamer Kontext der Werkzeuge (TMcpToolContext) und
/// Hilfen für ihre Argumente, ihr Schema und das Lesen von Quelltext.</remarks>
unit Mcp.Internals.Tools.Context;

interface

uses
  System.SysUtils,
  System.JSON,
  Mcp.Internals.IdeConnection,
  Mcp.Internals.Server,
  Mcp.Internals.IndexTools,
  Mcp.Internals.CodeTools,
  Mcp.Internals.Paths,
  Mcp.Internals.EditTools,
  Mcp.Contract.Host,
  Mcp.Contract.Workspace,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Architecture.Report,
  Atlas.Common.Architecture.SymbolPath.Search,
  Atlas.Common.Architecture.UsesService,
  Atlas.Common.Index.Contract,
  Atlas.Common.Hotspots.Service,
  Atlas.Common.Index.Meaning.Service,
  Atlas.Common.Semantics.OutputSource,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Text der Architekturübersicht (#1118) zu Abschnitt bzw. Unit ('' = Abschnitt); mit ACompareWith
  /// (absoluter Pfad eines gespeicherten Stands, #1121) der Text des Vergleichs. AResolution: Feinheit γ für
  /// diesen Aufruf (#1366), 0 = architecture.grouping.resolution.</summary>
  TMcpArchitectureFunc = reference to function(ASection: TArchitectureSection;
    const AUnit, ACompareWith: string; AResolution: Double): string;
  /// <summary>Antwort von find_path (#1117) als Text.</summary>
  TMcpFindPathFunc = reference to function(const ARequest: TSymbolPathRequest): string;

  /// <summary>Was die Werkzeuge des MCP-Modus brauchen; ToolNames füllt nur Server (die Werkzeuge greifen erst
  /// beim Aufruf auf die Dienste zu).</summary>
  TMcpToolContext = record
    Server: TMcpServer;
    Tools: TMcpIndexTools;
    Code: TMcpCodeTools;
    /// <summary>Arbeitsbereich des Servers; nil, wenn nur die Namen der Werkzeuge gebraucht werden.</summary>
    Workspace: IMcpWorkspace;
    /// <summary>Uses-Graph der Gruppe (#64); nil wie Workspace.</summary>
    UsesGraph: TUsesGraphService;
    Root: string;
    Guard: TMcpPathGuard;
    Edit: TMcpEditTools;
    Architecture: TMcpArchitectureFunc;
    FindPath: TMcpFindPathFunc;
    /// <summary>Symbole und Include-Dateien je Datei (#860) aus Workspace.</summary>
    CheckSource: TPascalSourceFunc;
    Index: ISymbolIndex;
    Hotspots: THotspotService;
    /// <summary>Suche nach Bedeutung (#2294, search_meaning); nil, wenn nur die Namen der Werkzeuge gebraucht
    /// werden.</summary>
    Meaning: TMeaningSearchService;
    /// <summary>Ausgabe zur Stelle (#2613, find_output_source); nil wie Meaning.</summary>
    OutputSources: TOutputSourceService;
    ImpactOptionsFor: TImpactOptionsProvider;
    Adapters: TMcpHostAdapters;
    /// <summary>IDE des letzten debug_start (#1874); nil, wenn nur die Namen der Werkzeuge gebraucht werden.</summary>
    DebugSession: IMcpIdeDebugSession;
    /// <summary>Start des MCP-Prozesses für get_server_status.</summary>
    Started: TDateTime;
    /// <summary>Codepages je Ordner aus Workspace; nil ohne Arbeitsbereich.</summary>
    function Encodings: IFileEncodings;
    /// <summary>Liest den Text von AFileName mit den Codepages des Arbeitsbereichs.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>ReadText als Methodenreferenz für Dienste, die selbst lesen.</summary>
    function Reader: TDocumentReadText;
  end;

  /// <summary>Werkzeug mit seinem Kontext; ContextTool macht daraus den Handler für TMcpServer.AddTool.</summary>
  TMcpContextTool = function(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;

/// <summary>Handler, der ATool mit einer Kopie von AContext aufruft.</summary>
function ContextTool(const AContext: TMcpToolContext; ATool: TMcpContextTool): TMcpToolHandler;
/// <summary>dryRun-Argument; Vorgabe true (#61).</summary>
function DryRunOf(const AArguments: TJSONObject): Boolean;
/// <summary>Argument format in Kleinschrift: '' (nicht angegeben), text, markdown oder json; jeder andere Wert ist ein
/// Werkzeugfehler mit den erlaubten Werten.</summary>
function TextFormatOf(const AArguments: TJSONObject): string;
/// <summary>Eingabeschema ASchema mit den Beschreibungen in der Sprache der Texte (#1458): Jedes %s in ASchema steht
/// für eine Beschreibung und wird der Reihe nach durch ADescriptions als JSON-Text ersetzt, so bleibt der Aufbau
/// des Schemas für beide Sprachen derselbe. Weniger Beschreibungen als Platzhalter lassen den Rest stehen
/// (ungültiges JSON, das die Tests der Werkzeuge melden).</summary>
function SchemaWith(const ASchema: string; const ADescriptions: array of string): string;
/// <summary>Liest Quelltexte mit den Codepages AEncodings; nil = UTF-8.</summary>
function SourceReader(const AEncodings: IFileEncodings): TDocumentReadText;
/// <summary>Abbruchwunsch der laufenden Anfrage für lange Läufe: notifications/cancelled, oder der Client ist fort. Das
/// Token gehört dem Thread der Anfrage, deshalb hier gelesen und festgehalten.</summary>
function CancelledOfRequest: TFunc<Boolean>;
/// <summary>AWorkspace.CheckSource als Methodenreferenz. Als anonyme Methode, weil Free Pascal (Linux-Bau) an der
/// Umwandlung einer Methode eines anderen Objekts intern abbricht; in eigener Routine, weil eine anonyme Methode in
/// einer Variablen, die die anderen anonymen Methoden derselben Routine einfangen, ihren eigenen Rahmen festhält
/// (Leck unter Delphi). AWorkspace erst beim Aufruf: Tests registrieren die Werkzeuge ohne Arbeitsbereich.</summary>
function CheckSourceOf(const AWorkspace: IMcpWorkspace): TPascalSourceFunc;

implementation

uses
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.JsonRpc.PendingRequests,
  Atlas.Common.Localization.RequestTexts,
  Atlas.Text.Json,
  Atlas.Common.Documents.FileEncoding,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments;

{ TMcpToolContext }

function TMcpToolContext.Encodings: IFileEncodings;
begin
  Result := nil;
  if Workspace <> nil then
  begin
    Result := Workspace.Encodings;
  end;
end;

function TMcpToolContext.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := TFileEncoding.TryLoadText(AFileName, Encodings, AText);
end;

function TMcpToolContext.Reader: TDocumentReadText;
begin
  Result := SourceReader(Encodings);
end;

/// <summary>dryRun-Argument; Vorgabe true (#61).</summary>
function DryRunOf(const AArguments: TJSONObject): Boolean;
begin
  if (AArguments = nil) or not AArguments.TryGetValue<Boolean>('dryRun', Result) then
  begin
    Result := True;
  end;
end;

function TextFormatOf(const AArguments: TJSONObject): string;
begin
  Result := LowerCase(Trim(TMcpArgs.OptionalString(AArguments, 'format')));
  if (Result <> '') and (Result <> 'text') and (Result <> 'markdown') and (Result <> 'json') then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('format', ['text', 'markdown', 'json']));
  end;
end;

function SchemaWith(const ASchema: string; const ADescriptions: array of string): string;
var
  mRest: string;
  mIndex, mAt: Integer;
begin
  Result := '';
  mRest := ASchema;
  for mIndex := 0 to High(ADescriptions) do
  begin
    mAt := Pos('%s', mRest);
    if mAt = 0 then
    begin
      Break;
    end;
    Result := Result + Copy(mRest, 1, mAt - 1) + TJsonText.Quote(ADescriptions[mIndex]);
    mRest := Copy(mRest, mAt + 2, MaxInt);
  end;
  Result := Result + mRest;
end;

function SourceReader(const AEncodings: IFileEncodings): TDocumentReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TFileEncoding.TryLoadText(AFileName, AEncodings, AText);
    end;
end;

function CancelledOfRequest: TFunc<Boolean>;
var
  mToken: IJsonRpcCancellationToken;
begin
  mToken := TJsonRpcCurrentRequest.Token;
  Result :=
    function: Boolean
    begin
      Result := TJsonRpcCancellation.GivenUp(mToken);
    end;
end;

function CheckSourceOf(const AWorkspace: IMcpWorkspace): TPascalSourceFunc;
begin
  Result :=
    function(const AFileName: string): TPascalSource
    begin
      Result := AWorkspace.CheckSource(AFileName);
    end;
end;

function ContextTool(const AContext: TMcpToolContext; ATool: TMcpContextTool): TMcpToolHandler;
var
  mContext: TMcpToolContext;
begin
  mContext := AContext;
  Result :=
    function(const AArguments: TJSONObject): string
    begin
      Result := ATool(mContext, AArguments);
    end;
end;

end.
