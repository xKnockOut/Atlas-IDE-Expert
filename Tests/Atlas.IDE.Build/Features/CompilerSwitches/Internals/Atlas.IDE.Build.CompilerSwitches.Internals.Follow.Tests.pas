unit Atlas.IDE.Build.CompilerSwitches.Internals.Follow.Tests;

// Fenster „Compiler-Schalter“ (#558): Entprellen der Cursorbewegung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasSwitchFollowTests = class
  public
    [Test]
    procedure FollowWaitsForQuietCursor;
    [Test]
    procedure FollowInvalidateAsksAtOnce;
  end;

implementation

uses
  Atlas.IDE.Build.CompilerSwitches.Internals.Follow;

{ TAtlasSwitchFollowTests }

procedure TAtlasSwitchFollowTests.FollowWaitsForQuietCursor;
var
  mFollow: TAtlasSwitchFollow;
begin
  mFollow := TAtlasSwitchFollow.Create;
  try
    Assert.IsFalse(mFollow.Due(1000), 'ohne Cursor nichts fällig');
    Assert.IsTrue(mFollow.Moved('C:\P\A.pas', 3, 0, 1000));
    Assert.IsFalse(mFollow.Due(1100));
    Assert.IsTrue(mFollow.Moved('C:\P\A.pas', 4, 0, 1100), 'neue Zeile');
    Assert.IsFalse(mFollow.Due(1200), '150 ms ab der letzten Bewegung');
    Assert.IsFalse(mFollow.Moved('c:\p\a.pas', 4, 0, 1240), 'gleiche Stelle');
    Assert.IsTrue(mFollow.Due(1250));
    Assert.IsFalse(mFollow.Due(1400), 'nur einmal');
    Assert.AreEqual(4, mFollow.Line);
  finally
    mFollow.Free;
  end;
end;

procedure TAtlasSwitchFollowTests.FollowInvalidateAsksAtOnce;
var
  mFollow: TAtlasSwitchFollow;
begin
  mFollow := TAtlasSwitchFollow.Create;
  try
    mFollow.Moved('C:\P\A.pas', 3, 0, 1000);
    Assert.IsTrue(mFollow.Due(1200));
    mFollow.Invalidate;
    Assert.IsTrue(mFollow.Due(1201));
    Assert.IsFalse(mFollow.Due(1500));
  finally
    mFollow.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSwitchFollowTests);

end.
