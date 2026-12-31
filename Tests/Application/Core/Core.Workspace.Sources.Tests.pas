unit Core.Workspace.Sources.Tests;

// Datenquellen der Übersichten: ohne Arbeitsbereich keine Quelle, mit einem Arbeitsbereich Wurzel und Titel des
// Ordners für Metriken, Architektur, Abfragen und Unit-Beziehungen.

interface

uses
  DUnitX.TestFramework,
  Core.Workspace,
  Core.Workspace.Registry,
  Core.Workspace.Settings,
  Core.Workspace.Sources;

type
  [TestFixture]
  TCoreWorkspaceSourcesTests = class
  private
    FRegistry: TCoreWorkspaceRegistry;
    FSettings: TCoreWorkspaceSettings;
    FSources: TCoreWorkspaceSources;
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
    /// <summary>Architektur im Umfang „project“ übernimmt Wurzel, Titel und Umfang.</summary>
    [Test]
    procedure SingleWorkspaceArchitecture;
    /// <summary>Abfragen und Unit-Beziehungen nehmen den einzigen Arbeitsbereich.</summary>
    [Test]
    procedure SingleWorkspaceQueryAndRelations;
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

{ TCoreWorkspaceSourcesTests }

procedure TCoreWorkspaceSourcesTests.AddWorkspace;
begin
  FRegistry.Add(TCoreWorkspace.Create(FRoot, 'Ordner', TCoreWorkspaceServices.Create(TDocumentStore.Create,
    TJsonRpcStreamTransport.Create(nil, TBytesStream.Create, True), TLogger.Create, TSymbolIndex.Create,
    'atlas-test-index', TShellPlatformAdapters.WorkspaceFactories)));
end;

procedure TCoreWorkspaceSourcesTests.Setup;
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
  FSources := TCoreWorkspaceSources.Create(mServices);
  FRoot := TPath.Combine(TPath.GetTempPath, 'AtlasSources');
end;

procedure TCoreWorkspaceSourcesTests.TearDown;
begin
  FreeAndNil(FSources);
  FreeAndNil(FSettings);
  FreeAndNil(FRegistry);
  FRoot := '';
end;

procedure TCoreWorkspaceSourcesTests.NoWorkspaceNoSource;
var
  mMetrics: TCoreProjectSource;
  mArchitecture: TArchitectureRequest;
  mHotspots: THotspotRequest;
  mQuery: TQuerySource;
  mSettings: TServerSettings;
  mVcs: IHotspotVcs;
  mError, mRoot: string;
  mNamespaces: TArray<string>;
  mRelations: TUsesGraphOptions;
begin
  Assert.IsFalse(FSources.MetricsSourceFor('', True, mMetrics));
  Assert.IsFalse(FSources.ArchitectureSourceFor('', '', mArchitecture, mSettings));
  Assert.IsFalse(FSources.HotspotSourceFor('', mHotspots, mSettings, mVcs, mError));
  Assert.IsNull(mVcs);
  Assert.AreEqual('', mError);
  Assert.IsFalse(FSources.QuerySource()(mQuery));
  Assert.IsFalse(FSources.QuerySettings()('', mSettings, mRoot));
  Assert.IsFalse(FSources.SymbolPathSourceFor('', mSettings, mNamespaces));
  Assert.AreEqual(0, Integer(Length(mNamespaces)));
  mRelations := FSources.UnitRelationsOptionsFor('');
  Assert.IsTrue(mRelations.IncludeLibrary);
  Assert.AreEqual('', mRelations.Root);
end;

procedure TCoreWorkspaceSourcesTests.SingleWorkspaceMetrics;
var
  mMetrics: TCoreProjectSource;
  mSettings: TServerSettings;
  mRoot: string;
begin
  AddWorkspace;
  Assert.IsTrue(FSources.MetricsSourceFor('', False, mMetrics));
  Assert.AreEqual(FRoot, mMetrics.Root);
  Assert.AreEqual('Ordner', mMetrics.Title);
  Assert.IsTrue(FSources.QuerySettings()('', mSettings, mRoot));
  Assert.AreEqual(FRoot, mRoot);
end;

procedure TCoreWorkspaceSourcesTests.SingleWorkspaceArchitecture;
var
  mArchitecture: TArchitectureRequest;
  mSettings: TServerSettings;
begin
  AddWorkspace;
  Assert.IsTrue(FSources.ArchitectureSourceFor('', 'project', mArchitecture, mSettings));
  Assert.AreEqual('project', mArchitecture.Scope);
  Assert.AreEqual(FRoot, mArchitecture.Root);
  Assert.AreEqual('Ordner', mArchitecture.Title);
end;

procedure TCoreWorkspaceSourcesTests.SingleWorkspaceQueryAndRelations;
var
  mQuery: TQuerySource;
  mRelations: TUsesGraphOptions;
begin
  AddWorkspace;
  Assert.IsTrue(FSources.QuerySource()(mQuery));
  mRelations := FSources.UnitRelationsOptionsFor(TPath.Combine(FRoot, 'A.pas'));
  Assert.AreEqual(FRoot, mRelations.Root);
end;

procedure TCoreWorkspaceSourcesTests.DefaultsWithoutWorkspace;
var
  mRationale: TRationaleOptions;
begin
  mRationale := FSources.RationaleOptionsFor('file:///C:/A.pas');
  Assert.AreEqual(TRationaleOptions.FromSettings(FSettings.Loose, '').Enabled, mRationale.Enabled);
  Assert.AreEqual('', mRationale.AdrFolder);
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreWorkspaceSourcesTests);

end.
