/// <summary>Adapter zwischen Mcp und dem Host: Arbeitsbereich aus der Arbeitsbereichsgruppe für die
/// MCP-Werkzeuge.</summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und dem Host: Die MCP-Werkzeuge lesen den Arbeitsbereich über IMcpWorkspace, der Host
/// hält ihn in der Arbeitsbereichsgruppe (TCoreWorkspaceGroup). Erzeugt nur in Shell.*; kennt nur den Contract und
/// Core.</remarks>
unit Adapters.Mcp.Workspace;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Query.Contract,
  Mcp.Contract.Workspace,
  Core.WorkspaceGroup,
  Atlas.Common.Documents.Contract;

type
  TMcpWorkspaceAdapter = class(TInterfacedObject, IMcpWorkspace)
  private
    FGroup: TCoreWorkspaceGroup;
  public
    /// <summary>AGroup gehört dem Aufrufer und lebt länger als der Adapter.</summary>
    constructor Create(AGroup: TCoreWorkspaceGroup);
    /// <summary>Neuer Adapter über AGroup als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function ForGroup(AGroup: TCoreWorkspaceGroup): IMcpWorkspace; static;
    /// <summary>CheckSource von AWorkspace als Quelle je Datei. Die anonyme Methode fängt nur AWorkspace ein.
    /// </summary>
    class function SourceOf(const AWorkspace: IMcpWorkspace): TPascalSourceFunc; static;
    /// <inheritdoc/>
    function Settings: TServerSettings;
    /// <inheritdoc/>
    function SettingsOf(const AFileName: string): TServerSettings;
    /// <inheritdoc/>
    function SettingsFile: string;
    /// <inheritdoc/>
    function GlobalSettingsFile: string;
    /// <inheritdoc/>
    function Namespaces: TArray<string>;
    /// <inheritdoc/>
    function ProjectFiles: TArray<string>;
    /// <inheritdoc/>
    function AllFiles: TArray<string>;
    /// <inheritdoc/>
    function Ready(out AReason: string): Boolean;
    /// <inheritdoc/>
    function WaitForIndex(ATimeoutMs: Cardinal): Boolean;
    /// <inheritdoc/>
    function Client: string;
    /// <inheritdoc/>
    function Session: string;
    /// <inheritdoc/>
    function Index: ISymbolIndex;
    /// <inheritdoc/>
    function UnitLookup: IUnitLookup;
    /// <inheritdoc/>
    function EnsureUnit(const AUnitName: string): Boolean;
    /// <inheritdoc/>
    function UnitLoader: TEnsureUnitFunc;
    /// <inheritdoc/>
    function DefinesOf(const AFileName: string): TArray<string>;
    /// <inheritdoc/>
    function IncludePaths: TArray<string>;
    /// <inheritdoc/>
    function CheckSource(const AFileName: string): TPascalSource;
    /// <inheritdoc/>
    function Queries: ICodeQueries;
    /// <inheritdoc/>
    function Encodings: IFileEncodings;
    /// <inheritdoc/>
    function LibraryNames: TLibraryNameStage;
  end;

implementation

uses
  Atlas.Common.Index.SymbolIndex,
  Core.Bootstrap,
  Core.LibraryNames;

{ TMcpWorkspaceAdapter }

constructor TMcpWorkspaceAdapter.Create(AGroup: TCoreWorkspaceGroup);
begin
  inherited Create;
  FGroup := AGroup;
end;

class function TMcpWorkspaceAdapter.ForGroup(AGroup: TCoreWorkspaceGroup): IMcpWorkspace;
begin
  Result := TMcpWorkspaceAdapter.Create(AGroup);
end;

class function TMcpWorkspaceAdapter.SourceOf(const AWorkspace: IMcpWorkspace): TPascalSourceFunc;
var
  mWorkspace: IMcpWorkspace;
begin
  mWorkspace := AWorkspace;
  Result :=
    function(const AFileName: string): TPascalSource
    begin
      Result := mWorkspace.CheckSource(AFileName);
    end;
end;

function TMcpWorkspaceAdapter.Settings: TServerSettings;
begin
  Result := FGroup.Main.Configuration.Settings;
end;

function TMcpWorkspaceAdapter.SettingsOf(const AFileName: string): TServerSettings;
begin
  Result := FGroup.WorkspaceOf(AFileName).Configuration.Settings;
end;

function TMcpWorkspaceAdapter.SettingsFile: string;
begin
  Result := FGroup.Main.Configuration.Files.Read;
end;

function TMcpWorkspaceAdapter.GlobalSettingsFile: string;
begin
  Result := TCoreBootstrap.GlobalSettingsFile;
end;

function TMcpWorkspaceAdapter.Namespaces: TArray<string>;
begin
  Result := FGroup.Main.State.Namespaces;
end;

function TMcpWorkspaceAdapter.ProjectFiles: TArray<string>;
begin
  Result := FGroup.Main.State.ProjectFiles;
end;

function TMcpWorkspaceAdapter.AllFiles: TArray<string>;
begin
  Result := FGroup.AllFiles;
end;

function TMcpWorkspaceAdapter.Ready(out AReason: string): Boolean;
begin
  Result := FGroup.Ready(AReason);
end;

function TMcpWorkspaceAdapter.WaitForIndex(ATimeoutMs: Cardinal): Boolean;
begin
  Result := FGroup.WaitForIndex(ATimeoutMs);
end;

function TMcpWorkspaceAdapter.Client: string;
begin
  Result := FGroup.ProcessIdentity.Client;
end;

function TMcpWorkspaceAdapter.Session: string;
begin
  Result := FGroup.ProcessIdentity.Session;
end;

function TMcpWorkspaceAdapter.Index: ISymbolIndex;
begin
  Result := FGroup.Index;
end;

function TMcpWorkspaceAdapter.UnitLookup: IUnitLookup;
begin
  Result := FGroup.Main.State.UnitLookup;
end;

function TMcpWorkspaceAdapter.EnsureUnit(const AUnitName: string): Boolean;
begin
  Result := FGroup.EnsureUnit(AUnitName);
end;

function TMcpWorkspaceAdapter.UnitLoader: TEnsureUnitFunc;
begin
  Result := FGroup.UnitLoader();
end;

function TMcpWorkspaceAdapter.DefinesOf(const AFileName: string): TArray<string>;
begin
  if not FGroup.WorkspaceOf(AFileName).State.Defines(Result) then
  begin
    Result := nil;
  end;
end;

function TMcpWorkspaceAdapter.IncludePaths: TArray<string>;
begin
  Result := FGroup.Main.State.IncludePaths;
end;

function TMcpWorkspaceAdapter.CheckSource(const AFileName: string): TPascalSource;
begin
  Result := FGroup.Main.State.CheckSource(AFileName);
  Result.Declared := TSymbolIndex.DeclaredIn(FGroup.Index);
end;

function TMcpWorkspaceAdapter.Queries: ICodeQueries;
begin
  Result := FGroup.Queries;
end;

function TMcpWorkspaceAdapter.Encodings: IFileEncodings;
begin
  Result := FGroup.Encodings;
end;

function TMcpWorkspaceAdapter.LibraryNames: TLibraryNameStage;
begin
  Result := TCoreLibraryNames.StageOf(FGroup.Main);
end;

end.
