unit Atlas.Text.StepFilter.Contract.Tests;

// Tests der Arten des Schrittfilters als Werttyp (#850, #3093): Die Arten bilden eine Menge, und der alte Name in
// Atlas.Text.StepFilter ist derselbe Typ.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TStepFilterContractTests = class
  public
    [Test]
    procedure KindsFormASet;
    [Test]
    procedure AliasIsSameType;
  end;

implementation

uses
  Atlas.Text.StepFilter.Contract,
  Atlas.Text.StepFilter;

procedure TStepFilterContractTests.KindsFormASet;
var
  mKinds: Atlas.Text.StepFilter.Contract.TStepFilterKinds;
begin
  mKinds := [TStepFilterKind.Getters, TStepFilterKind.Operators];
  Assert.IsTrue(TStepFilterKind.Getters in mKinds);
  Assert.IsFalse(TStepFilterKind.Setters in mKinds);
end;

procedure TStepFilterContractTests.AliasIsSameType;
var
  mKinds: Atlas.Text.StepFilter.Contract.TStepFilterKinds;
begin
  mKinds := TStepFilterNames.ParseKinds('getters,emptyConstructors');
  Assert.IsTrue(TStepFilterKind.EmptyConstructors in mKinds);
  Assert.AreEqual('getters,emptyConstructors', TStepFilterNames.KindsText(mKinds));
end;

initialization
  TDUnitX.RegisterTestFixture(TStepFilterContractTests);

end.
