unit Atlas.IDE.VersionControl.Framework.Hunks.Shelf.Tests;

// Block beiseitelegen (#898): Block samt Umgebung festhalten, als Patch
// schreiben und wieder anwenden – an der alten Stelle, verschoben (darüber
// eingefügte Zeilen) oder als Konflikt, wenn die Umgebung fehlt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasHunkShelfTests = class
  public
    /// <summary>Umgebung oben und unten, am Anfang des Puffers gekürzt.</summary>
    [Test]
    procedure CaptureKeepsContext;
    /// <summary>Die Umgebung endet am Nachbarblock, auch an einer reinen Löschung (#4305).</summary>
    [Test]
    procedure CaptureStopsAtNeighbours;
    /// <summary>Zwei nahe Blöcke beiseitegelegt: Beide lassen sich in jeder Reihenfolge wieder einsetzen
    /// (#4305).</summary>
    [Test]
    procedure NeighboursReapplyInAnyOrder;
    /// <summary>Mit gekürzter Umgebung gilt eine verschobene Stelle nur, wenn sie die einzige ist (#4305).</summary>
    [Test]
    procedure ShortContextNeedsTheOnlyPlace;
    /// <summary>Patch mit Kopf, Umgebung, alten und neuen Zeilen.</summary>
    [Test]
    procedure PatchOfModifiedBlock;
    /// <summary>Patch einer Löschung: nur alte Zeilen, leerer neuer Bereich.</summary>
    [Test]
    procedure PatchOfDeletedBlock;
    /// <summary>Unveränderter Puffer: Block passt an der alten Stelle.</summary>
    [Test]
    procedure ReapplyAtSameLine;
    /// <summary>Zehn Zeilen darüber eingefügt: Block wird verschoben gefunden.</summary>
    [Test]
    procedure ReapplyAfterInsertedLines;
    /// <summary>Umgebung geändert: Konflikt, keine Änderung.</summary>
    [Test]
    procedure ReapplyConflictWithoutContext;
    /// <summary>Hinzugefügte Zeilen wieder einfügen; gelöschte wieder entfernen.</summary>
    [Test]
    procedure ReapplyAddedAndDeleted;
    /// <summary>Bei zwei passenden Stellen gewinnt die nächste zur alten Zeile.</summary>
    [Test]
    procedure ReapplyPrefersNearestMatch;
    /// <summary>Ganze neue Datei beiseitegelegt: Der geleerte Puffer bekommt genau ihren Text zurück.</summary>
    [Test]
    procedure ReapplyWholeFileIntoEmptyBuffer;
    /// <summary>Steht inzwischen anderes in der Datei, ist das ein Konflikt, kein zweiter Text davor.</summary>
    [Test]
    procedure ReapplyWholeFileConflictsWithOtherText;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.IDE.VersionControl.Framework.Hunks.Shelf;

// Stand der Basis.
function Base: TArray<string>;
begin
  Result := ['a', 'b', 'c', 'd', 'e', 'f'];
end;

// Block aus ANew gegenüber Base, beiseitegelegt mit einer Zeile Umgebung.
function Shelve(const ANew: TArray<string>): TAtlasShelvedHunk;
var
  mChanges: TAtlasLineChangeList;
begin
  mChanges := TAtlasLineChanges.Compute(Base, ANew);
  Assert.AreEqual(1, Integer(Length(mChanges)), 'genau ein Block');
  Result := TAtlasHunkShelf.Capture(mChanges[0], mChanges, ANew, 1);
end;

function Prepend(ACount: Integer; const ALines: TArray<string>): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 1 to ACount do
  begin
    Result := Result + ['neu' + IntToStr(mIndex)];
  end;
  Result := Result + ALines;
end;

{ TAtlasHunkShelfTests }

procedure TAtlasHunkShelfTests.CaptureKeepsContext;
var
  mHunk: TAtlasShelvedHunk;
  mChanges: TAtlasLineChangeList;
begin
  mHunk := Shelve(['a', 'b', 'C', 'd', 'e', 'f']);
  Assert.AreEqual(2, mHunk.Line);
  Assert.AreEqual('b', string.Join('|', mHunk.Before));
  Assert.AreEqual('d', string.Join('|', mHunk.After));
  Assert.AreEqual('c', string.Join('|', mHunk.OldLines));
  Assert.AreEqual('C', string.Join('|', mHunk.NewLines));
  mChanges := TAtlasLineChanges.Compute(Base, ['A', 'b', 'c', 'd', 'e', 'f']);
  mHunk := TAtlasHunkShelf.Capture(mChanges[0], mChanges, ['A', 'b', 'c', 'd', 'e', 'f'], 3);
  Assert.AreEqual(0, Integer(Length(mHunk.Before)), 'am Anfang keine Umgebung davor');
  Assert.AreEqual('b|c|d', string.Join('|', mHunk.After));
end;

// Block AIndex der Änderungen von AOld zu ANew mit der üblichen Umgebung.
function Near(const AOld, ANew: TArray<string>; AIndex: Integer): TAtlasShelvedHunk;
var
  mChanges: TAtlasLineChangeList;
begin
  mChanges := TAtlasLineChanges.Compute(AOld, ANew);
  Result := TAtlasHunkShelf.Capture(mChanges[AIndex], mChanges, ANew, 3);
end;

procedure TAtlasHunkShelfTests.CaptureStopsAtNeighbours;
var
  mHunk: TAtlasShelvedHunk;
  mOld: TArray<string>;
begin
  mOld := ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'];
  mHunk := Near(mOld, ['a', 'b', 'C', 'd', 'E', 'f', 'g', 'h'], 0);
  Assert.AreEqual('a|b', string.Join('|', mHunk.Before));
  Assert.AreEqual('d', string.Join('|', mHunk.After));
  Assert.IsTrue(mHunk.Truncated);
  mHunk := Near(mOld, ['a', 'b', 'C', 'd', 'E', 'f', 'g', 'h'], 1);
  Assert.AreEqual('d', string.Join('|', mHunk.Before));
  Assert.AreEqual('f|g|h', string.Join('|', mHunk.After));
  Assert.IsTrue(mHunk.Truncated);
  // „e“ gelöscht: Die Löschung steht vor „f“ und hat selbst keine Zeile.
  mHunk := Near(mOld, ['a', 'b', 'C', 'd', 'f', 'g', 'h'], 0);
  Assert.AreEqual('d', string.Join('|', mHunk.After));
  Assert.IsTrue(mHunk.Truncated);
  mHunk := Near(mOld, ['a', 'b', 'd', 'e', 'F', 'g', 'h'], 1);
  Assert.AreEqual('d|e', string.Join('|', mHunk.Before));
  Assert.IsTrue(mHunk.Truncated);
  // Am Dateirand ist nichts gekürzt.
  mHunk := Near(mOld, ['a', 'B', 'c', 'd', 'e', 'f', 'g', 'h'], 0);
  Assert.AreEqual('a', string.Join('|', mHunk.Before));
  Assert.IsFalse(mHunk.Truncated);
end;

procedure TAtlasHunkShelfTests.NeighboursReapplyInAnyOrder;
var
  mOld, mBoth, mSecondOnly: TArray<string>;
  mFirst, mSecond: TAtlasShelvedHunk;
  mLine: Integer;
begin
  mOld := ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'];
  mBoth := ['a', 'b', 'C', 'd', 'E', 'f', 'g', 'h'];
  mSecondOnly := ['a', 'b', 'c', 'd', 'E', 'f', 'g', 'h'];
  mFirst := Near(mOld, mBoth, 0);
  mSecond := Near(mOld, mSecondOnly, 0);
  Assert.AreEqual(Ord(TAtlasShelfFit.Exact), Ord(TAtlasHunkShelf.Locate(mFirst, mOld, mLine)), 'C zuerst');
  Assert.AreEqual(2, mLine);
  Assert.AreEqual(Ord(TAtlasShelfFit.Exact), Ord(TAtlasHunkShelf.Locate(mSecond, mOld, mLine)), 'E zuerst');
  Assert.AreEqual(4, mLine);
  Assert.AreEqual(Ord(TAtlasShelfFit.Exact), Ord(TAtlasHunkShelf.Locate(mFirst, mSecondOnly, mLine)), 'C nach E');
end;

procedure TAtlasHunkShelfTests.ShortContextNeedsTheOnlyPlace;
var
  mHunk: TAtlasShelvedHunk;
  mLine: Integer;
begin
  mHunk := Near(['a', 'b', 'c', 'd', 'e', 'f'], ['A', 'b', 'C', 'd', 'E', 'f'], 1);
  Assert.AreEqual('b', string.Join('|', mHunk.Before));
  Assert.AreEqual('d', string.Join('|', mHunk.After));
  Assert.AreEqual(Ord(TAtlasShelfFit.Shifted),
    Ord(TAtlasHunkShelf.Locate(mHunk, ['x', 'a', 'b', 'c', 'd'], mLine)), 'nur eine Stelle');
  Assert.AreEqual(3, mLine);
  Assert.AreEqual(Ord(TAtlasShelfFit.Conflict),
    Ord(TAtlasHunkShelf.Locate(mHunk, ['x', 'a', 'b', 'c', 'd', 'b', 'c', 'd'], mLine)), 'zwei Stellen');
  Assert.AreEqual(-1, mLine);
  Assert.AreEqual(Ord(TAtlasShelfFit.Exact),
    Ord(TAtlasHunkShelf.Locate(mHunk, ['a', 'b', 'c', 'd', 'b', 'c', 'd'], mLine)), 'alte Stelle');
end;

procedure TAtlasHunkShelfTests.PatchOfModifiedBlock;
begin
  Assert.AreEqual('--- a/Unit1.pas'#10'+++ b/Unit1.pas'#10'@@ -2,3 +2,3 @@'#10' b'#10'-c'#10'+C'#10' d',
    string.Join(#10, TAtlasHunkShelf.Patch(Shelve(['a', 'b', 'C', 'd', 'e', 'f']), 'Unit1.pas')));
end;

procedure TAtlasHunkShelfTests.PatchOfDeletedBlock;
begin
  Assert.AreEqual('--- a/Unit1.pas'#10'+++ b/Unit1.pas'#10'@@ -2,3 +2,2 @@'#10' b'#10'-c'#10' d',
    string.Join(#10, TAtlasHunkShelf.Patch(Shelve(['a', 'b', 'd', 'e', 'f']), 'Unit1.pas')));
end;

procedure TAtlasHunkShelfTests.ReapplyAtSameLine;
var
  mEdit: TAtlasLineEdit;
begin
  Assert.AreEqual(Ord(TAtlasShelfFit.Exact),
    Ord(TAtlasHunkShelf.Reapply(Shelve(['a', 'b', 'C', 'd', 'e', 'f']), Base, #10, mEdit)));
  Assert.AreEqual(2, mEdit.StartLine);
  Assert.AreEqual(3, mEdit.EndLine);
  Assert.AreEqual('C'#10, mEdit.NewText);
end;

procedure TAtlasHunkShelfTests.ReapplyAfterInsertedLines;
var
  mEdit: TAtlasLineEdit;
  mLine: Integer;
begin
  Assert.AreEqual(Ord(TAtlasShelfFit.Shifted),
    Ord(TAtlasHunkShelf.Locate(Shelve(['a', 'b', 'C', 'd', 'e', 'f']), Prepend(10, Base), mLine)));
  Assert.AreEqual(12, mLine);
  Assert.AreEqual(Ord(TAtlasShelfFit.Shifted),
    Ord(TAtlasHunkShelf.Reapply(Shelve(['a', 'b', 'C', 'd', 'e', 'f']), Prepend(10, Base), #10, mEdit)));
  Assert.AreEqual(12, mEdit.StartLine);
  Assert.AreEqual(13, mEdit.EndLine);
  Assert.AreEqual('C'#10, mEdit.NewText);
end;

procedure TAtlasHunkShelfTests.ReapplyConflictWithoutContext;
var
  mEdit: TAtlasLineEdit;
  mLine: Integer;
begin
  Assert.AreEqual(Ord(TAtlasShelfFit.Conflict),
    Ord(TAtlasHunkShelf.Locate(Shelve(['a', 'b', 'C', 'd', 'e', 'f']), ['a', 'B', 'c', 'd', 'e', 'f'], mLine)));
  Assert.AreEqual(-1, mLine);
  Assert.AreEqual(Ord(TAtlasShelfFit.Conflict),
    Ord(TAtlasHunkShelf.Reapply(Shelve(['a', 'b', 'C', 'd', 'e', 'f']), ['a', 'b', 'x', 'd', 'e', 'f'], #10,
    mEdit)));
  Assert.AreEqual('', mEdit.NewText);
end;

procedure TAtlasHunkShelfTests.ReapplyAddedAndDeleted;
var
  mEdit: TAtlasLineEdit;
begin
  // Hinzugefügte Zeile: vor „c“ einfügen.
  Assert.AreEqual(Ord(TAtlasShelfFit.Exact),
    Ord(TAtlasHunkShelf.Reapply(Shelve(['a', 'b', 'neu', 'c', 'd', 'e', 'f']), Base, #10, mEdit)));
  Assert.AreEqual(2, mEdit.StartLine);
  Assert.AreEqual(2, mEdit.EndLine);
  Assert.AreEqual('neu'#10, mEdit.NewText);
  // Gelöschte Zeile: „c“ samt Umbruch entfernen.
  Assert.AreEqual(Ord(TAtlasShelfFit.Exact),
    Ord(TAtlasHunkShelf.Reapply(Shelve(['a', 'b', 'd', 'e', 'f']), Base, #10, mEdit)));
  Assert.AreEqual(2, mEdit.StartLine);
  Assert.AreEqual(3, mEdit.EndLine);
  Assert.AreEqual('', mEdit.NewText);
end;

procedure TAtlasHunkShelfTests.ReapplyPrefersNearestMatch;
var
  mLine: Integer;
begin
  // Zwei Stellen mit „d e f“: Die alte Umgebung begann bei Zeile 3; die Stelle ab 5 liegt näher als die ab 0.
  Assert.AreEqual(Ord(TAtlasShelfFit.Shifted),
    Ord(TAtlasHunkShelf.Locate(Shelve(['a', 'b', 'c', 'd', 'E', 'f']), ['d', 'e', 'f', 'x', 'x', 'd', 'e', 'f'],
    mLine)));
  Assert.AreEqual(6, mLine);
end;

// Neue Datei „a“, „b“ als ein Block, ganz beiseitegelegt.
function ShelvedFile: TAtlasShelvedHunk;
var
  mNew: TArray<string>;
  mChanges: TAtlasLineChangeList;
begin
  mNew := ['a', 'b', ''];
  mChanges := TAtlasLineChanges.Compute(nil, mNew);
  Result := TAtlasHunkShelf.Capture(mChanges[0], mChanges, mNew, 3);
end;

procedure TAtlasHunkShelfTests.ReapplyWholeFileIntoEmptyBuffer;
var
  mEdit: TAtlasLineEdit;
begin
  Assert.AreEqual(Ord(TAtlasShelfFit.Exact), Ord(TAtlasHunkShelf.Reapply(ShelvedFile, [''], #10, mEdit)));
  Assert.AreEqual(0, mEdit.StartLine);
  Assert.AreEqual(0, mEdit.EndLine);
  Assert.AreEqual(0, mEdit.EndCharacter);
  Assert.AreEqual('a'#10'b'#10, mEdit.NewText);
end;

procedure TAtlasHunkShelfTests.ReapplyWholeFileConflictsWithOtherText;
var
  mEdit: TAtlasLineEdit;
begin
  Assert.AreEqual(Ord(TAtlasShelfFit.Conflict), Ord(TAtlasHunkShelf.Reapply(ShelvedFile, ['anderes', ''], #10,
    mEdit)));
  Assert.AreEqual('', mEdit.NewText);
end;

end.
