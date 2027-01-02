unit Atlas.IDE.Debugger.Debug.Internals.StepIntoJump.Tests;

// Tests für den Ablauf von „Gezielt hineinspringen“ nach der Liste (#836, #1967): Angebot, Tasten, Auswahl,
// Haltepunkt auf der Folgeanweisung, Halt nach dem Sprung, Debug-DCUs; ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasStepIntoJumpTests = class
  public
    [Test]
    procedure OfferFollowsRows;
    [Test]
    procedure KeysOfList;
    [Test]
    procedure AcceptOnlyAvailable;
    [Test]
    procedure FollowBreakUnlessTarget;
    [Test]
    procedure ArrivalKinds;
    [Test]
    procedure DebugDcusValue;
    [Test]
    procedure ArrivalAtStartAfterAnotherStop;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.StepInto,
  Atlas.IDE.Debugger.Debug.Internals.StepIntoJump,
  Atlas.IDE.Debugger.Debug.Contract.StepInto;

const
  cStart = 'C:\P\Main.pas';
  cTarget = 'C:\P\Kunden.pas';

function Row(AAvailable: Boolean): TAtlasStepRow;
begin
  Result := Default(TAtlasStepRow);
  Result.HasTarget := AAvailable;
  Result.Caption := 'TKunde.GetName';
  Result.Unavailable := TAtlasStepUnavailable.None;
end;

function Jump: TAtlasStepJump;
begin
  Result := Default(TAtlasStepJump);
  Result.StartFile := cStart;
  Result.StartLine := 10;
  Result.Target.FileName := cTarget;
  Result.Target.Line := 42;
  Result.FollowLine := 11;
end;

{ TAtlasStepIntoJumpTests }

procedure TAtlasStepIntoJumpTests.OfferFollowsRows;
begin
  Assert.AreEqual<TAtlasStepOffer>(TAtlasStepOffer.StepInto, TAtlasStepIntoJump.Offer(nil));
  Assert.AreEqual<TAtlasStepOffer>(TAtlasStepOffer.StepInto, TAtlasStepIntoJump.Offer([Row(True)]));
  Assert.AreEqual<TAtlasStepOffer>(TAtlasStepOffer.Nothing, TAtlasStepIntoJump.Offer([Row(False), Row(False)]));
  Assert.AreEqual<TAtlasStepOffer>(TAtlasStepOffer.List, TAtlasStepIntoJump.Offer([Row(False), Row(True)]));
end;

procedure TAtlasStepIntoJumpTests.KeysOfList;
var
  mDigit: Integer;
begin
  Assert.AreEqual<TAtlasStepKey>(TAtlasStepKey.Accept,
    TAtlasStepIntoJump.KeyOf(TAtlasStepIntoJump.cKeyReturn, mDigit));
  Assert.AreEqual<TAtlasStepKey>(TAtlasStepKey.Cancel,
    TAtlasStepIntoJump.KeyOf(TAtlasStepIntoJump.cKeyEscape, mDigit));
  Assert.AreEqual<TAtlasStepKey>(TAtlasStepKey.Up, TAtlasStepIntoJump.KeyOf(TAtlasStepIntoJump.cKeyUp, mDigit));
  Assert.AreEqual<TAtlasStepKey>(TAtlasStepKey.Down, TAtlasStepIntoJump.KeyOf(TAtlasStepIntoJump.cKeyDown, mDigit));
  Assert.AreEqual<TAtlasStepKey>(TAtlasStepKey.Digit, TAtlasStepIntoJump.KeyOf(Ord('3'), mDigit));
  Assert.AreEqual(3, mDigit);
  Assert.AreEqual<TAtlasStepKey>(TAtlasStepKey.Digit, TAtlasStepIntoJump.KeyOf(TAtlasStepIntoJump.cKeyNumpad9,
    mDigit));
  Assert.AreEqual(9, mDigit);
  Assert.AreEqual<TAtlasStepKey>(TAtlasStepKey.None, TAtlasStepIntoJump.KeyOf(Ord('0'), mDigit));
  Assert.AreEqual<TAtlasStepKey>(TAtlasStepKey.None, TAtlasStepIntoJump.KeyOf(Ord('A'), mDigit));
end;

procedure TAtlasStepIntoJumpTests.AcceptOnlyAvailable;
var
  mRows: TArray<TAtlasStepRow>;
begin
  mRows := [Row(True), Row(False)];
  Assert.IsTrue(TAtlasStepIntoJump.CanAccept(mRows, 0));
  Assert.IsFalse(TAtlasStepIntoJump.CanAccept(mRows, 1));
  Assert.IsFalse(TAtlasStepIntoJump.CanAccept(mRows, 2));
  Assert.IsFalse(TAtlasStepIntoJump.CanAccept(mRows, -1));
end;

procedure TAtlasStepIntoJumpTests.FollowBreakUnlessTarget;
var
  mJump: TAtlasStepJump;
begin
  mJump := Jump;
  Assert.IsTrue(TAtlasStepIntoJump.NeedsFollowBreak(mJump, cStart));
  // Ziel ist selbst die Folgeanweisung (rekursiver Aufruf in der nächsten Zeile).
  mJump.Target.FileName := cStart;
  mJump.Target.Line := 11;
  Assert.IsFalse(TAtlasStepIntoJump.NeedsFollowBreak(mJump, cStart));
  mJump := Jump;
  mJump.FollowLine := -1;
  Assert.IsFalse(TAtlasStepIntoJump.NeedsFollowBreak(mJump, cStart));
end;

procedure TAtlasStepIntoJumpTests.ArrivalKinds;
var
  mJump: TAtlasStepJump;
begin
  mJump := Jump;
  Assert.AreEqual<TAtlasStepArrival>(TAtlasStepArrival.NotYet, TAtlasStepIntoJump.Arrival(mJump, 'c:\p\main.pas', 10,
    cStart, True));
  Assert.AreEqual<TAtlasStepArrival>(TAtlasStepArrival.AtTarget, TAtlasStepIntoJump.Arrival(mJump, cTarget, 42, cStart,
    True));
  Assert.AreEqual<TAtlasStepArrival>(TAtlasStepArrival.NotCalled, TAtlasStepIntoJump.Arrival(mJump, cStart, 11, cStart,
    True));
  Assert.AreEqual<TAtlasStepArrival>(TAtlasStepArrival.Elsewhere, TAtlasStepIntoJump.Arrival(mJump, cTarget, 50,
    cStart, True));
  Assert.AreEqual<TAtlasStepArrival>(TAtlasStepArrival.Other, TAtlasStepIntoJump.Arrival(mJump, cTarget, 50, cStart,
    False));
  // Gelaufen und wieder am Start (Schleife): ein neuer Halt.
  mJump.SeenRunning := True;
  Assert.AreEqual<TAtlasStepArrival>(TAtlasStepArrival.Elsewhere, TAtlasStepIntoJump.Arrival(mJump, cStart, 10, cStart,
    True));
end;

procedure TAtlasStepIntoJumpTests.DebugDcusValue;
begin
  Assert.IsTrue(TAtlasStepIntoJump.DebugDcus(' True '));
  Assert.IsFalse(TAtlasStepIntoJump.DebugDcus('false'));
  Assert.IsFalse(TAtlasStepIntoJump.DebugDcus(''));
end;

procedure TAtlasStepIntoJumpTests.ArrivalAtStartAfterAnotherStop;
var
  mJump: TAtlasStepJump;
begin
  // Der Lauf war kürzer als der Takt: nie als laufend gesehen, aber ein neuer Halt an derselben Stelle.
  mJump := Jump;
  mJump.StartStop := 4;
  mJump.Stop := 4;
  Assert.AreEqual<TAtlasStepArrival>(TAtlasStepArrival.NotYet, TAtlasStepIntoJump.Arrival(mJump, cStart, 10, cStart,
    True));
  mJump.Stop := 5;
  Assert.AreEqual<TAtlasStepArrival>(TAtlasStepArrival.Elsewhere, TAtlasStepIntoJump.Arrival(mJump, cStart, 10, cStart,
    True));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStepIntoJumpTests);

end.
