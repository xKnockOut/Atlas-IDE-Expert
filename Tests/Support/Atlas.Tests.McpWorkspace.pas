unit Atlas.Tests.McpWorkspace;

// Testhilfe: Arbeitsbereich der MCP-Werkzeuge ohne Projekt (IMcpWorkspace) mit den Einstellungen, die der Test
// vorgibt, und einem leeren Index. Für die Tests der Host-Adapter in Adapters.Mcp.*.

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Query.Contract,
  Mcp.Contract.Workspace,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Arbeitsbereich ohne Projekt: nur Einstellungen und ein leerer Index.</summary>
  TFakeMcpWorkspace = class(TInterfacedObject, IMcpWorkspace)
  private
    FSettings: TServerSettings;
    FIndex: ISymbolIndex;
    FNamespaces: TArray<string>;
    FFiles: TArray<string>;
    FProjectFiles: TArray<string>;
    FPending: string;
  public
    constructor Create(const ASettings: TServerSettings);
    function Settings: TServerSettings;
    function SettingsOf(const AFileName: string): TServerSettings;
    function SettingsFile: string;
    function GlobalSettingsFile: string;
    function Namespaces: TArray<string>;
    function ProjectFiles: TArray<string>;
    function AllFiles: TArray<string>;
    function Ready(out AReason: string): Boolean;
    /// <inheritdoc/>
    function WaitForIndex(ATimeoutMs: Cardinal): Boolean;
    function Client: string;
    function Session: string;
    function Index: ISymbolIndex;
    function EnsureUnit(const AUnitName: string): Boolean;
    function UnitLoader: TEnsureUnitFunc;
    function DefinesOf(const AFileName: string): TArray<string>;
    function IncludePaths: TArray<string>;
    function CheckSource(const AFileName: string): TPascalSource;
    function Queries: ICodeQueries;
    function UnitLookup: IUnitLookup;
    /// <inheritdoc/>
    function Encodings: IFileEncodings;
    /// <inheritdoc/>
    function LibraryNames: TLibraryNameStage;
    /// <summary>Antwort von Namespaces; Vorgabe leer.</summary>
    property UsedNamespaces: TArray<string> read FNamespaces write FNamespaces;
    /// <summary>Dateien des ganzen Arbeitsbereichs; ohne Angabe keine.</summary>
    property Files: TArray<string> read FFiles write FFiles;
    /// <summary>Dateien des aktiven Projekts; ohne Angabe keine.</summary>
    property OwnFiles: TArray<string> read FProjectFiles write FProjectFiles;
    /// <summary>Grund, aus dem der Index noch nicht fertig ist (Antwort von Ready); '' = fertig.</summary>
    property Pending: string read FPending write FPending;
  end;

implementation

uses
  Atlas.Common.Index.SymbolIndex;

{ TFakeMcpWorkspace }

constructor TFakeMcpWorkspace.Create(const ASettings: TServerSettings);
begin
  inherited Create;
  FSettings := ASettings;
  FIndex := TSymbolIndex.Create;
end;

function TFakeMcpWorkspace.Settings: TServerSettings;
begin
  Result := FSettings;
end;

function TFakeMcpWorkspace.SettingsOf(const AFileName: string): TServerSettings;
begin
  Result := FSettings;
end;

function TFakeMcpWorkspace.SettingsFile: string;
begin
  Result := '';
end;

function TFakeMcpWorkspace.GlobalSettingsFile: string;
begin
  Result := '';
end;

function TFakeMcpWorkspace.Namespaces: TArray<string>;
begin
  Result := FNamespaces;
end;

function TFakeMcpWorkspace.ProjectFiles: TArray<string>;
begin
  Result := FProjectFiles;
end;

function TFakeMcpWorkspace.AllFiles: TArray<string>;
begin
  Result := FFiles;
end;

function TFakeMcpWorkspace.Ready(out AReason: string): Boolean;
begin
  AReason := FPending;
  Result := FPending = '';
end;

function TFakeMcpWorkspace.WaitForIndex(ATimeoutMs: Cardinal): Boolean;
begin
  Result := True;
end;

function TFakeMcpWorkspace.Client: string;
begin
  Result := '';
end;

function TFakeMcpWorkspace.Session: string;
begin
  Result := '';
end;

function TFakeMcpWorkspace.Index: ISymbolIndex;
begin
  Result := FIndex;
end;

function TFakeMcpWorkspace.EnsureUnit(const AUnitName: string): Boolean;
begin
  Result := False;
end;

function TFakeMcpWorkspace.UnitLoader: TEnsureUnitFunc;
begin
  Result := nil;
end;

function TFakeMcpWorkspace.DefinesOf(const AFileName: string): TArray<string>;
begin
  Result := nil;
end;

function TFakeMcpWorkspace.IncludePaths: TArray<string>;
begin
  Result := nil;
end;

function TFakeMcpWorkspace.CheckSource(const AFileName: string): TPascalSource;
begin
  Result := Default(TPascalSource);
end;

function TFakeMcpWorkspace.Queries: ICodeQueries;
begin
  Result := nil;
end;

function TFakeMcpWorkspace.UnitLookup: IUnitLookup;
begin
  Result := nil;
end;

function TFakeMcpWorkspace.Encodings: IFileEncodings;
begin
  Result := nil;
end;

function TFakeMcpWorkspace.LibraryNames: TLibraryNameStage;
begin
  Result := Default(TLibraryNameStage);
end;

end.
