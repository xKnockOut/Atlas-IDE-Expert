unit Shell.Composition.Sources.Tests;

// Datenquellen als Funktionen der Features: Jede reicht das Ergebnis aus Core.Workspace.Sources durch, ohne
// Arbeitsbereich keine Quelle, sonst Wurzel und Titel des Ordners.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.WorkspaceSources,
  Shell.Composition.Sources;

type
  [TestFixture]
  TShellSourcesTests = class
  private
    FBench: TWorkspaceSourcesBench;
    FSources: TShellSources;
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
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Metrics.Contract,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.Hotspots.Service,
  Atlas.Common.Architecture.Service,
  Atlas.Common.Query.Contract,
  Lsp.Contract.Metrics,
  Atlas.Common.Semantics.Rationale,
  Atlas.Common.Architecture.Contract;

{ TShellSourcesTests }

procedure TShellSourcesTests.Setup;
begin
  FBench := TWorkspaceSourcesBench.Create;
  FSources := TShellSources.Create(FBench.Services, nil);
end;

procedure TShellSourcesTests.TearDown;
begin
  FreeAndNil(FSources);
  FreeAndNil(FBench);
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
  FBench.AddWorkspace;
  Assert.IsTrue(FSources.MetricsSource()('', False, mMetrics));
  Assert.AreEqual(FBench.Root, mMetrics.Root);
  Assert.AreEqual('Ordner', mMetrics.Title);
  Assert.IsTrue(FSources.QuerySettings()('', mSettings, mRoot));
  Assert.AreEqual(FBench.Root, mRoot);
end;

procedure TShellSourcesTests.DefaultsWithoutWorkspace;
var
  mRationale: TRationaleOptions;
begin
  mRationale := FSources.RationaleOptions()('file:///C:/A.pas');
  Assert.AreEqual(TRationaleOptions.FromSettings(FBench.Settings.Loose, '').Enabled, mRationale.Enabled);
  Assert.AreEqual('', mRationale.AdrFolder);
end;

initialization
  TDUnitX.RegisterTestFixture(TShellSourcesTests);

end.
