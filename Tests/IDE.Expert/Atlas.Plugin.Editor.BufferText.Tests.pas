unit Atlas.Plugin.Editor.BufferText.Tests;

// Text und Einstellungen aus dem Editorpuffer (Atlas.Plugin.Editor.BufferText, #3536): Lesen in Stücken über einen
// nachgebildeten Leser der IDE, erste Zeile, Tabulatorweite, Einrückung.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Editor.BufferText;

type
  [TestFixture]
  TBufferTextTests = class
  private
    FCalls: Integer;
    /// <summary>Leser über AData, der höchstens AChunk Bytes je Aufruf liefert (wie IOTAEditReader).</summary>
    function ReaderOver(const AData: TBytes): TAtlasBufferRead;
    function Utf8(const AText: string): TBytes;
  public
    [Setup]
    procedure Setup;
    [Test]
    procedure ReadAllOfAnEmptyBuffer;
    [Test]
    procedure ReadAllOfAShortText;
    [Test]
    procedure ReadAllDecodesUmlautsAsUtf8;
    [Test]
    procedure ReadAllJoinsSeveralChunks;
    [Test]
    procedure ReadAllOfExactlyOneChunkAsksOnceMore;
    [Test]
    procedure ReadAllKeepsACharacterOnAChunkBorder;
    [Test]
    procedure ReadAllAsksForConsecutiveRanges;
    [Test]
    procedure FirstLineStopsAtCarriageReturn;
    [Test]
    procedure FirstLineStopsAtLineFeed;
    [Test]
    procedure FirstLineOfAChunkWithoutLineEnd;
    [Test]
    procedure FirstLineIgnoresBytesBeyondTheCount;
    [Test]
    procedure FirstLineOfAnEmptyLineIsEmpty;
    [Test]
    procedure FirstLineDecodesUtf8;
    [Test]
    procedure TabWidthTakesTheFirstStop;
    [Test]
    procedure TabWidthDefaultsWithoutStops;
    [Test]
    procedure TabWidthDefaultsForJunkAndNonPositiveValues;
    [Test]
    procedure BlockIndentKeepsPositiveValues;
    [Test]
    procedure BlockIndentDefaultsBelowOne;
  end;

implementation

{ TBufferTextTests }

procedure TBufferTextTests.Setup;
begin
  FCalls := 0;
end;

function TBufferTextTests.Utf8(const AText: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(AText);
end;

function TBufferTextTests.ReaderOver(const AData: TBytes): TAtlasBufferRead;
var
  mData: TBytes;
begin
  mData := AData;
  Result :=
    function(APosition: Integer; ATarget: PAnsiChar; ACount: Integer): Integer
    begin
      Inc(FCalls);
      Result := Length(mData) - APosition;
      if Result > ACount then
      begin
        Result := ACount;
      end;
      if Result < 0 then
      begin
        Result := 0;
      end;
      if Result > 0 then
      begin
        Move(mData[APosition], ATarget^, Result);
      end;
    end;
end;

procedure TBufferTextTests.ReadAllOfAnEmptyBuffer;
begin
  Assert.AreEqual('', TAtlasBufferText.ReadAll(ReaderOver(nil)));
  Assert.AreEqual(1, FCalls);
end;

procedure TBufferTextTests.ReadAllOfAShortText;
begin
  Assert.AreEqual('unit A;', TAtlasBufferText.ReadAll(ReaderOver(Utf8('unit A;'))));
  Assert.AreEqual(1, FCalls);
end;

procedure TBufferTextTests.ReadAllDecodesUmlautsAsUtf8;
begin
  Assert.AreEqual('Größe: 5 €', TAtlasBufferText.ReadAll(ReaderOver(Utf8('Größe: 5 €'))));
end;

procedure TBufferTextTests.ReadAllJoinsSeveralChunks;
var
  mText: string;
begin
  mText := StringOfChar('a', TAtlasBufferText.cChunkSize * 2 + 17);
  Assert.AreEqual(mText, TAtlasBufferText.ReadAll(ReaderOver(Utf8(mText))));
  Assert.AreEqual(3, FCalls);
end;

procedure TBufferTextTests.ReadAllOfExactlyOneChunkAsksOnceMore;
var
  mText: string;
begin
  // Ein volles Stück kann mehr Text bedeuten: Erst ein kürzeres Stück (hier leer) beendet das Lesen.
  mText := StringOfChar('b', TAtlasBufferText.cChunkSize);
  Assert.AreEqual(mText, TAtlasBufferText.ReadAll(ReaderOver(Utf8(mText))));
  Assert.AreEqual(2, FCalls);
end;

procedure TBufferTextTests.ReadAllKeepsACharacterOnAChunkBorder;
var
  mText: string;
begin
  // „ä“ belegt zwei Bytes; das erste liegt als letztes Byte im ersten Stück.
  mText := StringOfChar('x', TAtlasBufferText.cChunkSize - 1) + 'ä' + 'end';
  Assert.AreEqual(mText, TAtlasBufferText.ReadAll(ReaderOver(Utf8(mText))));
end;

procedure TBufferTextTests.ReadAllAsksForConsecutiveRanges;
var
  mPositions: TArray<Integer>;
  mRead: TAtlasBufferRead;
  mInner: TAtlasBufferRead;
begin
  mInner := ReaderOver(Utf8(StringOfChar('c', TAtlasBufferText.cChunkSize + 5)));
  mPositions := nil;
  mRead :=
    function(APosition: Integer; ATarget: PAnsiChar; ACount: Integer): Integer
    begin
      SetLength(mPositions, Length(mPositions) + 1);
      mPositions[High(mPositions)] := APosition;
      Result := mInner(APosition, ATarget, ACount);
    end;
  TAtlasBufferText.ReadAll(mRead);
  Assert.AreEqual(2, Integer(Length(mPositions)));
  Assert.AreEqual(0, mPositions[0]);
  Assert.AreEqual(TAtlasBufferText.cChunkSize, mPositions[1]);
end;

procedure TBufferTextTests.FirstLineStopsAtCarriageReturn;
begin
  Assert.AreEqual('begin', TAtlasBufferText.FirstLine(AnsiString('begin'#13#10'  Foo;'), 13));
end;

procedure TBufferTextTests.FirstLineStopsAtLineFeed;
begin
  Assert.AreEqual('begin', TAtlasBufferText.FirstLine(AnsiString('begin'#10'  Foo;'), 12));
end;

procedure TBufferTextTests.FirstLineOfAChunkWithoutLineEnd;
begin
  Assert.AreEqual('end.', TAtlasBufferText.FirstLine(AnsiString('end.'), 4));
end;

procedure TBufferTextTests.FirstLineIgnoresBytesBeyondTheCount;
begin
  // Der Leser füllt nur ACount Bytes; was dahinter im Puffer liegt, gehört nicht zur Zeile.
  Assert.AreEqual('begin', TAtlasBufferText.FirstLine(AnsiString('beginXXXX'), 5));
end;

procedure TBufferTextTests.FirstLineOfAnEmptyLineIsEmpty;
begin
  Assert.AreEqual('', TAtlasBufferText.FirstLine(AnsiString(#13#10'next'), 6));
  Assert.AreEqual('', TAtlasBufferText.FirstLine(AnsiString(''), 0));
end;

procedure TBufferTextTests.FirstLineDecodesUtf8;
var
  mBytes: TBytes;
  mChunk: AnsiString;
begin
  mBytes := Utf8('Größe'#10'x');
  SetLength(mChunk, Length(mBytes));
  Move(mBytes[0], mChunk[1], Length(mBytes));
  Assert.AreEqual('Größe', TAtlasBufferText.FirstLine(mChunk, Length(mBytes)));
end;

procedure TBufferTextTests.TabWidthTakesTheFirstStop;
begin
  Assert.AreEqual(4, TAtlasBufferText.TabWidth('4 8 12'));
  Assert.AreEqual(2, TAtlasBufferText.TabWidth('  2  '));
  Assert.AreEqual(6, TAtlasBufferText.TabWidth('6'));
end;

procedure TBufferTextTests.TabWidthDefaultsWithoutStops;
begin
  Assert.AreEqual(8, TAtlasBufferText.TabWidth(''));
  Assert.AreEqual(8, TAtlasBufferText.TabWidth('   '));
  Assert.AreEqual(TAtlasBufferText.cDefaultTabWidth, TAtlasBufferText.TabWidth(''));
end;

procedure TBufferTextTests.TabWidthDefaultsForJunkAndNonPositiveValues;
begin
  Assert.AreEqual(8, TAtlasBufferText.TabWidth('abc 4'));
  Assert.AreEqual(8, TAtlasBufferText.TabWidth('0 4'));
  Assert.AreEqual(8, TAtlasBufferText.TabWidth('-3'));
end;

procedure TBufferTextTests.BlockIndentKeepsPositiveValues;
begin
  Assert.AreEqual(1, TAtlasBufferText.BlockIndent(1));
  Assert.AreEqual(4, TAtlasBufferText.BlockIndent(4));
end;

procedure TBufferTextTests.BlockIndentDefaultsBelowOne;
begin
  Assert.AreEqual(2, TAtlasBufferText.BlockIndent(0));
  Assert.AreEqual(2, TAtlasBufferText.BlockIndent(-5));
  Assert.AreEqual(TAtlasBufferText.cDefaultBlockIndent, TAtlasBufferText.BlockIndent(0));
end;

end.
