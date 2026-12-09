unit Atlas.Plugin.Problems.RelatedCells.Tests;

// Zellen der Unterzeilen weiterer Stellen (#2569): Spalte von Pfeil und Beschriftung, Text je Spalte.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasRelatedCellsTests = class
  public
    /// <summary>Pfeil und Beschriftung stehen in der Meldung; ohne sie in der ersten Spalte nach dem Symbol.</summary>
    [Test]
    procedure ColumnIsTheMessageOrTheFirstAfterTheIcon;
    [Test]
    procedure SubItemIsTheIndexOfThatColumn;
    /// <summary>Beschriftung eingerückt in der Meldungsspalte, der Ort in der Spalte „Stelle“.</summary>
    [Test]
    procedure CellsShowLabelAndLocation;
    /// <summary>Eine Stelle ohne Datei zeigt nur die Beschriftung.</summary>
    [Test]
    procedure PlaceWithoutFileShowsOnlyTheLabel;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Findings,
  Atlas.Plugin.Problems.FindingsView,
  Atlas.Plugin.Problems.RelatedCells;

function Problem(const AUri: string): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.StartLine := 10;
  Result.StartCharacter := 2;
  Result.EndLine := 10;
  Result.EndCharacter := 5;
  Result.Code := 'use-after-free';
  Result.Message := 'Meldung';
  Result.Source := 'Atlas';
  Result.Severity := TAtlasProblemSeverity.Warning;
  Result.Category := 'bug';
  SetLength(Result.Related, 1);
  Result.Related[0].Uri := AUri;
  Result.Related[0].Line := 3;
  Result.Related[0].Character := 4;
  Result.Related[0].Message := 'freigegeben in Run';
end;

/// <summary>Ansicht mit einem Befund mit einer weiteren Stelle, aufgeklappt; die Unterzeile in AOpen.</summary>
function OpenView(const AUri: string; out ARow: TAtlasFindingRow): TAtlasFindingsView;
var
  mRow: TAtlasFindingRow;
begin
  Result := TAtlasFindingsView.Create;
  Result.SetFindings(TAtlasFindings.FromProblems('C:\P\A.pas', [Problem(AUri)], nil));
  for mRow in Result.Rows do
  begin
    if not mRow.IsGroup and not mRow.IsRelated then
    begin
      Result.SetRelatedExpanded(Result.Finding(mRow.Finding).Key, True);
    end;
  end;
  ARow := Default(TAtlasFindingRow);
  for mRow in Result.Rows do
  begin
    if mRow.IsRelated then
    begin
      ARow := mRow;
    end;
  end;
end;

{ TAtlasRelatedCellsTests }

procedure TAtlasRelatedCellsTests.ColumnIsTheMessageOrTheFirstAfterTheIcon;
begin
  Assert.AreEqual(Ord(TAtlasFindingColumn.Message), Ord(TAtlasRelatedCells.Column(
    [TAtlasFindingColumn.Icon, TAtlasFindingColumn.Rule, TAtlasFindingColumn.Message])));
  Assert.AreEqual(Ord(TAtlasFindingColumn.Rule), Ord(TAtlasRelatedCells.Column(
    [TAtlasFindingColumn.Icon, TAtlasFindingColumn.Rule, TAtlasFindingColumn.Location])));
end;

procedure TAtlasRelatedCellsTests.SubItemIsTheIndexOfThatColumn;
begin
  Assert.AreEqual(2, TAtlasRelatedCells.SubItem([TAtlasFindingColumn.Icon, TAtlasFindingColumn.Rule,
    TAtlasFindingColumn.Message]));
  Assert.AreEqual(-1, TAtlasRelatedCells.SubItem(nil));
  Assert.AreEqual(-1, TAtlasRelatedCells.SubItem([TAtlasFindingColumn.Icon]));
end;

procedure TAtlasRelatedCellsTests.CellsShowLabelAndLocation;
var
  mView: TAtlasFindingsView;
  mRow: TAtlasFindingRow;
begin
  mView := OpenView('file:///c%3A/P/Frei.pas', mRow);
  try
    Assert.IsTrue(mRow.IsRelated, 'Unterzeile vorhanden');
    Assert.AreEqual(TAtlasRelatedCells.cIndent + 'freigegeben in Run',
      TAtlasRelatedCells.Text(mView, mRow, TAtlasFindingColumn.Message, TAtlasFindingColumn.Message));
    Assert.IsTrue(Pos('Frei.pas', TAtlasRelatedCells.Text(mView, mRow, TAtlasFindingColumn.Location,
      TAtlasFindingColumn.Message)) > 0, 'Ort in der Spalte Stelle');
    Assert.AreEqual('', TAtlasRelatedCells.Text(mView, mRow, TAtlasFindingColumn.Rule, TAtlasFindingColumn.Message));
  finally
    mView.Free;
  end;
end;

procedure TAtlasRelatedCellsTests.PlaceWithoutFileShowsOnlyTheLabel;
var
  mView: TAtlasFindingsView;
  mRow: TAtlasFindingRow;
begin
  mView := OpenView('', mRow);
  try
    Assert.IsTrue(mRow.IsRelated, 'Unterzeile vorhanden');
    Assert.AreEqual(TAtlasRelatedCells.cIndent + 'freigegeben in Run',
      TAtlasRelatedCells.Text(mView, mRow, TAtlasFindingColumn.Message, TAtlasFindingColumn.Message));
    Assert.AreEqual('', TAtlasRelatedCells.Text(mView, mRow, TAtlasFindingColumn.Location,
      TAtlasFindingColumn.Message));
  finally
    mView.Free;
  end;
end;

end.
