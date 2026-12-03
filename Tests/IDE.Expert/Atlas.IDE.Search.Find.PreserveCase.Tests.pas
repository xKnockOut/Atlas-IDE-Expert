unit Atlas.IDE.Search.Find.PreserveCase.Tests;

// Tests für „Schreibweise erhalten“ beim Ersetzen (#2285): ganz groß, großer Anfang, klein, Umlaute, Ziffern,
// Trenner je Teil, Einbuchstaben-Treffer; im Zusammenspiel mit Ersetzen auch Regex-Gruppen und „Groß/klein“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasPreserveCaseTests = class
  public
    [Test]
    procedure UpperStaysUpper;
    [Test]
    procedure CapitalStaysCapital;
    [Test]
    procedure LowerKeepsTyped;
    [Test]
    procedure Umlauts;
    [Test]
    procedure DigitsDoNotCount;
    [Test]
    procedure SeparatorsPerPart;
    [Test]
    procedure SeparatorCountsDiffer;
    [Test]
    procedure SingleLetterIsCapital;
    [Test]
    procedure CamelCaseInsideIsNotKept;
    [Test]
    procedure ReplaceAllKeepsCase;
    [Test]
    procedure CaseSensitiveSwitchesItOff;
    [Test]
    procedure RegexGroupsFirst;
    [Test]
    procedure PreviewShowsKeptCase;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Search.Find.Matching,
  Atlas.IDE.Search.Find.Replace,
  Atlas.IDE.Search.Find.PreserveCase,
  Atlas.IDE.Search.Find.Contract;

function Query(const AText: string; ACase, ARegex: Boolean): TAtlasSearchQuery;
begin
  Result := Default(TAtlasSearchQuery);
  Result.Text := AText;
  Result.Options := TAtlasSearchOptions.Create(ACase, False, False, ARegex);
  Result.Options.PreserveCase := True;
end;

function ReplaceAll(const AText: string; const AQuery: TAtlasSearchQuery; const AReplace: string): string;
var
  mLines: TArray<string>;
  mHits: TArray<TAtlasSearchHit>;
begin
  mLines := TTextLines.SplitLines(AText);
  mHits := TAtlasTextSearch.FindAll(mLines, AQuery.Text, AQuery.Options, TAtlasSearchArea.Whole(mLines));
  Result := TLspEdits.Apply(AText, TAtlasSearchReplace.Edits(mLines, mHits, AQuery, AReplace));
end;

{ TAtlasPreserveCaseTests }

procedure TAtlasPreserveCaseTests.UpperStaysUpper;
begin
  Assert.AreEqual('RENDERER', TAtlasPreserveCase.Apply('PAINTER', 'renderer'));
  Assert.AreEqual('RENDERER', TAtlasPreserveCase.Apply('PAINTER', 'Renderer'));
end;

procedure TAtlasPreserveCaseTests.CapitalStaysCapital;
begin
  Assert.AreEqual('Renderer', TAtlasPreserveCase.Apply('Painter', 'renderer'));
  // Nur der Anfang wird groß, der Rest bleibt wie getippt.
  Assert.AreEqual('FileFinder', TAtlasPreserveCase.Apply('Painter', 'fileFinder'));
end;

procedure TAtlasPreserveCaseTests.LowerKeepsTyped;
begin
  Assert.AreEqual('renderer', TAtlasPreserveCase.Apply('painter', 'renderer'));
  Assert.AreEqual('reNderer', TAtlasPreserveCase.Apply('painter', 'reNderer'));
end;

procedure TAtlasPreserveCaseTests.Umlauts;
begin
  // Großschreibung außerhalb von ASCII kann die FPC-RTL ohne Widestring-Manager nicht (Tools/Linux/Test-Fpc.sh).
  {$IFNDEF FPC}
  Assert.AreEqual('ÄNDERUNG', TAtlasPreserveCase.Apply('WECHSEL', 'änderung'));
  Assert.AreEqual('Änderung', TAtlasPreserveCase.Apply('Wechsel', 'änderung'));
  {$ENDIF}
  Assert.AreEqual('WECHSEL', TAtlasPreserveCase.Apply('ÄNDERUNG', 'wechsel'));
end;

procedure TAtlasPreserveCaseTests.DigitsDoNotCount;
begin
  Assert.AreEqual('RENDERER2', TAtlasPreserveCase.Apply('PAINTER1', 'renderer2'));
  Assert.AreEqual('Renderer', TAtlasPreserveCase.Apply('1Painter', 'renderer'));
  // Keine Buchstaben im Treffer: wie getippt.
  Assert.AreEqual('abc', TAtlasPreserveCase.Apply('123', 'abc'));
end;

procedure TAtlasPreserveCaseTests.SeparatorsPerPart;
begin
  Assert.AreEqual('RENDERER_edge', TAtlasPreserveCase.Apply('PAINTER_margin', 'renderer_edge'));
  Assert.AreEqual('Renderer-Edge', TAtlasPreserveCase.Apply('Painter-Margin', 'renderer-edge'));
  // Der Trenner des Ersatzes bleibt.
  Assert.AreEqual('RENDERER-EDGE', TAtlasPreserveCase.Apply('PAINTER_MARGIN', 'renderer-edge'));
end;

procedure TAtlasPreserveCaseTests.SeparatorCountsDiffer;
begin
  // Verschieden viele Teile: die Regel für den ganzen Treffer.
  Assert.AreEqual('RENDERER', TAtlasPreserveCase.Apply('PAINTER_MARGIN', 'renderer'));
  Assert.AreEqual('Renderer_edge', TAtlasPreserveCase.Apply('Painter', 'renderer_edge'));
end;

procedure TAtlasPreserveCaseTests.SingleLetterIsCapital;
begin
  // Ein großer Buchstabe ist mehrdeutig; er gilt als großer Anfang.
  Assert.AreEqual('Renderer', TAtlasPreserveCase.Apply('P', 'renderer'));
  Assert.AreEqual('renderer', TAtlasPreserveCase.Apply('p', 'renderer'));
end;

procedure TAtlasPreserveCaseTests.CamelCaseInsideIsNotKept;
begin
  Assert.AreEqual('fileFinder', TAtlasPreserveCase.Apply('unitSearch', 'fileFinder'));
end;

procedure TAtlasPreserveCaseTests.ReplaceAllKeepsCase;
begin
  Assert.AreEqual('FRenderer TAtlasRenderer cRENDERER_MARGIN // renderer',
    ReplaceAll('FPainter TAtlasPainter cPAINTER_MARGIN // painter', Query('painter', False, False), 'renderer'));
end;

procedure TAtlasPreserveCaseTests.CaseSensitiveSwitchesItOff;
var
  mQuery: TAtlasSearchQuery;
begin
  mQuery := Query('Painter', True, False);
  Assert.IsFalse(mQuery.Options.KeepsCase);
  Assert.AreEqual('Frenderer', ReplaceAll('FPainter', mQuery, 'renderer'));
  // Bezeichner ohne Regex sucht ohne Rücksicht auf die Schreibweise: dann gilt „AB“ trotz „Groß/klein“.
  mQuery.Options.Identifier := True;
  Assert.IsTrue(mQuery.Options.KeepsCase);
  mQuery.Options.PreserveCase := False;
  Assert.IsFalse(mQuery.Options.KeepsCase);
end;

procedure TAtlasPreserveCaseTests.RegexGroupsFirst;
begin
  // Die Regel gilt für den ganzen Ersatz nach dem Einsetzen der Gruppen.
  Assert.AreEqual('PAINTED', ReplaceAll('PAINTER', Query('(paint)er', False, True), '$1ed'));
  Assert.AreEqual('Painted', ReplaceAll('Painter', Query('(paint)er', False, True), '$1ed'));
end;

procedure TAtlasPreserveCaseTests.PreviewShowsKeptCase;
var
  mLines: TArray<string>;
  mPreview: TAtlasReplacePreview;
begin
  mLines := TArray<string>.Create('x := FPainter;');
  mPreview := TAtlasSearchReplace.Preview(mLines, TAtlasSearchHit.Create(0, 6, 7), Query('painter', False, False),
    'renderer');
  Assert.AreEqual('Painter', mPreview.Before);
  Assert.AreEqual('Renderer', mPreview.After);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPreserveCaseTests);

end.
