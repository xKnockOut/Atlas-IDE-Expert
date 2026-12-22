/// Tests für die Stelle eines Blocks im Staging-Bereich (#898): Atlas.Plugin.Editor.LineChanges.StagedBlocks.
unit Atlas.Plugin.Editor.LineChanges.StagedBlocks.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Editor.Contract;

type
  [TestFixture]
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
    /// <summary>Beliebige Auswahl ganzer Blöcke zwischen gleichen Zeilen: Der Staging-Bereich nennt genau sie, und jeder
    /// weitere kommt allein dazu.</summary>
    [Test]
    procedure WholeBlocksAreFoundAndTakenAlone;
    /// <summary>Zwei Leerzeilen gestaged, eine davon im Puffer wieder weg: Die andere bleibt gestaged, obwohl der
    /// Vergleich sie eine Zeile früher findet.</summary>
    [Test]
    procedure RepeatedLineIsFoundNextToOtherChanges;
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
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.Plugin.Editor.LineChanges.StagedBlocks;

function DiffOf(const AOld, ANew: TArray<string>): TAtlasLineDiff;
begin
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
  Assert.IsTrue(TAtlasStagedBlocks.Spans(DiffOf(['', 'x', ''], ['', 'x', '', '']), ['', '', 'x', '', ''])[0].Staged);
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

initialization
  TDUnitX.RegisterTestFixture(TAtlasStagedBlocksTests);

end.
