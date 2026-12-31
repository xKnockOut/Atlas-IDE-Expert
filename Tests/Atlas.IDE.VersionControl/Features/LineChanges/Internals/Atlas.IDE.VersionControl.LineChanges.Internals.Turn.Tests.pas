/// <summary>Tests für den Abschnitt eines Stands der Änderungsmarken.</summary>
unit Atlas.IDE.VersionControl.LineChanges.Internals.Turn.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasLineTurn.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineTurnTests = class
  public
    /// <summary>Gilt ab dem Anlegen bis Expire, auch für den, der nur IAtlasLineTurn hält.</summary>
    [Test]
    procedure ValidUntilExpired;
  end;

implementation

uses
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch,
  Atlas.IDE.VersionControl.LineChanges.Internals.Turn;

{ TAtlasLineTurnTests }

procedure TAtlasLineTurnTests.ValidUntilExpired;
var
  mOwner: IAtlasEndingTurn;
  mTurn: IAtlasLineTurn;
begin
  mOwner := TAtlasLineTurn.Create;
  mTurn := mOwner;
  Assert.IsTrue(mTurn.Valid);
  mOwner.Expire;
  Assert.IsFalse(mTurn.Valid);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineTurnTests);

end.
