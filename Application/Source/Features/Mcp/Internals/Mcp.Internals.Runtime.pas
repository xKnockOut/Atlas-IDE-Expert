/// <summary>Ein MCP-Lauf: Server mit allen Werkzeugen, Prompts und der Aufrufstatistik über dem Host.</summary>
/// <remarks>
/// Legt die Dienste hinter den Werkzeugen an: Index-, Code- und Bearbeitungswerkzeuge, Pfadregeln (#99), Architektur
/// (#1118), Hotspots (#1354), Suche nach Bedeutung (#2294) und den Uses-Graph für find_path (#1117), und meldet damit
/// Werkzeuge, batch (#2638), Konventionen, Prompts und Ressourcenvorlagen (#1357, abschaltbar mit mcp.prompts) am Server
/// an. Aufrufstatistik (#2611, mcp.statistics): zählt je Sitzung. Der Lauf entsteht vor dem Laden der Einstellungen;
/// deshalb gibt es sie immer, und jeder Zugriff fragt die Einstellung.</remarks>
unit Mcp.Internals.Runtime;

interface

uses
  System.SysUtils,
  Atlas.Common.Architecture.Service,
  Atlas.Common.Architecture.UsesLocator,
  Atlas.Common.Architecture.UsesService,
  Atlas.Common.Hotspots.Service,
  Atlas.Common.Meaning.Service,
  Atlas.Common.Semantics.OutputSource,
  Mcp.Contract.Host,
  Mcp.Internals.Prompts,
  Mcp.Internals.Server,
  Mcp.Internals.Statistics,
  Mcp.Internals.Tools.Context,
  Mcp.Internals.WorkspaceTools;

type
  /// <summary>Dienste aus Atlas.Common hinter den Werkzeugen; dieselben wie im LSP-Server und auf der
  /// Kommandozeile.</summary>
  TMcpRuntimeServices = record
    Architecture: TArchitectureService;
    Hotspots: THotspotService;
    Meaning: TMeaningSearchService;
    OutputSources: TOutputSourceService;
    /// <summary>Weg zwischen Symbolen (#1117): eigener Uses-Graph samt Bibliotheks-Units (Start oder Ziel).</summary>
    PathGraphs: TUsesGraphService;
    PathLocator: TUsesLocator;
    /// <summary>Dienste über dem Index des Arbeitsbereichs von AHost.</summary>
    class function Create(const AHost: TMcpHost): TMcpRuntimeServices; static;
    /// <summary>Gibt die Dienste frei.</summary>
    procedure Free;
  end;

  /// <summary>Server, Werkzeuge und Prompts eines MCP-Laufs.</summary>
  TMcpRuntime = class
  private
    FHost: TMcpHost;
    FTools: TMcpWorkspaceTools;
    FServices: TMcpRuntimeServices;
    FServer: TMcpServer;
    /// <summary>Aufrufstatistik, auch ohne mcp.statistics; nil nach ReleaseStatistics. Ob sie gilt, sagt
    /// Statistics.</summary>
    FStatistics: TMcpStatistics;
    FPrompts: TMcpPrompts;
    FContext: TMcpToolContext;
    /// <summary>Kontext der Werkzeuge über FHost, FTools und FServices.</summary>
    function NewContext: TMcpToolContext;
    /// <summary>Hinweis an den Client, Statistik, Rückrufe und eingeschränkter Modus.</summary>
    procedure PrepareServer;
    /// <summary>Meldet die Werkzeuge am Server an.</summary>
    procedure RegisterTools;
    /// <summary>Meldet die Prompts am Server an.</summary>
    procedure RegisterPrompts;
    /// <summary>Statistik, wenn mcp.statistics jetzt an ist; sonst nil.</summary>
    function GetStatistics: TMcpStatistics;
  public
    /// <summary>Server mit Werkzeugen und Prompts über AHost.</summary>
    constructor Create(const AHost: TMcpHost);
    destructor Destroy; override;
    /// <summary>Namen aller Werkzeuge in der Reihenfolge von tools/list, ohne Dienste anzulegen (für den Abgleich mit
    /// docs/MCP.md).</summary>
    class function ToolNames: TArray<string>; static;
    /// <summary>Nimmt die Aufrufstatistik aus dem Lauf; sie gehört dann dem Aufrufer. nil ohne mcp.statistics.</summary>
    function ReleaseStatistics: TMcpStatistics;
    /// <summary>MCP-Server mit allen Werkzeugen und Prompts.</summary>
    property Server: TMcpServer read FServer;
    /// <summary>Kontext, mit dem die Werkzeuge laufen.</summary>
    property Context: TMcpToolContext read FContext;
    /// <summary>Aufrufstatistik der Sitzung; nil, wenn mcp.statistics aus ist.</summary>
    property Statistics: TMcpStatistics read GetStatistics;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.JSON,
  Atlas.Common.Architecture.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.Localization.Texts,
  Mcp.Contract.Workspace,
  Mcp.Internals.BatchTool,
  Mcp.Internals.IdeConnection,
  Mcp.Internals.Paths,
  Mcp.Internals.Progress,
  Mcp.Internals.Settings,
  Mcp.Internals.Tools,
  Mcp.Internals.Tools.Architecture,
  Mcp.Internals.PromptSources,
  Mcp.Internals.Tools.Conventions,
  Atlas.Common.Documents.Contract;

type
{$SCOPEDENUMS ON}
  TMcpRuntimeText = (Instructions);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpRuntimeText] of TAtlasText = (
    (De: 'Delphi-Projekt in %s. Für Fragen zu Typen, Units und Formularen zuerst diese Werkzeuge nutzen statt ' +
    'Quelldateien vollständig zu lesen.';
    En: 'Delphi project in %s. For questions about types, units and forms, use these tools first instead of ' +
    'reading source files completely.'));

/// <summary>Defines des Projekts, zu dem die Datei gehört (Projektgruppe, #1112).</summary>
function DefinesOf(const AWorkspace: IMcpWorkspace): TUsesDefinesFunc;
var
  mWorkspace: IMcpWorkspace;
begin
  mWorkspace := AWorkspace;
  Result :=
    function(const AFileName: string): TArray<string>
    begin
      Result := mWorkspace.DefinesOf(AFileName);
    end;
end;

function EnsureUnitOf(const AWorkspace: IMcpWorkspace): TFunc<string, Boolean>;
var
  mWorkspace: IMcpWorkspace;
begin
  mWorkspace := AWorkspace;
  Result :=
    function(AUnitName: string): Boolean
    begin
      Result := mWorkspace.EnsureUnit(AUnitName);
    end;
end;

function ResolveFileOf(AGuard: TMcpPathGuard): TFunc<string, string>;
begin
  Result :=
    function(APath: string): string
    begin
      Result := AGuard.Resolve(APath);
    end;
end;

/// <summary>Grenzen von batch (#2638): requestTimeoutMs und Abbruch über notifications/cancelled.</summary>
function BatchLimitsOf(const AWorkspace: IMcpWorkspace): TFunc<TMcpBatchLimits>;
var
  mWorkspace: IMcpWorkspace;
begin
  mWorkspace := AWorkspace;
  Result :=
    function: TMcpBatchLimits
    var
      mToken: IJsonRpcCancellationToken;
    begin
      Result := Default(TMcpBatchLimits);
      Result.TimeoutMs := mWorkspace.Settings.RequestTimeoutMs;
      mToken := TJsonRpcCurrentRequest.Token;
      Result.Cancelled :=
        function: Boolean
        begin
          Result := (mToken <> nil) and mToken.IsCancellationRequested;
        end;
    end;
end;

/// <summary>ABefore mit dem Wunsch des laufenden Aufrufs nach Fortschritt; nil ohne ABefore.</summary>
function BeforeToolCallOf(const ABefore: TMcpBeforeToolCall): TProc<string>;
var
  mBefore: TMcpBeforeToolCall;
begin
  Result := nil;
  if not Assigned(ABefore) then
  begin
    Exit;
  end;
  mBefore := ABefore;
  Result :=
    procedure(AName: string)
    begin
      mBefore(AName, TMcpProgress.Wanted);
    end;
end;

/// <summary>Ist mcp.statistics an? Nach dem Stand von AWorkspace beim Aufruf.</summary>
function StatisticsEnabledOf(const AWorkspace: IMcpWorkspace): TFunc<Boolean>;
var
  mWorkspace: IMcpWorkspace;
begin
  mWorkspace := AWorkspace;
  Result :=
    function: Boolean
    begin
      Result := TMcpSettings.From(mWorkspace.Settings).Statistics;
    end;
end;

/// <summary>Name des Clients an AHost (nil = keiner) und die Statistik.</summary>
function ClientInfoOf(const AHost: TProc<string>; AStatistics: TMcpStatistics): TProc<string>;
var
  mHost: TProc<string>;
begin
  mHost := AHost;
  Result :=
    procedure(AClient: string)
    begin
      if Assigned(mHost) then
      begin
        mHost(AClient);
      end;
      AStatistics.SetClient(AClient);
    end;
end;

{ TMcpRuntimeServices }

class function TMcpRuntimeServices.Create(const AHost: TMcpHost): TMcpRuntimeServices;
var
  mIndex: ISymbolIndex;
  mReadText: TDocumentReadText;
  mPathOptions: TUsesGraphOptions;
begin
  mIndex := AHost.Workspace.Index;
  mReadText := SourceReader(AHost.Workspace.Encodings);
  Result.Architecture := TArchitectureService.Create(mIndex, mReadText, DefinesOf(AHost.Workspace));
  Result.Hotspots := THotspotService.Create(mIndex, mReadText);
  Result.Meaning := TMeaningSearchService.Create(mIndex, mReadText);
  Result.OutputSources := TOutputSourceService.Create(mIndex, mReadText);
  mPathOptions := TUsesGraphOptions.Default;
  mPathOptions.IncludeLibrary := True;
  Result.PathGraphs := TUsesGraphService.Create(mIndex, mPathOptions);
  Result.PathLocator := TUsesLocator.Create(mReadText, DefinesOf(AHost.Workspace));
end;

procedure TMcpRuntimeServices.Free;
begin
  Architecture.Free;
  OutputSources.Free;
  Meaning.Free;
  Hotspots.Free;
  PathLocator.Free;
  PathGraphs.Free;
end;

{ TMcpRuntime }

constructor TMcpRuntime.Create(const AHost: TMcpHost);
begin
  inherited Create;
  FHost := AHost;
  FTools := TMcpWorkspaceTools.Create(AHost);
  FServices := TMcpRuntimeServices.Create(AHost);
  FServer := TMcpServer.Create(AHost.Name, AHost.Version);
  FStatistics := TMcpStatistics.Create(AHost.Root, Now);
  PrepareServer;
  FContext := NewContext;
  RegisterTools;
  RegisterPrompts;
end;

destructor TMcpRuntime.Destroy;
begin
  FServer.Free;
  FStatistics.Free;
  FPrompts.Free;
  FServices.Free;
  FTools.Free;
  inherited;
end;

procedure TMcpRuntime.PrepareServer;
begin
  FServer.Instructions := cTexts[TMcpRuntimeText.Instructions].Fmt([FHost.Root]);
  // Vor den Werkzeugen, damit AddTool jedes bekannt macht.
  FServer.Statistics := FStatistics;
  FServer.OnStatisticsEnabled := StatisticsEnabledOf(FHost.Workspace);
  FServer.Restricted := FHost.Restricted;
  FServer.OnDisabledTools := FHost.DisabledTools;
  FServer.OnAudit := FHost.Audit;
  FServer.OnBeforeToolCall := BeforeToolCallOf(FHost.BeforeToolCall);
  FServer.OnToolReady := FHost.ToolReady;
  FServer.Outgoing := FHost.Outgoing;
  FServer.OnClientInfo := ClientInfoOf(FHost.ClientInfo, FStatistics);
end;

function TMcpRuntime.NewContext: TMcpToolContext;
begin
  Result := Default(TMcpToolContext);
  Result.Server := FServer;
  Result.Tools := FTools.Index;
  Result.Code := FTools.Code;
  Result.Workspace := FHost.Workspace;
  Result.Root := FHost.Root;
  Result.Guard := FTools.Guard;
  Result.Edit := FTools.Edit;
  Result.Architecture := ArchitectureOf(FHost.Workspace, FServices.Architecture, FHost.Root);
  Result.FindPath := FindPathOf(FHost.Workspace.Index, FServices.PathGraphs, FServices.PathLocator, FHost.Workspace,
    EnsureUnitOf(FHost.Workspace), FHost.Root);
  Result.Index := FHost.Workspace.Index;
  Result.Hotspots := FServices.Hotspots;
  Result.Meaning := FServices.Meaning;
  Result.OutputSources := FServices.OutputSources;
  Result.ImpactOptionsFor := FTools.Code.ImpactOptionsFor;
  Result.Adapters := FHost.Adapters;
  Result.DebugSession := TMcpIdeDebugSession.Create;
  Result.Started := Now;
end;

procedure TMcpRuntime.RegisterTools;
begin
  RegisterContextTools(FContext);
  TMcpBatchTool.Register(FServer, BatchLimitsOf(FHost.Workspace));
  TMcpConventions.Register(FServer, FHost.Workspace, FHost.Adapters.Conventions);
end;

procedure TMcpRuntime.RegisterPrompts;
begin
  FPrompts := TMcpPrompts.Create(FServer, TMcpWorkspaceTools.SettingsOf(FHost.Workspace));
  FPrompts.ReadText := SourceReader(FHost.Workspace.Encodings);
  FPrompts.ResolveFile := ResolveFileOf(FTools.Guard);
  FPrompts.ResolveUnit := UnitFileOf(FHost.Workspace.Index, FHost.Workspace, FTools.Guard);
  FPrompts.Changes := ChangesOf(FHost.Adapters, FHost.Workspace, FHost.Root);
  FPrompts.Register;
end;

function TMcpRuntime.GetStatistics: TMcpStatistics;
begin
  Result := FServer.Statistics;
end;

function TMcpRuntime.ReleaseStatistics: TMcpStatistics;
begin
  Result := Statistics;
  FServer.Statistics := nil;
  FServer.OnClientInfo := FHost.ClientInfo;
  if Result = nil then
  begin
    FStatistics.Free;
  end;
  FStatistics := nil;
end;

/// <summary>Namen aus der Antwort auf tools/list von AServer.</summary>
function ListedNames(AServer: TMcpServer): TArray<string>;
var
  mListed: TJSONObject;
  mTool: TJSONValue;
begin
  Result := nil;
  mListed := AServer.ListTools;
  try
    for mTool in mListed.GetValue<TJSONArray>('tools') do
    begin
      Result := Result + [mTool.GetValue<string>('name')];
    end;
  finally
    mListed.Free;
  end;
end;

class function TMcpRuntime.ToolNames: TArray<string>;
var
  mContext: TMcpToolContext;
  mServer: TMcpServer;
begin
  // Nur anmelden, nicht aufrufen: Die Werkzeuge greifen erst beim Aufruf auf ihre Dienste zu.
  mServer := TMcpServer.Create('Atlas', '0');
  try
    mContext := Default(TMcpToolContext);
    mContext.Server := mServer;
    RegisterContextTools(mContext);
    TMcpBatchTool.Register(mServer, nil);
    Result := ListedNames(mServer);
  finally
    mServer.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Runtime', cTexts);

end.
