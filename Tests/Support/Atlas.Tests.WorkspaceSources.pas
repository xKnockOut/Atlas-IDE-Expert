unit Atlas.Tests.WorkspaceSources;

// Testhilfe: Umfeld für TCoreWorkspaceSources und TShellSources, erst ohne Arbeitsbereich, nach AddWorkspace mit einem
// ohne geladenes Projekt.

interface

uses
  Core.Workspace.Registry,
  Core.Workspace.Settings,
  Core.Workspace.Sources;

type
  /// <summary>Arbeitsbereiche, Einstellungen und Dienste der Datenquellen.</summary>
  TWorkspaceSourcesBench = class
  private
    FRegistry: TCoreWorkspaceRegistry;
    FSettings: TCoreWorkspaceSettings;
    FServices: TCoreSourcesServices;
    FRoot: string;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Fügt den Arbeitsbereich „Ordner“ unter Root hinzu.</summary>
    procedure AddWorkspace;
    /// <summary>Fügt den Arbeitsbereich AName für den Ordner ARoot hinzu und lädt ihn mit dem Text AGlobal der
    /// globalen settings.json.</summary>
    procedure LoadWorkspace(const ARoot, AName, AGlobal: string);
    /// <summary>Einstellungen der Arbeitsbereiche.</summary>
    property Settings: TCoreWorkspaceSettings read FSettings;
    /// <summary>Dienste für die Datenquellen.</summary>
    property Services: TCoreSourcesServices read FServices;
    /// <summary>Ordner des Arbeitsbereichs.</summary>
    property Root: string read FRoot;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.JsonRpc.Providers.StreamTransport,
  Atlas.Common.Logging.Providers.Logger,
  Core.Workspace,
  Core.Workspace.Setup,
  Shell.Composition.Platform;

function NoText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

function NoSelection(const AOrigin: string): string;
begin
  Result := '';
end;

function NoActive: string;
begin
  Result := '';
end;

function NoLanguageLevel(const AUri: string): string;
begin
  Result := '';
end;

function NoUnit(const AUnitName: string): Boolean;
begin
  Result := False;
end;

{ TWorkspaceSourcesBench }

constructor TWorkspaceSourcesBench.Create;
var
  mRegistry: TCoreWorkspaceRegistryServices;
  mIndex: ISymbolIndex;
begin
  inherited Create;
  FRoot := TPath.Combine(TPath.GetTempPath, 'AtlasSources');
  mRegistry := Default(TCoreWorkspaceRegistryServices);
  mRegistry.Logger := TLogger.Create;
  mRegistry.SelectedProject := NoSelection;
  mRegistry.ActiveProject := NoActive;
  mRegistry.ReadText := NoText;
  FRegistry := TCoreWorkspaceRegistry.Create(mRegistry);
  FSettings := TCoreWorkspaceSettings.Create(FRegistry, NoLanguageLevel);
  mIndex := TSymbolIndex.Create;
  FServices := Default(TCoreSourcesServices);
  FServices.Workspaces := FRegistry;
  FServices.Settings := FSettings;
  FServices.Index :=
    function: ISymbolIndex
    begin
      Result := mIndex;
    end;
  FServices.EnsureUnit := NoUnit;
  FServices.ReadText := NoText;
  FServices.ActiveProject := NoActive;
end;

destructor TWorkspaceSourcesBench.Destroy;
begin
  FSettings.Free;
  FRegistry.Free;
  inherited;
end;

/// <summary>Arbeitsbereich AName für den Ordner ARoot, noch ohne Einstellungen.</summary>
function NewWorkspace(const ARoot, AName: string): TCoreWorkspace;
begin
  Result := TCoreWorkspace.Create(ARoot, AName, TCoreWorkspaceServices.Create(TDocumentStore.Create,
    TJsonRpcStreamTransport.Create(nil, TBytesStream.Create, True), TLogger.Create, TSymbolIndex.Create,
    'atlas-test-index', TShellPlatformAdapters.WorkspaceFactories(nil)));
end;

procedure TWorkspaceSourcesBench.AddWorkspace;
begin
  FRegistry.Add(NewWorkspace(FRoot, 'Ordner'));
end;

procedure TWorkspaceSourcesBench.LoadWorkspace(const ARoot, AName, AGlobal: string);
var
  mWorkspace: TCoreWorkspace;
begin
  mWorkspace := NewWorkspace(ARoot, AName);
  FRegistry.Add(mWorkspace);
  mWorkspace.Load(AGlobal);
end;

end.
