unit Atlas.IDE.Debugger.Debug.Hosting.Services.Tests;

// Dienste des Debuggers: Was noch eingereiht ist, läuft nach dem Abmelden des Moduls nicht mehr.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Hosting.Services;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugServicesTests = class
  private
    FServices: TAtlasDebugServices;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure LaterRunsAfterTheCurrentEvent;
    [Test]
    procedure NothingRunsAfterFinish;
    [Test]
    procedure MarkEndsWithTheServices;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Debugger.Debug.Composition,
  Atlas.IDE.Debugger.Debug.Hosting.Host,
  Atlas.IDE.Debugger.Debug.Hosting.LifeMark;

{ TAtlasDebugServicesTests }

procedure TAtlasDebugServicesTests.Setup;
begin
  FServices := TAtlasDebugServices.Create(Default(TAtlasDebugHost), NewDebugLogic);
end;

procedure TAtlasDebugServicesTests.TearDown;
begin
  FreeAndNil(FServices);
end;

procedure TAtlasDebugServicesTests.LaterRunsAfterTheCurrentEvent;
var
  mCount: Integer;
begin
  mCount := 0;
  FServices.Later(
    procedure
    begin
      Inc(mCount);
    end);
  Assert.AreEqual(0, mCount, 'nicht im laufenden Ereignis');
  CheckSynchronize;
  Assert.AreEqual(1, mCount);
end;

procedure TAtlasDebugServicesTests.NothingRunsAfterFinish;
var
  mCount: Integer;
begin
  mCount := 0;
  FServices.Later(
    procedure
    begin
      Inc(mCount);
    end);
  FServices.Finish;
  CheckSynchronize;
  Assert.AreEqual(0, mCount);
end;

procedure TAtlasDebugServicesTests.MarkEndsWithTheServices;
var
  mMark: IAtlasDebugLifeMark;
begin
  mMark := FServices.Mark;
  Assert.IsTrue(mMark.Alive);
  FreeAndNil(FServices);
  Assert.IsFalse(mMark.Alive, 'die Marke überlebt die Dienste und meldet ihr Ende');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugServicesTests);

end.
