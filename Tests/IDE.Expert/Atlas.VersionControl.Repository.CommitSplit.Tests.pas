unit Atlas.VersionControl.Repository.CommitSplit.Tests;

// Tests des Zusammensetzens von Dateiständen (#2589): Teile der Änderungen, Zeilenenden, fehlendes Ende der letzten
// Zeile, neue und gelöschte Dateien, Prüfung der Blöcke gegen beide Stände.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasVcsSplitContentTests = class
  public
    /// <summary>Erst der eine, dann beide Blöcke; mit beiden steht genau der neue Stand da.</summary>
    [Test]
    procedure BlocksArriveInOrderOfCommits;
    [Test]
    procedure LaterBlockFirst;
    [Test]
    procedure BlockWithoutCommitStaysOut;
    /// <summary>Unveränderte Zeilen behalten die Zeilenenden des Ausgangsstands.</summary>
    [Test]
    procedure UntouchedLinesKeepOldLineEnds;
    /// <summary>Letzte Zeile ohne Zeilenende, danach neue Zeilen: das Ende kommt dazu, sonst wüchsen beide zusammen.
    /// </summary>
    [Test]
    procedure MissingLineEndIsAdded;
    [Test]
    procedure MissingLineEndFollowsCrlf;
    [Test]
    procedure NewAndDeletedFile;
    [Test]
    procedure FitsAcceptsOtherLineEnds;
    [Test]
    procedure FitsRejectsChangedText;
    [Test]
    procedure FitsRejectsShiftedBlocks;
    [Test]
    procedure FileKnowsItsCommits;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.CommitSplit,
  Atlas.VersionControl.Repository.Contract.CommitSplit;

const
  cOld = 'a'#10'b'#10'c'#10'd'#10;
  cNew = 'a'#10'B'#10'c'#10'd'#10'e'#10;

/// <summary>AText als Bytes.</summary>
function Raw(const AText: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(AText);
end;

/// <summary>Block mit den Zeilen und dem Commit ACommit.</summary>
function Block(AOldStart, AOldCount, ANewStart, ANewCount, ACommit: Integer): TAtlasVcsSplitBlock;
begin
  Result.OldStart := AOldStart;
  Result.OldCount := AOldCount;
  Result.NewStart := ANewStart;
  Result.NewCount := ANewCount;
  Result.Commit := ACommit;
end;

/// <summary>Stand nach ACommit als Text.</summary>
function Composed(const AOld, ANew: string; const ABlocks: TArray<TAtlasVcsSplitBlock>; ACommit: Integer): string;
begin
  Assert.IsTrue(TAtlasVcsSplitContent.Fits(Raw(AOld), Raw(ANew), ABlocks), 'Blöcke passen');
  Result := TEncoding.UTF8.GetString(TAtlasVcsSplitContent.Compose(Raw(AOld), Raw(ANew), ABlocks, ACommit));
end;

{ TAtlasVcsSplitContentTests }

procedure TAtlasVcsSplitContentTests.BlocksArriveInOrderOfCommits;
var
  mBlocks: TArray<TAtlasVcsSplitBlock>;
begin
  mBlocks := [Block(1, 1, 1, 1, 0), Block(4, 0, 4, 1, 1)];
  Assert.AreEqual('a'#10'B'#10'c'#10'd'#10, Composed(cOld, cNew, mBlocks, 0));
  Assert.AreEqual(cNew, Composed(cOld, cNew, mBlocks, 1));
end;

procedure TAtlasVcsSplitContentTests.LaterBlockFirst;
var
  mBlocks: TArray<TAtlasVcsSplitBlock>;
begin
  mBlocks := [Block(1, 1, 1, 1, 1), Block(4, 0, 4, 1, 0)];
  Assert.AreEqual(cOld + 'e'#10, Composed(cOld, cNew, mBlocks, 0));
  Assert.AreEqual(cNew, Composed(cOld, cNew, mBlocks, 1));
end;

procedure TAtlasVcsSplitContentTests.BlockWithoutCommitStaysOut;
var
  mBlocks: TArray<TAtlasVcsSplitBlock>;
begin
  mBlocks := [Block(1, 1, 1, 1, TAtlasVcsSplitBlock.cNoCommit), Block(4, 0, 4, 1, 0)];
  Assert.AreEqual(cOld + 'e'#10, Composed(cOld, cNew, mBlocks, 5));
end;

procedure TAtlasVcsSplitContentTests.UntouchedLinesKeepOldLineEnds;
begin
  Assert.AreEqual('a'#13#10'B'#10'c'#13#10, Composed('a'#13#10'b'#13#10'c'#13#10, 'a'#10'B'#10'c'#10,
    [Block(1, 1, 1, 1, 0)], 0));
end;

procedure TAtlasVcsSplitContentTests.MissingLineEndIsAdded;
begin
  Assert.AreEqual('a'#10'b'#10'c'#10, Composed('a'#10'b', 'a'#10'b'#10'c'#10, [Block(2, 0, 2, 1, 0)], 0));
end;

procedure TAtlasVcsSplitContentTests.MissingLineEndFollowsCrlf;
begin
  Assert.AreEqual('a'#13#10'b'#13#10'c', Composed('a'#13#10'b', 'a'#13#10'b'#13#10'c', [Block(2, 0, 2, 1, 0)], 0));
end;

procedure TAtlasVcsSplitContentTests.NewAndDeletedFile;
begin
  Assert.AreEqual('a'#10'b', Composed('', 'a'#10'b', [Block(0, 0, 0, 2, 0)], 0));
  Assert.AreEqual('', Composed('a'#10'b', '', [Block(0, 2, 0, 0, 0)], 0));
end;

procedure TAtlasVcsSplitContentTests.FitsAcceptsOtherLineEnds;
begin
  Assert.IsTrue(TAtlasVcsSplitContent.Fits(Raw('a'#13#10'b'), Raw('a'#10'b'#10), nil));
end;

procedure TAtlasVcsSplitContentTests.FitsRejectsChangedText;
begin
  Assert.IsFalse(TAtlasVcsSplitContent.Fits(Raw(cOld), Raw('a'#10'B'#10'x'#10'd'#10), [Block(1, 1, 1, 1, 0)]));
  Assert.IsFalse(TAtlasVcsSplitContent.Fits(Raw(cOld), Raw(cNew), [Block(1, 1, 1, 1, 0)]), 'Zeile am Ende fehlt');
end;

procedure TAtlasVcsSplitContentTests.FitsRejectsShiftedBlocks;
begin
  Assert.IsFalse(TAtlasVcsSplitContent.Fits(Raw(cOld), Raw(cNew), [Block(1, 1, 2, 1, 0), Block(4, 0, 4, 1, 0)]));
  Assert.IsFalse(TAtlasVcsSplitContent.Fits(Raw(cOld), Raw(cNew), [Block(1, 1, 1, 1, 0), Block(9, 1, 9, 1, 0)]));
end;

procedure TAtlasVcsSplitContentTests.FileKnowsItsCommits;
var
  mFile: TAtlasVcsSplitFile;
begin
  mFile := Default(TAtlasVcsSplitFile);
  mFile.Blocks := [Block(1, 1, 1, 1, 2), Block(4, 0, 4, 1, 1)];
  Assert.AreEqual(1, TAtlasVcsSplitContent.FirstCommit(mFile));
  Assert.IsFalse(TAtlasVcsSplitContent.Touches(mFile, 0));
  Assert.IsTrue(TAtlasVcsSplitContent.Touches(mFile, 2));
  Assert.IsFalse(TAtlasVcsSplitContent.IsComplete(mFile, 1));
  Assert.IsTrue(TAtlasVcsSplitContent.IsComplete(mFile, 2));
  mFile.Blocks[0].Commit := TAtlasVcsSplitBlock.cNoCommit;
  Assert.IsFalse(TAtlasVcsSplitContent.IsComplete(mFile, 2));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsSplitContentTests);

end.
