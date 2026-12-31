unit Atlas.Common.Mutation.Operators.Tests;

// Tests der Kennungen der Mutationsoperatoren und des Anwendens eines Mutanten (#1460).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMutationOperatorsTests = class
  public
    /// <summary>Jeder Operator kommt über seine Kennung zurück.</summary>
    [Test]
    procedure EveryIdReadsBack;
    /// <summary>Unbekannte Kennungen kommen getrennt zurück, leere fallen weg.</summary>
    [Test]
    procedure UnknownIdsAreReported;
    /// <summary>Apply ersetzt genau den Bereich zwischen den Offsets.</summary>
    [Test]
    procedure ApplyReplacesRange;
  end;

implementation

uses
  Atlas.Common.Mutation.Contract,
  Atlas.Common.Mutation.Operators;

{ TMutationOperatorsTests }

procedure TMutationOperatorsTests.EveryIdReadsBack;
var
  mOperator, mRead: TMutationOperator;
begin
  for mOperator := Low(TMutationOperator) to High(TMutationOperator) do
  begin
    Assert.IsTrue(mOperator in TMutation.AllOperators);
    Assert.IsTrue(TMutation.TryParseOperator(TMutation.OperatorId(mOperator), mRead));
    Assert.IsTrue(mOperator = mRead, TMutation.OperatorId(mOperator));
  end;
end;

procedure TMutationOperatorsTests.UnknownIdsAreReported;
var
  mUnknown: TArray<string>;
  mOperators: TMutationOperators;
begin
  mOperators := TMutation.ParseOperators(TArray<string>.Create('Boundary', 'x', ' ', 'exit'), mUnknown);
  Assert.IsTrue(mOperators = [TMutationOperator.Boundary, TMutationOperator.ExitDefault]);
  Assert.AreEqual(1, Integer(Length(mUnknown)));
  Assert.AreEqual('x', mUnknown[0]);
end;

procedure TMutationOperatorsTests.ApplyReplacesRange;
var
  mMutant: TMutant;
begin
  mMutant := Default(TMutant);
  mMutant.StartOffset := 5;
  mMutant.EndOffset := 6;
  mMutant.Replacement := '>=';
  Assert.AreEqual('if A >= B', TMutation.Apply('if A < B', mMutant));
end;

initialization
  TDUnitX.RegisterTestFixture(TMutationOperatorsTests);

end.
