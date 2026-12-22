/// <summary>Zeilen des Reiters „Stabilität“ (#4016): Zahlen und Markierungen je Version, Angaben je Ereignis, gleich
/// viele Zellen wie Spalten.</summary>
unit Atlas.IDE.Base.Platform.Diagnostics.StabilityRows.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasStabilityGridRowsTests = class
  public
    [Test]
    procedure VersionRowHasOneCellPerColumn;
    [Test]
    procedure CrashesAreBadManyHangsAreWarned;
    [Test]
    procedure EventRowNamesTimeKindCauseAndValue;
    [Test]
    procedure NumberColumnsKeepTheirWidth;
    [Test]
    procedure EventsFitTheSmallestTab;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Diagnostics.StabilityLayout,
  Atlas.Plugin.Diagnostics.StabilityView,
  Atlas.Text.Stability.Contract,
  Atlas.IDE.Base.Platform.Diagnostics.Grid,
  Atlas.IDE.Base.Platform.Diagnostics.StabilityRows,
  Atlas.Tests.StabilitySample;

/// <summary>Kennzahlen der Version 2.6.0 an ADays Tagen.</summary>
function Version(ADays, ACrashes, ALongHangs: Integer): TStabilityVersion;
begin
  Result := Default(TStabilityVersion);
  Result.Version := '2.6.0';
  Result.Delphi := 'Delphi 13';
  Result.Days := ADays;
  Result.Crashes := ACrashes;
  Result.LongHangs := ALongHangs;
  Result.Trips := 7;
  Result.ServerRestarts := 8;
  Result.CompilerErrors := 9;
end;

{ TAtlasStabilityGridRowsTests }

procedure TAtlasStabilityGridRowsTests.VersionRowHasOneCellPerColumn;
var
  mGrid: TAtlasDiagnosticGrid;
  mRow: TAtlasGridRow;
begin
  mRow := TAtlasStabilityGridRows.Versions(TArray<TStabilityVersion>.Create(Version(3, 1, 5)))[0];
  Assert.AreEqual('2.6.0 · Delphi 13|3|1|5|7|8|9', string.Join('|', mRow.Cells));
  Assert.IsTrue(mRow.Bar < 0, 'kein Anteilsbalken');
  mGrid := TAtlasDiagnosticGrid.Create(nil);
  try
    TAtlasStabilityGridRows.SetVersionColumns(mGrid);
    Assert.AreEqual(Integer(Length(mRow.Cells)), Integer(Length(mGrid.Columns)));
  finally
    mGrid.Free;
  end;
end;

procedure TAtlasStabilityGridRowsTests.CrashesAreBadManyHangsAreWarned;
var
  mRows: TArray<TAtlasGridRow>;
begin
  mRows := TAtlasStabilityGridRows.Versions(TArray<TStabilityVersion>.Create(
    Version(1, 0, TAtlasStabilityView.cManyHangsPerDay - 1), Version(1, 2, TAtlasStabilityView.cManyHangsPerDay)));
  Assert.AreEqual(Ord(TAtlasGridMark.None), Ord(mRows[0].Mark(TAtlasStabilityGridRows.cCrashColumn)));
  Assert.AreEqual(Ord(TAtlasGridMark.None), Ord(mRows[0].Mark(TAtlasStabilityGridRows.cHangColumn)));
  Assert.AreEqual(Ord(TAtlasGridMark.Bad), Ord(mRows[1].Mark(TAtlasStabilityGridRows.cCrashColumn)));
  Assert.AreEqual(Ord(TAtlasGridMark.Warn), Ord(mRows[1].Mark(TAtlasStabilityGridRows.cHangColumn)));
end;

procedure TAtlasStabilityGridRowsTests.EventRowNamesTimeKindCauseAndValue;
var
  mEvent: TStabilityEvent;
  mGrid: TAtlasDiagnosticGrid;
  mRow: TAtlasGridRow;
begin
  mEvent := TStabilitySample.Event(1, TStabilityKind.Trip, '2.6.0');
  mEvent.Feature := 'Minimap';
  mEvent.Detail := 'EAccessViolation';
  mRow := TAtlasStabilityGridRows.Events(TArray<TStabilityEvent>.Create(mEvent), TStabilitySample.cOffset)[0];
  Assert.AreEqual(TAtlasStabilityView.TimeText(mEvent.TimeUtc, TStabilitySample.cOffset), mRow.Cells[0]);
  Assert.AreEqual(TAtlasStabilityView.KindText(TStabilityKind.Trip), mRow.Cells[1]);
  Assert.AreEqual(TAtlasStabilityView.Cause(mEvent), mRow.Cells[TAtlasStabilityGridRows.cCauseColumn]);
  Assert.AreEqual(TAtlasStabilityView.Value(mEvent), mRow.Cells[3]);
  mGrid := TAtlasDiagnosticGrid.Create(nil);
  try
    TAtlasStabilityGridRows.SetEventColumns(mGrid);
    Assert.AreEqual(Integer(Length(mRow.Cells)), Integer(Length(mGrid.Columns)));
  finally
    mGrid.Free;
  end;
end;

procedure TAtlasStabilityGridRowsTests.NumberColumnsKeepTheirWidth;
var
  mGrid: TAtlasDiagnosticGrid;
  mIndex: Integer;
  mSpan: TPoint;
begin
  mGrid := TAtlasDiagnosticGrid.Create(nil);
  try
    TAtlasStabilityGridRows.SetVersionColumns(mGrid);
    // Darunter rollt die Tabelle; gekürzt wird nur die Version.
    for mIndex := 1 to High(mGrid.Columns) do
    begin
      mSpan := mGrid.ColumnSpan(mIndex, mGrid.LeastWidth);
      Assert.AreEqual(mGrid.ScaleValue(mGrid.Columns[mIndex].Width), mSpan.Y - mSpan.X, mGrid.Columns[mIndex].Caption);
    end;
  finally
    mGrid.Free;
  end;
end;

procedure TAtlasStabilityGridRowsTests.EventsFitTheSmallestTab;
var
  mGrid: TAtlasDiagnosticGrid;
begin
  mGrid := TAtlasDiagnosticGrid.Create(nil);
  try
    TAtlasStabilityGridRows.SetEventColumns(mGrid);
    Assert.IsTrue(mGrid.LeastWidth <= mGrid.ScaleValue(TAtlasStabilityLayout.cMinWidth));
  finally
    mGrid.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStabilityGridRowsTests);

end.
