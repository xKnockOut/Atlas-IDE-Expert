unit Core.Workspace.Sources.Tests;

// Datenquellen der Übersichten: ohne Arbeitsbereich keine Quelle, mit einem Arbeitsbereich Wurzel und Titel des
// Ordners für Metriken, Architektur, Abfragen und Unit-Beziehungen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.WorkspaceSources,
  Core.Workspace.Sources;

type
  [TestFixture]
  TCoreWorkspaceSourcesTests = class
  private
    FBench: TWorkspaceSourcesBench;
    FSources: TCoreWorkspaceSources;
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
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Metrics.Contract,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.Hotspots.Service,
  Atlas.Common.Architecture.Service,
  Atlas.Common.Query.Contract,
  Atlas.Common.Semantics.Rationale,
  Atlas.Common.Architecture.Contract;

{ TCoreWorkspaceSourcesTests }

procedure TCoreWorkspaceSourcesTests.Setup;
begin
  FBench := TWorkspaceSourcesBench.Create;
  FSources := TCoreWorkspaceSources.Create(FBench.Services);
end;

procedure TCoreWorkspaceSourcesTests.TearDown;
begin
  FreeAndNil(FSources);
  FreeAndNil(FBench);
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
  FBench.AddWorkspace;
  Assert.IsTrue(FSources.MetricsSourceFor('', False, mMetrics));
  Assert.AreEqual(FBench.Root, mMetrics.Root);
  Assert.AreEqual('Ordner', mMetrics.Title);
  Assert.IsTrue(FSources.QuerySettings()('', mSettings, mRoot));
  Assert.AreEqual(FBench.Root, mRoot);
end;

procedure TCoreWorkspaceSourcesTests.SingleWorkspaceArchitecture;
var
  mArchitecture: TArchitectureRequest;
  mSettings: TServerSettings;
begin
  FBench.AddWorkspace;
  Assert.IsTrue(FSources.ArchitectureSourceFor('', 'project', mArchitecture, mSettings));
  Assert.AreEqual('project', mArchitecture.Scope);
  Assert.AreEqual(FBench.Root, mArchitecture.Root);
  Assert.AreEqual('Ordner', mArchitecture.Title);
end;

procedure TCoreWorkspaceSourcesTests.SingleWorkspaceQueryAndRelations;
var
  mQuery: TQuerySource;
  mRelations: TUsesGraphOptions;
begin
  FBench.AddWorkspace;
  Assert.IsTrue(FSources.QuerySource()(mQuery));
  mRelations := FSources.UnitRelationsOptionsFor(TPath.Combine(FBench.Root, 'A.pas'));
  Assert.AreEqual(FBench.Root, mRelations.Root);
end;

procedure TCoreWorkspaceSourcesTests.DefaultsWithoutWorkspace;
var
  mRationale: TRationaleOptions;
begin
  mRationale := FSources.RationaleOptionsFor('file:///C:/A.pas');
  Assert.AreEqual(TRationaleOptions.FromSettings(FBench.Settings.Loose, '').Enabled, mRationale.Enabled);
  Assert.AreEqual('', mRationale.AdrFolder);
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreWorkspaceSourcesTests);

end.
