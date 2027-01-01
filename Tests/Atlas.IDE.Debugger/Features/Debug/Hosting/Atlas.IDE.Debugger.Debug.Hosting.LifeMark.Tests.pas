unit Atlas.IDE.Debugger.Debug.Hosting.LifeMark.Tests;

// Tests der Lebensmarke: Was eingereiht ist, läuft nach dem Abmelden nicht mehr.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugLifeMarkTests = class
  public
    [Test]
    procedure AliveUntilFinish;
    [Test]
    procedure LaterRunsWithTheNextMessages;
    [Test]
    procedure LaterSkipsAfterFinish;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Debugger.Debug.Hosting.LifeMark;

{ TAtlasDebugLifeMarkTests }

procedure TAtlasDebugLifeMarkTests.AliveUntilFinish;
var
  mMark: IAtlasDebugLifeMark;
begin
  mMark := TAtlasDebugLifeMark.Create;
  Assert.IsTrue(mMark.Alive);
  mMark.Finish;
  Assert.IsFalse(mMark.Alive);
  mMark.Finish;
  Assert.IsFalse(mMark.Alive, 'zweites Beenden ändert nichts');
end;

procedure TAtlasDebugLifeMarkTests.LaterRunsWithTheNextMessages;
var
  mMark: IAtlasDebugLifeMark;
  mCount: Integer;
begin
  mCount := 0;
  mMark := TAtlasDebugLifeMark.Create;
  TAtlasDebugLifeMark.Later(mMark,
    procedure
    begin
      Inc(mCount);
    end);
  Assert.AreEqual(0, mCount, 'nicht im laufenden Ereignis');
  CheckSynchronize;
  Assert.AreEqual(1, mCount);
end;

procedure TAtlasDebugLifeMarkTests.LaterSkipsAfterFinish;
var
  mMark: IAtlasDebugLifeMark;
  mCount: Integer;
begin
  mCount := 0;
  mMark := TAtlasDebugLifeMark.Create;
  TAtlasDebugLifeMark.Later(mMark,
    procedure
    begin
      Inc(mCount);
    end);
  mMark.Finish;
  CheckSynchronize;
  Assert.AreEqual(0, mCount);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugLifeMarkTests);

end.
