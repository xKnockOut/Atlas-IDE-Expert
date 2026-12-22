unit Shell.Composition.IndexArea.Tests;

// Teilwurzel Index auf einem Kern ohne Ordner und ohne Diagnosen: Index und Uses-Graph bestehen, ein geladenes
// Projekt verteilt Namespaces und Bibliotheksordner, eine fertige Stufe prüft die Konfigurationen in der
// Nachrichtenschleife neu.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Shell.Composition.Core,
  Shell.Composition.DiagnosticsArea,
  Shell.Composition.IndexArea,
  Shell.Composition.TestSupport;

type
  [TestFixture]
  TShellIndexAreaTests = class
  private
    FDocuments: IDocumentStore;
    FCore: TShellCore;
    FDispatcher: TJsonRpcDispatcher;
    FArea: TShellIndexArea;
    /// <summary>Diagnosen zum Index; nil wie beim Beenden.</summary>
    FDiagnostics: TShellDiagnosticsArea;
    /// <summary>Neuprüfungen von FDiagnostics; nil ohne.</summary>
    FRefreshes: TRefreshCounter;
    FProjectStarts: Integer;
    FNamespaceCalls: Integer;
    FRootCalls: Integer;
    FQueued: Integer;
    function NewServices: TShellIndexAreaServices;
    /// <summary>Legt Diagnosen an, die ihre Neuprüfungen in FRefreshes zählen.</summary>
    procedure CreateDiagnostics;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Index und Uses-Graph bestehen ab dem Anlegen.</summary>
    [Test]
    procedure CreatesIndexAndUsesGraph;
    /// <summary>Ein geladenes Projekt startet den Compiler neu und verteilt Namespaces und Bibliotheksordner.</summary>
    [Test]
    procedure ProjectLoadedNotifiesListeners;
    /// <summary>Eine fertige Stufe reiht die neue Prüfung der Konfigurationen in die Nachrichtenschleife ein.</summary>
    [Test]
    procedure IndexStageDoneQueuesRevalidation;
    /// <summary>Nach der Projektstufe und nach dem Ende des Aufbaus wird neu geprüft: Erst am Ende prüfen die Regeln
    /// mit Index, bis dahin schweigen sie.</summary>
    [Test]
    procedure BothIndexStagesRefreshTheChecks;
    /// <summary>Beim Beenden endet der Index nach den Prüfungen: Seine Meldungen bleiben dann ohne Wirkung.</summary>
    [Test]
    procedure StagesAfterTheChecksAreIgnored;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Diagnostics.Anonymizer,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Pascal.Preprocessor;

function NoIndex: ISymbolIndex;
begin
  Result := nil;
end;

function NoSelection(const AOrigin: string): string;
begin
  Result := '';
end;

function NoActive: string;
begin
  Result := '';
end;

{ TShellIndexAreaTests }

function TShellIndexAreaTests.NewServices: TShellIndexAreaServices;
begin
  Result := Default(TShellIndexAreaServices);
  Result.Dispatcher := FDispatcher;
  Result.Core :=
    function: TShellCore
    begin
      Result := FCore;
    end;
  Result.Diagnostics :=
    function: TShellDiagnosticsArea
    begin
      Result := FDiagnostics;
    end;
  Result.Anonymizer :=
    function: ILogAnonymizer
    begin
      Result := nil;
    end;
  Result.ProjectStarted :=
    procedure
    begin
      Inc(FProjectStarts);
    end;
  Result.NamespacesChanged :=
    procedure(const ANames: TArray<string>)
    begin
      Inc(FNamespaceCalls);
    end;
  Result.LibraryRootsChanged :=
    procedure(const ANames: TArray<string>)
    begin
      Inc(FRootCalls);
    end;
  Result.Queue :=
    function(const AWork: TProc): Boolean
    begin
      Inc(FQueued);
      Result := True;
    end;
end;

procedure TShellIndexAreaTests.CreateDiagnostics;
var
  mServices: TShellDiagnosticsAreaServices;
begin
  mServices := Default(TShellDiagnosticsAreaServices);
  mServices.Logger := TLogger.Create;
  mServices.Dispatcher := FDispatcher;
  mServices.Documents := FDocuments;
  mServices.Core :=
    function: TShellCore
    begin
      Result := FCore;
    end;
  FDiagnostics := TShellDiagnosticsArea.Create(mServices);
  FRefreshes := TRefreshCounter.Create(FDiagnostics.Syntax);
end;

procedure TShellIndexAreaTests.Setup;
var
  mCoreServices: TShellCoreServices;
begin
  FDocuments := TDocumentStore.Create;
  mCoreServices := Default(TShellCoreServices);
  mCoreServices.Logger := TLogger.Create;
  mCoreServices.Documents := FDocuments;
  mCoreServices.Index := NoIndex;
  mCoreServices.SelectedProject := NoSelection;
  mCoreServices.ActiveProject := NoActive;
  FCore := TShellCore.Create(mCoreServices);
  FDispatcher := TJsonRpcDispatcher.Create;
  FProjectStarts := 0;
  FNamespaceCalls := 0;
  FRootCalls := 0;
  FQueued := 0;
  FArea := TShellIndexArea.Create(NewServices);
end;

procedure TShellIndexAreaTests.TearDown;
begin
  // Declared(X) hält den Index; ohne Abmelden lebte er bis zum Programmende.
  TPascalPreprocessor.SetDeclaredProvider(nil);
  FreeAndNil(FDiagnostics);
  FreeAndNil(FRefreshes);
  FreeAndNil(FArea);
  FreeAndNil(FDispatcher);
  FDocuments := nil;
  FCore.FreeWorkspaces;
  FreeAndNil(FCore);
end;

procedure TShellIndexAreaTests.CreatesIndexAndUsesGraph;
begin
  Assert.IsNotNull(FArea.Index);
  Assert.IsNotNull(FArea.UsesGraph);
end;

procedure TShellIndexAreaTests.ProjectLoadedNotifiesListeners;
begin
  FArea.ProjectLoaded;
  Assert.AreEqual(1, FProjectStarts);
  Assert.AreEqual(1, FNamespaceCalls);
  Assert.AreEqual(1, FRootCalls);
end;

procedure TShellIndexAreaTests.IndexStageDoneQueuesRevalidation;
begin
  FArea.IndexStageDone(True);
  Assert.AreEqual(1, FQueued);
end;

procedure TShellIndexAreaTests.BothIndexStagesRefreshTheChecks;
begin
  CreateDiagnostics;
  FArea.IndexStageDone(True);
  Assert.IsTrue(FRefreshes.Reached(1), 'Projektstufe');
  FArea.IndexStageDone(False);
  Assert.IsTrue(FRefreshes.Reached(2), 'Ende des Aufbaus');
end;

procedure TShellIndexAreaTests.StagesAfterTheChecksAreIgnored;
begin
  CreateDiagnostics;
  FDiagnostics.FreeChecks;
  FArea.ProjectLoaded;
  FArea.IndexStageDone(True);
  FArea.IndexStageDone(False);
  Assert.AreEqual(0, FRefreshes.Count);
  Assert.AreEqual(2, FQueued, 'die Konfigurationen prüft die Nachrichtenschleife weiter');
end;

initialization
  TDUnitX.RegisterTestFixture(TShellIndexAreaTests);

end.
