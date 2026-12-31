/// <summary>Diagramm der Build-Dauern im Verlauf: ein Balken je Build und eine Linie beim Median.</summary>
/// <remarks>
/// Diagramm der Build-Dauern im Verlauf der Builds (#570): ein Balken je Build, der älteste links, mit einer Linie
/// beim Median. Das Diagramm zeichnet nur; die Höhen rechnet TAtlasSlowBuild.</remarks>
unit Atlas.IDE.Build.Messages.Hosting.Chart;

interface

uses
  System.Classes,
  Vcl.Controls;

type
  TAtlasBuildDurationChart = class(TGraphicControl)
  private
    FDurations: TArray<Int64>;
    FMedianMs: Int64;
  protected
    procedure Paint; override;
  public
    /// <summary>ADurations: Dauern in ms, der älteste zuerst (0 = unbekannt, kein Balken); AMedianMs: Linie, 0 = keine.
    /// </summary>
    procedure SetDurations(const ADurations: TArray<Int64>; AMedianMs: Int64);
    /// <summary>Zahl der Balken.</summary>
    function BarCount: Integer;
  end;

implementation

uses
  System.Types,
  Vcl.Graphics,
  Atlas.IDE.Build.Framework.BuildReport.Assessment,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Theme.Service;

const
  // Logische Pixel bei 96 dpi.
  cGap = 2;
  cMargin = 4;

{ TAtlasBuildDurationChart }

procedure TAtlasBuildDurationChart.SetDurations(const ADurations: TArray<Int64>; AMedianMs: Int64);
begin
  FDurations := Copy(ADurations);
  FMedianMs := AMedianMs;
  Invalidate;
end;

function TAtlasBuildDurationChart.BarCount: Integer;
begin
  Result := Length(FDurations);
end;

procedure TAtlasBuildDurationChart.Paint;
var
  mColors: TAtlasColors;
  mHeights: TArray<Integer>;
  mMargin, mGap, mWidth, mHeight, mIndex, mBar, mLine: Integer;
  mValues: TArray<Int64>;
begin
  mColors := TAtlasUiTheme.WindowColors(Self);
  Canvas.Brush.Color := TColor(mColors.Surface);
  Canvas.FillRect(ClientRect);
  if Length(FDurations) = 0 then
  begin
    Exit;
  end;
  mMargin := ScaleValue(cMargin);
  mGap := ScaleValue(cGap);
  mHeight := ClientHeight - 2 * mMargin;
  mWidth := (ClientWidth - 2 * mMargin - (Length(FDurations) - 1) * mGap) div Length(FDurations);
  mValues := Copy(FDurations);
  if FMedianMs > 0 then
  begin
    mValues := mValues + [FMedianMs];
  end;
  mHeights := TAtlasSlowBuild.BarHeights(mValues, mHeight);
  Canvas.Brush.Color := TColor(mColors.Accent);
  for mIndex := 0 to High(FDurations) do
  begin
    mBar := mHeights[mIndex];
    if (mBar > 0) and (mWidth > 0) then
    begin
      Canvas.FillRect(TRect.Create(mMargin + mIndex * (mWidth + mGap), mMargin + mHeight - mBar,
        mMargin + mIndex * (mWidth + mGap) + mWidth, mMargin + mHeight));
    end;
  end;
  if FMedianMs > 0 then
  begin
    mLine := mMargin + mHeight - mHeights[High(mHeights)];
    Canvas.Pen.Color := TColor(mColors.Muted);
    Canvas.MoveTo(mMargin, mLine);
    Canvas.LineTo(ClientWidth - mMargin, mLine);
  end;
end;

end.
