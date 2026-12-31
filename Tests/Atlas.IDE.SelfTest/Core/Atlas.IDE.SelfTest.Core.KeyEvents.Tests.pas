unit Atlas.IDE.SelfTest.Core.KeyEvents.Tests;

// Tests für die Ereignisse eines Tastendrucks im Selbsttest (#3638): Reihenfolge der Umschalttasten, loslassen in
// umgekehrter Reihenfolge, erweiterte Tasten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasScenarioKeyEventsTests = class
  public
    /// <summary>Eine Taste ohne Umschalttasten wird gedrückt und losgelassen, mehr nicht.</summary>
    [Test]
    procedure PlainKeyIsPressAndRelease;
    /// <summary>Umschalttasten gehen vor der Taste herunter (Ctrl, Shift, Alt) und danach in umgekehrter
    /// Reihenfolge hinauf.</summary>
    [Test]
    procedure KeyIsWrappedInModifiers;
    /// <summary>Pfeile, Pos1, Ende, Bild auf/ab, Einfg und Entf sind erweiterte Tasten, Buchstaben nicht.</summary>
    [Test]
    procedure NavigationKeysAreExtended;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  Atlas.IDE.SelfTest.Core.KeyEvents;

const
  // Virtuelle Tasten von Windows, hier ohne die Unit von Windows.
  cVkBack = $08;
  cVkTab = $09;
  cVkReturn = $0D;
  cVkEscape = $1B;
  cVkSpace = $20;
  cVkPrior = $21;
  cVkDown = $28;
  cVkInsert = $2D;
  cVkDelete = $2E;
  cVkF5 = $74;
  cVkF12 = $7B;

procedure TAtlasScenarioKeyEventsTests.PlainKeyIsPressAndRelease;
var
  mEvents: TArray<TAtlasScenarioKeyEvent>;
begin
  mEvents := TAtlasScenarioKeyEvents.ForKey(cVkF12, []);
  Assert.AreEqual(2, Integer(Length(mEvents)));
  Assert.AreEqual(cVkF12, Integer(mEvents[0].Code));
  Assert.IsFalse(mEvents[0].Up);
  Assert.AreEqual(cVkF12, Integer(mEvents[1].Code));
  Assert.IsTrue(mEvents[1].Up);
end;

procedure TAtlasScenarioKeyEventsTests.KeyIsWrappedInModifiers;
var
  mEvents: TArray<TAtlasScenarioKeyEvent>;
begin
  mEvents := TAtlasScenarioKeyEvents.ForKey(Ord('A'), [ssAlt, ssShift, ssCtrl]);
  Assert.AreEqual(8, Integer(Length(mEvents)));
  // Herunter: Ctrl ($11), Shift ($10), Alt ($12), dann A.
  Assert.AreEqual($11, Integer(mEvents[0].Code));
  Assert.AreEqual($10, Integer(mEvents[1].Code));
  Assert.AreEqual($12, Integer(mEvents[2].Code));
  Assert.AreEqual(Ord('A'), Integer(mEvents[3].Code));
  Assert.IsFalse(mEvents[3].Up);
  Assert.IsTrue(mEvents[4].Up);
  // Hinauf in umgekehrter Reihenfolge.
  Assert.AreEqual($12, Integer(mEvents[5].Code));
  Assert.AreEqual($10, Integer(mEvents[6].Code));
  Assert.AreEqual($11, Integer(mEvents[7].Code));
  Assert.IsTrue(mEvents[5].Up and mEvents[6].Up and mEvents[7].Up);
end;

procedure TAtlasScenarioKeyEventsTests.NavigationKeysAreExtended;
var
  mCode: Integer;
begin
  // Bild auf, Bild ab, Ende, Pos1 und die vier Pfeile liegen hintereinander.
  for mCode := cVkPrior to cVkDown do
  begin
    Assert.IsTrue(TAtlasScenarioKeyEvents.ForKey(mCode, [])[0].Extended, IntToStr(mCode));
  end;
  for mCode in TArray<Integer>.Create(cVkInsert, cVkDelete) do
  begin
    Assert.IsTrue(TAtlasScenarioKeyEvents.ForKey(mCode, [])[0].Extended, IntToStr(mCode));
  end;
  for mCode in TArray<Integer>.Create(Ord('A'), cVkReturn, cVkSpace, cVkF5, cVkTab, cVkEscape, cVkBack) do
  begin
    Assert.IsFalse(TAtlasScenarioKeyEvents.ForKey(mCode, [])[0].Extended, IntToStr(mCode));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScenarioKeyEventsTests);

end.
