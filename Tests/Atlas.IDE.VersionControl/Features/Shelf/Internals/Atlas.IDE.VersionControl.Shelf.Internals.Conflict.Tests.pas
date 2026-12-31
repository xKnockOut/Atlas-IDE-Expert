/// <summary>Tests für den Vergleich zu einem beiseitegelegten Block, der nicht mehr passt (#898).</summary>
unit Atlas.IDE.VersionControl.Shelf.Internals.Conflict.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TAtlasShelfConflict: beide Seiten und die Stelle im jetzigen Text.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasShelfConflictTests = class
  public
    [Test]
    procedure ConflictShowsBothSides;
    [Test]
    procedure ConflictStaysInAShortFile;
    /// <summary>Darüber kamen 50 Zeilen dazu: Der Vergleich zeigt die Stelle, an der die Umgebung jetzt steht, nicht
    /// die alte Zeilennummer.</summary>
    [Test]
    procedure ConflictFollowsTheMovedPlace;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.Framework.Hunks.Shelf,
  Atlas.IDE.VersionControl.Shelf.Internals.Conflict;

/// <summary>Zeile 12 geändert, mit je einer Zeile Umgebung.</summary>
function Sample: TAtlasShelvedHunk;
begin
  Result := Default(TAtlasShelvedHunk);
  Result.Line := 11;
  Result.Before := ['begin'];
  Result.OldLines := ['  Alt;'];
  Result.NewLines := ['  Neu;', '  Mehr;'];
  Result.After := ['end;'];
end;

{ TAtlasShelfConflictTests }

procedure TAtlasShelfConflictTests.ConflictShowsBothSides;
var
  mLines: TArray<string>;
  mSides: TAtlasShelfSides;
begin
  mLines := nil;
  SetLength(mLines, 20);
  mLines[10] := 'begin';
  mLines[11] := '  Anders;';
  mLines[12] := 'end;';
  mSides := TAtlasShelfConflict.Sides(Sample, mLines);
  Assert.AreEqual('begin|  Anders;|end;', string.Join('|', mSides.Current));
  Assert.AreEqual('begin|  Neu;|  Mehr;|end;', string.Join('|', mSides.Shelved));
end;

procedure TAtlasShelfConflictTests.ConflictStaysInAShortFile;
begin
  Assert.AreEqual('b|c|d', string.Join('|', TAtlasShelfConflict.Sides(Sample, ['a', 'b', 'c', 'd']).Current));
  Assert.AreEqual('a', string.Join('|', TAtlasShelfConflict.Sides(Sample, ['a']).Current));
end;

procedure TAtlasShelfConflictTests.ConflictFollowsTheMovedPlace;
const
  cCount = 100;
  cMoved = 60;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  mLines := nil;
  SetLength(mLines, cCount);
  for mIndex := 0 to High(mLines) do
  begin
    mLines[mIndex] := 'x' + IntToStr(mIndex);
  end;
  mLines[cMoved] := 'begin';
  mLines[cMoved + 1] := '  Anders;';
  mLines[cMoved + 2] := 'end;';
  Assert.AreEqual('begin|  Anders;|end;', string.Join('|', TAtlasShelfConflict.Sides(Sample, mLines).Current));
  // Eine einzelne gleiche Zeile an der alten Stelle zählt weniger als zwei an der neuen.
  mLines[10] := 'begin';
  Assert.AreEqual('begin|  Anders;|end;', string.Join('|', TAtlasShelfConflict.Sides(Sample, mLines).Current));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasShelfConflictTests);

end.
