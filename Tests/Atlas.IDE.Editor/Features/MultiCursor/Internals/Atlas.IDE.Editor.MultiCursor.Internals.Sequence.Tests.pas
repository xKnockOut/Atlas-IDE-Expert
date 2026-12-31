unit Atlas.IDE.Editor.MultiCursor.Internals.Sequence.Tests;

// Tests für fortlaufende Werte an allen Marken (#2559): Folge, Formate, Reihenfolge, Überlauf, Startwert und der Text
// zum Einfügen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasCaretSequenceTests = class
  public
    [Test]
    procedure CountsInTextOrder;
    [Test]
    procedure ReverseCountsDown;
    [Test]
    procedure FormatsAtEighthCaret;
    [Test]
    procedure LettersContinueAfterZ;
    [Test]
    procedure NegativeStartAndStep;
    [Test]
    procedure OverflowIsRejected;
    [Test]
    procedure UnknownFormatIsRejected;
    [Test]
    procedure StartFromSelectedNumber;
    [Test]
    procedure NumbersFromInputFields;
    [Test]
    procedure PasteTextHasOneLinePerCaret;
  end;

implementation

uses
  Atlas.IDE.Editor.MultiCursor.Internals.Sequence;

function Joined(const ATexts: TArray<string>): string;
var
  mText: string;
begin
  Result := '';
  for mText in ATexts do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mText;
  end;
end;

function Value(AValue: Int64; const AFormat: string): string;
begin
  if not TAtlasCaretSequence.FormatValue(AValue, AFormat, Result) then
  begin
    Result := '<ungültig>';
  end;
end;

{ TAtlasCaretSequenceTests }

procedure TAtlasCaretSequenceTests.CountsInTextOrder;
var
  mTexts: TArray<string>;
begin
  Assert.IsTrue(TAtlasCaretSequence.Texts(4, 0, 1, '0', False, mTexts));
  Assert.AreEqual('0,1,2,3', Joined(mTexts));
  Assert.IsTrue(TAtlasCaretSequence.Texts(3, 10, 5, '0', False, mTexts));
  Assert.AreEqual('10,15,20', Joined(mTexts));
end;

procedure TAtlasCaretSequenceTests.ReverseCountsDown;
var
  mTexts: TArray<string>;
begin
  Assert.IsTrue(TAtlasCaretSequence.Texts(4, 0, 1, '0', True, mTexts));
  Assert.AreEqual('3,2,1,0', Joined(mTexts));
end;

procedure TAtlasCaretSequenceTests.FormatsAtEighthCaret;
var
  mTexts: TArray<string>;
begin
  Assert.IsTrue(TAtlasCaretSequence.Texts(8, 0, 1, '00', False, mTexts));
  Assert.AreEqual('07', mTexts[7]);
  Assert.IsTrue(TAtlasCaretSequence.Texts(8, 3, 1, '$00', False, mTexts));
  Assert.AreEqual('$0A', mTexts[7]);
  Assert.IsTrue(TAtlasCaretSequence.Texts(8, 2, 1, 'A', False, mTexts));
  Assert.AreEqual('J', mTexts[7]);
  Assert.IsTrue(TAtlasCaretSequence.Texts(8, 0, 1, 'cProfile#', False, mTexts));
  Assert.AreEqual('cProfile7', mTexts[7]);
  Assert.AreEqual('Item007x', Value(7, 'Item###x'));
  Assert.AreEqual('c', Value(2, 'a'));
  Assert.AreEqual('$FF', Value(255, '$0'));
  Assert.AreEqual('1234', Value(1234, '00'), 'mehr Stellen als das Format');
end;

procedure TAtlasCaretSequenceTests.LettersContinueAfterZ;
begin
  Assert.AreEqual('Z', Value(25, 'A'));
  Assert.AreEqual('AA', Value(26, 'A'));
  Assert.AreEqual('AB', Value(27, 'A'));
  Assert.AreEqual('ZZ', Value(701, 'A'));
  Assert.AreEqual('AAA', Value(702, 'A'));
end;

procedure TAtlasCaretSequenceTests.NegativeStartAndStep;
var
  mTexts: TArray<string>;
begin
  Assert.IsTrue(TAtlasCaretSequence.Texts(4, 2, -2, '00', False, mTexts));
  Assert.AreEqual('02,00,-02,-04', Joined(mTexts));
  Assert.AreEqual('<ungültig>', Value(-1, 'A'), 'Buchstaben nur ab 0');
  Assert.AreEqual('<ungültig>', Value(-1, '$0'), 'hexadezimal nur ab 0');
end;

procedure TAtlasCaretSequenceTests.OverflowIsRejected;
var
  mTexts: TArray<string>;
begin
  Assert.IsFalse(TAtlasCaretSequence.Texts(3, High(Int64) - 1, 1, '0', False, mTexts));
  Assert.AreEqual(0, Integer(Length(mTexts)));
  Assert.IsFalse(TAtlasCaretSequence.Texts(2, Low(Int64), -1, '0', False, mTexts));
  Assert.IsTrue(TAtlasCaretSequence.Texts(2, High(Int64) - 1, 1, '0', False, mTexts), 'genau bis zur Grenze');
end;

procedure TAtlasCaretSequenceTests.UnknownFormatIsRejected;
var
  mTexts: TArray<string>;
begin
  Assert.IsFalse(TAtlasCaretSequence.Texts(2, 0, 1, 'x', False, mTexts));
  Assert.IsFalse(TAtlasCaretSequence.Texts(2, 0, 1, '', False, mTexts));
  Assert.IsFalse(TAtlasCaretSequence.Texts(0, 0, 1, '0', False, mTexts), 'keine Marke');
end;

procedure TAtlasCaretSequenceTests.StartFromSelectedNumber;
var
  mStart: Int64;
begin
  Assert.IsTrue(TAtlasCaretSequence.StartOf(' 42 ', mStart));
  Assert.AreEqual(Int64(42), mStart);
  Assert.IsTrue(TAtlasCaretSequence.StartOf('$1F', mStart));
  Assert.AreEqual(Int64(31), mStart);
  Assert.IsTrue(TAtlasCaretSequence.StartOf('7'#13#10'9', mStart), 'Markierung der ersten Marke');
  Assert.AreEqual(Int64(7), mStart);
  Assert.IsFalse(TAtlasCaretSequence.StartOf('cChunk', mStart));
  Assert.AreEqual(Int64(0), mStart);
end;

procedure TAtlasCaretSequenceTests.NumbersFromInputFields;
var
  mStart, mStep: Int64;
begin
  Assert.IsTrue(TAtlasCaretSequence.Numbers(' 10 ', '-2', mStart, mStep));
  Assert.AreEqual(Int64(10), mStart);
  Assert.AreEqual(Int64(-2), mStep);
  Assert.IsTrue(TAtlasCaretSequence.Numbers('$F', '1', mStart, mStep));
  Assert.AreEqual(Int64(15), mStart);
  Assert.IsFalse(TAtlasCaretSequence.Numbers('x', '1', mStart, mStep), 'Startwert');
  Assert.IsFalse(TAtlasCaretSequence.Numbers('1', '', mStart, mStep), 'Schritt');
end;

procedure TAtlasCaretSequenceTests.PasteTextHasOneLinePerCaret;
begin
  Assert.AreEqual('1'#13#10'2'#13#10'3', TAtlasCaretSequence.PasteText(TArray<string>.Create('1', '2', '3')));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCaretSequenceTests);

end.
