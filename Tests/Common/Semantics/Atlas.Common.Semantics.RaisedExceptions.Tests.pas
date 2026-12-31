unit Atlas.Common.Semantics.RaisedExceptions.Tests;

// Ergebnis von „Kann auslösen“ (#2598): Weg vom Ziel zur auslösenden Stelle und Vollständigkeit.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Semantics.RaisedExceptions;

type
  [TestFixture]
  TRaisedExceptionsTests = class
  public
    [Test]
    procedure PathRunsFromRaiserToTarget;
    [Test]
    procedure LimitsAreNotEmpty;
  end;

implementation

uses
  Atlas.Tests.RaisedSamples;

procedure TRaisedExceptionsTests.PathRunsFromRaiserToTarget;
var
  mRaises: TRaisedExceptions;
begin
  mRaises := TRaisedSamples.Load;
  Assert.AreEqual('TFileStream.Create ← ReadText ← Load', mRaises.PathText(mRaises.Items[0]));
  Assert.AreEqual('', mRaises.PathText(mRaises.Items[1]));
end;

procedure TRaisedExceptionsTests.LimitsAreNotEmpty;
var
  mRaises: TRaisedExceptions;
begin
  mRaises := Default(TRaisedExceptions);
  Assert.IsTrue(mRaises.IsEmpty);
  mRaises.Truncated := True;
  Assert.IsFalse(mRaises.IsEmpty);
end;

end.
