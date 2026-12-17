/// <summary>Zeichenfläche für Diagramme, Raster und Bilder, die ihre Farben aus dem Thema holt und nach einem
/// Themenwechsel neu zeichnet.</summary>
/// <remarks>
/// Zeichenfläche für Diagramme, Raster und Bilder (Zeitmessung, Diagnoseraster, Zuordnung der Architektur,
/// Bildbetrachter, Formularvorschau, Bildmarkierung). Frames nahmen je ein TPaintBox und holten die Farben in OnPaint
/// selbst; nach einem Themenwechsel der IDE blieb die Fläche aber in den alten Farben stehen, bis zufällig etwas
/// anderes neu zeichnete, denn ein TPaintBox erfährt vom Wechsel nichts.
/// - Erbt von TPaintBox: Aufrufer tauschen nur den Erzeuger, OnPaint und Mausereignisse bleiben.
/// - Meldet sich bei TAtlasUiTheme an und zeichnet nach jedem Themenwechsel neu (abgemeldet im Destruktor).
/// - Fill: füllt vor OnPaint mit der Fensterfarbe des Themas (SurfaceColor), für Flächen ohne eigenen Hintergrund.
/// - SurfaceColors: Palette der Fensterfläche (TAtlasUiTheme.WindowColors) für OnPaint.</remarks>
unit Atlas.Vcl.Controls.PaintSurface;

interface

uses
  System.Classes,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Palette;

type
  TAtlasPaintSurface = class(TPaintBox)
  private
    FFill: Boolean;
    /// <summary>Schaltet das Füllen mit SurfaceColor vor OnPaint ein bzw. aus und zeichnet neu; gleicher Wert ändert
    /// nichts.</summary>
    procedure SetFill(AValue: Boolean);
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Palette der Fensterfläche nach dem Thema des Fensters.</summary>
    function SurfaceColors: TAtlasColors;
    /// <summary>Hintergrund der Fläche: clWindow des Stils.</summary>
    function SurfaceColor: TColor;
    /// <summary>Vor OnPaint mit SurfaceColor füllen.</summary>
    property Fill: Boolean read FFill write SetFill;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Themes,
  Atlas.Vcl.Theme.Service;

{ TAtlasPaintSurface }

constructor TAtlasPaintSurface.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  TAtlasUiTheme.Subscribe(Self,
    procedure
    begin
      Invalidate;
    end);
end;

destructor TAtlasPaintSurface.Destroy;
begin
  TAtlasUiTheme.Unsubscribe(Self);
  inherited Destroy;
end;

procedure TAtlasPaintSurface.SetFill(AValue: Boolean);
begin
  if AValue = FFill then
  begin
    Exit;
  end;
  FFill := AValue;
  Invalidate;
end;

function TAtlasPaintSurface.SurfaceColors: TAtlasColors;
begin
  Result := TAtlasUiTheme.WindowColors(Self);
end;

function TAtlasPaintSurface.SurfaceColor: TColor;
begin
  Result := StyleServices(Self).GetSystemColor(clWindow);
end;

procedure TAtlasPaintSurface.Paint;
begin
  if FFill then
  begin
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := SurfaceColor;
    Canvas.FillRect(ClientRect);
  end;
  inherited Paint;
end;

end.
