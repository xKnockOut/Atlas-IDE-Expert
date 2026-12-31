unit Atlas.IDE.Editor.MultiCursor.Internals.CaretRanges.Tests;

// Einfügemarken als Bereiche des Texts und zurück (#672).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasCaretRangesTests = class
  public
    [Test]
    procedure RangesRoundTrip;
    [Test]
    procedure KeepsOrderAndEmptyCarets;
  end;

implementation

uses
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.IDE.Editor.MultiCursor.Contract,
  Atlas.IDE.Editor.MultiCursor.Internals.CaretRanges;

{ TAtlasCaretRangesTests }

procedure TAtlasCaretRangesTests.RangesRoundTrip;
var
  mCarets: TAtlasCarets;
  mRanges: TArray<TLspRange>;
begin
  mCarets := nil;
  SetLength(mCarets, 1);
  // Markierung rückwärts: Anker hinter dem Cursor.
  mCarets[0] := TAtlasCaret.Range(2, 8, 1, 4);
  mRanges := TAtlasCaretRanges.RangesOf(mCarets);
  Assert.AreEqual(1, mRanges[0].StartPos.Line);
  Assert.AreEqual(4, mRanges[0].StartPos.Character);
  Assert.AreEqual(2, mRanges[0].EndPos.Line);
  Assert.AreEqual(8, mRanges[0].EndPos.Character);
  mCarets := TAtlasCaretRanges.CaretsOf(mRanges);
  Assert.AreEqual(2, mCarets[0].Line, 'Cursor am Ende');
  Assert.AreEqual(8, mCarets[0].Character);
end;

procedure TAtlasCaretRangesTests.KeepsOrderAndEmptyCarets;
var
  mCarets: TAtlasCarets;
  mRanges: TArray<TLspRange>;
begin
  mCarets := nil;
  SetLength(mCarets, 2);
  mCarets[0] := TAtlasCaret.At(5, 3);
  mCarets[1] := TAtlasCaret.Range(1, 0, 1, 2);
  mRanges := TAtlasCaretRanges.RangesOf(mCarets);
  Assert.AreEqual(2, Integer(Length(mRanges)));
  Assert.AreEqual(5, mRanges[0].StartPos.Line, 'Reihenfolge der Marken');
  Assert.AreEqual(3, mRanges[0].EndPos.Character, 'ohne Markierung leerer Bereich');
  mCarets := TAtlasCaretRanges.CaretsOf(mRanges);
  Assert.IsFalse(mCarets[0].HasSelection);
  Assert.IsTrue(mCarets[1].HasSelection);
  Assert.AreEqual(0, Integer(Length(TAtlasCaretRanges.RangesOf(nil))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCaretRangesTests);

end.
