/// <summary>Tests für den Vergleich der Fassungen eines Merge-Konflikts (#1892): Ausrichtung mit und ohne Basis,
/// Lücken und abweichende Zeilen.</summary>
unit Atlas.IDE.VersionControl.Conflicts.Internals.Rows.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasConflictRows.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasConflictRowsTests = class
  public
    /// <summary>Ohne Basis stehen gleiche Zeilen nebeneinander, abweichende sind auf beiden Seiten markiert.</summary>
    [Test]
    procedure AlignsTwoSides;
    /// <summary>Eine nur auf einer Seite vorhandene Zeile hat gegenüber eine Lücke.</summary>
    [Test]
    procedure LeavesAGapForAddedLines;
    /// <summary>Mit Basis ist nur die Seite markiert, die von ihr abweicht.</summary>
    [Test]
    procedure MarksAgainstTheBase;
    /// <summary>Einfügungen beider Seiten an derselben Stelle stehen vor der nächsten Basiszeile.</summary>
    [Test]
    procedure KeepsInsertionsInPlace;
    /// <summary>Eine gelöschte Basiszeile bleibt mit Lücke auf der löschenden Seite sichtbar.</summary>
    [Test]
    procedure ShowsDeletedBaseLines;
    /// <summary>Eine ganz neu formatierte Datei ist ein Block; er darf den Hauptthread nicht aufhalten.</summary>
    [Test]
    [Category('Benchmark')]
    procedure AlignsTenThousandLinesQuickly;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Text.ConflictMarkers,
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.IDE.VersionControl.Conflicts.Contract,
  Atlas.IDE.VersionControl.Conflicts.Internals.Rows;

/// <summary>Zelle als Text: "-" für eine Lücke, "*" vor abweichenden Zeilen.</summary>
function CellText(const ACell: TAtlasConflictCell): string;
begin
  Result := '-';
  if ACell.Has then
  begin
    Result := ACell.Text;
    if ACell.Changed then
    begin
      Result := '*' + Result;
    end;
  end;
end;

/// <summary>Zeilen des Vergleichs zum einzigen Block in ALines, je Zeile "eigene|Basis|andere".</summary>
function Aligned(const ALines: TArray<string>): string;
var
  mBlocks: TArray<TConflictBlock>;
  mRow: TAtlasConflictRow;
begin
  mBlocks := TConflictMarkers.Find(string.Join(#10, ALines));
  Assert.AreEqual(1, Integer(Length(mBlocks)));
  Result := '';
  for mRow in TAtlasConflictRows.Align(mBlocks[0]) do
  begin
    Result := Result + CellText(mRow.Mine) + '|' + CellText(mRow.Base) + '|' + CellText(mRow.Theirs) + ' ';
  end;
  Result := TrimRight(Result);
end;

{ TAtlasConflictRowsTests }

procedure TAtlasConflictRowsTests.AlignsTwoSides;
begin
  Assert.AreEqual('a|-|a *b|-|*x c|-|c', Aligned(TArray<string>.Create('<<<<<<< m', 'a', 'b', 'c', '=======', 'a', 'x',
    'c', '>>>>>>> t')));
end;

procedure TAtlasConflictRowsTests.LeavesAGapForAddedLines;
begin
  Assert.AreEqual('a|-|a -|-|*x b|-|b', Aligned(TArray<string>.Create('<<<<<<< m', 'a', 'b', '=======', 'a', 'x', 'b',
    '>>>>>>> t')));
  Assert.AreEqual('*a|-|- *b|-|-', Aligned(TArray<string>.Create('<<<<<<< m', 'a', 'b', '=======', '>>>>>>> t')));
end;

procedure TAtlasConflictRowsTests.MarksAgainstTheBase;
begin
  Assert.AreEqual('a|a|a b|b|*x', Aligned(TArray<string>.Create('<<<<<<< m', 'a', 'b', '||||||| base', 'a', 'b',
    '=======', 'a', 'x', '>>>>>>> t')));
end;

procedure TAtlasConflictRowsTests.KeepsInsertionsInPlace;
begin
  Assert.AreEqual('a|a|a *m|-|*t -|-|*u b|b|b', Aligned(TArray<string>.Create('<<<<<<< m', 'a', 'm', 'b',
    '||||||| base', 'a', 'b', '=======', 'a', 't', 'u', 'b', '>>>>>>> t')));
end;

procedure TAtlasConflictRowsTests.ShowsDeletedBaseLines;
begin
  Assert.AreEqual('a|a|a -|b|b c|c|*x', Aligned(TArray<string>.Create('<<<<<<< m', 'a', 'c', '||||||| base', 'a', 'b',
    'c', '=======', 'a', 'b', 'x', '>>>>>>> t')));
end;

procedure TAtlasConflictRowsTests.AlignsTenThousandLinesQuickly;
const
  cCount = 10000;
var
  mBlock: TConflictBlock;
  mIndex: Integer;
  mWatch: TStopwatch;
  mRows: TArray<TAtlasConflictRow>;
begin
  mBlock := Default(TConflictBlock);
  mBlock.BaseLine := -1;
  SetLength(mBlock.Mine, cCount);
  for mIndex := 0 to cCount - 1 do
  begin
    mBlock.Mine[mIndex] := '  Zeile ' + mIndex.ToString;
  end;
  mBlock.Theirs := Copy(mBlock.Mine);
  mBlock.Theirs[cCount div 2] := 'anders';
  mBlock.Theirs := mBlock.Theirs + ['angehängt'];
  mWatch := TStopwatch.StartNew;
  mRows := TAtlasConflictRows.Align(mBlock);
  mWatch.Stop;
  Assert.AreEqual(cCount + 1, Integer(Length(mRows)));
  Assert.IsTrue(mRows[cCount div 2].Theirs.Changed);
  Assert.IsFalse(mRows[cCount].Mine.Has);
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 1000, mWatch.ElapsedMilliseconds.ToString + ' ms');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConflictRowsTests);

end.
