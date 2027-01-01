unit Atlas.IDE.Editor.Selection.Internals.Search.Tests;

// Tests für die Suche nach der Markierung (F3, Umschalt+F3).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasSelectionSearchTests = class
  public
    /// <summary>F3 mit Markierung: nächstes und vorheriges Vorkommen, über das Dateiende hinweg.</summary>
    [Test]
    procedure SearchFindsNextAndPreviousWithWrap;
  end;

implementation

uses
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.IDE.Editor.Selection.Internals.Search;

{ TAtlasSelectionSearchTests }

procedure TAtlasSelectionSearchTests.SearchFindsNextAndPreviousWithWrap;
var
  mLines: TArray<string>;
  mFound: TLspRange;
begin
  mLines := ['Foo := Bar;', 'if foo then', '  Baz(Foo);'];
  // Markierung „Foo“ in Zeile 0, Zeichen 0..3: weiter ab dem Ende.
  Assert.IsTrue(TAtlasSelectionSearch.Find(mLines, 'Foo', TLspTextPosition.Create(0, 3), False, mFound));
  Assert.IsTrue(mFound.Same(TLspRange.Create(1, 3, 1, 6)), 'ohne Groß-/Kleinschreibung');
  Assert.IsTrue(TAtlasSelectionSearch.Find(mLines, 'Foo', TLspTextPosition.Create(2, 9), False, mFound));
  Assert.IsTrue(mFound.Same(TLspRange.Create(0, 0, 0, 3)), 'am Ende von vorn');
  // Rückwärts: endet vor dem Anfang der Markierung.
  Assert.IsTrue(TAtlasSelectionSearch.Find(mLines, 'Foo', TLspTextPosition.Create(2, 6), True, mFound));
  Assert.IsTrue(mFound.Same(TLspRange.Create(1, 3, 1, 6)));
  Assert.IsTrue(TAtlasSelectionSearch.Find(mLines, 'Foo', TLspTextPosition.Create(0, 0), True, mFound));
  Assert.IsTrue(mFound.Same(TLspRange.Create(2, 6, 2, 9)), 'am Anfang von hinten');
  Assert.IsTrue(TAtlasSelectionSearch.Find(mLines, 'Bar', TLspTextPosition.Create(0, 10), False, mFound));
  Assert.IsTrue(mFound.Same(TLspRange.Create(0, 7, 0, 10)), 'einziges Vorkommen: wieder dasselbe');
  Assert.IsFalse(TAtlasSelectionSearch.Find(mLines, 'Nichts', TLspTextPosition.Create(0, 0), False, mFound));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelectionSearchTests);

end.
