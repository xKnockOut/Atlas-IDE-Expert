unit Atlas.IDE.Search.Find.Internals.SelectAll.Tests;

// Tests für „Alle Treffer markieren“ (#2284, TAtlasSearchSelectAll): Treffer werden Marken mit Markierung, die
// Hauptmarke steht am Treffer ab dem Cursor, Grenze, keine Treffer; dazu Treffer aus Bereich und Regex über die
// Textsuche selbst.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasSearchSelectAllTests = class
  public
    [Test]
    procedure HitsBecomeSelectedCarets;
    [Test]
    procedure MainCaretIsHitAtOrAfterCursor;
    [Test]
    procedure LimitAndNoHits;
    [Test]
    procedure MethodAreaAndRegexHits;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.MultiCarets,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Internals.Matching,
  Atlas.IDE.Search.Find.Internals.SelectAll;

const
  // Beispiel aus dem Issue: viermal FPreviewTimer in einer Methode, einmal außerhalb.
  cLines: array[0..6] of string = (
    'procedure TForm1.CreateSearch;',
    'begin',
    '  FPreviewTimer := TTimer.Create(Self);',
    '  FPreviewTimer.Enabled := False;',
    '  FPreviewTimer.Interval := 150;',
    '  FPreviewTimer.OnTimer := PreviewTick;',
    'end; // FPreviewTimer');

function Lines: TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(cLines));
  for mIndex := 0 to High(cLines) do
  begin
    Result[mIndex] := cLines[mIndex];
  end;
end;

{ TAtlasSearchSelectAllTests }

procedure TAtlasSearchSelectAllTests.HitsBecomeSelectedCarets;
var
  mSpans: TArray<TAtlasCaretSpan>;
begin
  Assert.AreEqual(Ord(TAtlasSelectAllCheck.Ready), Ord(TAtlasSearchSelectAll.Spans([TAtlasSearchHit.Create(2, 2, 13),
    TAtlasSearchHit.Create(3, 2, 13)], TAtlasSearchPos.Create(0, 0), cAtlasSearchSelectAllLimit, mSpans)));
  Assert.AreEqual(2, Integer(Length(mSpans)));
  Assert.AreEqual(2, mSpans[0].AnchorLine);
  Assert.AreEqual(2, mSpans[0].AnchorCharacter, 'Markierung ab dem Anfang des Treffers');
  Assert.AreEqual(2, mSpans[0].Line);
  Assert.AreEqual(15, mSpans[0].Character, 'Marke am Ende des Treffers');
  Assert.AreEqual(3, mSpans[1].Line);
end;

procedure TAtlasSearchSelectAllTests.MainCaretIsHitAtOrAfterCursor;
var
  mSpans: TArray<TAtlasCaretSpan>;
  mHits: TArray<TAtlasSearchHit>;
begin
  mHits := [TAtlasSearchHit.Create(1, 0, 1), TAtlasSearchHit.Create(2, 0, 1), TAtlasSearchHit.Create(3, 0, 1)];
  TAtlasSearchSelectAll.Spans(mHits, TAtlasSearchPos.Create(2, 0), cAtlasSearchSelectAllLimit, mSpans);
  Assert.AreEqual(2, mSpans[0].Line, 'Hauptmarke am Treffer unter dem Cursor');
  Assert.AreEqual(1, mSpans[1].Line, 'übrige in Textreihenfolge');
  Assert.AreEqual(3, mSpans[2].Line);
  TAtlasSearchSelectAll.Spans(mHits, TAtlasSearchPos.Create(9, 0), cAtlasSearchSelectAllLimit, mSpans);
  Assert.AreEqual(1, mSpans[0].Line, 'hinter dem letzten Treffer: der erste');
end;

procedure TAtlasSearchSelectAllTests.LimitAndNoHits;
var
  mSpans: TArray<TAtlasCaretSpan>;
begin
  Assert.AreEqual(Ord(TAtlasSelectAllCheck.TooMany), Ord(TAtlasSearchSelectAll.Spans([TAtlasSearchHit.Create(0, 0, 1),
    TAtlasSearchHit.Create(1, 0, 1), TAtlasSearchHit.Create(2, 0, 1)], TAtlasSearchPos.Create(0, 0), 2, mSpans)));
  Assert.AreEqual(0, Integer(Length(mSpans)), 'über der Grenze keine Marken');
  Assert.AreEqual(Ord(TAtlasSelectAllCheck.NoHits), Ord(TAtlasSearchSelectAll.Spans(nil, TAtlasSearchPos.Create(0, 0),
    cAtlasSearchSelectAllLimit, mSpans)));
end;

procedure TAtlasSearchSelectAllTests.MethodAreaAndRegexHits;
var
  mHits: TArray<TAtlasSearchHit>;
  mSpans: TArray<TAtlasCaretSpan>;
  mArea: TAtlasSearchArea;
begin
  // Bereich „Methode“ bis zum Ende von „end;“ ohne den Kommentar dahinter.
  mArea := TAtlasSearchArea.Create(0, 0, 6, 4);
  mHits := TAtlasTextSearch.FindAll(Lines, 'FPreviewTimer', TAtlasSearchOptions.Create(False, True, False), mArea);
  Assert.AreEqual(Ord(TAtlasSelectAllCheck.Ready), Ord(TAtlasSearchSelectAll.Spans(mHits, TAtlasSearchPos.Create(0, 0),
    cAtlasSearchSelectAllLimit, mSpans)));
  Assert.AreEqual(4, Integer(Length(mSpans)), 'vier Treffer im Bereich');
  // Regex-Treffer werden wie gefunden markiert.
  mHits := TAtlasTextSearch.FindAll(Lines, 'F\w+Timer\.\w+', TAtlasSearchOptions.Create(False, False, False, True),
    TAtlasSearchArea.Whole(Lines));
  TAtlasSearchSelectAll.Spans(mHits, TAtlasSearchPos.Create(0, 0), cAtlasSearchSelectAllLimit, mSpans);
  Assert.AreEqual(3, Integer(Length(mSpans)));
  Assert.AreEqual(3, mSpans[0].AnchorLine);
  Assert.AreEqual(Integer(Length('  FPreviewTimer.Enabled')), mSpans[0].Character);
end;

end.
