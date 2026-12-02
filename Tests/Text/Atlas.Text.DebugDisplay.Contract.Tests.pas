unit Atlas.Text.DebugDisplay.Contract.Tests;

// Tests für den Werttyp der eigenen Wertdarstellung (#854, #3093): Atlas.Text.DebugDisplay reicht die Herkunft einer
// Regel aus dem Contract unter demselben Namen weiter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextDebugDisplayContractTests = class
  public
    [Test]
    procedure OriginIsTheSameType;
  end;

implementation

uses
  Atlas.Text.DebugDisplay.Contract,
  Atlas.Text.DebugDisplay;

procedure TTextDebugDisplayContractTests.OriginIsTheSameType;
var
  mSource: TDebugDisplaySource;
  mOrigin: Atlas.Text.DebugDisplay.Contract.TDebugDisplayOrigin;
begin
  mSource := Default(TDebugDisplaySource);
  mOrigin := Atlas.Text.DebugDisplay.Contract.TDebugDisplayOrigin.Project;
  mSource.Origin := mOrigin;
  Assert.AreEqual(Ord(Atlas.Text.DebugDisplay.TDebugDisplayOrigin.Project), Ord(mSource.Origin));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextDebugDisplayContractTests);

end.
