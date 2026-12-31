unit Shell.Composition.Sources.Tests;

// Datenquellen als Funktionen der Features: Jede reicht das Ergebnis aus Core.Workspace.Sources durch, ohne
// Arbeitsbereich keine Quelle, sonst Wurzel und Titel des Ordners.

interface

uses
  DUnitX.TestFramework,
  Core.Workspace,
  Core.Workspace.Registry,
  Core.Workspace.Settings,
  Core.Workspace.Sources,
  Shell.Composition.Sources;

type
  [TestFixture]
  TShellSourcesTests = class
  private
    FRegistry: TCoreWorkspaceRegistry;
    FSettings: TCoreWorkspaceSettings;
    FSources: TShellSources;
    FRoot: string;
    procedure AddWorkspace;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Arbeitsbereich liefert keine Quelle etwas; Unit-Beziehungen zeigen trotzdem die Bibliothek.
    /// </summary>
    [Test]
    procedure NoWorkspaceNoSource;
    /// <summary>Ein Arbeitsbereich ohne geladenes Projekt: Wurzel und Name des Ordners.</summary>
    [Test]
    procedure SingleWorkspaceMetrics;
    /// <summary>Begründungen und Code Lens ohne Arbeitsbereich: Einstellungen ohne Ordner bzw. Vorgaben.</summary>
    [Test]
    procedure DefaultsWithoutWorkspace;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Metrics.Contract,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.Hotspots.Service,
  Atlas.Common.Architecture.Service,
  Atlas.Common.Query.Contract,
  Lsp.Contract.Metrics,
  Atlas.Common.Semantics.Rationale,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.JsonRpc.Providers.StreamTransport,
  Atlas.Common.Architecture.Contract,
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

{ TShellSourcesTests }

procedure TShellSourcesTests.AddWorkspace;
begin
  FRegistry.Add(TCoreWorkspace.Create(FRoot, 'Ordner', TCoreWorkspaceServices.Create(TDocumentStore.Create,
    TJsonRpcStreamTransport.Create(nil, TBytesStream.Create, True), TLogger.Create, TSymbolIndex.Create,
    'atlas-test-index', TShellPlatformAdapters.WorkspaceFactories)));
end;

procedure TShellSourcesTests.Setup;
var
  mRegistry: TCoreWorkspaceRegistryServices;
  mServices: TCoreSourcesServices;
  mIndex: ISymbolIndex;
begin
  mRegistry := Default(TCoreWorkspaceRegistryServices);
  mRegistry.Logger := TLogger.Create;
  mRegistry.SelectedProject := NoSelection;
  mRegistry.ActiveProject := NoActive;
  mRegistry.ReadText := NoText;
  FRegistry := TCoreWorkspaceRegistry.Create(mRegistry);
  FSettings := TCoreWorkspaceSettings.Create(FRegistry, NoLanguageLevel);
  mIndex := TSymbolIndex.Create;
  mServices := Default(TCoreSourcesServices);
  mServices.Workspaces := FRegistry;
  mServices.Settings := FSettings;
  mServices.Index :=
    function: ISymbolIndex
    begin
      Result := mIndex;
    end;
  mServices.EnsureUnit := NoUnit;
  mServices.ReadText := NoText;
  mServices.ActiveProject := NoActive;
  FSources := TShellSources.Create(mServices);
  FRoot := TPath.Combine(TPath.GetTempPath, 'AtlasSources');
end;

procedure TShellSourcesTests.TearDown;
begin
  FreeAndNil(FSources);
  FreeAndNil(FSettings);
  FreeAndNil(FRegistry);
  FRoot := '';
end;

procedure TShellSourcesTests.NoWorkspaceNoSource;
var
  mMetrics: TLspMetricsSource;
  mArchitecture: TArchitectureRequest;
  mHotspots: THotspotRequest;
  mQuery: TQuerySource;
  mSettings: TServerSettings;
  mVcs: IHotspotVcs;
  mError, mRoot: string;
  mNamespaces: TArray<string>;
  mRelations: TUsesGraphOptions;
begin
  Assert.IsFalse(FSources.MetricsSource()('', True, mMetrics));
  Assert.IsFalse(FSources.ArchitectureSource()('', '', mArchitecture, mSettings));
  Assert.IsFalse(FSources.HotspotSource()('', mHotspots, mSettings, mVcs, mError));
  Assert.IsNull(mVcs);
  Assert.AreEqual('', mError);
  Assert.IsFalse(FSources.QuerySource()(mQuery));
  Assert.IsFalse(FSources.QuerySettings()('', mSettings, mRoot));
  Assert.IsFalse(FSources.SymbolPathSource()('', mSettings, mNamespaces));
  Assert.AreEqual(0, Integer(Length(mNamespaces)));
  mRelations := FSources.UnitRelationsOptions()('');
  Assert.IsTrue(mRelations.IncludeLibrary);
  Assert.AreEqual('', mRelations.Root);
end;

procedure TShellSourcesTests.SingleWorkspaceMetrics;
var
  mMetrics: TLspMetricsSource;
  mSettings: TServerSettings;
  mRoot: string;
begin
  AddWorkspace;
  Assert.IsTrue(FSources.MetricsSource()('', False, mMetrics));
  Assert.AreEqual(FRoot, mMetrics.Root);
  Assert.AreEqual('Ordner', mMetrics.Title);
  Assert.IsTrue(FSources.QuerySettings()('', mSettings, mRoot));
  Assert.AreEqual(FRoot, mRoot);
end;

procedure TShellSourcesTests.DefaultsWithoutWorkspace;
var
  mRationale: TRationaleOptions;
begin
  mRationale := FSources.RationaleOptions()('file:///C:/A.pas');
  Assert.AreEqual(TRationaleOptions.FromSettings(FSettings.Loose, '').Enabled, mRationale.Enabled);
  Assert.AreEqual('', mRationale.AdrFolder);
end;

initialization
  TDUnitX.RegisterTestFixture(TShellSourcesTests);

end.
