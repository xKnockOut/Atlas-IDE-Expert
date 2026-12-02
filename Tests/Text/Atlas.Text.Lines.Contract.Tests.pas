unit Atlas.Text.Lines.Contract.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextPositionContractTests = class
  public
    [Test]
    procedure CompareOrdersLineBeforeCharacter;
    [Test]
    procedure EqualComparesBothParts;
    [Test]
    procedure AliasInLinesIsSameType;
  end;

implementation

uses
  Atlas.Text.Lines.Contract,
  Atlas.Text.Lines;

{ TTextPositionContractTests }

procedure TTextPositionContractTests.CompareOrdersLineBeforeCharacter;
begin
  Assert.IsTrue(Atlas.Text.Lines.Contract.TTextPosition.Compare(Atlas.Text.Lines.Contract.TTextPosition.Create(1, 0),
    Atlas.Text.Lines.Contract.TTextPosition.Create(0, 9)) > 0);
  Assert.IsTrue(Atlas.Text.Lines.Contract.TTextPosition.Compare(Atlas.Text.Lines.Contract.TTextPosition.Create(2, 3),
    Atlas.Text.Lines.Contract.TTextPosition.Create(2, 5)) < 0);
  Assert.AreEqual<Integer>(0, Atlas.Text.Lines.Contract.TTextPosition.Compare(
    Atlas.Text.Lines.Contract.TTextPosition.Create(4, 4), Atlas.Text.Lines.Contract.TTextPosition.Create(4, 4)));
end;

procedure TTextPositionContractTests.EqualComparesBothParts;
var
  mA, mB: Atlas.Text.Lines.Contract.TTextPosition;
begin
  mA := Atlas.Text.Lines.Contract.TTextPosition.Create(3, 7);
  mB := Atlas.Text.Lines.Contract.TTextPosition.Create(3, 7);
  Assert.IsTrue(mA = mB);
  mB.Character := 8;
  Assert.IsTrue(mA <> mB);
end;

procedure TTextPositionContractTests.AliasInLinesIsSameType;
var
  mContract: Atlas.Text.Lines.Contract.TTextPosition;
  mLines: Atlas.Text.Lines.TTextPosition;
begin
  mContract := Atlas.Text.Lines.Contract.TTextPosition.Create(1, 2);
  mLines := mContract;
  Assert.AreEqual<Integer>(5, TLineTable.Build('ab'#10'cd').OffsetAt(mLines));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextPositionContractTests);

end.
