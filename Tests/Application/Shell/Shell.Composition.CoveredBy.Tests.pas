unit Shell.Composition.CoveredBy.Tests;

// „Getestet von“ der Komposition (#1778, #1783): Suchraum wie die betroffenen Tests.

interface

uses
  DUnitX.TestFramework,
  Shell.Composition.Workspaces,
  Shell.Composition.Settings,
  Shell.Composition.AffectedTests;

type
  [TestFixture]
  TShellCoveredByRequestTests = class
  private
    FRegistry: TShellWorkspaceRegistry;
    FSettings: TShellSettings;
    FServices: TShellAffectedTestsServices;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Suchraum wie die betroffenen Tests: Projektdateien und Optionen der Auswirkungsanalyse.</summary>
    [Test]
    procedure ScopeFollowsAffectedTests;
    /// <summary>atlas/untestedMethods antwortet über den Verteiler mit dem Suchraum der Komposition.</summary>
    [Test]
    procedure FeatureAnswersWithScope;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Semantics.Impact,
  Editing.Contract.TestUnits,
  Lsp.Adapters.CoveredBy,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Tests.LspRequests,
  Shell.Composition.CoveredBy;

const
  cUri = 'file:///C:/Projekt/ATest.pas';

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

function NoFiles: TArray<string>;
begin
  Result := nil;
end;

function NoContext(const AUri: string; out AProgram: TEditingTestProgram): Boolean;
begin
  AProgram := Default(TEditingTestProgram);
  Result := False;
end;

function NoNames: TArray<string>;
begin
  Result := nil;
end;

function DefaultImpact(const AUri: string): TImpactOptions;
begin
  Result := TImpactOptions.Default;
end;

{ TShellCoveredByRequestTests }

procedure TShellCoveredByRequestTests.Setup;
var
  mRegistry: TShellWorkspaceRegistryServices;
begin
  mRegistry := Default(TShellWorkspaceRegistryServices);
  mRegistry.Logger := TLogger.Create;
  mRegistry.SelectedProject := NoSelection;
  mRegistry.ActiveProject := NoActive;
  mRegistry.ReadText := NoText;
  FRegistry := TShellWorkspaceRegistry.Create(mRegistry);
  FSettings := TShellSettings.Create(FRegistry, NoLanguageLevel);
  FServices := Default(TShellAffectedTestsServices);
  FServices.Workspaces := FRegistry;
  FServices.Settings := FSettings;
  FServices.ReadText := NoText;
  FServices.ProjectFiles := NoFiles;
  FServices.TestProgramOf := NoContext;
  FServices.ImpactOptions := DefaultImpact;
end;

procedure TShellCoveredByRequestTests.TearDown;
begin
  FServices := Default(TShellAffectedTestsServices);
  FreeAndNil(FSettings);
  FreeAndNil(FRegistry);
end;

procedure TShellCoveredByRequestTests.ScopeFollowsAffectedTests;
var
  mScope: TLspTestScope;
begin
  mScope := TShellCoveredByRequest.ScopeFor(FServices, cUri);
  Assert.AreEqual(0, Integer(Length(mScope.Files)));
  Assert.AreEqual(TImpactOptions.Default.TimeoutMs, mScope.Options.TimeoutMs);
end;

procedure TShellCoveredByRequestTests.FeatureAnswersWithScope;
var
  mBench: TLspRequestBench;
  mFeature: IJsonRpcFeature;
begin
  FServices.Namespaces := NoNames;
  mFeature := TShellCoveredByRequest.NewFeature(FServices);
  mBench := TLspRequestBench.Create;
  try
    mFeature.Attach(mBench.Dispatcher);
    Assert.Contains(mBench.ResultOf('atlas/untestedMethods', '{"textDocument":{"uri":"' + cUri + '"}}'),
      '"skipped":0');
  finally
    mBench.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellCoveredByRequestTests);

end.
