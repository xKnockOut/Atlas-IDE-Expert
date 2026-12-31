unit Atlas.IDE.SelfTest.Adapters.KeyEvents.Tests;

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
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Internals.Keys,
  Atlas.IDE.SelfTest.Adapters.KeyEvents;

/// <summary>Taste zum Text AText („Ctrl+Space“).</summary>
function KeyOf(const AText: string): TAtlasScenarioKey;
begin
  Assert.IsTrue(TAtlasScenarioKeys.Parse(AText, Result), AText);
end;

procedure TAtlasScenarioKeyEventsTests.PlainKeyIsPressAndRelease;
var
  mEvents: TArray<TAtlasScenarioKeyEvent>;
begin
  mEvents := TAtlasScenarioKeyEvents.ForKey(KeyOf('F12'));
  Assert.AreEqual(2, Integer(Length(mEvents)));
  Assert.AreEqual($7B, Integer(mEvents[0].Code));
  Assert.IsFalse(mEvents[0].Up);
  Assert.AreEqual($7B, Integer(mEvents[1].Code));
  Assert.IsTrue(mEvents[1].Up);
end;

procedure TAtlasScenarioKeyEventsTests.KeyIsWrappedInModifiers;
var
  mEvents: TArray<TAtlasScenarioKeyEvent>;
begin
  mEvents := TAtlasScenarioKeyEvents.ForKey(KeyOf('Alt+Shift+Ctrl+A'));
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
  mName: string;
begin
  for mName in ['Up', 'Down', 'Left', 'Right', 'Home', 'End', 'PageUp', 'PageDown', 'Insert', 'Delete'] do
  begin
    Assert.IsTrue(TAtlasScenarioKeyEvents.ForKey(KeyOf(mName))[0].Extended, mName);
  end;
  for mName in ['A', 'Enter', 'Space', 'F5', 'Tab', 'Esc'] do
  begin
    Assert.IsFalse(TAtlasScenarioKeyEvents.ForKey(KeyOf(mName))[0].Extended, mName);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScenarioKeyEventsTests);

end.
