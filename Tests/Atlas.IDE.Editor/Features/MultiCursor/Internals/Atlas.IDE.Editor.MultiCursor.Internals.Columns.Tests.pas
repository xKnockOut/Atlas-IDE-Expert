unit Atlas.IDE.Editor.MultiCursor.Internals.Columns.Tests;

// Tests für die Anzeigespalten der Mehrfachmarken (#589, #2290): Tabs springen zur nächsten Tabulatorposition.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasCaretColumnsTests = class
  public
    [Test]
    procedure DisplayResolvesTabs;
    [Test]
    procedure CharacterAtInsideTabTakesNextCharacter;
    [Test]
    procedure CharacterAtStopsAtLineEnd;
  end;

implementation

uses
  Atlas.IDE.Editor.MultiCursor.Internals.Columns;

const
  cTab = 4;

{ TAtlasCaretColumnsTests }

procedure TAtlasCaretColumnsTests.DisplayResolvesTabs;
begin
  Assert.AreEqual(4, TAtlasCaretColumns.Display(#9'a', 1, cTab), 'Tab am Anfang');
  Assert.AreEqual(4, TAtlasCaretColumns.Display('ab'#9'c', 3, cTab), 'Tab mitten');
  Assert.AreEqual(5, TAtlasCaretColumns.Width('ab'#9'c', cTab), 'Breite');
end;

procedure TAtlasCaretColumnsTests.CharacterAtInsideTabTakesNextCharacter;
begin
  Assert.AreEqual(1, TAtlasCaretColumns.CharacterAt(#9'a', 2, cTab));
  Assert.AreEqual(0, TAtlasCaretColumns.CharacterAt(#9'a', 0, cTab));
end;

procedure TAtlasCaretColumnsTests.CharacterAtStopsAtLineEnd;
begin
  Assert.AreEqual(3, TAtlasCaretColumns.CharacterAt('abc', 10, cTab));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCaretColumnsTests);

end.
