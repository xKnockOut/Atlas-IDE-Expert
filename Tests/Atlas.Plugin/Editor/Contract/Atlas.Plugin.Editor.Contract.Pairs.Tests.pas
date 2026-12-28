unit Atlas.Plugin.Editor.Contract.Pairs.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasPairsContractTests = class
  public
    [Test]
    procedure AnalyzeFillsContractTypes;
  end;

implementation

uses
  Atlas.Plugin.Editor.Contract.Pairs,
  Atlas.Plugin.Editor.Pairs;

{ TAtlasPairsContractTests }

procedure TAtlasPairsContractTests.AnalyzeFillsContractTypes;
var
  mTokens: TArray<Atlas.Plugin.Editor.Contract.Pairs.TAtlasPairToken>;
  mBlocks: TArray<Atlas.Plugin.Editor.Contract.Pairs.TAtlasPairBlock>;
begin
  mTokens := TAtlasPairs.Analyze('begin' + sLineBreak + 'end;', mBlocks);
  Assert.AreEqual<Integer>(2, Integer(Length(mTokens)));
  Assert.AreEqual<Integer>(1, mTokens[1].Line);
  Assert.IsFalse(mTokens[1].Unpaired);
  Assert.AreEqual<Integer>(1, Integer(Length(mBlocks)));
  Assert.AreEqual<Integer>(0, mBlocks[0].OpenLine);
  Assert.AreEqual<Integer>(1, mBlocks[0].CloseLine);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPairsContractTests);

end.
