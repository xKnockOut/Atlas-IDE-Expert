unit Atlas.IDE.Base.Core.Session.CrashSkips.Tests;

// Tests für TAtlasCrashSkips (#1355): Beginn, Wiederholung und Ende des Überspringens.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasCrashSkipsTests = class
  public
    [Test]
    procedure SkipListFollowsBeginAndEnd;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Session.CrashCases,
  Atlas.IDE.Base.Core.Session.CrashSkips;

procedure TAtlasCrashSkipsTests.SkipListFollowsBeginAndEnd;
var
  mSkips: TAtlasCrashSkips;
  mSkip: TAtlasCrashSkip;
begin
  mSkips := TAtlasCrashSkips.Create;
  try
    mSkip := Default(TAtlasCrashSkip);
    mSkip.Method := 'textDocument/hover';
    mSkip.Uri := 'file:///a.pas';
    mSkip.Active := True;
    Assert.IsTrue(mSkips.Apply(mSkip));
    Assert.IsTrue(mSkips.Apply(mSkip), 'erneuter Beginn ersetzt');
    Assert.AreEqual(1, Integer(mSkips.Count));
    mSkip.Active := False;
    Assert.IsTrue(mSkips.Apply(mSkip));
    Assert.AreEqual(0, Integer(mSkips.Count));
    Assert.IsFalse(mSkips.Apply(mSkip), 'Ende ohne Beginn');
  finally
    mSkips.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCrashSkipsTests);

end.
