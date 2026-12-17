/// <summary>Einzeiliger Tooltip im Atlas-Stil (#420), der den vollständigen Text eines gekürzten Eintrags
/// zeigt.</summary>
/// <remarks>
/// Kleiner Tooltip im Atlas-Stil (#420): zeigt den vollständigen Text eines
/// gekürzten Eintrags. Ohne Fokus wie alle Atlas-Fenster, eine Zeile in der
/// Editorschrift, höchstens so breit wie der Arbeitsbereich des Monitors.</remarks>
unit Atlas.Vcl.Popup.Tip;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Graphics,
  Atlas.Vcl.Popup.Window;

type
  TAtlasTextTip = class(TAtlasPopupWindow)
  private const
    /// <summary>Logische Bildpunkte bei 96 dpi: Abstand des Textes links und rechts, Rand oben und unten
    /// zusammen.</summary>
    cPadding = 9;
    cVerticalPadding = 10;
  private
    FText: string;
  protected
    procedure Paint; override;
  public
    /// <summary>Zeigt AText mit der linken oberen Ecke an APoint (Bildschirmkoordinaten).</summary>
    procedure ShowText(const AText: string; const APoint: TPoint);
    /// <summary>Gezeigter Text aus dem letzten ShowText.</summary>
    property Text: string read FText;
  end;

implementation

uses
  System.Math;

{ TAtlasTextTip }

procedure TAtlasTextTip.Paint;
var
  mText: TRect;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Surface);
  Canvas.FillRect(ClientRect);
  Canvas.Font := Font;
  Canvas.Font.Color := ToColor(Colors.Text);
  Canvas.Brush.Style := bsClear;
  mText := Rect(Scale(cPadding), 0, ClientWidth - Scale(cPadding), ClientHeight);
  DrawText(Canvas.Handle, PChar(FText), -1, mText, DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or
    DT_END_ELLIPSIS);
  Canvas.Brush.Style := bsSolid;
  PaintBorder;
end;

procedure TAtlasTextTip.ShowText(const AText: string; const APoint: TPoint);
var
  mArea, mBounds: TRect;
  mWidth, mHeight: Integer;
begin
  FText := AText;
  Canvas.Font := Font;
  mArea := WorkAreaAt(APoint);
  mWidth := Min(Canvas.TextWidth(AText) + 2 * Scale(cPadding), mArea.Width);
  mHeight := Canvas.TextHeight('Wg') + Scale(cVerticalPadding);
  mBounds := TRect.Create(APoint, mWidth, mHeight);
  if mBounds.Right > mArea.Right then
  begin
    mBounds.SetLocation(Max(mArea.Left, mArea.Right - mWidth), mBounds.Top);
  end;
  if mBounds.Bottom > mArea.Bottom then
  begin
    mBounds.SetLocation(mBounds.Left, mArea.Bottom - mHeight);
  end;
  ShowAt(mBounds);
  Invalidate;
end;

end.
