unit Atlas.IDE.Editor.Outline.Hosting.ChangeRows.Tests;

// Geänderte Einträge in den Zeilen der Gliederung (#2576): Punkte, Zeile „Zeilen gelöscht“ und wann die Zeilen
// dieselben bleiben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlineChangeRowsTests = class
  public
    [Test]
    procedure RowsGetMarksAndDeletedLine;
    [Test]
    procedure DeletedLineStandsBeforeInherited;
    [Test]
    procedure RowsWithoutHintsForHiddenTypes;
    [Test]
    procedure SameRowsOnlyWithoutStructuralChange;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Contract.Changes,
  Atlas.IDE.Editor.Outline.Contract.Ancestors,
  Atlas.IDE.Editor.Outline.Hosting.ChangeRows,
  Atlas.IDE.Editor.Outline.Hosting.ExtraRows,
  Atlas.IDE.Editor.Outline.Hosting.InheritedRows,
  Atlas.IDE.Editor.Outline.Hosting.Texts,
  Atlas.IDE.Editor.Outline.TestSupport,
  Atlas.Plugin.Outline.TestSupport;

/// <summary>Texte der Zeilen ARows, mit „|“ getrennt; Marken davor: + neu, ~ geändert.</summary>
function RowsText(const ANodes: TAtlasOutlineNodes; const ARows: TArray<TAtlasOutlineRow>;
  const AExtras: TAtlasOutlineExtraRows): string;
const
  cMarks: array[TAtlasOutlineChange] of string = ('', '+', '~');
var
  mRow: TAtlasOutlineRow;
  mText: string;
begin
  Result := '';
  for mRow in ARows do
  begin
    mText := ANodes[mRow.Node].Name;
    if mRow.Kind = TAtlasOutlineRowKind.Extra then
    begin
      mText := AExtras[mRow.Extra].Text;
    end;
    if Result <> '' then
    begin
      Result := Result + '|';
    end;
    Result := Result + StringOfChar(' ', mRow.Depth) + cMarks[mRow.Change] + mText;
  end;
end;

{ TAtlasOutlineChangeRowsTests }

procedure TAtlasOutlineChangeRowsTests.RowsGetMarksAndDeletedLine;
var
  mBefore: TOutlineBefore;
  mNodes: TAtlasOutlineNodes;
  mFilter: TAtlasOutlineFilter;
  mSet: TAtlasOutlineChangeSet;
  mRows: TArray<TAtlasOutlineRow>;
  mExtras: TAtlasOutlineExtraRows;
begin
  mBefore := TOutlineBefore.Source.DeletedBefore('    procedure Leeren;'#10,
    '    procedure Oeffnen;'#10'    procedure Zu;'#10)
    .Added('    FStand: Integer;'#10).Was('  Runden;'#10'end;', '  // Runden;'#10'end;');
  mNodes := mBefore.Nodes;
  mSet := mBefore.Build;
  mFilter := TAtlasOutlineFilter.All;
  mFilter.Only := mSet.Own;
  mExtras := nil;
  mRows := TAtlasOutlineChangeRows.Build(TAtlasOutline.Rows(mNodes, mFilter, TAtlasOutlineSort.Source), mSet, mExtras);
  Assert.AreEqual('interface| ~TKasse|  +FStand|  ~Buchen|  ' +
    TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineDeletedLines, [2]),
    RowsText(mNodes, mRows, mExtras));
  Assert.AreEqual(1, Integer(Length(mExtras)));
  Assert.AreEqual(Ord(TAtlasOutlineExtraStyle.Deleted), Ord(mExtras[0].Style));
  Assert.AreEqual('', mExtras[0].FileName, 'kein Sprungziel');
  Assert.AreEqual(TOutlineTest.Find(mNodes, 'TKasse'), mRows[High(mRows)].Node);
end;

procedure TAtlasOutlineChangeRowsTests.DeletedLineStandsBeforeInherited;
var
  mBefore: TOutlineBefore;
  mNodes: TAtlasOutlineNodes;
  mInherited: TAtlasOutlineInheritedSet;
  mRows: TArray<TAtlasOutlineRow>;
  mExtras: TAtlasOutlineExtraRows;
  mFilter: TAtlasOutlineFilter;
  mText: string;
begin
  mBefore := TOutlineBefore.Source.DeletedBefore('    procedure Leeren;'#10, '    procedure Oeffnen;'#10);
  mNodes := mBefore.Nodes;
  mFilter := TAtlasOutlineFilter.All;
  mFilter.Categories := [TAtlasOutlineCategory.TypeDecl, TAtlasOutlineCategory.Field];
  SetLength(mInherited, 1);
  mInherited[0].TypeName := 'TKasse';
  SetLength(mInherited[0].Ancestors, 1);
  mInherited[0].Ancestors[0].Name := 'TBasis';
  mRows := TAtlasOutlineInheritedRows.Build(mNodes, TAtlasOutline.Rows(mNodes, mFilter, TAtlasOutlineSort.Source),
    [TOutlineTest.Find(mNodes, 'TKasse')], mInherited, mExtras);
  mRows := TAtlasOutlineChangeRows.Build(mRows, mBefore.Build, mExtras);
  mText := RowsText(mNodes, mRows, mExtras);
  // Nach den eigenen Mitgliedern samt verschachtelten Typen, vor „geerbt von TBasis“; deren Beschreibung bleibt.
  Assert.AreEqual('interface| ~TKasse|  FSumme|  FStand|  TPosten|   Name|   Preis|   Menge|  ' +
    TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineDeletedLines, [1]) + '|  ' +
    TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineInheritedFrom, ['TBasis']) + '| TArt', mText);
end;

procedure TAtlasOutlineChangeRowsTests.RowsWithoutHintsForHiddenTypes;
var
  mBefore: TOutlineBefore;
  mNodes: TAtlasOutlineNodes;
  mRows: TArray<TAtlasOutlineRow>;
  mExtras: TAtlasOutlineExtraRows;
  mFilter: TAtlasOutlineFilter;
begin
  // Ein ausgefilterter Typ nimmt seinen Hinweis mit.
  mBefore := TOutlineBefore.Source.DeletedBefore('    procedure Leeren;'#10, '    procedure Oeffnen;'#10);
  mNodes := mBefore.Nodes;
  mFilter := TAtlasOutlineFilter.All;
  mFilter.Categories := [TAtlasOutlineCategory.EnumMember];
  mExtras := nil;
  mRows := TAtlasOutlineChangeRows.Build(TAtlasOutline.Rows(mNodes, mFilter, TAtlasOutlineSort.Source), mBefore.Build,
    mExtras);
  Assert.AreEqual('interface| TArt|  aBar|  aKarte', RowsText(mNodes, mRows, mExtras));
  Assert.AreEqual(0, Integer(Length(mExtras)));
  // Ohne Vergleichsstand bleiben die Zeilen, wie sie sind.
  mRows := TAtlasOutlineChangeRows.Build(mRows, Default(TAtlasOutlineChangeSet), mExtras);
  Assert.AreEqual(4, Integer(Length(mRows)));
end;

procedure TAtlasOutlineChangeRowsTests.SameRowsOnlyWithoutStructuralChange;
var
  mField, mMethod, mHint: TAtlasOutlineChangeSet;
begin
  mField := TOutlineBefore.Source.Was('FStand: Integer;', 'FStand: Word;').Build;
  mMethod := TOutlineBefore.Source.Was('procedure Leeren;', 'procedure LEEREN;').Build;
  mHint := TOutlineBefore.Source.DeletedBefore('    procedure Leeren;'#10, '    procedure Oeffnen;'#10).Build;
  // Ohne Filter ändern sich nur die Punkte, mit Filter die Treffer; ein Hinweis ist immer eine Zeile mehr.
  Assert.IsTrue(TAtlasOutlineChangeRows.SameRows(mField, mMethod, False));
  Assert.IsFalse(TAtlasOutlineChangeRows.SameRows(mField, mMethod, True));
  Assert.IsFalse(TAtlasOutlineChangeRows.SameRows(mField, mHint, False));
  Assert.IsTrue(TAtlasOutlineChangeRows.SameRows(mHint, mHint, True));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineChangeRowsTests);

end.
