unit Atlas.Plugin.Lsp.Contract.AccessChains.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasAccessChainsContractTests = class
  public
    [Test]
    procedure AliasTakesContractChains;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Contract.AccessChains,
  Atlas.Plugin.Lsp.AccessChains;

{ TAtlasAccessChainsContractTests }

procedure TAtlasAccessChainsContractTests.AliasTakesContractChains;
var
  mContract: Atlas.Plugin.Lsp.Contract.AccessChains.TAtlasAvChains;
  mChains: Atlas.Plugin.Lsp.AccessChains.TAtlasAvChains;
begin
  mContract := Default(Atlas.Plugin.Lsp.Contract.AccessChains.TAtlasAvChains);
  mContract.Found := True;
  SetLength(mContract.Chains, 1);
  mContract.Chains[0].Text := 'A.B';
  mChains := mContract;
  Assert.IsTrue(mChains.Found);
  Assert.AreEqual('A.B', mChains.Chains[0].Text);
  Assert.AreEqual<Integer>(8, TAtlasAvJson.PointerSize('Win64'));
  mContract := Default(Atlas.Plugin.Lsp.Contract.AccessChains.TAtlasAvChains);
  mChains := Default(Atlas.Plugin.Lsp.AccessChains.TAtlasAvChains);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAccessChainsContractTests);

end.
