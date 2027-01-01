unit Editing.Adapters.TestUnitCommands.Tests;

// Befehle der Testunits: Anmeldung nebenläufig, die Antwort kommt aus den Testunits bzw. aus dem gelesenen Text.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TEditingTestUnitCommandsTests = class
  public
    [Test]
    procedure TestUnitCommandsRunConcurrently;
    [Test]
    procedure CaseCommandsReadByUri;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Tests.EditingTestUnits,
  Editing.Adapters.TestUnitCommands,
  Editing.Contract.TestUnits,
  Editing.Internals.BoundaryCases.Protocol,
  Editing.Internals.BoundaryTests.Protocol,
  Editing.Internals.MutantCases.Protocol,
  Editing.Internals.PropertyCases,
  Editing.Internals.TestFromDebug.Protocol,
  Editing.Internals.TestUnits.Protocol,
  Editing.Providers.TestUnits,
  Lsp.Adapters.Commands;

{ TEditingTestUnitCommandsTests }

procedure TEditingTestUnitCommandsTests.TestUnitCommandsRunConcurrently;
var
  mCommands: TLspCommands;
  mFeature: IServerCommandFeature;
  mTestUnits: IEditingTestUnits;
  mName: string;
begin
  mTestUnits := TEditingTestUnitsProvider.Create(TEditingTestUnitBench.Services(True));
  mFeature := TEditingTestUnitCommands.Create(mTestUnits);
  mCommands := TLspCommands.Create;
  try
    mFeature.RegisterCommands(mCommands);
    for mName in TArray<string>.Create(TTestUnitsProtocol.cCommand, TTestFromDebugProtocol.cCommand,
      TBoundaryTestsProtocol.cCommand) do
    begin
      Assert.IsTrue(mCommands.IsConcurrentCommand(mName), mName);
    end;
  finally
    mCommands.Free;
  end;
end;

procedure TEditingTestUnitCommandsTests.CaseCommandsReadByUri;
const
  cUri = 'file:///C:/P/A.pas';
var
  mCommands: TLspCommands;
  mFeature: IServerCommandFeature;
  mArguments: TJSONArray;
  mAsked, mName: string;
begin
  mAsked := '';
  mFeature := TEditingTestCaseCommands.Create(
    function(const AUri: string; out AText: string): Boolean
    begin
      mAsked := AUri;
      AText := '';
      Result := False;
    end, nil);
  mCommands := TLspCommands.Create;
  mArguments := TJSONObject.ParseJSONValue('["' + cUri + '",0]') as TJSONArray;
  try
    mFeature.RegisterCommands(mCommands);
    for mName in TArray<string>.Create(TBoundaryCasesProtocol.cCommand, TPropertyCases.cCommand,
      TMutantCasesProtocol.cCommand) do
    begin
      Assert.IsTrue(mCommands.IsConcurrentCommand(mName), mName);
    end;
    try
      mCommands.Execute(TBoundaryCasesProtocol.cCommand, mArguments).Free;
    except
      on EJsonRpcError do
        Assert.AreEqual(cUri, mAsked, 'nicht lesbar');
    end;
    Assert.AreEqual(cUri, mAsked);
  finally
    mArguments.Free;
    mCommands.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TEditingTestUnitCommandsTests);

end.
