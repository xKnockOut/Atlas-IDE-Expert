unit Atlas.IDE.Search.UnitSearch.Hosting.Painter.Tests;

// Tests für die Klickflächen des Fensters „Units suchen“ (TAtlasUnitSearchPainter.HitAt): Angeschnittene Zeilen
// reichen nicht über die Liste hinaus.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasUnitSearchPainterTests = class
  public
    /// <summary>Halb aus der Liste gerollte Zeilen und ihre Häkchen nehmen keine Klicks auf Filter und Fußzeile.
    /// </summary>
    [Test]
    procedure ScrolledRowsStayInsideTheList;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Search.UnitSearch.Contract,
  Atlas.IDE.Search.UnitSearch.Hosting.Data,
  Atlas.IDE.Search.UnitSearch.Hosting.Painter,
  Atlas.IDE.Search.UnitSearch.Providers.Logic;

const
  cWidth = 500;
  cHeight = 300;

/// <summary>Zustand mit 30 Units ohne Gruppen in einem Fenster von cWidth x cHeight, um zehn Pixel gerollt.</summary>
function NewData: TAtlasUnitSearchData;
var
  mOptions: TAtlasUnitSearchOptions;
  mEntries: TAtlasUnitEntries;
  mIndex: Integer;
begin
  mOptions := Default(TAtlasUnitSearchOptions);
  mOptions.Logic := TAtlasUnitSearchLogic.Create;
  mOptions.Filters := True;
  mOptions.MultiSelect := True;
  mOptions.Grouping := TAtlasUnitGrouping.None;
  mOptions.DefaultOrigins := [TAtlasUnitOrigin.Active];
  mEntries := nil;
  SetLength(mEntries, 30);
  for mIndex := 0 to High(mEntries) do
  begin
    mEntries[mIndex] := Default(TAtlasUnitEntry);
    mEntries[mIndex].Name := Format('u%.2d', [mIndex]);
    mEntries[mIndex].FileName := 'C:\Src\' + mEntries[mIndex].Name + '.pas';
  end;
  Result := TAtlasUnitSearchData.Create(mOptions, mOptions.Logic.NewState);
  Result.SetEntries(mEntries);
  Result.Refilter(False);
  Result.Layout(cWidth, cHeight);
  Result.EnsureVisible;
  Result.ScrollBy(10);
end;

/// <summary>Liegt an (AX, AY) eine Zeile oder ihr Häkchen?</summary>
function HitsRow(APainter: TAtlasUnitSearchPainter; AX, AY: Integer): Boolean;
var
  mArea: TAtlasUnitSearchHitArea;
begin
  Result := APainter.HitAt(AX, AY, mArea) and
    (mArea.Kind in [TAtlasUnitSearchHit.Row, TAtlasUnitSearchHit.Check]);
end;

{ TAtlasUnitSearchPainterTests }

procedure TAtlasUnitSearchPainterTests.ScrolledRowsStayInsideTheList;
var
  mData: TAtlasUnitSearchData;
  mPainter: TAtlasUnitSearchPainter;
  mBitmap: TBitmap;
  mList: TRect;
begin
  mData := NewData;
  mPainter := TAtlasUnitSearchPainter.Create(mData, Default(TAtlasColors));
  mBitmap := TBitmap.Create;
  try
    mBitmap.SetSize(cWidth, cHeight);
    mPainter.Paint(mBitmap.Canvas, Rect(0, 0, cWidth, cHeight), '');
    mList := mData.List.Rect;
    Assert.AreEqual(10, mData.List.Scroll);
    Assert.IsTrue(HitsRow(mPainter, mList.Left + 100, mList.Top), 'erste Zeile');
    Assert.IsFalse(HitsRow(mPainter, mList.Left + 100, mList.Top - 1), 'über der Liste');
    Assert.IsTrue(HitsRow(mPainter, mList.Left + 100, mList.Bottom - 1), 'letzte Zeile');
    Assert.IsFalse(HitsRow(mPainter, mList.Left + 100, mList.Bottom), 'unter der Liste');
  finally
    mBitmap.Free;
    mPainter.Free;
    mData.Free;
  end;
end;

end.
