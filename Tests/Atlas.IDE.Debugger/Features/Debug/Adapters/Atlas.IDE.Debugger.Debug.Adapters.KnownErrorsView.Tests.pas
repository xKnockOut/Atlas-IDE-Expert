unit Atlas.IDE.Debugger.Debug.Adapters.KnownErrorsView.Tests;

// Test für den Empfänger der Meldung des Trackers (#2460) ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugKnownErrorsViewAdapterTests = class
  public
    [Test]
    procedure PassesOnMessage;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.KnownErrors,
  Atlas.IDE.Debugger.Debug.Adapters.KnownErrorsView;

{ TAtlasDebugKnownErrorsViewAdapterTests }

procedure TAtlasDebugKnownErrorsViewAdapterTests.PassesOnMessage;
var
  mView: IAtlasKnownErrorsView;
  mCount: Integer;
begin
  mCount := 0;
  mView := TAtlasDebugKnownErrorsViewAdapter.Create(
    procedure
    begin
      Inc(mCount);
    end);
  mView.KnownErrorsChanged;
  mView.KnownErrorsChanged;
  Assert.AreEqual(2, mCount);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugKnownErrorsViewAdapterTests);

end.
