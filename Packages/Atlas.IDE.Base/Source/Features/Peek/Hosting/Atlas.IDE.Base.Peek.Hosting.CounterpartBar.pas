/// <summary>Leiste „Gegenstück“ neben dem Editor: Kopfzeile und Code der Deklaration bzw. des Rumpfs.</summary>
/// <remarks>
/// Leiste „Gegenstück“ neben dem Editor (#2564), nur VCL:
/// - Steht rechts neben bzw. unter dem Editor (Placement, Align vom Dienst) und trennt sich mit einer Linie zum Editor
///   ab (Position).
/// - Kopfzeile: „Gegenstück · Implementierung von Start“ bzw. „… Deklaration von …“, rechts der Hinweis „Doppelklick
///   springt hin“.
/// - Darunter die Zeilen des Gegenstücks über TAtlasPeekPainter, dieselbe Darstellung wie „Definition einblenden“
///   (#505): Zeilennummern, Syntaxfarben, Editorschrift (SetCodeFont), Zielzeile hinterlegt.
/// - Ohne Rumpf bzw. ohne eigene Deklaration ein Hinweis statt Code; vor dem ersten Inhalt die Aufforderung, den Cursor
///   in eine Methode zu setzen.
/// - Stale (Cursor außerhalb einer Methode): der letzte Inhalt bleibt grau stehen.
/// - Mausrad scrollt drei Zeilen; Doppelklick auf eine Codezeile meldet ihre Stelle über OnJump (auf der Zielzeile die
///   Stelle des Namens).
/// Der Dienst (Atlas.IDE.Base.Peek.Hosting.CounterpartBars) setzt Inhalt, Farben und Schrift.</remarks>
unit Atlas.IDE.Base.Peek.Hosting.CounterpartBar;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Style.Syntax,
  Atlas.Vcl.Controls.EditorBar,
  Atlas.IDE.Base.Peek.Hosting.Model,
  Atlas.IDE.Base.Peek.Hosting.Counterpart,
  Atlas.IDE.Base.Peek.Hosting.Painter;

type
{$SCOPEDENUMS ON}
  /// <summary>Wo die Leiste neben dem Editor steht.</summary>
  TAtlasCounterpartPosition = (Right, Bottom);
{$SCOPEDENUMS OFF}

  TAtlasCounterpartBar = class(TAtlasEditorBar)
  public const
    /// <summary>Zeilen je Schritt des Mausrads.</summary>
    cWheelRows = 3;
  private
    FContent: TAtlasCounterpartContent;
    FHasContent: Boolean;
    FTokens: TArray<TAtlasTokens>;
    FFirstRow: Integer;
    FStale: Boolean;
    FPosition: TAtlasCounterpartPosition;
    FCodeFont: TFont;
    FOnJump: TProc<TAtlasPeekPlace>;
    /// <summary>Setzt den Inhalt als veraltet oder aktuell und zeichnet bei einer Änderung neu.</summary>
    procedure SetStale(AValue: Boolean);
    /// <summary>Setzt die Lage neben oder unter dem Editor und zeichnet bei einer Änderung neu.</summary>
    procedure SetPosition(AValue: TAtlasCounterpartPosition);
    /// <summary>Setzt die erste gezeigte Zeile, begrenzt auf den gültigen Bereich.</summary>
    procedure SetFirstRow(AValue: Integer);
    /// <summary>Zeichner für Codezeilen mit Farben und Schriften der Leiste.</summary>
    function CodePainter: TAtlasPeekPainter;
    /// <summary>Höhe der Kopfzeile.</summary>
    function HeaderHeight: Integer;
    /// <summary>Fläche des Codes unter der Kopfzeile, abgesetzt mit einer Linie zum Editor.</summary>
    function CodeRect: TRect;
    /// <summary>Titel der Kopfzeile: Implementierung oder Deklaration der Routine; leer ohne Inhalt.</summary>
    function Title: string;
    /// <summary>Hinweis statt Code: ohne Inhalt, ohne Rumpf oder ohne Deklaration; sonst leer.</summary>
    function HintText: string;
    /// <summary>Zeichnet die Kopfzeile.</summary>
    procedure PaintHeader;
    /// <summary>Zeichnet den Hinweis in die Fläche AArea.</summary>
    procedure PaintMessage(const AArea: TRect);
  protected
    procedure Paint; override;
    procedure DblClick; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Neuer Inhalt; scrollt an den Anfang, nimmt Stale zurück.</summary>
    procedure SetContent(const AContent: TAtlasCounterpartContent);
    /// <summary>Codeschrift wie im Editor (Name, Größe in Punkt, Pixeldichte samt Zoom).</summary>
    procedure SetCodeFont(const AName: string; ASize, APPI: Integer);
    /// <summary>Sichtbare Codezeilen in der aktuellen Größe (für Tests).</summary>
    [TestSeam]
    function PageRows: Integer;
    /// <summary>Größte sinnvolle oberste Zeile (für Tests).</summary>
    [TestSeam]
    function MaxFirstRow: Integer;
    /// <summary>Stelle der Codezeile am Punkt (Client); False außerhalb, bei Hinweisen und Trennzeilen (für
    /// Tests).</summary>
    [TestSeam]
    function PlaceAt(const APoint: TPoint; out APlace: TAtlasPeekPlace): Boolean;
    /// <summary>Gezeigter Inhalt.</summary>
    property Content: TAtlasCounterpartContent read FContent;
    /// <summary>True, wenn ein Inhalt gesetzt ist (für Tests).</summary>
    [TestSeam]
    property HasContent: Boolean read FHasContent;
    /// <summary>True, wenn der Inhalt nicht mehr zur Stelle im Editor passt.</summary>
    property Stale: Boolean read FStale write SetStale;
    /// <summary>Lage neben oder unter dem Editor.</summary>
    property Position: TAtlasCounterpartPosition read FPosition write SetPosition;
    /// <summary>Erste gezeigte Zeile des Codes (für Tests).</summary>
    [TestSeam]
    property FirstRow: Integer read FFirstRow write SetFirstRow;
    /// <summary>Klick auf eine Zeile: springt zur Stelle.</summary>
    property OnJump: TProc<TAtlasPeekPlace> read FOnJump write FOnJump;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Atlas.Plugin.Style.Color,
  Atlas.Vcl.Popup.Draw,
  Atlas.IDE.Base.Peek.Hosting.Strings;

const
  /// <summary>Maße bei 96 dpi: Innenrand von Kopf und Hinweis.</summary>
  cPad = 8;
  cHeaderPad = 5;
  /// <summary>Pixeldichte, auf die sich die Maße beziehen; kleiner wird nicht gezeichnet.</summary>
  cBasePpi = 96;

{ TAtlasCounterpartBar }

function TAtlasCounterpartBar.CodePainter: TAtlasPeekPainter;
begin
  Result := TAtlasPeekPainter.Create(Canvas, Colors, FCodeFont, Font, Max(CurrentPPI, cBasePpi));
end;

constructor TAtlasCounterpartBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FixedHeight := False;
  ControlStyle := ControlStyle + [csDoubleClicks];
  FCodeFont := TFont.Create;
  FCodeFont.Name := 'Consolas';
  FCodeFont.Size := 10;
end;

destructor TAtlasCounterpartBar.Destroy;
begin
  FCodeFont.Free;
  inherited Destroy;
end;

procedure TAtlasCounterpartBar.SetContent(const AContent: TAtlasCounterpartContent);
begin
  FContent := AContent;
  FHasContent := True;
  FTokens := TAtlasPeekPainter.Tokens(AContent.Rows);
  FFirstRow := 0;
  FStale := False;
  Invalidate;
end;

procedure TAtlasCounterpartBar.SetCodeFont(const AName: string; ASize, APPI: Integer);
begin
  if SameText(FCodeFont.Name, AName) and (FCodeFont.Size = ASize) and (FCodeFont.PixelsPerInch = APPI) then
  begin
    Exit;
  end;
  FCodeFont.Name := AName;
  FCodeFont.PixelsPerInch := APPI;
  FCodeFont.Size := ASize;
  SetFirstRow(FFirstRow);
  Invalidate;
end;

procedure TAtlasCounterpartBar.SetStale(AValue: Boolean);
begin
  if FStale <> AValue then
  begin
    FStale := AValue;
    Invalidate;
  end;
end;

procedure TAtlasCounterpartBar.SetPosition(AValue: TAtlasCounterpartPosition);
begin
  if FPosition <> AValue then
  begin
    FPosition := AValue;
    Invalidate;
  end;
end;

procedure TAtlasCounterpartBar.SetFirstRow(AValue: Integer);
var
  mTop: Integer;
begin
  mTop := EnsureRange(AValue, 0, MaxFirstRow);
  if mTop <> FFirstRow then
  begin
    FFirstRow := mTop;
    Invalidate;
  end;
end;

function TAtlasCounterpartBar.HeaderHeight: Integer;
begin
  Canvas.Font.Assign(Font);
  Result := Canvas.TextHeight('Wg') + Scale(2 * cHeaderPad);
end;

function TAtlasCounterpartBar.CodeRect: TRect;
begin
  // Eine Linie zum Editor: links neben, oben unter ihm.
  if FPosition = TAtlasCounterpartPosition.Right then
  begin
    Result := Rect(1, HeaderHeight + 1, ClientWidth, ClientHeight);
  end
  else
  begin
    Result := Rect(0, HeaderHeight + 1, ClientWidth, ClientHeight);
  end;
end;

function TAtlasCounterpartBar.PageRows: Integer;
var
  mRowHeight: Integer;
begin
  mRowHeight := CodePainter.RowHeight;
  Result := Max(1, CodeRect.Height div Max(1, mRowHeight));
end;

function TAtlasCounterpartBar.MaxFirstRow: Integer;
begin
  Result := Max(0, Length(FContent.Rows) - PageRows);
end;

function TAtlasCounterpartBar.Title: string;
begin
  Result := '';
  if not FHasContent then
  begin
    Exit;
  end;
  if FContent.Shows = TAtlasCounterpartSide.Body then
  begin
    Result := TAtlasPeekStrings.Fmt(TAtlasPeekTextId.CounterpartBody, [FContent.Name]);
  end
  else
  begin
    Result := TAtlasPeekStrings.Fmt(TAtlasPeekTextId.CounterpartDeclaration, [FContent.Name]);
  end;
end;

function TAtlasCounterpartBar.HintText: string;
begin
  Result := '';
  if not FHasContent then
  begin
    Result := TAtlasPeekStrings.Text(TAtlasPeekTextId.CounterpartEmpty);
  end
  else if FContent.Kind = TAtlasCounterpartKind.NoBody then
  begin
    Result := TAtlasPeekStrings.Fmt(TAtlasPeekTextId.CounterpartNoBody, [FContent.Name]);
  end
  else if FContent.Kind = TAtlasCounterpartKind.NoDeclaration then
  begin
    Result := TAtlasPeekStrings.Fmt(TAtlasPeekTextId.CounterpartNoDeclaration, [FContent.Name]);
  end;
end;

procedure TAtlasCounterpartBar.Paint;
var
  mPainter: TAtlasPeekPainter;
  mArea: TRect;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Surface);
  Canvas.FillRect(ClientRect);
  PaintHeader;
  mArea := CodeRect;
  if HintText <> '' then
  begin
    PaintMessage(mArea);
  end
  else
  begin
    mPainter := CodePainter;
    mPainter.Muted := FStale;
    mPainter.PaintRows(mArea, FContent.Rows, FTokens, FFirstRow, PageRows);
  end;
  // Linie zum Editor.
  Canvas.Pen.Color := ToColor(Colors.Line);
  if FPosition = TAtlasCounterpartPosition.Right then
  begin
    Canvas.MoveTo(0, 0);
    Canvas.LineTo(0, ClientHeight);
  end
  else
  begin
    Canvas.MoveTo(0, 0);
    Canvas.LineTo(ClientWidth, 0);
  end;
end;

procedure TAtlasCounterpartBar.PaintHeader;
var
  mArea: TRect;
  mHint, mTitle: string;
  mHintWidth: Integer;
begin
  mArea := Rect(0, 0, ClientWidth, HeaderHeight);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Gutter);
  Canvas.FillRect(mArea);
  Canvas.Pen.Color := ToColor(Colors.Line);
  Canvas.MoveTo(0, mArea.Bottom);
  Canvas.LineTo(ClientWidth, mArea.Bottom);
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Assign(Font);
  mArea.Inflate(-Scale(cPad), 0);
  if FHasContent and (FContent.Kind = TAtlasCounterpartKind.Code) and not FStale then
  begin
    mHint := TAtlasPeekStrings.Text(TAtlasPeekTextId.CounterpartHint);
    Canvas.Font.Color := ToColor(Colors.Muted);
    mHintWidth := Canvas.TextWidth(mHint);
    if mHintWidth < mArea.Width div 2 then
    begin
      DrawText(Canvas.Handle, PChar(mHint), Length(mHint), mArea, DT_RIGHT or DT_VCENTER or DT_SINGLELINE or
        DT_NOPREFIX);
      Dec(mArea.Right, mHintWidth + Scale(cPad));
    end;
  end;
  mTitle := Title;
  Canvas.Font.Color := ToColor(Colors.Text);
  if FStale then
  begin
    Canvas.Font.Color := ToColor(Colors.Muted);
  end;
  Canvas.Font.Style := [fsBold];
  DrawText(Canvas.Handle, PChar(mTitle), Length(mTitle), mArea,
    DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
  Canvas.Font.Style := [];
end;

procedure TAtlasCounterpartBar.PaintMessage(const AArea: TRect);
var
  mArea: TRect;
  mText: string;
begin
  mText := HintText;
  mArea := AArea;
  mArea.Inflate(-Scale(cPad), -Scale(cPad));
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Assign(Font);
  Canvas.Font.Color := ToColor(Colors.Muted);
  DrawText(Canvas.Handle, PChar(mText), Length(mText), mArea, DT_LEFT or DT_TOP or DT_WORDBREAK or DT_NOPREFIX);
end;

function TAtlasCounterpartBar.PlaceAt(const APoint: TPoint; out APlace: TAtlasPeekPlace): Boolean;
var
  mArea: TRect;
  mIndex, mRowHeight: Integer;
  mRow: TAtlasPeekRow;
begin
  Result := False;
  APlace := Default(TAtlasPeekPlace);
  mArea := CodeRect;
  if (HintText <> '') or not mArea.Contains(APoint) then
  begin
    Exit;
  end;
  mRowHeight := CodePainter.RowHeight;
  mIndex := FFirstRow + (APoint.Y - mArea.Top) div Max(1, mRowHeight);
  if (mIndex < 0) or (mIndex > High(FContent.Rows)) then
  begin
    Exit;
  end;
  mRow := FContent.Rows[mIndex];
  if mRow.Kind <> TAtlasPeekRowKind.Code then
  begin
    Exit;
  end;
  APlace := TAtlasPeekPlace.Create(mRow.FileName, mRow.Line, 0);
  if mRow.Line = FContent.Place.Line then
  begin
    APlace := FContent.Place;
  end;
  Result := True;
end;

procedure TAtlasCounterpartBar.DblClick;
var
  mPlace: TAtlasPeekPlace;
begin
  inherited;
  if Assigned(FOnJump) and PlaceAt(ScreenToClient(Mouse.CursorPos), mPlace) then
  begin
    FOnJump(mPlace);
  end;
end;

function TAtlasCounterpartBar.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if not Result then
  begin
    SetFirstRow(FFirstRow - Sign(WheelDelta) * cWheelRows);
    Result := True;
  end;
end;

end.
