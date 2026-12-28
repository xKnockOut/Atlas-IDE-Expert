unit Atlas.Plugin.Outline.Contract.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasOutlineContractTests = class
  public
    [Test]
    procedure ModelUsesContractNode;
  end;

implementation

uses
  Atlas.Plugin.Outline.Contract,
  Atlas.Plugin.Outline.Model;

{ TAtlasOutlineContractTests }

procedure TAtlasOutlineContractTests.ModelUsesContractNode;
var
  mNodes: Atlas.Plugin.Outline.Contract.TAtlasOutlineNodes;
  mModel: Atlas.Plugin.Outline.Model.TAtlasOutlineNodes;
begin
  SetLength(mNodes, 1);
  mNodes[0].Name := 'Laden';
  mNodes[0].Category := Atlas.Plugin.Outline.Contract.TAtlasOutlineCategory.Method;
  mModel := mNodes;
  Assert.AreEqual('Laden', mModel[0].Name);
  Assert.IsTrue(mModel[0].Category = Atlas.Plugin.Outline.Model.TAtlasOutlineCategory.Method);
  mNodes := nil;
  mModel := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineContractTests);

end.
