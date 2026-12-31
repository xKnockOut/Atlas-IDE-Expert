/// <summary>Zeichenfläche des Hover-Tooltips als Messung für den Satz.</summary>
/// <remarks>
/// Umsetzung von IAtlasHoverMeasure (Atlas.IDE.Editor.Hover.Hosting.Items): Textbreiten und -höhen in den Schriften
/// des Tooltips, Absatzhöhe in der UI-Schrift, Breite und Umbruch der eingefärbten Deklaration in der Editorschrift.
/// Der Tooltip legt sie je Satz an.</remarks>
unit Atlas.IDE.Editor.Hover.Hosting.TipMeasure;

interface

uses
  System.Types,
  Vcl.Graphics,
  Atlas.Vcl.Popup.Styled,
  Atlas.IDE.Editor.Hover.Hosting.Items;

type
  /// <summary>Messung über die Zeichenfläche des Tooltips.</summary>
  TAtlasHoverTipMeasure = class(TInterfacedObject, IAtlasHoverMeasure)
  private
    FCanvas: TCanvas;
    FFont: TFont;
    FUIFont: TFont;
    FDeclaration: TAtlasStyledText;
  public
    /// <summary>ACanvas und die Schriften gehören dem Tooltip und leben länger als der Satz.</summary>
    constructor Create(ACanvas: TCanvas; AFont, AUIFont: TFont; const ADeclaration: TAtlasStyledText);
    /// <inheritdoc/>
    function TextWidth(const AFace: TAtlasHoverFace; const AText: string): Integer;
    /// <inheritdoc/>
    function TextHeight(const AFace: TAtlasHoverFace): Integer;
    /// <inheritdoc/>
    function BlockHeight(const AText: string; AWidth: Integer): Integer;
    /// <inheritdoc/>
    function DeclarationWidth(AFrom, ATill: Integer): Integer;
    /// <inheritdoc/>
    function DeclarationLines(AWidth, AIndent: Integer): TArray<TPoint>;
  end;

/// <summary>Wählt die Schrift AFace in ACanvas; Kleinere Schrift für Beschriftungen (UI) bzw. Abschnittstitel
/// (Editorschrift).</summary>
procedure ApplyHoverFace(ACanvas: TCanvas; AFont, AUIFont: TFont; const AFace: TAtlasHoverFace;
  ABadgeHeight: Integer);

implementation

uses
  Winapi.Windows,
  Atlas.Plugin.Style.Palette;

const
  /// <summary>Kleine Schriften: Anteil an der UI- bzw. Editorschrift.</summary>
  cSmallUiShare = 0.88;
  cSmallMonoShare = 0.8;

procedure ApplyHoverFace(ACanvas: TCanvas; AFont, AUIFont: TFont; const AFace: TAtlasHoverFace;
  ABadgeHeight: Integer);
begin
  case AFace.Font of
    TAtlasHoverFont.Mono:
      ACanvas.Font := AFont;
    TAtlasHoverFont.SmallUi:
      begin
        ACanvas.Font := AUIFont;
        ACanvas.Font.Height := Round(AUIFont.Height * cSmallUiShare);
      end;
    TAtlasHoverFont.SmallMono:
      begin
        ACanvas.Font := AFont;
        ACanvas.Font.Height := Round(AFont.Height * cSmallMonoShare);
      end;
    TAtlasHoverFont.Badge:
      begin
        // Größe aus der Höhe des Kästchens: nur für Kästchen fester Größe (Kopfzeile), nicht zum Messen.
        ACanvas.Font := AFont;
        ACanvas.Font.Height := -Round(ABadgeHeight * cAtlasBadgeFontShare);
      end;
  else
    ACanvas.Font := AUIFont;
  end;
  ACanvas.Font.Style := [];
  if AFace.Bold then
  begin
    ACanvas.Font.Style := [fsBold];
  end;
  if AFace.Underline then
  begin
    ACanvas.Font.Style := ACanvas.Font.Style + [fsUnderline];
  end;
end;

{ TAtlasHoverTipMeasure }

constructor TAtlasHoverTipMeasure.Create(ACanvas: TCanvas; AFont, AUIFont: TFont;
  const ADeclaration: TAtlasStyledText);
begin
  inherited Create;
  FCanvas := ACanvas;
  FFont := AFont;
  FUIFont := AUIFont;
  FDeclaration := ADeclaration;
end;

function TAtlasHoverTipMeasure.TextWidth(const AFace: TAtlasHoverFace; const AText: string): Integer;
begin
  ApplyHoverFace(FCanvas, FFont, FUIFont, AFace, 0);
  Result := FCanvas.TextWidth(AText);
end;

function TAtlasHoverTipMeasure.TextHeight(const AFace: TAtlasHoverFace): Integer;
begin
  ApplyHoverFace(FCanvas, FFont, FUIFont, AFace, 0);
  Result := FCanvas.TextHeight('Wg');
end;

function TAtlasHoverTipMeasure.BlockHeight(const AText: string; AWidth: Integer): Integer;
var
  mArea: TRect;
begin
  FCanvas.Font := FUIFont;
  mArea := Rect(0, 0, AWidth, 0);
  DrawText(FCanvas.Handle, PChar(AText), -1, mArea, DT_WORDBREAK or DT_NOPREFIX or DT_CALCRECT);
  Result := mArea.Bottom;
end;

function TAtlasHoverTipMeasure.DeclarationWidth(AFrom, ATill: Integer): Integer;
begin
  FCanvas.Font := FFont;
  Result := FDeclaration.Width(FCanvas, AFrom, ATill);
end;

function TAtlasHoverTipMeasure.DeclarationLines(AWidth, AIndent: Integer): TArray<TPoint>;
begin
  FCanvas.Font := FFont;
  Result := FDeclaration.WrapAtSpaces(FCanvas, AWidth, AIndent);
end;

end.
