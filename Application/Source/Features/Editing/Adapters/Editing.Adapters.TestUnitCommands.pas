/// <summary>Befehle der Testunits: Gegenstück, Test aus dem Debug-Halt, Grenzfälle übernehmen und Testfälle
/// ermitteln.</summary>
/// <remarks>TEditingTestUnitCommands meldet atlas.server.testUnit (#274), testFromDebugStop (#1873) und boundaryTests
/// (#2173) an, TEditingTestCaseCommands atlas.server.boundaryCases (#2173), propertyCase (#2629) und mutantCases
/// (#2406). Alle laufen nebenläufig.</remarks>
unit Editing.Adapters.TestUnitCommands;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Editing.Contract.TestUnits;

type
  /// <summary>Befehle über IEditingTestUnits.</summary>
  TEditingTestUnitCommands = class(TInterfacedObject, IServerCommandFeature)
  private
    FTestUnits: IEditingTestUnits;
    /// <summary>Befehl atlas.server.testUnit.</summary>
    function RunCounterpart(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl atlas.server.testFromDebugStop.</summary>
    function RunFromDebug(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl atlas.server.boundaryTests.</summary>
    function RunBoundaryTests(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>Befehle mit den Testunits ATestUnits.</summary>
    constructor Create(const ATestUnits: IEditingTestUnits);
    /// <inheritdoc/>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
  end;

  /// <summary>Befehle, die Testfälle zu einer Routine ermitteln.</summary>
  TEditingTestCaseCommands = class(TInterfacedObject, IServerCommandFeature)
  private
    /// <summary>Quelle der Symbole je Datei (Projekt); nil = Vordefinitionen.</summary>
    FSourceOf: TPascalSourceFunc;
    FReadUri: TDocumentReadText;
    /// <summary>Befehl atlas.server.boundaryCases.</summary>
    function RunBoundaryCases(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl atlas.server.propertyCase.</summary>
    function RunPropertyCase(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl atlas.server.mutantCases.</summary>
    function RunMutantCases(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>Befehle, die Dateien über AReadUri nach ihrer URI lesen.</summary>
    constructor Create(const AReadUri: TDocumentReadText; const ASourceOf: TPascalSourceFunc);
    /// <inheritdoc/>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
  end;

implementation

uses
  Editing.Internals.BoundaryCases.Protocol,
  Editing.Internals.BoundaryTests.Protocol,
  Editing.Internals.MutantCases.Protocol,
  Editing.Internals.PropertyCases,
  Editing.Internals.TestFromDebug.Protocol,
  Editing.Internals.TestUnits.Protocol;

{ TEditingTestUnitCommands }

constructor TEditingTestUnitCommands.Create(const ATestUnits: IEditingTestUnits);
begin
  inherited Create;
  FTestUnits := ATestUnits;
end;

function TEditingTestUnitCommands.RunCounterpart(const AArguments: TJSONArray): TJSONValue;
begin
  Result := FTestUnits.Counterpart(AArguments);
end;

function TEditingTestUnitCommands.RunFromDebug(const AArguments: TJSONArray): TJSONValue;
begin
  Result := FTestUnits.TestFromDebugStop(AArguments);
end;

function TEditingTestUnitCommands.RunBoundaryTests(const AArguments: TJSONArray): TJSONValue;
begin
  Result := FTestUnits.BoundaryTests(AArguments);
end;

procedure TEditingTestUnitCommands.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  // Nebenläufig: derselbe Weg wie die Code-Aktionen (sonst bis 9 s in der Schlange).
  ARegistrar.RegisterConcurrent(TTestUnitsProtocol.cCommand, RunCounterpart);
  ARegistrar.RegisterConcurrent(TTestFromDebugProtocol.cCommand, RunFromDebug);
  ARegistrar.RegisterConcurrent(TBoundaryTestsProtocol.cCommand, RunBoundaryTests);
end;

{ TEditingTestCaseCommands }

constructor TEditingTestCaseCommands.Create(const AReadUri: TDocumentReadText; const ASourceOf: TPascalSourceFunc);
begin
  inherited Create;
  FSourceOf := ASourceOf;
  FReadUri := AReadUri;
end;

function TEditingTestCaseCommands.RunBoundaryCases(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TBoundaryCasesProtocol.Execute(AArguments, FReadUri, FSourceOf);
end;

function TEditingTestCaseCommands.RunPropertyCase(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TPropertyCases.Execute(AArguments, FReadUri);
end;

function TEditingTestCaseCommands.RunMutantCases(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TMutantCasesProtocol.Execute(AArguments, FReadUri, FSourceOf);
end;

procedure TEditingTestCaseCommands.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(TBoundaryCasesProtocol.cCommand, RunBoundaryCases);
  ARegistrar.RegisterConcurrent(TPropertyCases.cCommand, RunPropertyCase);
  ARegistrar.RegisterConcurrent(TMutantCasesProtocol.cCommand, RunMutantCases);
end;

end.
