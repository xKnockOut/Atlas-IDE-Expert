unit Atlas.IDE.Debugger.Debug.Composition.Tests;

// Tests der Composition des Debuggers (#3093): Logik des Hostings setzen und zurücknehmen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugCompositionTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UseSetsCallStackLogic;
    [Test]
    procedure ReleaseClearsLogic;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  Atlas.IDE.Debugger.Debug.Composition;

procedure TAtlasDebugCompositionTests.TearDown;
begin
  // Andere Tests des Hostings erwarten die Logik (Atlas.Tests.DebugLogic).
  UseDebugLogic;
end;

procedure TAtlasDebugCompositionTests.UseSetsCallStackLogic;
var
  mFrames: TAtlasDebugFrames;
begin
  UseDebugLogic;
  Assert.IsTrue(TAtlasDebugCallStackSlot.Assigned);
  Assert.AreEqual('Unit1.TForm1.Button1Click',
    TAtlasDebugCallStackSlot.Get.RoutineOf('Unit1.TForm1.Button1Click(Self=$02A3F2C0)'));
  mFrames := [TAtlasDebugFrame.Create(':00401000 Project1.exe', '', 0),
    TAtlasDebugFrame.Create('Unit1.Laden', 'C:\P\Unit1.pas', 12)];
  Assert.AreEqual(1, TAtlasDebugCallStackSlot.Get.FirstWithSource(mFrames));
end;

procedure TAtlasDebugCompositionTests.ReleaseClearsLogic;
var
  mLogic: TAtlasDebugCallStackLogic;
begin
  UseDebugLogic;
  ReleaseDebugLogic;
  Assert.IsFalse(TAtlasDebugCallStackSlot.Assigned);
  mLogic := TAtlasDebugCallStackSlot.Get;
  Assert.IsFalse(Assigned(mLogic.RoutineOf));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugCompositionTests);

end.
