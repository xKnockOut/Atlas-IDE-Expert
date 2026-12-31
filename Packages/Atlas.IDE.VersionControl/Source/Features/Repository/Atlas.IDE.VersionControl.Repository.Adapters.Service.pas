/// <summary>Dienst der Versionsverwaltung für Base und andere Module: IAtlasVcsService über FEngine.</summary>
/// <remarks>
/// Dienst der Versionsverwaltung für Base und andere Module (#1891): TAtlasVcsServiceAdapter erfüllt IAtlasVcsService
/// (Atlas.IDE.Base.Foundation.VersionControl) über FEngine. Die Composition setzt ihn bei TAtlasIdeVcs ein und
/// stellt ihn über den Scope des Moduls bereit.</remarks>
unit Atlas.IDE.VersionControl.Repository.Adapters.Service;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Projects.Contract.VersionControl,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.Repository.Contract;

type
  /// <summary>IAtlasVcsService über FEngine.</summary>
  TAtlasVcsServiceAdapter = class(TInterfacedObject, IAtlasVcsService)
  private
    FEngine: IAtlasVcsEngine;
  public
    /// <summary>Reicht jeden Aufruf an AEngine weiter.</summary>
    constructor Create(const AEngine: IAtlasVcsEngine);
    /// <inheritdoc/>
    procedure Report(const AText: string);
    /// <inheritdoc/>
    function Provider: TAtlasVcsProvider;
    /// <inheritdoc/>
    function TimeoutMs: Cardinal;
    /// <inheritdoc/>
    procedure Reload;
    /// <inheritdoc/>
    function ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
    /// <inheritdoc/>
    function MainBranchOf(const AProjectFile, AGroupFile: string): string;
    /// <inheritdoc/>
    function Projects: TArray<TAtlasVcsProjectMapping>;
    /// <inheritdoc/>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <inheritdoc/>
    function Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation;
    /// <inheritdoc/>
    function CheckTool(AKind: TAtlasVcsKind; const APath: string; const ADone: TProc<TAtlasVcsToolCheck>): Boolean;
    /// <inheritdoc/>
    function QueryProject(const AProjectFile, AGroupFile: string; const ADone: TProc<TAtlasVcsProjectState>): Boolean;
    /// <inheritdoc/>
    function CheckServer(const AFolder: string; const ADone: TProc<TAtlasVcsServerCheck>): Boolean;
    /// <inheritdoc/>
    function ServerState(const AFolder: string): TAtlasVcsServerCheck;
    /// <inheritdoc/>
    function OpenServerLogin(const ACheck: TAtlasVcsServerCheck; const AClosed: TProc): Boolean;
  end;

implementation

{ TAtlasVcsServiceAdapter }

constructor TAtlasVcsServiceAdapter.Create(const AEngine: IAtlasVcsEngine);
begin
  inherited Create;
  FEngine := AEngine;
end;

procedure TAtlasVcsServiceAdapter.Report(const AText: string);
begin
  FEngine.Report(AText);
end;

function TAtlasVcsServiceAdapter.Provider: TAtlasVcsProvider;
begin
  Result := FEngine.Provider;
end;

function TAtlasVcsServiceAdapter.TimeoutMs: Cardinal;
begin
  Result := FEngine.TimeoutMs;
end;

procedure TAtlasVcsServiceAdapter.Reload;
begin
  FEngine.Reload;
end;

function TAtlasVcsServiceAdapter.ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
begin
  Result := FEngine.ForFolder(AFolder, ATimeoutMs);
end;

function TAtlasVcsServiceAdapter.MainBranchOf(const AProjectFile, AGroupFile: string): string;
begin
  Result := FEngine.MainBranchOf(AProjectFile, AGroupFile);
end;

function TAtlasVcsServiceAdapter.Projects: TArray<TAtlasVcsProjectMapping>;
begin
  Result := FEngine.Projects;
end;

function TAtlasVcsServiceAdapter.Run(const AWork, ADone: TProc): Boolean;
begin
  Result := FEngine.Run(AWork, ADone);
end;

function TAtlasVcsServiceAdapter.Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation;
begin
  Result := FEngine.Locate(AKind, APath);
end;

function TAtlasVcsServiceAdapter.CheckTool(AKind: TAtlasVcsKind; const APath: string;
  const ADone: TProc<TAtlasVcsToolCheck>): Boolean;
begin
  Result := FEngine.CheckTool(AKind, APath, ADone);
end;

function TAtlasVcsServiceAdapter.QueryProject(const AProjectFile, AGroupFile: string;
  const ADone: TProc<TAtlasVcsProjectState>): Boolean;
begin
  Result := FEngine.QueryProject(AProjectFile, AGroupFile, ADone);
end;

function TAtlasVcsServiceAdapter.CheckServer(const AFolder: string;
  const ADone: TProc<TAtlasVcsServerCheck>): Boolean;
begin
  Result := FEngine.CheckServer(AFolder, ADone);
end;

function TAtlasVcsServiceAdapter.ServerState(const AFolder: string): TAtlasVcsServerCheck;
begin
  Result := FEngine.ServerState(AFolder);
end;

function TAtlasVcsServiceAdapter.OpenServerLogin(const ACheck: TAtlasVcsServerCheck; const AClosed: TProc): Boolean;
begin
  Result := FEngine.OpenServerLogin(ACheck, AClosed);
end;

end.
