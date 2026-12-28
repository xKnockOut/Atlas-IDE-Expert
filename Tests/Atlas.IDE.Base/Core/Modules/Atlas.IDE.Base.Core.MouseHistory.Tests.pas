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
    /// <summary>Ein freier Platz zwischen zwei angemeldeten Fenstern geht an das nächste; die anderen behalten ihren.
    /// </summary>
    [Test]
    procedure FreeSlotBetweenIsReused;
  end;

implementation

uses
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
  mFirstId, mSecondId: Integer;
begin
  mSecond := nil;
  mFirst := TProbe.Create;
  try
    mSecond := TProbe.Create;
    mFirst.Own := 10;
    mSecond.Own := 20;
    mFirstId := TAtlasMouseHistory.Register(mFirst.Handler());
    mSecondId := TAtlasMouseHistory.Register(mSecond.Handler());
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
      TAtlasMouseHistory.Unregister(mSecondId);
      TAtlasMouseHistory.Unregister(mFirstId);
    end;
  finally
    mSecond.Free;
    mFirst.Free;
  end;
end;

procedure TAtlasMouseHistoryTests.UnregisteredIsNotAsked;
var
  mProbe: TProbe;
  mId, mAgain: Integer;
begin
  mProbe := TProbe.Create;
  try
    mProbe.Own := 10;
    mId := TAtlasMouseHistory.Register(mProbe.Handler());
    TAtlasMouseHistory.Unregister(mId);
    Assert.IsFalse(TAtlasMouseHistory.Route(10, True));
    Assert.AreEqual(0, mProbe.Asked);
    // Der freie Platz wird wiederverwendet.
    mAgain := TAtlasMouseHistory.Register(mProbe.Handler());
    try
      Assert.AreEqual(mId, mAgain);
      Assert.IsTrue(TAtlasMouseHistory.Route(10, True));
    finally
      TAtlasMouseHistory.Unregister(mAgain);
    end;
    TAtlasMouseHistory.Unregister(-1);
  finally
    mProbe.Free;
  end;
end;

procedure TAtlasMouseHistoryTests.FreeSlotBetweenIsReused;
var
  mFirst, mMiddle, mLast: TProbe;
  mIds: array[0..2] of Integer;
  mAgain: Integer;
begin
  mFirst := TProbe.Create;
  mMiddle := TProbe.Create;
  mLast := TProbe.Create;
  try
    mFirst.Own := 10;
    mMiddle.Own := 20;
    mLast.Own := 30;
    mIds[0] := TAtlasMouseHistory.Register(mFirst.Handler());
    mIds[1] := TAtlasMouseHistory.Register(mMiddle.Handler());
    mIds[2] := TAtlasMouseHistory.Register(mLast.Handler());
    TAtlasMouseHistory.Unregister(mIds[1]);
    Assert.IsFalse(TAtlasMouseHistory.Route(20, True), 'abgemeldet');
    Assert.IsTrue(TAtlasMouseHistory.Route(30, True), 'das letzte bleibt angemeldet');
    mAgain := TAtlasMouseHistory.Register(mMiddle.Handler());
    Assert.AreEqual(mIds[1], mAgain, 'freier Platz in der Mitte');
    Assert.IsTrue(TAtlasMouseHistory.Route(20, True));
  finally
    TAtlasMouseHistory.Unregister(mIds[2]);
    TAtlasMouseHistory.Unregister(mIds[1]);
    TAtlasMouseHistory.Unregister(mIds[0]);
    mLast.Free;
    mMiddle.Free;
    mFirst.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMouseHistoryTests);

end.
