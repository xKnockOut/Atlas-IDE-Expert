/// Tests für die Stelle eines Blocks im Staging-Bereich (#898):
/// Atlas.IDE.VersionControl.LineChanges.Internals.StagedBlocks.
unit Atlas.IDE.VersionControl.LineChanges.Internals.StagedBlocks.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Editor.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasStagedBlocksTests = class
  private
    /// <summary>Zustand der Zufallszahlen; überall dieselbe Folge.</summary>
    FSeed: Int64;
    function NextNumber(ALimit: Integer): Integer;
    /// <summary>ACount Zeilen aus wenigen Zeichen, damit sich viele wiederholen.</summary>
    function RandomLines(ACount: Integer): TArray<string>;
    /// <summary>ALines nach einer zufälligen Änderung.</summary>
    function Edited(const ALines: TArray<string>): TArray<string>;
    /// <summary>Prüft alle Blöcke von ADiff gegen den Staging-Bereich aus den Blöcken AStaged.</summary>
    procedure CheckBlocks(const ADiff: TAtlasLineDiff; const AStaged: TArray<Boolean>);
  public
    [Setup]
    procedure Setup;
    /// <summary>Zweite Leerzeile neben der ersten, davor ist ein anderer Block gestaged: Sie gilt nicht als
    /// gestaged.</summary>
    [Test]
    procedure RepeatedLineIsNotTakenForStaged;
    /// <summary>Beliebige Auswahl ganzer Blöcke zwischen gleichen Zeilen: Der Staging-Bereich nennt genau sie, und
    /// jeder weitere kommt allein dazu.</summary>
    [Test]
    procedure WholeBlocksAreFoundAndTakenAlone;
    /// <summary>Eine weitere gleiche Zeile ist gestaged, der Vergleich findet sie hinter dem Block: Zwischen gleichen
    /// Zeilen verschoben, gehört sie zu ihm, und er kommt allein dazu.</summary>
    [Test]
    procedure RepeatedLineIsFoundNextToOtherChanges;
    /// <summary>Wie oben, wenn im Staging-Bereich eine der gleichen Zeilen fehlt.</summary>
    [Test]
    procedure RepeatedDeletionIsFoundNextToOtherChanges;
    /// <summary>Danach hätte ein anderer Block einen anderen Stand: vermischt statt mitgenommen.</summary>
    [Test]
    procedure PlaceThatChangesAnotherBlockIsMixed;
    /// <summary>Nach dem Stagen weiter bearbeitet: Der Block ist offen, sein Nachbar bleibt gestaged.</summary>
    [Test]
    procedure EditedAfterStaging;
    /// <summary>Eingefügte Zeile gestaged, danach die Zeile davor geändert: Sie kommt nicht zweimal.</summary>
    [Test]
    procedure GrownBlockReplacesItsStagedPart;
    /// <summary>Weit entferntes im Staging-Bereich, das der Puffer nicht mehr hat, bleibt unberührt.</summary>
    [Test]
    procedure FarLinesStayStaged;
    /// <summary>Der Staging-Bereich enthält an der Stelle mehr als den Block.</summary>
    [Test]
    procedure MixedPlace;
    /// <summary>20.000 Zeilen, jede zweite geändert, und ein Staging-Bereich, der sich nicht aus Blöcken zusammensetzt:
    /// Die Stelle eines Blocks steht trotzdem schnell fest.</summary>
    [Test]
    [Category('Benchmark')]
    procedure ManyBlocksStayFast;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Text.Lines,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.IDE.VersionControl.LineChanges.Internals.StagedBlocks;

function DiffOf(const AOld, ANew: TArray<string>): TAtlasLineDiff;
begin
  Result := Default(TAtlasLineDiff);
  Result.Old := AOld;
  Result.New := ANew;
  Result.Changes := TAtlasLineChanges.Compute(AOld, ANew);
end;

function NewLines(const ADiff: TAtlasLineDiff; AChange: Integer): TArray<string>;
begin
  Result := Copy(ADiff.New, ADiff.Changes[AChange].Line, ADiff.Changes[AChange].Count);
end;

// Repository mit den Blöcken von ADiff, für die AStaged gilt.
function Composed(const ADiff: TAtlasLineDiff; const AStaged: TArray<Boolean>): TArray<string>;
var
  mIndex: Integer;
begin
  Result := Copy(ADiff.Old);
  // Von hinten: Die Zeilen davor behalten ihre Nummern.
  for mIndex := High(ADiff.Changes) downto 0 do
  begin
    if AStaged[mIndex] then
    begin
      Result := TTextLines.ReplaceRange(Result, ADiff.Changes[mIndex].OldLine,
        Length(ADiff.Changes[mIndex].OldLines), NewLines(ADiff, mIndex));
    end;
  end;
end;

// Zeilen von AStaged, nachdem der Block AChange aufgenommen ist.
function Taken(const ADiff: TAtlasLineDiff; const AStaged: TArray<string>; AChange: Integer): string;
var
  mSpan: TAtlasStagedSpan;
begin
  mSpan := TAtlasStagedBlocks.SpanToTake(ADiff, AStaged, AChange);
  Assert.IsFalse(mSpan.Staged, 'schon gestaged');
  Assert.IsFalse(mSpan.Mixed, 'vermischt');
  Result := string.Join('|', TTextLines.ReplaceRange(AStaged, mSpan.Start, mSpan.Count, NewLines(ADiff, AChange)));
end;

// Der erste Block aus ADiff ersetzt in AStaged die ersten ACount Zeilen, danach steht dort AExpected.
procedure CheckPlace(const ADiff: TAtlasLineDiff; const AStaged: TArray<string>; ACount: Integer;
  const AExpected: string);
var
  mSpan: TAtlasStagedSpan;
begin
  mSpan := TAtlasStagedBlocks.SpanToTake(ADiff, AStaged, 0);
  Assert.IsFalse(mSpan.Mixed, 'vermischt');
  Assert.AreEqual(0, mSpan.Start);
  Assert.AreEqual(ACount, mSpan.Count);
  Assert.AreEqual(AExpected, Taken(ADiff, AStaged, 0));
end;

{ TAtlasStagedBlocksTests }

procedure TAtlasStagedBlocksTests.Setup;
begin
  FSeed := 2583;
end;

function TAtlasStagedBlocksTests.NextNumber(ALimit: Integer): Integer;
begin
  FSeed := (FSeed * 48271) mod 2147483647;
  Result := FSeed mod ALimit;
end;

function TAtlasStagedBlocksTests.RandomLines(ACount: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result[mIndex] := Chr(Ord('a') + NextNumber(3));
  end;
end;

function TAtlasStagedBlocksTests.Edited(const ALines: TArray<string>): TArray<string>;
var
  mStart, mCount: Integer;
begin
  mStart := NextNumber(Length(ALines) + 1);
  mCount := NextNumber(3);
  if mStart + mCount > Length(ALines) then
  begin
    mCount := Length(ALines) - mStart;
  end;
  Result := TTextLines.ReplaceRange(ALines, mStart, mCount, RandomLines(NextNumber(3)));
end;

procedure TAtlasStagedBlocksTests.CheckBlocks(const ADiff: TAtlasLineDiff; const AStaged: TArray<Boolean>);
var
  mIndexed: TArray<string>;
  mSpans: TArray<TAtlasStagedSpan>;
  mWanted: TArray<Boolean>;
  mIndex: Integer;
  mText, mOther: string;
begin
  mIndexed := Composed(ADiff, AStaged);
  mText := string.Join('|', ADiff.Old) + ' -> ' + string.Join('|', ADiff.New) + ', gestaged ' +
    string.Join('|', mIndexed);
  mSpans := TAtlasStagedBlocks.Spans(ADiff, mIndexed);
  for mIndex := 0 to High(ADiff.Changes) do
  begin
    mWanted := Copy(AStaged);
    mWanted[mIndex] := not mWanted[mIndex];
    mOther := string.Join('|', Composed(ADiff, mWanted));
    // Ergibt die andere Wahl denselben Text, ist beides richtig.
    if mOther <> string.Join('|', mIndexed) then
    begin
      Assert.AreEqual(AStaged[mIndex], mSpans[mIndex].Staged, mText + ', Block ' + IntToStr(mIndex));
      if not AStaged[mIndex] then
      begin
        Assert.AreEqual(mOther, Taken(ADiff, mIndexed, mIndex), mText + ', Block ' + IntToStr(mIndex));
      end;
    end;
  end;
end;

procedure TAtlasStagedBlocksTests.RepeatedLineIsNotTakenForStaged;
var
  mDiff: TAtlasLineDiff;
  mSpans: TArray<TAtlasStagedSpan>;
begin
  mDiff := DiffOf(['uses A;', 'begin', 'x := 1;', '', 'end;'], ['uses A, B;', 'begin', 'x := 1;', '', '', 'end;']);
  mSpans := TAtlasStagedBlocks.Spans(mDiff, ['uses A, B;', 'begin', 'x := 1;', '', 'end;']);
  Assert.AreEqual(2, Integer(Length(mSpans)));
  Assert.IsTrue(mSpans[0].Staged);
  Assert.IsFalse(mSpans[1].Staged);
  Assert.AreEqual('uses A, B;|begin|x := 1;|||end;',
    Taken(mDiff, ['uses A, B;', 'begin', 'x := 1;', '', 'end;'], 1));
end;

procedure TAtlasStagedBlocksTests.WholeBlocksAreFoundAndTakenAlone;
const
  cRounds = 400;
var
  mRound, mIndex: Integer;
  mOld: TArray<string>;
  mDiff: TAtlasLineDiff;
  mStaged: TArray<Boolean>;
begin
  for mRound := 1 to cRounds do
  begin
    mOld := RandomLines(4 + NextNumber(12));
    mDiff := DiffOf(mOld, Edited(Edited(Edited(mOld))));
    mStaged := nil;
    SetLength(mStaged, Length(mDiff.Changes));
    for mIndex := 0 to High(mStaged) do
    begin
      mStaged[mIndex] := NextNumber(2) = 0;
    end;
    CheckBlocks(mDiff, mStaged);
  end;
end;

procedure TAtlasStagedBlocksTests.RepeatedLineIsFoundNextToOtherChanges;
begin
  CheckPlace(DiffOf(['c', 'c'], ['a', 'c', 'c']), ['c', 'c', 'c'], 1, 'a|c|c');
end;

procedure TAtlasStagedBlocksTests.RepeatedDeletionIsFoundNextToOtherChanges;
begin
  CheckPlace(DiffOf(['a', 'a'], ['c', 'a']), ['a'], 0, 'c|a');
end;

procedure TAtlasStagedBlocksTests.PlaceThatChangesAnotherBlockIsMixed;
begin
  Assert.IsTrue(TAtlasStagedBlocks.SpanToTake(DiffOf(['b', 'c'], ['c', 'b']), ['b'], 0).Mixed, 'b,c');
  Assert.IsTrue(TAtlasStagedBlocks.SpanToTake(DiffOf(['a', 'c'], ['c', 'b']), ['c', 'c'], 1).Mixed, 'a,c');
end;

procedure TAtlasStagedBlocksTests.EditedAfterStaging;
var
  mDiff: TAtlasLineDiff;
  mIndexed: TArray<string>;
  mSpans: TArray<TAtlasStagedSpan>;
begin
  mIndexed := ['a', 'B', 'c', 'd', 'E', 'f'];
  mDiff := DiffOf(['a', 'b', 'c', 'd', 'e', 'f'], ['a', 'B2', 'B3', 'c', 'd', 'E', 'f']);
  mSpans := TAtlasStagedBlocks.Spans(mDiff, mIndexed);
  Assert.IsFalse(mSpans[0].Staged);
  Assert.IsTrue(mSpans[1].Staged);
  Assert.AreEqual('a|B2|B3|c|d|E|f', Taken(mDiff, mIndexed, 0));
end;

procedure TAtlasStagedBlocksTests.GrownBlockReplacesItsStagedPart;
begin
  Assert.AreEqual('a|B|neu|c',
    Taken(DiffOf(['a', 'b', 'c'], ['a', 'B', 'neu', 'c']), ['a', 'b', 'neu', 'c'], 0));
end;

procedure TAtlasStagedBlocksTests.FarLinesStayStaged;
var
  mOld, mNew, mIndexed: TArray<string>;
  mIndex: Integer;
begin
  mOld := nil;
  SetLength(mOld, 20);
  for mIndex := 0 to High(mOld) do
  begin
    mOld[mIndex] := IntToStr(mIndex);
  end;
  mNew := Copy(mOld);
  mNew[2] := 'neu';
  mIndexed := Copy(mOld);
  mIndexed[15] := 'nur gestaged';
  Assert.AreEqual('0|1|neu|3|4|5|6|7|8|9|10|11|12|13|14|nur gestaged|16|17|18|19',
    Taken(DiffOf(mOld, mNew), mIndexed, 0));
end;

procedure TAtlasStagedBlocksTests.MixedPlace;
var
  mSpan: TAtlasStagedSpan;
begin
  // Gestaged sind zwei Zeilen, im Puffer ist nur noch die erste anders.
  mSpan := TAtlasStagedBlocks.SpanToTake(DiffOf(['a', 'b', 'c'], ['x', 'b', 'c']), ['A', 'B', 'c'], 0);
  Assert.IsFalse(mSpan.Staged);
  Assert.IsTrue(mSpan.Mixed);
end;

procedure TAtlasStagedBlocksTests.ManyBlocksStayFast;
const
  cCount = 20000;
  cEditedAfterStaging = 5;
  cBlock = 6000;
  cMaxMilliseconds = 2000;
var
  mOld, mNew, mIndexed: TArray<string>;
  mIndex: Integer;
  mDiff: TAtlasLineDiff;
  mSpan: TAtlasStagedSpan;
  mWatch: TStopwatch;
begin
  mOld := nil;
  SetLength(mOld, cCount);
  for mIndex := 0 to High(mOld) do
  begin
    mOld[mIndex] := IntToStr(mIndex);
  end;
  mNew := Copy(mOld);
  for mIndex := 0 to cCount div 2 - 1 do
  begin
    mNew[2 * mIndex + 1] := 'neu ' + IntToStr(mIndex);
  end;
  mIndexed := Copy(mNew);
  mIndexed[cEditedAfterStaging] := 'gestaged';
  mIndexed[2 * cBlock + 1] := mOld[2 * cBlock + 1];
  mDiff := DiffOf(mOld, mNew);
  mWatch := TStopwatch.StartNew;
  mSpan := TAtlasStagedBlocks.SpanToTake(mDiff, mIndexed, cBlock);
  mWatch.Stop;
  Assert.AreEqual(2 * cBlock + 1, mSpan.Start);
  Assert.IsFalse(mSpan.Staged or mSpan.Mixed);
  Assert.IsTrue(mWatch.ElapsedMilliseconds < cMaxMilliseconds, Format('%d ms', [mWatch.ElapsedMilliseconds]));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStagedBlocksTests);

end.
