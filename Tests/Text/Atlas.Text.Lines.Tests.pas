unit Atlas.Text.Lines.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextLinesTests = class
  public
    [Test]
    procedure LineBreakOfPrefersCrlf;
    [Test]
    procedure SplitLikeStringsDropsTrailingEmpty;
    [Test]
    procedure KindOfMixed;
    [Test]
    procedure DominantOfPrefersGivenOnTie;
    [Test]
    procedure SplitLinesCrLfCr;
    [Test]
    procedure SplitLinesTrailingBreakGivesEmptyLine;
    [Test]
    procedure SplitLinesEmptyGivesOneLine;
    [Test]
    procedure SplitLinesReturnsLineBreak;
    /// <summary>Text ohne Umbruch: eingefügte Zeilen bekommen den Umbruch des Systems.</summary>
    [Test]
    procedure SplitForInsertFallsBackToSystemBreak;
    [Test]
    procedure SplitKeepingBreaksKeepsEnds;
    /// <summary>Charakterisierung der RTL: TStringHelper.Split verwirft unter Delphi ein leeres letztes Element
    /// und liefert für '' ein leeres Array; FPC (trunk) behält das letzte Element und liefert für '' eines.
    /// SplitLines verhält sich auf beiden gleich.</summary>
    [Test]
    procedure SplitHelperDiffersFromSplitLines;
    [Test]
    procedure IndentOfSpacesTabs;
    [Test]
    procedure IndentOfWhitespaceOnly;
    [Test]
    procedure IndentOfLineOfText;
    [Test]
    procedure LineAtOutsideIsEmpty;
    [Test]
    procedure JoinLines;
    [Test]
    procedure StripTrailingCr;
    [Test]
    procedure NormalizeLineBreaks;
    [Test]
    procedure CollapseSpace;
    [Test]
    procedure SplitAtLineFeedKeepsLoneCr;
    [Test]
    procedure ReplaceRangeReplacesAndKeepsRest;
    [Test]
    procedure ShortLine;
    [Test]
    procedure PositionCompareLineFirst;
  end;

  [TestFixture]
  TLineTableTests = class
  public
    [Test]
    procedure PositionAtCrlf;
    [Test]
    procedure PositionAtInsideCrlfStaysOnLine;
    [Test]
    procedure PositionAtClampsBeyondEnd;
    [Test]
    procedure OffsetAtClampsToLineEnd;
    [Test]
    procedure OffsetAtLineBeyondEnd;
    [Test]
    procedure RoundTripAllOffsets;
    [Test]
    procedure LineStartsAndEnds;
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.Tests.RecordText;

{ TTextLinesTests }

procedure TTextLinesTests.SplitLikeStringsDropsTrailingEmpty;
var
  mLines: TArray<string>;
begin
  mLines := TTextLines.SplitLikeStrings('eins'#13#10'zwei'#13#10);
  Assert.AreEqual(2, Integer(Length(mLines)), 'Umbruch am Ende ohne leere Zeile');
  Assert.AreEqual('zwei', mLines[1]);
  Assert.AreEqual(3, Integer(Length(TTextLines.SplitLikeStrings('a'#10'b'#13'c'))));
  Assert.AreEqual(2, Integer(Length(TTextLines.SplitLikeStrings('a'#10#10))), 'nur der letzte Umbruch zählt nicht');
  Assert.AreEqual(0, Integer(Length(TTextLines.SplitLikeStrings(''))));
  mLines := nil;
end;

procedure TTextLinesTests.LineBreakOfPrefersCrlf;
begin
  Assert.AreEqual(#13#10, TTextLines.LineBreakOf('a'#10'b'#13#10'c'));
  Assert.AreEqual(#10, TTextLines.LineBreakOf('a'#10'b'));
  Assert.AreEqual(#10, TTextLines.LineBreakOf('a'#13'b'));
  Assert.AreEqual(#10, TTextLines.LineBreakOf(''));
end;

procedure TTextLinesTests.KindOfMixed;
begin
  Assert.AreEqual<TTextLineBreak>(TTextLineBreak.None, TTextLines.KindOf('abc'));
  Assert.AreEqual<TTextLineBreak>(TTextLineBreak.CRLF, TTextLines.KindOf('a'#13#10'b'#13#10));
  Assert.AreEqual<TTextLineBreak>(TTextLineBreak.LF, TTextLines.KindOf('a'#10'b'));
  Assert.AreEqual<TTextLineBreak>(TTextLineBreak.CR, TTextLines.KindOf('a'#13'b'));
  Assert.AreEqual<TTextLineBreak>(TTextLineBreak.Mixed, TTextLines.KindOf('a'#13#10'b'#10));
end;

procedure TTextLinesTests.DominantOfPrefersGivenOnTie;
var
  mMixed: Boolean;
begin
  Assert.AreEqual<TTextLineBreak>(TTextLineBreak.LF, TTextLines.DominantOf('a'#10'b'#13#10'c'#10, mMixed));
  Assert.IsTrue(mMixed);
  Assert.AreEqual<TTextLineBreak>(TTextLineBreak.CRLF, TTextLines.DominantOf('a'#10'b'#13#10, mMixed));
  Assert.AreEqual<TTextLineBreak>(TTextLineBreak.LF, TTextLines.DominantOf('a'#10'b'#13#10, TTextLineBreak.LF, mMixed));
  Assert.AreEqual<TTextLineBreak>(TTextLineBreak.CRLF, TTextLines.DominantOf('a'#13#10'b', TTextLineBreak.LF, mMixed));
  Assert.IsFalse(mMixed);
  Assert.AreEqual<TTextLineBreak>(TTextLineBreak.None, TTextLines.DominantOf('abc', mMixed));
  Assert.IsFalse(mMixed);
end;

procedure TTextLinesTests.SplitLinesCrLfCr;
var
  mLines: TArray<string>;
begin
  mLines := TTextLines.SplitLines('a'#13#10'b'#10'c'#13'd');
  Assert.AreEqual<Integer>(4, Length(mLines));
  Assert.AreEqual('a', mLines[0]);
  Assert.AreEqual('b', mLines[1]);
  Assert.AreEqual('c', mLines[2]);
  Assert.AreEqual('d', mLines[3]);
end;

procedure TTextLinesTests.SplitLinesTrailingBreakGivesEmptyLine;
var
  mLines: TArray<string>;
begin
  mLines := TTextLines.SplitLines('a'#13#10);
  Assert.AreEqual<Integer>(2, Length(mLines));
  Assert.AreEqual('a', mLines[0]);
  Assert.AreEqual('', mLines[1]);
end;

procedure TTextLinesTests.SplitLinesEmptyGivesOneLine;
var
  mLines: TArray<string>;
begin
  mLines := TTextLines.SplitLines('');
  Assert.AreEqual<Integer>(1, Length(mLines));
  Assert.AreEqual('', mLines[0]);
end;

procedure TTextLinesTests.SplitLinesReturnsLineBreak;
var
  mLines: TArray<string>;
  mLineBreak: string;
begin
  mLines := TTextLines.SplitLines('a'#13#10'b'#10'c', mLineBreak);
  Assert.AreEqual(#13#10, mLineBreak);
  Assert.AreEqual<Integer>(3, Length(mLines));
  Assert.AreEqual('c', mLines[2]);
end;

procedure TTextLinesTests.SplitForInsertFallsBackToSystemBreak;
var
  mLines: TArray<string>;
  mLineBreak: string;
begin
  mLines := TTextLines.SplitForInsert('', mLineBreak);
  Assert.AreEqual<Integer>(1, Length(mLines));
  Assert.AreEqual(sLineBreak, mLineBreak, 'leer');
  TTextLines.SplitForInsert('a', mLineBreak);
  Assert.AreEqual(sLineBreak, mLineBreak, 'eine Zeile');
  mLines := TTextLines.SplitForInsert('a'#10'b', mLineBreak);
  Assert.AreEqual<Integer>(2, Length(mLines));
  Assert.AreEqual(#10, mLineBreak, 'LF');
  TTextLines.SplitForInsert('a'#13#10'b', mLineBreak);
  Assert.AreEqual(#13#10, mLineBreak, 'CRLF');
end;

procedure TTextLinesTests.SplitKeepingBreaksKeepsEnds;
var
  mLines: TArray<string>;
begin
  mLines := TTextLines.SplitKeepingBreaks('a'#13#10'b'#10'c'#13'd');
  Assert.AreEqual<Integer>(4, Length(mLines));
  Assert.AreEqual('a'#13#10, mLines[0]);
  Assert.AreEqual('b'#10, mLines[1]);
  Assert.AreEqual('c'#13, mLines[2]);
  Assert.AreEqual('d', mLines[3]);
  mLines := TTextLines.SplitKeepingBreaks('a'#10);
  Assert.AreEqual<Integer>(1, Length(mLines));
  Assert.AreEqual('a'#10, mLines[0]);
  Assert.AreEqual<Integer>(0, Length(TTextLines.SplitKeepingBreaks('')));
end;

procedure TTextLinesTests.SplitHelperDiffersFromSplitLines;
var
  mText: string;
begin
  // Verhalten der Laufzeitbibliothek von FPC trunk (Stand FPC_COMMIT in Build-AtlasServer.sh); FPC 3.2 verwarf die
  // leere letzte Zeile noch. SplitLines gilt für beide.
  {$IFDEF FPC}
  mText := 'a'#10;
  Assert.AreEqual<Integer>(2, Length(mText.Split([#10])), 'Split behält die leere letzte Zeile');
  mText := '';
  Assert.AreEqual<Integer>(1, Length(mText.Split([#10])), 'Split liefert für leeren Text eine leere Zeile');
  {$ELSE}
  mText := '';
  {$ENDIF}
  Assert.AreEqual<Integer>(2, Length(TTextLines.SplitLines('a'#10)));
  Assert.AreEqual<Integer>(1, Length(TTextLines.SplitLines('')));
end;

procedure TTextLinesTests.IndentOfSpacesTabs;
begin
  Assert.AreEqual('  '#9' ', TTextLines.IndentOf('  '#9' x := 1;'));
  Assert.AreEqual<Integer>(4, TTextLines.IndentLength('  '#9' x := 1;'));
  Assert.AreEqual('', TTextLines.IndentOf('x'));
end;

procedure TTextLinesTests.IndentOfWhitespaceOnly;
begin
  Assert.AreEqual('   ', TTextLines.IndentOf('   '));
  Assert.AreEqual<Integer>(3, TTextLines.IndentLength('   '));
  Assert.AreEqual('', TTextLines.IndentOf(''));
end;

procedure TTextLinesTests.LineAtOutsideIsEmpty;
var
  mLines: TArray<string>;
begin
  mLines := TArray<string>.Create('a', 'b');
  Assert.AreEqual('a', TTextLines.LineAt(mLines, 0));
  Assert.AreEqual('b', TTextLines.LineAt(mLines, 1));
  Assert.AreEqual('', TTextLines.LineAt(mLines, 2));
  Assert.AreEqual('', TTextLines.LineAt(mLines, -1));
  Assert.AreEqual('', TTextLines.LineAt(nil, 0));
  mLines := nil;
end;

procedure TTextLinesTests.IndentOfLineOfText;
const
  cText = 'begin'#13#10'    x := 1;'#13'  y'#10'z';
begin
  Assert.AreEqual('', TTextLines.IndentOf(cText, 0));
  Assert.AreEqual('    ', TTextLines.IndentOf(cText, 1));
  Assert.AreEqual('  ', TTextLines.IndentOf(cText, 2));
  Assert.AreEqual('', TTextLines.IndentOf(cText, 3));
  Assert.AreEqual('', TTextLines.IndentOf(cText, 4));
  Assert.AreEqual('', TTextLines.IndentOf(cText, -1));
end;

procedure TTextLinesTests.JoinLines;
begin
  Assert.AreEqual('a'#13#10'b'#13#10'c', TTextLines.JoinLines(['a', 'b', 'c'], #13#10));
  Assert.AreEqual('', TTextLines.JoinLines([], #10));
end;

procedure TTextLinesTests.StripTrailingCr;
begin
  Assert.AreEqual('a', TTextLines.StripTrailingCr('a'#13));
  Assert.AreEqual('a', TTextLines.StripTrailingCr('a'));
  Assert.AreEqual('', TTextLines.StripTrailingCr(''));
end;

procedure TTextLinesTests.NormalizeLineBreaks;
begin
  Assert.AreEqual('a'#13#10'b'#13#10'c'#13#10, TTextLines.NormalizeLineBreaks('a'#10'b'#13'c'#13#10, #13#10));
  Assert.AreEqual('a'#10'b', TTextLines.NormalizeLineBreaks('a'#13#10'b', #10));
end;

procedure TTextLinesTests.ShortLine;
begin
  // Windows-Zeilenende ergibt ein Leerzeichen, nicht zwei.
  Assert.AreEqual('a b c', TTextLines.ShortLine(' a'#13#10'b'#10'c ', 10));
  Assert.AreEqual('abc…', TTextLines.ShortLine('abcdef', 4));
  Assert.AreEqual('abcd', TTextLines.ShortLine('abcd', 4));
end;

procedure TTextLinesTests.CollapseSpace;
begin
  Assert.AreEqual('a b c', TTextLines.CollapseSpace('  a'#9#10' b   c  '));
  Assert.AreEqual('array of string', TTextLines.CollapseSpace('array'#13#10'  of'#13'string'));
  Assert.AreEqual('x', TTextLines.CollapseSpace('x'));
  Assert.AreEqual('', TTextLines.CollapseSpace(' '#9#13#10' '));
  Assert.AreEqual('', TTextLines.CollapseSpace(''));
end;

{ TLineTableTests }

procedure TLineTableTests.PositionAtCrlf;
var
  mTable: TLineTable;
begin
  mTable := TLineTable.Build('ab'#13#10'cd'#10'e');
  Assert.AreEqual<Integer>(3, mTable.LineCount);
  Assert.AreEqual(TRecordText.Position(0, 0), TRecordText.Position(mTable.PositionAt(0)));
  Assert.AreEqual(TRecordText.Position(1, 0), TRecordText.Position(mTable.PositionAt(4)));
  Assert.AreEqual(TRecordText.Position(1, 2), TRecordText.Position(mTable.PositionAt(6)));
  Assert.AreEqual(TRecordText.Position(2, 0), TRecordText.Position(mTable.PositionAt(7)));
end;

procedure TLineTableTests.PositionAtInsideCrlfStaysOnLine;
var
  mTable: TLineTable;
begin
  mTable := TLineTable.Build('ab'#13#10'cd');
  // Offset 3 liegt zwischen CR und LF: Ende der ersten Zeile.
  Assert.AreEqual(TRecordText.Position(0, 2), TRecordText.Position(mTable.PositionAt(3)));
  Assert.AreEqual(TRecordText.Position(0, 2), TRecordText.Position(mTable.PositionAt(2)));
end;

procedure TLineTableTests.PositionAtClampsBeyondEnd;
var
  mTable: TLineTable;
begin
  mTable := TLineTable.Build('ab'#10'c');
  Assert.AreEqual(TRecordText.Position(1, 1), TRecordText.Position(mTable.PositionAt(99)));
  Assert.AreEqual(TRecordText.Position(0, 0), TRecordText.Position(mTable.PositionAt(-5)));
end;

procedure TLineTableTests.OffsetAtClampsToLineEnd;
var
  mTable: TLineTable;
begin
  mTable := TLineTable.Build('ab'#13#10'cd');
  Assert.AreEqual<Integer>(2, mTable.OffsetAt(TTextPosition.Create(0, 10)));
  Assert.AreEqual<Integer>(5, mTable.OffsetAt(TTextPosition.Create(1, 1)));
  Assert.AreEqual<Integer>(4, mTable.OffsetAt(TTextPosition.Create(1, -3)));
end;

procedure TLineTableTests.OffsetAtLineBeyondEnd;
var
  mTable: TLineTable;
begin
  mTable := TLineTable.Build('ab'#10'cd');
  Assert.AreEqual<Integer>(5, mTable.OffsetAt(TTextPosition.Create(9, 0)));
  Assert.AreEqual<Integer>(0, mTable.OffsetAt(TTextPosition.Create(-1, 4)));
end;

procedure TLineTableTests.RoundTripAllOffsets;
const
  // CR, LF, CRLF und ein Surrogatpaar (U+1F600).
  cText = 'a'#13'b'#10'c'#13#10#$D83D#$DE00'd'#10;
var
  mTable: TLineTable;
  mOffset: Integer;
begin
  mTable := TLineTable.Build(cText);
  Assert.AreEqual<Integer>(5, mTable.LineCount);
  // Text[Offset] gilt nur ab 1.
  for mOffset := 0 to Length(cText) do // lsp-ignore: loop-off-by-one -- Offsets zwischen den Zeichen
  begin
    // Der Offset zwischen CR und LF hat keine eigene Position.
    if (mOffset > 0) and (mOffset < Length(cText)) and (cText[mOffset] = #13) and (cText[mOffset + 1] = #10) then
    begin
      Continue;
    end;
    Assert.AreEqual<Integer>(mOffset, mTable.OffsetAt(mTable.PositionAt(mOffset)), Format('Offset %d', [mOffset]));
  end;
end;

procedure TLineTableTests.LineStartsAndEnds;
var
  mTable: TLineTable;
begin
  mTable := TLineTable.Build('ab'#13#10'c'#13);
  Assert.AreEqual<Integer>(3, mTable.LineCount);
  Assert.AreEqual<Integer>(0, mTable.LineStart(0));
  Assert.AreEqual<Integer>(2, mTable.LineContentEnd(0));
  Assert.AreEqual<Integer>(4, mTable.LineStart(1));
  Assert.AreEqual<Integer>(5, mTable.LineContentEnd(1));
  Assert.AreEqual<Integer>(6, mTable.LineStart(2));
  Assert.AreEqual<Integer>(6, mTable.LineContentEnd(2));
  Assert.AreEqual<Integer>(6, mTable.TextLength);
end;

procedure TTextLinesTests.SplitAtLineFeedKeepsLoneCr;
var
  mLines: TArray<string>;
begin
  mLines := TTextLines.SplitAtLineFeed('a'#13#10'b'#13'c'#10);
  Assert.AreEqual(3, Integer(Length(mLines)));
  Assert.AreEqual('a', mLines[0]);
  Assert.AreEqual('b'#13'c', mLines[1]);
  Assert.AreEqual('', mLines[2]);
  mLines := nil;
end;

procedure TTextLinesTests.ReplaceRangeReplacesAndKeepsRest;
var
  mLines: TArray<string>;
begin
  mLines := TTextLines.ReplaceRange(TArray<string>.Create('a', 'b', 'c', 'd'), 1, 2,
    TArray<string>.Create('x', 'y', 'z'));
  Assert.AreEqual('a|x|y|z|d', string.Join('|', mLines));
  mLines := TTextLines.ReplaceRange(TArray<string>.Create('a', 'b'), 2, 0, TArray<string>.Create('c'));
  Assert.AreEqual('a|b|c', string.Join('|', mLines));
  mLines := TTextLines.ReplaceRange(TArray<string>.Create('a', 'b'), 0, 1, nil);
  Assert.AreEqual('b', string.Join('|', mLines));
  mLines := nil;
end;

procedure TTextLinesTests.PositionCompareLineFirst;
begin
  Assert.IsTrue(TTextPosition.Compare(TTextPosition.Create(1, 9), TTextPosition.Create(2, 0)) < 0);
  Assert.IsTrue(TTextPosition.Compare(TTextPosition.Create(2, 3), TTextPosition.Create(2, 1)) > 0);
  Assert.AreEqual(0, TTextPosition.Compare(TTextPosition.Create(4, 5), TTextPosition.Create(4, 5)));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextLinesTests);
  TDUnitX.RegisterTestFixture(TLineTableTests);

end.
