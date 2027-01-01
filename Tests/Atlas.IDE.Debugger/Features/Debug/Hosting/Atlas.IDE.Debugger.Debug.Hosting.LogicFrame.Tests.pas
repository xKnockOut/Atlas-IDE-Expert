unit Atlas.IDE.Debugger.Debug.Hosting.LogicFrame.Tests;

// Gemeinsame Basis der Frames des Debuggers: Die Dienste kommen erst nach dem Anlegen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugLogicFrameTests = class
  public
    [Test]
    procedure ServicesArriveAfterCreation;
  end;

implementation

uses
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.LogicFrame,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsFrame,
  Atlas.Tests.DebugLogic;

{ TAtlasDebugLogicFrameTests }

procedure TAtlasDebugLogicFrameTests.ServicesArriveAfterCreation;
var
  mHost: TForm;
  mExceptions: TAtlasDebugExceptionsFrame;
  mFrame: TAtlasDebugLogicFrame;
begin
  mHost := TForm.CreateNew(nil);
  try
    mExceptions := TAtlasDebugExceptionsFrame.Create(mHost);
    mExceptions.Parent := mHost;
    mFrame := mExceptions;
    Assert.IsTrue(mFrame.Debug = nil, 'die IDE legt den Frame ohne Dienste an');
    mFrame.Debug := TestDebugLogic;
    Assert.IsTrue(mFrame.Debug = TestDebugLogic);
    Assert.IsTrue(mExceptions.Stack.Debug = TestDebugLogic, 'die Teile bekommen sie mit');
  finally
    mHost.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugLogicFrameTests);

end.
