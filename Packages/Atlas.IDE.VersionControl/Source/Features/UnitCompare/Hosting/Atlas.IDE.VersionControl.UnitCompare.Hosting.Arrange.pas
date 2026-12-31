/// <summary>Anordnung im Fenster „Atlas-Vergleich“ (#2055): Baum und Zeilenvergleich nebeneinander, bei schmalem
/// Fenster untereinander.</summary>
/// <remarks>
/// Ab cBesideWidth steht der Baum links (40 %, bis jemand den Teiler zieht), darunter liegt der Zeilenvergleich unter
/// dem Baum. Wird es eng, gibt zuerst der Nebenbereich ab. Gilt nur der Zeilenvergleich, hat er die ganze
/// Fläche.</remarks>
unit Atlas.IDE.VersionControl.UnitCompare.Hosting.Arrange;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls;

type
{$SCOPEDENUMS ON}
  /// <summary>Wie Baum und Zeilenvergleich liegen.</summary>
  TAtlasCompareLayout = (Beside, Below, LinesOnly);
{$SCOPEDENUMS OFF}

  /// <summary>Legt Baum, Teiler und Zeilenvergleich in ihrer Fläche an; gehört der Fläche.</summary>
  TAtlasUnitCompareArrange = class(TComponent)
  private
    FBody: TPanel;
    FTree: TWinControl;
    FSide: TPanel;
    FSplitter: TSplitter;
    FLayout: TAtlasCompareLayout;
    /// <summary>Schon einmal angeordnet?</summary>
    FPlaced: Boolean;
    /// <summary>Gezogene Breite des Baums, Pixel; 0 = Anteil.</summary>
    FTreeWanted: Integer;
    /// <summary>Gezogene Höhe des Zeilenvergleichs unter dem Baum, Pixel; 0 = Vorgabe.</summary>
    FSideWanted: Integer;
    /// <summary>Alle Teile nach ALayout ausrichten.</summary>
    procedure Place(ALayout: TAtlasCompareLayout);
    /// <summary>Legt den Teiler neben ANeighbor neu an; der frühere ist schon frei.</summary>
    procedure NewSplitter(ANeighbor: TControl; AAlign: TAlign);
    /// <summary>Breite des Baums bzw. Höhe des Zeilenvergleichs an die Fläche anpassen.</summary>
    procedure FitSizes;
    /// <summary>Teiler gezogen: Größe merken.</summary>
    procedure SplitterMoved(Sender: TObject);
  public const
    /// <summary>Ab dieser Breite nebeneinander, Pixel bei 96 dpi.</summary>
    cBesideWidth = 560;
  public
    /// <summary>Anordnung bei der Breite AWidth96 (96 dpi).</summary>
    class function LayoutFor(AWidth96: Integer; ALinesOnly: Boolean): TAtlasCompareLayout; static;
    /// <summary>Ordnet ATree und ASide in ABody an; alle drei gehören schon zusammen.</summary>
    constructor Create(ABody: TPanel; ATree: TWinControl; ASide: TPanel); reintroduce;
    /// <summary>An die Größe der Fläche anpassen; ALinesOnly: nur der Zeilenvergleich.</summary>
    procedure Fit(ALinesOnly: Boolean);
    /// <summary>Gezogene Größen im Verhältnis AM zu AD mitskalieren.</summary>
    procedure Scale(AM, AD: Integer);
    /// <summary>Geltende Anordnung.</summary>
    property Layout: TAtlasCompareLayout read FLayout;
    /// <summary>Teiler zwischen beiden; nil bei LinesOnly. Eine andere Anordnung legt einen neuen an.</summary>
    property Splitter: TSplitter read FSplitter;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Atlas.Vcl.Controls.SplitPane;

const
  /// <summary>Anteil des Baums an der Breite in Prozent.</summary>
  cTreePercent = 40;
  cFullPercent = 100;
  /// <summary>Maße bei 96 dpi: Mindestbreiten nebeneinander, Mindesthöhen und Vorgabe untereinander, Teiler.</summary>
  cMinTreeWidth = 150;
  cMinSideWidth = 200;
  cMinTreeHeight = 100;
  cMinSideHeight = 60;
  cSideHeight = 150;
  cSplitterSize = 4;
  cDefaultPpi = 96;

{ TAtlasUnitCompareArrange }

constructor TAtlasUnitCompareArrange.Create(ABody: TPanel; ATree: TWinControl; ASide: TPanel);
begin
  inherited Create(ABody);
  FBody := ABody;
  FTree := ATree;
  FSide := ASide;
end;

class function TAtlasUnitCompareArrange.LayoutFor(AWidth96: Integer; ALinesOnly: Boolean): TAtlasCompareLayout;
begin
  Result := TAtlasCompareLayout.Below;
  if ALinesOnly then
  begin
    Result := TAtlasCompareLayout.LinesOnly;
  end
  else if AWidth96 >= cBesideWidth then
  begin
    Result := TAtlasCompareLayout.Beside;
  end;
end;

procedure TAtlasUnitCompareArrange.Fit(ALinesOnly: Boolean);
var
  mLayout: TAtlasCompareLayout;
begin
  mLayout := LayoutFor(MulDiv(FBody.Width, cDefaultPpi, FBody.CurrentPPI), ALinesOnly);
  FBody.DisableAlign;
  try
    if not FPlaced or (mLayout <> FLayout) then
    begin
      Place(mLayout);
    end;
    FitSizes;
  finally
    FBody.EnableAlign;
  end;
end;

procedure TAtlasUnitCompareArrange.NewSplitter(ANeighbor: TControl; AAlign: TAlign);
begin
  FSplitter := TAtlasSplitPane.Place(FBody, FBody, ANeighbor, AAlign, cMinSideHeight, cSplitterSize);
  FSplitter.AutoSnap := False;
  FSplitter.ResizeStyle := rsUpdate;
  FSplitter.OnMoved := SplitterMoved;
end;

procedure TAtlasUnitCompareArrange.Place(ALayout: TAtlasCompareLayout);
begin
  FLayout := ALayout;
  FPlaced := True;
  FTree.Visible := ALayout <> TAtlasCompareLayout.LinesOnly;
  FreeAndNil(FSplitter);
  FTree.Align := alNone;
  FSide.Align := alNone;
  case ALayout of
    TAtlasCompareLayout.Beside:
      begin
        FTree.SetBounds(0, 0, FBody.ScaleValue(cMinTreeWidth), FBody.Height);
        NewSplitter(FTree, alLeft);
        FTree.Align := alLeft;
      end;
    TAtlasCompareLayout.Below:
      begin
        FSide.SetBounds(0, FBody.Height - FBody.ScaleValue(cSideHeight), FBody.Width, FBody.ScaleValue(cSideHeight));
        NewSplitter(FSide, alBottom);
        FSide.Align := alBottom;
        FTree.Align := alClient;
        Exit;
      end;
    TAtlasCompareLayout.LinesOnly:
      // Nur der Zeilenvergleich: kein Teiler.
  end;
  FSide.Align := alClient;
end;

procedure TAtlasUnitCompareArrange.FitSizes;
var
  mWanted, mSplitter: Integer;
begin
  mSplitter := FBody.ScaleValue(cSplitterSize);
  if FLayout = TAtlasCompareLayout.Beside then
  begin
    mWanted := FTreeWanted;
    if mWanted = 0 then
    begin
      mWanted := MulDiv(FBody.Width, cTreePercent, cFullPercent);
    end;
    FTree.Width := TAtlasSplitPane.SideSize(FBody.Width - mSplitter, mWanted, FBody.ScaleValue(cMinSideWidth),
      FBody.ScaleValue(cMinTreeWidth));
  end
  else if FLayout = TAtlasCompareLayout.Below then
  begin
    mWanted := FSideWanted;
    if mWanted = 0 then
    begin
      mWanted := FBody.ScaleValue(cSideHeight);
    end;
    FSide.Height := TAtlasSplitPane.SideSize(FBody.Height - mSplitter, mWanted, FBody.ScaleValue(cMinTreeHeight),
      FBody.ScaleValue(cMinSideHeight));
  end;
end;

procedure TAtlasUnitCompareArrange.SplitterMoved(Sender: TObject);
begin
  if FLayout = TAtlasCompareLayout.Beside then
  begin
    FTreeWanted := FTree.Width;
  end
  else
  begin
    FSideWanted := FSide.Height;
  end;
  Fit(FLayout = TAtlasCompareLayout.LinesOnly);
end;

procedure TAtlasUnitCompareArrange.Scale(AM, AD: Integer);
begin
  FTreeWanted := MulDiv(FTreeWanted, AM, AD);
  FSideWanted := MulDiv(FSideWanted, AM, AD);
end;

end.
