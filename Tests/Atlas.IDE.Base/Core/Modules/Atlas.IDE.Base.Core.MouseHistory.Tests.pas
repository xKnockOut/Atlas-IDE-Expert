unit Atlas.IDE.Base.Core.MouseHistory.Tests;

// Fenster mit eigenem Verlauf (#1889): Route fragt die Angemeldeten der Reihe
// nach, der erste mit True übernimmt die Taste; Abmelden gibt den Platz frei.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasMouseHistoryTests = class
  public
    [Test]
    procedure FirstTakerWins;
    [Test]
    procedure UnregisteredIsNotAsked;
    /// <summary>Abmelden in der Mitte lässt die übrigen Fenster angemeldet; ein neues kommt dazu.</summary>
    [Test]
    procedure RemovedBetweenKeepsOthers;
  end;

implementation

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.MouseHistory,
  Atlas.IDE.Base.Core.MouseHistory;

type
  /// <summary>Zählt Fragen und übernimmt nur das Fenster Own.</summary>
  TProbe = class
  public
    Asked: Integer;
    LastForward: Boolean;
    Own: THandle;
    function Handler: TAtlasMouseHistoryHandler;
  end;

function TProbe.Handler: TAtlasMouseHistoryHandler;
begin
  Result :=
    function(AWindow: THandle; AForward: Boolean): Boolean
    begin
      Inc(Asked);
      LastForward := AForward;
      Result := AWindow = Own;
    end;
end;

{ TAtlasMouseHistoryTests }

procedure TAtlasMouseHistoryTests.FirstTakerWins;
var
  mFirst, mSecond: TProbe;
  mFirstReg, mSecondReg: IAtlasRegistration;
begin
  mSecond := nil;
  mFirst := TProbe.Create;
  try
    mSecond := TProbe.Create;
    mFirst.Own := 10;
    mSecond.Own := 20;
    mFirstReg := TAtlasMouseHistory.Provide(nil, mFirst.Handler());
    mSecondReg := TAtlasMouseHistory.Provide(nil, mSecond.Handler());
    try
      Assert.IsTrue(TAtlasMouseHistory.Route(10, True));
      Assert.AreEqual(1, mFirst.Asked);
      Assert.AreEqual(0, mSecond.Asked, 'nach dem ersten Treffer fragt Route nicht weiter');
      Assert.IsTrue(mFirst.LastForward);
      Assert.IsTrue(TAtlasMouseHistory.Route(20, False));
      Assert.AreEqual(1, mSecond.Asked);
      Assert.IsFalse(mSecond.LastForward);
      Assert.IsFalse(TAtlasMouseHistory.Route(30, True), 'fremdes Fenster');
    finally
      mSecondReg.Revoke;
      mFirstReg.Revoke;
    end;
  finally
    mSecond.Free;
    mFirst.Free;
  end;
end;

procedure TAtlasMouseHistoryTests.UnregisteredIsNotAsked;
var
  mProbe: TProbe;
  mReg, mAgain: IAtlasRegistration;
begin
  mProbe := TProbe.Create;
  try
    mProbe.Own := 10;
    mReg := TAtlasMouseHistory.Provide(nil, mProbe.Handler());
    mReg.Revoke;
    Assert.IsFalse(TAtlasMouseHistory.Route(10, True));
    Assert.AreEqual(0, mProbe.Asked);
    // Neu angemeldet ohne Reste der alten Anmeldung: Diese löst danach nichts mehr.
    mAgain := TAtlasMouseHistory.Provide(nil, mProbe.Handler());
    try
      mReg.Revoke;
      Assert.IsTrue(TAtlasMouseHistory.Route(10, True));
    finally
      mAgain.Revoke;
    end;
  finally
    mProbe.Free;
  end;
end;

procedure TAtlasMouseHistoryTests.RemovedBetweenKeepsOthers;
var
  mFirst, mMiddle, mLast: TProbe;
  mRegs: array[0..2] of IAtlasRegistration;
  mAgain: IAtlasRegistration;
begin
  mFirst := TProbe.Create;
  mMiddle := TProbe.Create;
  mLast := TProbe.Create;
  try
    mFirst.Own := 10;
    mMiddle.Own := 20;
    mLast.Own := 30;
    mRegs[0] := TAtlasMouseHistory.Provide(nil, mFirst.Handler());
    mRegs[1] := TAtlasMouseHistory.Provide(nil, mMiddle.Handler());
    mRegs[2] := TAtlasMouseHistory.Provide(nil, mLast.Handler());
    mRegs[1].Revoke;
    Assert.IsFalse(TAtlasMouseHistory.Route(20, True), 'abgemeldet');
    Assert.IsTrue(TAtlasMouseHistory.Route(30, True), 'das letzte bleibt angemeldet');
    mAgain := TAtlasMouseHistory.Provide(nil, mMiddle.Handler());
    Assert.IsTrue(TAtlasMouseHistory.Route(20, True));
  finally
    mAgain.Revoke;
    mRegs[2].Revoke;
    mRegs[0].Revoke;
    mLast.Free;
    mMiddle.Free;
    mFirst.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMouseHistoryTests);

end.
