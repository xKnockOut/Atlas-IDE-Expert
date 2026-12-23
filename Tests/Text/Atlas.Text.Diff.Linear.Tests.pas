unit Atlas.Text.Diff.Linear.Tests;

// Zeilenvergleich ohne Flächengrenze: bei kurzen Texten so wenige geänderte Zeilen wie der genaue Vergleich
// (TTextDiff.Hunks), bei großen die einzelnen Änderungen statt eines Blocks. Jeder Vergleich muss den neuen Text ergeben,
// wenn man seine Blöcke auf den alten anwendet.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextLinearDiffTests = class
  private
    /// <summary>Stand der Zufallsfolge; fest, damit jeder Lauf dieselben Texte prüft.</summary>
    FState: Int64;
    /// <summary>Nächste Zahl der Folge unter ALimit.</summary>
    function Next(ALimit: Integer): Integer;
    /// <summary>ACount Zeilen aus AWords verschiedenen.</summary>
    function RandomLines(ACount, AWords: Integer): TArray<string>;
    /// <summary>Vergleicht AOld mit ANew, prüft das Ergebnis und liefert die Zahl der geänderten Zeilen.</summary>
    function CostOf(const AOld, ANew: TArray<string>): Integer;
  public
    [Setup]
    procedure SetUp;
    [Test]
    procedure EqualAndEmptyTexts;
    [Test]
    procedure BlocksLikeTheExactComparison;
    /// <summary>Tausende gleiche Zeilen zwischen zwei Änderungen: Neu sind nur die beiden, auch wenn sich die übrigen
    /// nicht voneinander unterscheiden.</summary>
    [Test]
    procedure ChangesFarApartStaySeparate;
    /// <summary>Tausende neue Zeilen machen die unveränderten davor und dahinter nicht zu geänderten.</summary>
    [Test]
    procedure RewrittenMiddleKeepsTheRest;
    [Test]
    procedure ShortTextsNeedNoMoreThanTheExactComparison;
    /// <summary>Viele Unterschiede in einem großen Text: Der Vergleich bricht die Suche ab und teilt, das Ergebnis stimmt
    /// trotzdem.</summary>
    [Test]
    procedure ManyDifferencesInALongText;
    /// <summary>Von gleichen Zeilen gilt wie bei git die letzte als eingefügt bzw. gelöscht.</summary>
    [Test]
    procedure RepeatedLinesAreTheLastOnes;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Diff,
  Atlas.Text.Diff.Linear;

/// <summary>Blöcke als "alt,Anzahl>neu,Anzahl" mit Leerzeichen dazwischen.</summary>
function TextOf(const AHunks: TArray<TTextLineHunk>): string;
var
  mHunk: TTextLineHunk;
begin
  Result := '';
  for mHunk in AHunks do
  begin
    Result := Trim(Result + Format(' %d,%d>%d,%d', [mHunk.OldStart, mHunk.OldCount, mHunk.NewStart, mHunk.NewCount]));
  end;
end;

/// <summary>Nummern der neuen Zeilen in AHunks, mit Leerzeichen dazwischen.</summary>
function NewLinesOf(const AHunks: TArray<TTextLineHunk>): string;
var
  mHunk: TTextLineHunk;
  mIndex: Integer;
begin
  Result := '';
  for mHunk in AHunks do
  begin
    for mIndex := mHunk.NewStart to mHunk.NewStart + mHunk.NewCount - 1 do
    begin
      Result := Trim(Result + ' ' + IntToStr(mIndex));
    end;
  end;
end;

/// <summary>AOld mit den Blöcken AHunks; die neuen Zeilen kommen aus ANew.</summary>
function Applied(const AOld, ANew: TArray<string>; const AHunks: TArray<TTextLineHunk>): string;
var
  mLines: TList<string>;
  mHunk: TTextLineHunk;
  mOld, mIndex: Integer;
begin
  mLines := TList<string>.Create;
  try
    mOld := 0;
    for mHunk in AHunks do
    begin
      while mOld < mHunk.OldStart do
      begin
        mLines.Add(AOld[mOld]);
        Inc(mOld);
      end;
      Assert.AreEqual<Integer>(mHunk.NewStart, mLines.Count, 'Beginn des Blocks im neuen Text');
      for mIndex := mHunk.NewStart to mHunk.NewStart + mHunk.NewCount - 1 do
      begin
        mLines.Add(ANew[mIndex]);
      end;
      Inc(mOld, mHunk.OldCount);
    end;
    while mOld < Length(AOld) do
    begin
      mLines.Add(AOld[mOld]);
      Inc(mOld);
    end;
    Result := string.Join(#10, mLines.ToArray);
  finally
    mLines.Free;
  end;
end;

/// <summary>Zahl der alten und neuen Zeilen in AHunks.</summary>
function LineCount(const AHunks: TArray<TTextLineHunk>): Integer;
var
  mHunk: TTextLineHunk;
begin
  Result := 0;
  for mHunk in AHunks do
  begin
    Inc(Result, mHunk.OldCount + mHunk.NewCount);
  end;
end;

/// <summary>ACount Zeilen: jede dritte mit ihrer Nummer und APrefix, die übrigen wie in jeder Unit.</summary>
function UnitLines(const APrefix: string; ACount: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    case mIndex mod 3 of
      0:
        Result[mIndex] := Format('procedure %s%d;', [APrefix, mIndex]);
      1:
        Result[mIndex] := 'begin';
    else
      Result[mIndex] := 'end;';
    end;
  end;
end;

{ TTextLinearDiffTests }

procedure TTextLinearDiffTests.SetUp;
begin
  FState := 4711;
end;

function TTextLinearDiffTests.Next(ALimit: Integer): Integer;
begin
  FState := (FState * 1103515245 + 12345) and $7FFFFFFF;
  Result := Integer((FState shr 8) mod ALimit);
end;

function TTextLinearDiffTests.RandomLines(ACount, AWords: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result[mIndex] := 'z' + IntToStr(Next(AWords));
  end;
end;

function TTextLinearDiffTests.CostOf(const AOld, ANew: TArray<string>): Integer;
var
  mHunks: TArray<TTextLineHunk>;
begin
  mHunks := TTextLinearDiff.Hunks(AOld, ANew);
  Assert.AreEqual(string.Join(#10, ANew), Applied(AOld, ANew, mHunks), TextOf(mHunks));
  Result := LineCount(mHunks);
end;

procedure TTextLinearDiffTests.EqualAndEmptyTexts;
begin
  Assert.AreEqual('', TextOf(TTextLinearDiff.Hunks(nil, nil)));
  Assert.AreEqual('', TextOf(TTextLinearDiff.Hunks(['a', 'b'], ['a', 'b'])));
  Assert.AreEqual('0,0>0,2', TextOf(TTextLinearDiff.Hunks(nil, ['a', 'b'])));
  Assert.AreEqual('0,2>0,0', TextOf(TTextLinearDiff.Hunks(['a', 'b'], nil)));
end;

procedure TTextLinearDiffTests.BlocksLikeTheExactComparison;
begin
  Assert.AreEqual('1,1>1,1 4,0>4,2',
    TextOf(TTextLinearDiff.Hunks(['a', 'b', 'c', 'd', 'e'], ['a', 'X', 'c', 'd', 'Y', 'Z', 'e'])));
  Assert.AreEqual('0,1>0,0 2,1>1,3', TextOf(TTextLinearDiff.Hunks(['weg', 'a', 'alt'], ['a', 'x', 'y', 'z'])));
end;

procedure TTextLinearDiffTests.ChangesFarApartStaySeparate;
const
  cCount = 5000;
var
  mOld, mNew: TArray<string>;
  mIndex: Integer;
begin
  mOld := nil;
  SetLength(mOld, cCount);
  for mIndex := 0 to High(mOld) do
  begin
    mOld[mIndex] := '  0, 0, 0,';
  end;
  mNew := Copy(mOld);
  mNew[1] := '  1, 0, 0,';
  mNew[cCount - 2] := '  0, 0, 1,';
  Assert.AreEqual('1 4998', NewLinesOf(TTextLinearDiff.Hunks(mOld, mNew)));
  Assert.AreEqual<Integer>(4, CostOf(mOld, mNew));
end;

procedure TTextLinearDiffTests.RewrittenMiddleKeepsTheRest;
const
  cPart = 3000;
var
  mTop, mBottom, mOld, mNew: TArray<string>;
  mHunk: TTextLineHunk;
begin
  mTop := UnitLines('Oben', cPart);
  mBottom := UnitLines('Unten', cPart);
  mOld := TArray<string>.Create('alt') + mTop + UnitLines('Alt', cPart) + mBottom + ['alt'];
  mNew := TArray<string>.Create('neu') + mTop + UnitLines('Neu', cPart) + mBottom + ['neu'];
  // Nur die Zeilen mit eigenem Namen unterscheiden sich.
  Assert.AreEqual<Integer>(2 * (cPart div 3 + 2), CostOf(mOld, mNew));
  for mHunk in TTextLinearDiff.Hunks(mOld, mNew) do
  begin
    Assert.IsTrue((mHunk.OldStart = 0) or (mHunk.OldStart = High(mOld)) or
      ((mHunk.OldStart > cPart) and (mHunk.OldStart <= 2 * cPart)), TextOf([mHunk]));
  end;
end;

procedure TTextLinearDiffTests.ShortTextsNeedNoMoreThanTheExactComparison;
var
  mRound: Integer;
  mOld, mNew: TArray<string>;
begin
  for mRound := 1 to 2000 do
  begin
    mOld := RandomLines(Next(14), 2 + Next(5));
    mNew := RandomLines(Next(14), 2 + Next(5));
    Assert.AreEqual<Integer>(LineCount(TTextDiff.Hunks(mOld, mNew)), CostOf(mOld, mNew),
      string.Join(' ', mOld) + ' / ' + string.Join(' ', mNew));
  end;
end;

procedure TTextLinearDiffTests.ManyDifferencesInALongText;
var
  mCost: Integer;
begin
  mCost := CostOf(RandomLines(4000, 30), RandomLines(3000, 30));
  Assert.IsTrue(mCost < 4000 + 3000, 'gleiche Zeilen bleiben stehen');
end;

procedure TTextLinearDiffTests.RepeatedLinesAreTheLastOnes;
begin
  Assert.AreEqual('3,0>3,2', TextOf(TTextLinearDiff.Hunks(['x', 'a', 'b', 'y'], ['x', 'a', 'b', 'a', 'b', 'y'])));
  Assert.AreEqual('3,2>3,0', TextOf(TTextLinearDiff.Hunks(['x', 'a', 'b', 'a', 'b', 'y'], ['x', 'a', 'b', 'y'])));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextLinearDiffTests);

end.
