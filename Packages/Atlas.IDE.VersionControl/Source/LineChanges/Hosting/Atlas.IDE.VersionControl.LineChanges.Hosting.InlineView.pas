/// <summary>Fenster des Inline-Diffs (#898): Kopfzeile mit Vergleichsbasis und Befehlen, darunter der alte Stand eines
/// Blocks.</summary>
/// <remarks>
/// Das Fenster des Inline-Diffs steht im Editor am Block, ohne ihm den Fokus zu nehmen (TAtlasPopupWindow). Die alten
/// Zeilen stehen Spalte unter Spalte zum Text im Editor, in der Editorschrift mit Syntaxfarben auf rotem Grund,
/// geänderte Wörter kräftiger. Die Basis und die Befehle in der Kopfzeile sind Links und melden sich mit ihrer Nummer
/// an OnPart. Passen die Zeilen nicht hinein, rollt das Mausrad sie. Wo das Fenster steht, rechnet
/// TAtlasInlineDiffPlan.
/// </remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.InlineView;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Syntax,
  Atlas.Vcl.Popup.Window,
  Atlas.IDE.VersionControl.LineChanges.Hosting.InlinePlan;

type
  /// <summary>Was das Fenster zeigt.</summary>
  TAtlasInlineContent = record
    /// <summary>Welcher Block es ist.</summary>
    Title: string;
    /// <summary>Vergleichsbasis, anklickbar.</summary>
    Base: string;
    /// <summary>Beschriftungen der Befehle.</summary>
    Commands: TArray<string>;
    /// <summary>Alter Stand des Blocks; leer, wenn der Block neu ist.</summary>
    Lines: TArray<TAtlasInlineLine>;
  end;

  /// <summary>Fenster des Inline-Diffs.</summary>
  TAtlasInlineDiffWindow = class(TAtlasPopupWindow)
  public const
    /// <summary>Teil der Kopfzeile mit der Vergleichsbasis.</summary>
    cBasePart = 1;
    /// <summary>Teil der Kopfzeile mit dem ersten Befehl; die übrigen folgen.</summary>
    cFirstCommand = 2;
  private const
    /// <summary>Abstände der Kopfzeile in logischen Pixeln: am Rand und zwischen den Teilen, über und unter dem
    /// Text.</summary>
    cGap = 10;
    cPadding = 3;
    /// <summary>Breite des Daumens in logischen Pixeln.</summary>
    cThumbWidth = 4;
    /// <summary>Anteil der Fehlerfarbe hinter geänderten Wörtern.</summary>
    cMarkStrength = 0.35;
  private
    FContent: TAtlasInlineContent;
    FTokens: TArray<TAtlasTokens>;
    FRows: Integer;
    /// <summary>Rest des Mausrads in Zeilen mal WHEEL_DELTA.</summary>
    FWheelRest: Integer;
    FRowHeight: Integer;
    FTextLeft: Integer;
    FTop: Integer;
    FParts: TArray<TRect>;
    FOnPart: TProc<Integer>;
    /// <summary>Teile der Kopfzeile: Titel, Basis, Befehle.</summary>
    function PartTexts: TArray<string>;
    /// <summary>Breiten von ATexts in der Schrift der Oberfläche.</summary>
    function PartWidths(const ATexts: TArray<string>): TArray<Integer>;
    /// <summary>Zeichnet die Kopfzeile und merkt, wo ihre Teile stehen.</summary>
    procedure PaintHeader;
    /// <summary>Zeichnet die alte Zeile AIndex in ARow.</summary>
    procedure PaintRow(AIndex: Integer; const ARow: TRect);
    /// <summary>Zeichnet den Daumen, wenn nicht alle Zeilen zu sehen sind.</summary>
    procedure PaintThumb;
  protected
    /// <inheritdoc/>
    procedure Paint; override;
    /// <inheritdoc/>
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    /// <inheritdoc/>
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    /// <inheritdoc/>
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    /// <summary>Leeres, verstecktes Fenster.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Übernimmt AContent und beginnt bei der ersten Zeile.</summary>
    procedure Load(const AContent: TAtlasInlineContent);
    /// <summary>Höhe der Kopfzeile samt Rahmen.</summary>
    function HeaderHeight: Integer;
    /// <summary>Breite, in der Titel und Befehle ganz stehen.</summary>
    function HeaderWidth: Integer;
    /// <summary>Zeigt das Fenster an APlace (Bildschirmkoordinaten) mit Zeilen der Höhe ARowHeight; die erste Spalte
    /// steht ATextLeft Pixel neben der linken Kante.</summary>
    procedure ShowPlaced(const APlace: TAtlasInlinePlace; ARowHeight, ATextLeft: Integer);
    /// <summary>Rollt um ADelta Zeilen.</summary>
    procedure ScrollRows(ADelta: Integer);
    /// <summary>Bildlauf um AWheelDelta des Mausrads bei ALines Zeilen je Raste (WHEEL_PAGESCROLL: eine Seite). Kleine
    /// Schritte eines Touchpads sammeln sich.</summary>
    procedure ScrollWheel(AWheelDelta, ALines: Integer);
    /// <summary>Anklickbarer Teil der Kopfzeile unter AX, AY; -1 ohne.</summary>
    function PartAt(AX, AY: Integer): Integer;
    /// <summary>Erste sichtbare Zeile des alten Stands.</summary>
    property TopRow: Integer read FTop;
    /// <summary>Klick auf die Basis (cBasePart) oder einen Befehl (ab cFirstCommand).</summary>
    property OnPart: TProc<Integer> read FOnPart write FOnPart;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  Vcl.Graphics,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Vcl.Popup.Accessibility,
  Atlas.Vcl.Popup.Draw,
  Atlas.Vcl.Popup.Styled;

{ TAtlasInlineDiffWindow }

constructor TAtlasInlineDiffWindow.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  GuardFeature := TAtlasFeature.LineChanges;
end;

procedure TAtlasInlineDiffWindow.Load(const AContent: TAtlasInlineContent);
var
  mTexts: TArray<string>;
  mIndex: Integer;
begin
  FContent := AContent;
  FTop := 0;
  FParts := nil;
  mTexts := nil;
  SetLength(mTexts, Length(FContent.Lines));
  for mIndex := 0 to High(mTexts) do
  begin
    mTexts[mIndex] := FContent.Lines[mIndex].Text;
  end;
  FTokens := TAtlasSyntax.LineTokens(mTexts);
  SetAccessible(cUiaToolTipControlType, FContent.Title);
end;

function TAtlasInlineDiffWindow.PartTexts: TArray<string>;
begin
  Result := TArray<string>.Create(FContent.Title, FContent.Base) + FContent.Commands;
end;

function TAtlasInlineDiffWindow.PartWidths(const ATexts: TArray<string>): TArray<Integer>;
var
  mIndex: Integer;
begin
  Canvas.Font := UIFont;
  Result := nil;
  SetLength(Result, Length(ATexts));
  for mIndex := 0 to High(ATexts) do
  begin
    Result[mIndex] := Canvas.TextWidth(ATexts[mIndex]);
  end;
end;

function TAtlasInlineDiffWindow.HeaderHeight: Integer;
begin
  Canvas.Font := UIFont;
  // Je ein Pixel für den Rahmen oben und die Linie zu den Zeilen.
  Result := Canvas.TextHeight('Wg') + 2 * Scale(cPadding) + 2;
end;

function TAtlasInlineDiffWindow.HeaderWidth: Integer;
begin
  Result := TAtlasInlineDiffPlan.HeaderWidth(PartWidths(PartTexts), Scale(cGap));
end;

procedure TAtlasInlineDiffWindow.ShowPlaced(const APlace: TAtlasInlinePlace; ARowHeight, ATextLeft: Integer);
begin
  FRows := APlace.Rows;
  FRowHeight := ARowHeight;
  FTextLeft := ATextLeft;
  FTop := TAtlasInlineDiffPlan.Scrolled(FTop, 0, Length(FContent.Lines), FRows);
  ShowAt(APlace.Bounds);
  Announce(FContent.Title);
end;

procedure TAtlasInlineDiffWindow.ScrollRows(ADelta: Integer);
var
  mTop: Integer;
begin
  mTop := TAtlasInlineDiffPlan.Scrolled(FTop, ADelta, Length(FContent.Lines), FRows);
  if mTop <> FTop then
  begin
    FTop := mTop;
    Invalidate;
  end;
end;

function TAtlasInlineDiffWindow.PartAt(AX, AY: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := cBasePart to High(FParts) do
  begin
    if FParts[mIndex].Contains(Point(AX, AY)) then
    begin
      Result := mIndex;
    end;
  end;
end;

procedure TAtlasInlineDiffWindow.Paint;
var
  mIndex, mTop: Integer;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Surface);
  Canvas.FillRect(ClientRect);
  PaintHeader;
  mTop := HeaderHeight;
  for mIndex := 0 to FRows - 1 do
  begin
    PaintRow(FTop + mIndex, Rect(0, mTop + mIndex * FRowHeight, ClientWidth, mTop + (mIndex + 1) * FRowHeight));
  end;
  PaintThumb;
  Canvas.Brush.Style := bsSolid;
  PaintBorder;
end;

procedure TAtlasInlineDiffWindow.PaintHeader;
var
  mTexts: TArray<string>;
  mSpots: TArray<TPoint>;
  mPart: TRect;
  mIndex, mHeight: Integer;
begin
  mHeight := HeaderHeight;
  mTexts := PartTexts;
  mSpots := TAtlasInlineDiffPlan.Header(PartWidths(mTexts), ClientWidth, Scale(cGap));
  FParts := nil;
  SetLength(FParts, Length(mTexts));
  Canvas.Brush.Style := bsClear;
  Canvas.Font := UIFont;
  Canvas.Font.Color := ToColor(Colors.Muted);
  for mIndex := 0 to High(mTexts) do
  begin
    // Nach dem Titel nur noch Links.
    if mIndex = cBasePart then
    begin
      Canvas.Font.Color := ToColor(Colors.Accent);
    end;
    FParts[mIndex] := Rect(mSpots[mIndex].X, 1, mSpots[mIndex].Y, mHeight - 1);
    mPart := FParts[mIndex];
    DrawText(Canvas.Handle, PChar(mTexts[mIndex]), -1, mPart, DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or
      DT_END_ELLIPSIS);
  end;
  if FRows > 0 then
  begin
    TAtlasDraw.Separator(Canvas, 0, ClientWidth, mHeight - 1, Colors.Line);
  end;
end;

procedure TAtlasInlineDiffWindow.PaintRow(AIndex: Integer; const ARow: TRect);
var
  mStyled: TAtlasStyledText;
  mWidths: TArray<Integer>;
  mMark: TPoint;
  mX: Integer;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.ErrorSoft);
  Canvas.FillRect(ARow);
  if AIndex > High(FContent.Lines) then
  begin
    Exit;
  end;
  mStyled := TAtlasStyledText.Create(FContent.Lines[AIndex].Text);
  mStyled.Tokens := FTokens[AIndex];
  // Standardwerte dämpft nur eine Signatur.
  mStyled.MutedRanges := nil;
  Canvas.Font := Font;
  mWidths := mStyled.PrefixWidths(Canvas);
  Canvas.Brush.Color := ToColor(TAtlasColorMath.Mix(Colors.Error, Colors.Surface, cMarkStrength));
  for mMark in FContent.Lines[AIndex].Marks do
  begin
    Canvas.FillRect(Rect(FTextLeft + mWidths[mMark.X], ARow.Top, FTextLeft + mWidths[mMark.Y], ARow.Bottom));
  end;
  Canvas.Brush.Style := bsClear;
  Canvas.Font := Font;
  Canvas.Font.Color := ToColor(Colors.Text);
  mX := FTextLeft;
  mStyled.Draw(TAtlasStyledTarget.Create(Canvas, Colors, Scale(TAtlasStyledTarget.cRadius)),
    Point(0, Length(mStyled.Text)), mX, ARow, False);
end;

procedure TAtlasInlineDiffWindow.PaintThumb;
var
  mTrack: TRect;
  mCount, mHeight, mTop: Integer;
begin
  mCount := Length(FContent.Lines);
  if (FRows <= 0) or (mCount <= FRows) then
  begin
    Exit;
  end;
  mTrack := Rect(ClientWidth - Scale(cThumbWidth) - 2, HeaderHeight, ClientWidth - 2,
    HeaderHeight + FRows * FRowHeight);
  mHeight := MulDiv(mTrack.Height, FRows, mCount);
  mTop := mTrack.Top + MulDiv(mTrack.Height - mHeight, FTop, mCount - FRows);
  TAtlasDraw.Thumb(Canvas, Rect(mTrack.Left, mTop, mTrack.Right, mTop + mHeight), Colors, 0);
end;

procedure TAtlasInlineDiffWindow.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mPart: Integer;
begin
  inherited MouseDown(Button, Shift, X, Y);
  mPart := PartAt(X, Y);
  if (Button = mbLeft) and (mPart >= 0) and Assigned(FOnPart) then
  begin
    FOnPart(mPart);
  end;
end;

procedure TAtlasInlineDiffWindow.MouseMove(Shift: TShiftState; X, Y: Integer);
const
  cCursors: array[Boolean] of TCursor = (crDefault, crHandPoint);
begin
  inherited MouseMove(Shift, X, Y);
  Cursor := cCursors[PartAt(X, Y) >= 0];
end;

procedure TAtlasInlineDiffWindow.ScrollWheel(AWheelDelta, ALines: Integer);
var
  mLines: Integer;
begin
  mLines := ALines;
  if mLines < 0 then
  begin
    mLines := Max(1, FRows);
  end;
  FWheelRest := FWheelRest + AWheelDelta * mLines;
  ScrollRows(-(FWheelRest div WHEEL_DELTA));
  FWheelRest := FWheelRest mod WHEEL_DELTA;
end;

function TAtlasInlineDiffWindow.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  // Auch ohne weitere Zeilen: Der Editor darunter soll nicht rollen.
  Result := True;
  ScrollWheel(WheelDelta, Mouse.WheelScrollLines);
end;

end.
