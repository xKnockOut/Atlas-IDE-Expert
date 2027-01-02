unit Atlas.Text.Diff.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextDiffTests = class
  public
    [Test]
    procedure PrefixSuffixNoOverlap;
    [Test]
    procedure HunksLcs;
    [Test]
    procedure HunksEqualIsEmpty;
    [Test]
    procedure HunksWithoutCommonLinesAreOneBlock;
    /// <summary>Große Texte aus lauter mehrfach vorkommenden Zeilen: Auch ohne Anker bleiben die Blöcke klein und
    /// führen vom alten zum neuen Text (#4306).</summary>
    [Test]
    procedure HunksWithoutUniqueLinesStaySmall;
    /// <summary>20.000 mehrfach vorkommende Zeilen, alt und neu ganz verschieden angeordnet, bleiben schnell.</summary>
    [Test]
    [Category('Benchmark')]
    procedure HunksWithoutUniqueLinesStayFast;
    /// <summary>Zwei weit entfernte Änderungen einer großen Unit bleiben zwei kleine Blöcke.</summary>
    [Test]
    procedure HunksFarApartStaySeparate;
    /// <summary>Verschobene Routinen, mehrfach vorkommende Zeilen und eine am Rand gleiche Mitte in großen Texten: Die
    /// Blöcke führen vom alten zum neuen Text.</summary>
    [Test]
    procedure HunksOfLargeTextWithMovedParts;
    /// <summary>Zufällige kleine Texte aus wenigen verschiedenen Zeilen: Die Blöcke führen vom alten zum neuen
    /// Text.</summary>
    [Test]
    procedure HunksOfRandomSmallTexts;
    /// <summary>Zufällige Änderungen in Texten über der Grenze des genauen Vergleichs: Die Blöcke führen vom alten zum
    /// neuen Text und bleiben klein.</summary>
    [Test]
    procedure HunksOfRandomLargeTexts;
    /// <summary>20.000 Zeilen mit Änderungen am Anfang, verstreut und am Ende bleiben schnell.</summary>
    [Test]
    [Category('Benchmark')]
    procedure HunksOfTwentyThousandLinesStayFast;
    [Test]
    procedure ChangedLinesSameCount;
    [Test]
    procedure ChangedLinesBlock;
    [Test]
    procedure ChangedLinesLimit;
    [Test]
    procedure ChangedLinesEqualIsEmpty;
    /// <summary>#1358: Kopf, Blöcke mit Umgebung, zusammengefasste Blöcke, Einfügen am Anfang, gleich = leer.
    /// </summary>
    [Test]
    procedure UnifiedDiff;
    /// <summary>#898: Kopf eines einzelnen Blocks wie in Unified (ab 1, leerer Bereich nennt die Zeile davor).
    /// </summary>
    [Test]
    procedure HunkHeaderLikeUnified;
    /// <summary>Gleicher Anfang und gleiches Ende direkt im Text wie über die Zeilen, für alle kurzen Texte aus
    /// „a“, „b“ und LF.</summary>
    [Test]
    procedure PrefixSuffixOfTextMatchesLines;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Text.Lines,
  Atlas.Text.Diff,
  Atlas.Text.Diff.TestSupport;

function Labels: TTextDiffLabels;
begin
  Result.Line := 'Zeile %d:';
  Result.FromLine := 'ab Zeile %d:';
end;

{ TTextDiffTests }

procedure TTextDiffTests.PrefixSuffixNoOverlap;
var
  mPrefix, mSuffix: Integer;
begin
  TTextDiff.CommonPrefixSuffix(['a', 'b', 'a'], ['a', 'b', 'x', 'b', 'a'], mPrefix, mSuffix);
  Assert.AreEqual<Integer>(2, mPrefix);
  Assert.AreEqual<Integer>(1, mSuffix);
  TTextDiff.CommonPrefixSuffix(['a', 'a'], ['a', 'a', 'a'], mPrefix, mSuffix);
  Assert.AreEqual<Integer>(2, mPrefix);
  Assert.AreEqual<Integer>(0, mSuffix);
end;

procedure TTextDiffTests.HunksLcs;
var
  mHunks: TArray<TTextLineHunk>;
begin
  mHunks := TTextDiff.Hunks(['a', 'b', 'c', 'd', 'e'], ['a', 'X', 'c', 'd', 'Y', 'Z', 'e']);
  Assert.AreEqual<Integer>(2, Length(mHunks));
  Assert.AreEqual<Integer>(1, mHunks[0].OldStart);
  Assert.AreEqual<Integer>(1, mHunks[0].OldCount);
  Assert.AreEqual<Integer>(1, mHunks[0].NewStart);
  Assert.AreEqual<Integer>(1, mHunks[0].NewCount);
  Assert.AreEqual<Integer>(4, mHunks[1].OldStart);
  Assert.AreEqual<Integer>(0, mHunks[1].OldCount);
  Assert.AreEqual<Integer>(4, mHunks[1].NewStart);
  Assert.AreEqual<Integer>(2, mHunks[1].NewCount);
end;

procedure TTextDiffTests.HunksEqualIsEmpty;
begin
  Assert.AreEqual<Integer>(0, Length(TTextDiff.Hunks(['a', 'b'], ['a', 'b'])));
end;

procedure TTextDiffTests.HunksWithoutCommonLinesAreOneBlock;
var
  mOld, mNew: TArray<string>;
  mHunks: TArray<TTextLineHunk>;
  mIndex: Integer;
begin
  mOld := nil;
  mNew := nil;
  SetLength(mOld, 2100);
  SetLength(mNew, 2100);
  for mIndex := 0 to High(mOld) do
  begin
    mOld[mIndex] := 'a' + IntToStr(mIndex);
    mNew[mIndex] := 'b' + IntToStr(mIndex);
  end;
  mHunks := TTextDiff.Hunks(mOld, mNew);
  Assert.AreEqual<Integer>(1, Length(mHunks));
  Assert.AreEqual<Integer>(2100, mHunks[0].OldCount);
  Assert.AreEqual<Integer>(2100, mHunks[0].NewCount);
end;

/// <summary>ACount Zeilen einer Unit: verschiedene Anweisungen, dazwischen immer wieder „begin“, „end;“ und leere
/// Zeilen.</summary>
function UnitLines(ACount: Integer): TArray<string>;
const
  cRepeated: array[0..2] of string = ('begin', 'end;', '');
  cPeriod = 5;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result[mIndex] := '  Call(' + IntToStr(mIndex) + ');';
    if mIndex mod cPeriod < Length(cRepeated) then
    begin
      Result[mIndex] := cRepeated[mIndex mod cPeriod];
    end;
  end;
end;

/// <summary>Prüft AHunks von AOld nach ANew: aufsteigend, keiner leer, dazwischen mindestens eine Zeile, alle Zeilen
/// außerhalb gleich. Damit ergeben die Blöcke, auf AOld angewendet, ANew.</summary>
procedure CheckHunks(const AOld, ANew: TArray<string>; const AHunks: TArray<TTextLineHunk>; const ANote: string);
var
  mHunk: TTextLineHunk;
  mOld, mNew: Integer;
  mFirst: Boolean;
begin
  mOld := 0;
  mNew := 0;
  mFirst := True;
  for mHunk in AHunks do
  begin
    Assert.IsTrue(mHunk.OldCount + mHunk.NewCount > 0, ANote + ': leerer Block');
    Assert.IsTrue(mFirst or (mHunk.OldStart > mOld), ANote + ': Blöcke berühren sich');
    Assert.AreEqual(mHunk.OldStart - mOld, mHunk.NewStart - mNew, ANote + ': Abstand');
    while mOld < mHunk.OldStart do
    begin
      if AOld[mOld] <> ANew[mNew] then
      begin
        Assert.Fail(ANote + ': ungleiche Zeile außerhalb der Blöcke');
      end;
      Inc(mOld);
      Inc(mNew);
    end;
    Inc(mOld, mHunk.OldCount);
    Inc(mNew, mHunk.NewCount);
    mFirst := False;
  end;
  Assert.AreEqual(Integer(Length(AOld)) - mOld, Integer(Length(ANew)) - mNew, ANote + ': Rest');
  while mOld < Length(AOld) do
  begin
    if AOld[mOld] <> ANew[mNew] then
    begin
      Assert.Fail(ANote + ': ungleiche Zeile hinter den Blöcken');
    end;
    Inc(mOld);
    Inc(mNew);
  end;
end;

procedure TTextDiffTests.HunksFarApartStaySeparate;
const
  cCount = 5000;
  cFirst = 20;
  cLast = 4500;
var
  mOld, mNew: TArray<string>;
  mHunks: TArray<TTextLineHunk>;
begin
  mOld := UnitLines(cCount);
  mNew := Copy(mOld);
  mNew[cFirst] := 'uses Neu;';
  mNew[cLast] := 'Neu;';
  mHunks := TTextDiff.Hunks(mOld, mNew);
  Assert.AreEqual<Integer>(2, Length(mHunks));
  Assert.AreEqual<Integer>(cFirst, mHunks[0].OldStart);
  Assert.AreEqual<Integer>(1, mHunks[0].OldCount);
  Assert.AreEqual<Integer>(1, mHunks[0].NewCount);
  Assert.AreEqual<Integer>(cLast, mHunks[1].NewStart);
  Assert.AreEqual<Integer>(1, mHunks[1].OldCount);
  Assert.AreEqual<Integer>(1, mHunks[1].NewCount);
end;

procedure TTextDiffTests.HunksOfLargeTextWithMovedParts;
const
  cCount = 6000;
  cPart = 1000;
var
  mOld, mNew: TArray<string>;
  mHunks: TArray<TTextLineHunk>;
begin
  mOld := UnitLines(cCount);
  // Der zweite Teil steht jetzt am Ende.
  mNew := Copy(mOld, 0, cPart) + Copy(mOld, 2 * cPart, cCount) + Copy(mOld, cPart, cPart);
  mHunks := TTextDiff.Hunks(mOld, mNew);
  CheckHunks(mOld, mNew, mHunks, 'verschoben');
  Assert.AreEqual<Integer>(2 * cPart, TTextDiffTestSupport.ChangedLines(mHunks));
  // Der alte Text doppelt: Keine Zeile ist mehr eindeutig.
  mNew := mOld + mOld;
  mHunks := TTextDiff.Hunks(mOld, mNew);
  CheckHunks(mOld, mNew, mHunks, 'doppelt');
  Assert.AreEqual<Integer>(cCount, TTextDiffTestSupport.ChangedLines(mHunks));
  // Umgekehrt; die Ränder sind verschieden, und in der Mitte ist nichts eindeutig.
  mOld := TArray<string>.Create('alt') + mNew + TArray<string>.Create('alt');
  mNew := TArray<string>.Create('neu') + UnitLines(cCount) + TArray<string>.Create('neu');
  CheckHunks(mOld, mNew, TTextDiff.Hunks(mOld, mNew), 'halb');
end;

procedure TTextDiffTests.HunksOfRandomSmallTexts;
const
  cRuns = 3000;
  cMaxLines = 12;
  cKinds = 4;
var
  mRun: Integer;

  function RandomLines: TArray<string>;
  var
    mIndex: Integer;
  begin
    Result := nil;
    SetLength(Result, Random(cMaxLines + 1));
    for mIndex := 0 to High(Result) do
    begin
      Result[mIndex] := IntToStr(Random(cKinds));
    end;
  end;

var
  mOld, mNew: TArray<string>;
begin
  RandSeed := 1;
  for mRun := 1 to cRuns do
  begin
    mOld := RandomLines;
    mNew := RandomLines;
    CheckHunks(mOld, mNew, TTextDiff.Hunks(mOld, mNew), string.Join(',', mOld) + ' -> ' + string.Join(',', mNew));
  end;
end;

/// <summary>ALines mit AEdits zufälligen Änderungen: Zeile ersetzt, eingefügt (auch als weitere gleiche) oder
/// gelöscht.</summary>
function RandomlyEdited(const ALines: TArray<string>; AEdits: Integer): TArray<string>;
const
  cKinds = 4;
var
  mEdit, mAt: Integer;
begin
  Result := Copy(ALines);
  for mEdit := 1 to AEdits do
  begin
    mAt := Random(Length(Result));
    case Random(cKinds) of
      0:
        Result[mAt] := 'geändert ' + IntToStr(mEdit);
      1:
        Result := TTextLines.ReplaceRange(Result, mAt, 0, ['neu ' + IntToStr(mEdit)]);
      2:
        Result := TTextLines.ReplaceRange(Result, mAt, 0, [Result[Random(Length(Result))]]);
    else
      Delete(Result, mAt, 1);
    end;
  end;
end;

procedure TTextDiffTests.HunksOfRandomLargeTexts;
const
  cRuns = 20;
  cMinLines = 2100;
  cSpread = 1500;
  cEdits = 60;
  // Ersetzen zählt eine alte und eine neue Zeile.
  cMostChanged = 2 * cEdits;
var
  mRun: Integer;
  mOld, mNew: TArray<string>;
  mHunks: TArray<TTextLineHunk>;
begin
  RandSeed := 2;
  for mRun := 1 to cRuns do
  begin
    mOld := UnitLines(cMinLines + Random(cSpread));
    mNew := RandomlyEdited(mOld, cEdits);
    mHunks := TTextDiff.Hunks(mOld, mNew);
    CheckHunks(mOld, mNew, mHunks, 'Lauf ' + IntToStr(mRun));
    Assert.IsTrue(TTextDiffTestSupport.ChangedLines(mHunks) <= cMostChanged, Format('Lauf %d: %d Zeilen', [mRun,
      TTextDiffTestSupport.ChangedLines(mHunks)]));
  end;
end;

/// <summary>ACount Zeilen aus AKinds verschiedenen, zufällig angeordnet.</summary>
function RepeatedLines(ACount, AKinds: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result[mIndex] := 'z' + IntToStr(Random(AKinds));
  end;
end;

/// <summary>ALines, davor und dahinter ARim.</summary>
function Rimmed(const ALines: TArray<string>; const ARim: string): TArray<string>;
begin
  Result := TArray<string>.Create(ARim) + ALines + TArray<string>.Create(ARim);
end;

procedure TTextDiffTests.HunksWithoutUniqueLinesStaySmall;
const
  cRuns = 20;
  cMinLines = 2100;
  cSpread = 1500;
  cKinds = 50;
  cEdits = 40;
var
  mRun, mIndex: Integer;
  mOld, mNew: TArray<string>;
  mHunks: TArray<TTextLineHunk>;
begin
  RandSeed := 4;
  for mRun := 1 to cRuns do
  begin
    mOld := RepeatedLines(cMinLines + Random(cSpread), cKinds);
    mNew := Copy(mOld);
    for mIndex := 1 to cEdits do
    begin
      mNew[Random(Length(mNew))] := 'z' + IntToStr(Random(cKinds));
    end;
    // Verschiedene Ränder: Sonst bliebe nach gleichem Anfang und Ende ein kleines Stück.
    mOld := Rimmed(mOld, 'alt');
    mNew := Rimmed(mNew, 'neu');
    mHunks := TTextDiff.Hunks(mOld, mNew);
    CheckHunks(mOld, mNew, mHunks, 'Lauf ' + IntToStr(mRun));
    Assert.IsTrue(TTextDiffTestSupport.ChangedLines(mHunks) <= 2 * (cEdits + 2), Format('Lauf %d: %d Zeilen', [mRun,
      TTextDiffTestSupport.ChangedLines(mHunks)]));
  end;
end;

procedure TTextDiffTests.HunksWithoutUniqueLinesStayFast;
const
  cCount = 20000;
  cKinds = 200;
  cMaxMilliseconds = 1000;
var
  mOld, mNew: TArray<string>;
  mHunks: TArray<TTextLineHunk>;
  mWatch: TStopwatch;
begin
  RandSeed := 5;
  mOld := Rimmed(RepeatedLines(cCount, cKinds), 'alt');
  mNew := Rimmed(RepeatedLines(cCount, cKinds), 'neu');
  mWatch := TStopwatch.StartNew;
  mHunks := TTextDiff.Hunks(mOld, mNew);
  mWatch.Stop;
  CheckHunks(mOld, mNew, mHunks, 'verschieden angeordnet');
  Assert.IsTrue(mWatch.ElapsedMilliseconds < cMaxMilliseconds, Format('%d ms', [mWatch.ElapsedMilliseconds]));
end;

procedure TTextDiffTests.HunksOfTwentyThousandLinesStayFast;
const
  cCount = 20000;
  cEdits = 400;
  cMaxMilliseconds = 1000;
var
  mOld, mNew: TArray<string>;
  mHunks: TArray<TTextLineHunk>;
  mWatch: TStopwatch;
begin
  RandSeed := 3;
  mOld := UnitLines(cCount);
  mNew := RandomlyEdited(mOld, cEdits);
  mNew[0] := 'unit Neu;';
  mNew[High(mNew)] := 'end.';
  mWatch := TStopwatch.StartNew;
  mHunks := TTextDiff.Hunks(mOld, mNew);
  mWatch.Stop;
  CheckHunks(mOld, mNew, mHunks, 'verstreut');
  Assert.IsTrue(mWatch.ElapsedMilliseconds < cMaxMilliseconds, Format('%d ms', [mWatch.ElapsedMilliseconds]));
end;

procedure TTextDiffTests.ChangedLinesSameCount;
var
  mLines: TArray<string>;
begin
  mLines := TTextDiff.ChangedLines(['a', 'b', 'c'], ['a', 'B', 'c'], Labels);
  Assert.AreEqual<Integer>(3, Length(mLines));
  Assert.AreEqual('Zeile 2:', mLines[0]);
  Assert.AreEqual('- b', mLines[1]);
  Assert.AreEqual('+ B', mLines[2]);
end;

procedure TTextDiffTests.ChangedLinesBlock;
var
  mLines: TArray<string>;
begin
  mLines := TTextDiff.ChangedLines(['a', 'b', 'c'], ['a', 'x', 'y', 'c'], Labels);
  Assert.AreEqual<Integer>(4, Length(mLines));
  Assert.AreEqual('ab Zeile 2:', mLines[0]);
  Assert.AreEqual('- b', mLines[1]);
  Assert.AreEqual('+ x', mLines[2]);
  Assert.AreEqual('+ y', mLines[3]);
end;

procedure TTextDiffTests.ChangedLinesLimit;
var
  mLines: TArray<string>;
begin
  mLines := TTextDiff.ChangedLines(['a'], ['b', 'c', 'd', 'e'], Labels, 3);
  Assert.AreEqual<Integer>(4, Length(mLines));
  Assert.AreEqual('ab Zeile 1:', mLines[0]);
  Assert.AreEqual('- a', mLines[1]);
  Assert.AreEqual('+ b', mLines[2]);
  Assert.AreEqual('…', mLines[3]);
end;

procedure TTextDiffTests.ChangedLinesEqualIsEmpty;
begin
  Assert.AreEqual<Integer>(0, Length(TTextDiff.ChangedLines(['a', ''], ['a', ''], Labels)));
  Assert.AreEqual<Integer>(0, Length(TTextDiff.ChangedLines(nil, nil, Labels)));
end;

procedure TTextDiffTests.UnifiedDiff;
begin
  Assert.AreEqual('--- a'#10'+++ b'#10'@@ -1,3 +1,3 @@'#10' 1'#10'-2'#10'+x'#10' 3',
    string.Join(#10, TTextDiff.Unified('a', 'b', ['1', '2', '3'], ['1', 'x', '3'], 1)));
  // Zwei Blöcke mit sich berührender Umgebung werden ein Abschnitt, entfernte zwei.
  Assert.AreEqual('--- a'#10'+++ b'#10'@@ -1,5 +1,5 @@'#10'-1'#10'+x'#10' 2'#10' 3'#10'-4'#10'+y'#10' 5',
    string.Join(#10, TTextDiff.Unified('a', 'b', ['1', '2', '3', '4', '5', '6', '7'],
    ['x', '2', '3', 'y', '5', '6', '7'], 1)));
  Assert.AreEqual('--- a'#10'+++ b'#10'@@ -1 +1 @@'#10'-1'#10'+x'#10'@@ -7 +7 @@'#10'-7'#10'+y',
    string.Join(#10, TTextDiff.Unified('a', 'b', ['1', '2', '3', '4', '5', '6', '7'],
    ['x', '2', '3', '4', '5', '6', 'y'], 0)));
  Assert.AreEqual('--- a'#10'+++ b'#10'@@ -0,0 +1 @@'#10'+neu',
    string.Join(#10, TTextDiff.Unified('a', 'b', ['1'], ['neu', '1'], 0)));
  Assert.AreEqual(0, Integer(Length(TTextDiff.Unified('a', 'b', ['1'], ['1'], 3))));
end;

procedure TTextDiffTests.HunkHeaderLikeUnified;
begin
  Assert.AreEqual('@@ -1,3 +1,3 @@', TTextDiff.HunkHeader(0, 3, 0, 3));
  Assert.AreEqual('@@ -7 +7 @@', TTextDiff.HunkHeader(6, 1, 6, 1));
  Assert.AreEqual('@@ -0,0 +1 @@', TTextDiff.HunkHeader(0, 0, 0, 1));
  Assert.AreEqual('@@ -4,2 +3,0 @@', TTextDiff.HunkHeader(3, 2, 3, 0));
end;

/// <summary>Zeilen an LF getrennt, auch die leere letzte.</summary>
function LfLines(const AText: string): TArray<string>;
var
  mStart, mIndex, mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AText) + 1);
  mCount := 0;
  mStart := 1;
  for mIndex := 1 to Length(AText) do
  begin
    if AText[mIndex] = #10 then
    begin
      Result[mCount] := Copy(AText, mStart, mIndex - mStart);
      Inc(mCount);
      mStart := mIndex + 1;
    end;
  end;
  Result[mCount] := Copy(AText, mStart, MaxInt);
  SetLength(Result, mCount + 1);
end;

/// <summary>Alle Texte aus „a“, „b“ und LF mit höchstens ALength Zeichen.</summary>
function ShortTexts(ALength: Integer): TArray<string>;
const
  cChars: array[0..2] of Char = ('a', 'b', #10);
var
  mShorter: TArray<string>;
  mText: string;
  mChar: Char;
begin
  Result := TArray<string>.Create('');
  if ALength = 0 then
  begin
    Exit;
  end;
  mShorter := ShortTexts(ALength - 1);
  for mText in mShorter do
  begin
    if Length(mText) = ALength - 1 then
    begin
      for mChar in cChars do
      begin
        Result := Result + [mText + mChar];
      end;
    end;
  end;
  Result := Result + Copy(mShorter, 1, MaxInt);
end;

procedure TTextDiffTests.PrefixSuffixOfTextMatchesLines;
var
  mTexts: TArray<string>;
  mOld, mNew: string;
  mPrefix, mSuffix, mLinePrefix, mLineSuffix, mOldCount, mNewCount: Integer;
begin
  mTexts := ShortTexts(4);
  for mOld in mTexts do
  begin
    for mNew in mTexts do
    begin
      TTextDiff.CommonPrefixSuffix(LfLines(mOld), LfLines(mNew), mLinePrefix, mLineSuffix);
      TTextDiff.CommonPrefixSuffix(mOld, mNew, mPrefix, mSuffix, mOldCount, mNewCount);
      Assert.AreEqual(mLinePrefix, mPrefix, 'Anfang ' + mOld.QuotedString + ' -> ' + mNew.QuotedString);
      Assert.AreEqual(mLineSuffix, mSuffix, 'Ende ' + mOld.QuotedString + ' -> ' + mNew.QuotedString);
      Assert.AreEqual(Integer(Length(LfLines(mNew))), mNewCount, 'Zeilen ' + mNew.QuotedString);
    end;
  end;
  mTexts := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TTextDiffTests);

end.
