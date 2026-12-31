unit Atlas.IDE.Editor.Completion.Internals.Alive.Tests;

// Merker für eingereihte Aufrufe, ob ihr Besitzer noch lebt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasAliveTokenTests = class
  public
    [Test]
    procedure QueuedCallSeesReleasedOwner;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Editor.Completion.Internals.Alive;

{ TAtlasAliveTokenTests }

procedure TAtlasAliveTokenTests.QueuedCallSeesReleasedOwner;
var
  mToken: TAtlasAliveToken;
  mOwner, mHeld: IInterface;
begin
  mToken := TAtlasAliveToken.Create;
  mOwner := mToken;
  mHeld := mToken;
  Assert.IsTrue(mToken.Alive, 'neuer Merker lebt');
  // Der Besitzer geht, der eingereihte Aufruf hält den Merker weiter.
  mToken.Alive := False;
  mOwner := nil;
  Assert.IsFalse(mToken.Alive);
  mHeld := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAliveTokenTests);

end.
