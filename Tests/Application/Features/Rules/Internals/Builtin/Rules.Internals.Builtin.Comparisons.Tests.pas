unit Rules.Internals.Builtin.Comparisons.Tests;

// Tests der Vergleichsoperatoren als Text: Seiten tauschen und verneinen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TComparisonTests = class
  public
    [Test]
    procedure MirroredSwapsTheDirection;
    [Test]
    procedure MirroredKeepsEqualityAndUnknownText;
    [Test]
    procedure NegatedGivesTheOpposite;
    [Test]
    procedure NegatedKeepsUnknownText;
    [Test]
    procedure NegatingTwiceGivesTheOriginal;
  end;

implementation

uses
  Rules.Internals.Builtin.Comparisons;

{ TComparisonTests }

procedure TComparisonTests.MirroredSwapsTheDirection;
begin
  Assert.AreEqual('>', MirroredComparison('<'));
  Assert.AreEqual('<', MirroredComparison('>'));
  Assert.AreEqual('>=', MirroredComparison('<='));
  Assert.AreEqual('<=', MirroredComparison('>='));
end;

procedure TComparisonTests.MirroredKeepsEqualityAndUnknownText;
begin
  Assert.AreEqual('=', MirroredComparison('='));
  Assert.AreEqual('<>', MirroredComparison('<>'));
  Assert.AreEqual('in', MirroredComparison('in'));
end;

procedure TComparisonTests.NegatedGivesTheOpposite;
begin
  Assert.AreEqual('<>', NegatedComparison('='));
  Assert.AreEqual('=', NegatedComparison('<>'));
  Assert.AreEqual('>=', NegatedComparison('<'));
  Assert.AreEqual('<', NegatedComparison('>='));
  Assert.AreEqual('>', NegatedComparison('<='));
  Assert.AreEqual('<=', NegatedComparison('>'));
end;

procedure TComparisonTests.NegatedKeepsUnknownText;
begin
  Assert.AreEqual('in', NegatedComparison('in'));
end;

procedure TComparisonTests.NegatingTwiceGivesTheOriginal;
const
  cOperators: array[0..5] of string = ('=', '<>', '<', '<=', '>', '>=');
var
  mOperator: string;
begin
  for mOperator in cOperators do
  begin
    Assert.AreEqual(mOperator, NegatedComparison(NegatedComparison(mOperator)));
    Assert.AreEqual(mOperator, MirroredComparison(MirroredComparison(mOperator)));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TComparisonTests);

end.
