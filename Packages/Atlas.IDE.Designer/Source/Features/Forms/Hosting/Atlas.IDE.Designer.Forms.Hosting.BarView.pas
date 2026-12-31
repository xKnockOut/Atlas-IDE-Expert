/// <summary>Designer-Leiste, Darstellung: eine Zeile mit Symbolen über dem Formular-Designer.</summary>
/// <remarks>
/// Designer-Leiste (#1442), Darstellung: eine Zeile mit 16-px-Symbolen über dem
/// Formular-Designer an Stelle von Brotkrumen und Editorleiste, im Stil der
/// Editorleiste (#1101). Die Knöpfe setzt der Aufrufer (SetButtons):
/// Komponenten suchen, Nichtvisuelle (Strg+H der IDE), Elternelement,
/// Tab-Reihenfolge, Ausrichten.
/// - Gedrückt (Pressed): Akzentfläche wie der aktuelle Abschnitt der
///   Editorleiste (Nichtvisuelle ausgeblendet, Tab-Reihenfolge an).
/// - Knopf mit Menü (Menu): rechts ein kleiner Pfeil. Ein Klick auf den Pfeil
///   meldet OnMenu mit dem Bildschirmpunkt unter dem Knopf, ein Klick auf das
///   Symbol OnCommand (Ausrichten wiederholt den letzten Befehl).
/// - Tooltip je Knopf: Name und Taste.
/// Höhe, Farben, Hervorhebung, Klick beim Loslassen, Kontextmenü (geht nie an
/// den Editor) und OnDisabled kommen vom Vorfahr TAtlasEditorBar (#1248).
/// Reine VCL; was die Knöpfe tun, entscheidet Atlas.IDE.Designer.Forms.Hosting.Bar.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.BarView;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.Vcl.Controls.EditorBar;

type
  TAtlasDesignerButton = record
    Id: string;
    Icon: TAtlasToolbarIcon;
    /// <summary>Tooltip: Name und Taste.</summary>
    Hint: string;
    Enabled: Boolean;
    Pressed: Boolean;
    /// <summary>Mit Pfeil für ein Menü.</summary>
    Menu: Boolean;
    /// <summary>Trennstrich davor.</summary>
    GapBefore: Boolean;
    /// <summary>Knopf mit Kennung AId, Symbol AIcon und Hinweis AHint.</summary>
    class function Create(const AId: string; AIcon: TAtlasToolbarIcon; const AHint: string): TAtlasDesignerButton;
      static;
    /// <summary>Gleicht der Knopf AOther in allen Werten?</summary>
    function SameAs(const AOther: TAtlasDesignerButton): Boolean;
  end;

  TAtlasDesignerBar = class(TAtlasEditorBar)
  private
    FButtons: TArray<TAtlasDesignerButton>;
    FRects: TArray<TRect>;
    FArrows: TArray<TRect>;
    FOnCommand: TProc<string>;
    FOnMenu: TProc<string, TPoint>;
    /// <summary>Berechnet die Lage der Knöpfe.</summary>
    procedure Layout;
    /// <summary>Größe der Symbole in der aktuellen Skalierung.</summary>
    function IconSize: Integer;
    /// <summary>Teil APart: Knopf 2·i, sein Pfeil 2·i + 1.</summary>
    function ButtonOf(APart: Integer): Integer;
    /// <summary>Zeichnet den Knopf AIndex.</summary>
    procedure DrawButton(AIndex: Integer);
  protected
    class function BaseHeight: Integer; override;
    function PartAt(X, Y: Integer): Integer; override;
    function PartHint(APart: Integer): string; override;
    function PartEnabled(APart: Integer): Boolean; override;
    procedure PartClicked(APart: Integer; AShift: TShiftState; X, Y: Integer); override;
    procedure Paint; override;
    procedure Resize; override;
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
  public
    /// <summary>Übernimmt die Farben AColors.</summary>
    procedure ApplyColors(const AColors: TAtlasColors);
    /// <summary>Knöpfe setzen; gleiche Knöpfe zeichnen nicht neu.</summary>
    procedure SetButtons(const AButtons: TArray<TAtlasDesignerButton>);
    /// <summary>Fläche des Knopfs AId (Client, ohne Pfeil); leer ohne ihn.</summary>
    function ButtonRect(const AId: string): TRect;
    /// <summary>Fläche des Pfeils am Knopf AId; leer ohne Menü.</summary>
    function ArrowRect(const AId: string): TRect;
    /// <summary>Tooltip über dem Punkt (Client); '' = keiner.</summary>
    function HintAt(AX, AY: Integer): string;
    /// <summary>Klick wie mit der linken Maustaste (Tests).</summary>
    [TestSeam]
    procedure ClickAt(AX, AY: Integer);
    /// <summary>Knöpfe der Leiste.</summary>
    property Buttons: TArray<TAtlasDesignerButton> read FButtons;
    /// <summary>Klick auf einen Knopf (Kennung).</summary>
    property OnCommand: TProc<string> read FOnCommand write FOnCommand;
    /// <summary>Klick auf den Pfeil: Menü des Knopfs an diesem Bildschirmpunkt.</summary>
    property OnMenu: TProc<string, TPoint> read FOnMenu write FOnMenu;
  end;

implementation

uses
  Atlas.Vcl.Images.ToolbarGlyphs;

const
  // Maße in logischen Pixeln (96 dpi), skaliert über Scale.
  /// <summary>Höhe der Leiste.</summary>
  cBaseHeight = 24;
  /// <summary>Größe der Symbole und ihr Abstand zum Rand des Knopfs.</summary>
  cIconSize = 16;
  cIconInset = 4;
  /// <summary>Abstand vor einer neuen Knopfgruppe; der Trennstrich steht cSeparatorOffset vor dem Knopf und
  /// hält oben und unten cSeparatorInset Abstand.</summary>
  cGroupGap = 9;
  cSeparatorOffset = 5;
  cSeparatorInset = 5;
  /// <summary>Rundung gedrückter und überfahrener Knöpfe.</summary>
  cCornerRadius = 4;
  /// <summary>Halbe Breite des Menü-Dreiecks.</summary>
  cArrowHalf = 3;

{ TAtlasDesignerButton }

class function TAtlasDesignerButton.Create(const AId: string; AIcon: TAtlasToolbarIcon;
  const AHint: string): TAtlasDesignerButton;
begin
  Result := Default(TAtlasDesignerButton);
  Result.Id := AId;
  Result.Icon := AIcon;
  Result.Hint := AHint;
  Result.Enabled := True;
end;

function TAtlasDesignerButton.SameAs(const AOther: TAtlasDesignerButton): Boolean;
begin
  Result := (Id = AOther.Id) and (Icon = AOther.Icon) and (Hint = AOther.Hint) and (Enabled = AOther.Enabled) and
    (Pressed = AOther.Pressed) and (Menu = AOther.Menu) and (GapBefore = AOther.GapBefore);
end;

{ TAtlasDesignerBar }

class function TAtlasDesignerBar.BaseHeight: Integer;
begin
  Result := cBaseHeight;
end;

function TAtlasDesignerBar.PartAt(X, Y: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FButtons) do
  begin
    if FRects[mIndex].Contains(Point(X, Y)) then
    begin
      Exit(2 * mIndex);
    end;
    if FButtons[mIndex].Menu and FArrows[mIndex].Contains(Point(X, Y)) then
    begin
      Exit(2 * mIndex + 1);
    end;
  end;
  Result := cPartNone;
end;

function TAtlasDesignerBar.PartHint(APart: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := ButtonOf(APart);
  if mIndex >= 0 then
  begin
    Result := FButtons[mIndex].Hint;
  end;
end;

function TAtlasDesignerBar.PartEnabled(APart: Integer): Boolean;
var
  mIndex: Integer;
begin
  mIndex := ButtonOf(APart);
  Result := (mIndex >= 0) and FButtons[mIndex].Enabled;
end;

procedure TAtlasDesignerBar.PartClicked(APart: Integer; AShift: TShiftState; X, Y: Integer);
var
  mIndex: Integer;
  mId: string;
begin
  mIndex := ButtonOf(APart);
  if (mIndex < 0) or not FButtons[mIndex].Enabled then
  begin
    Exit;
  end;
  // Kennung vorher merken: Der Aufrufer setzt im Ereignis oft neue Knöpfe.
  mId := FButtons[mIndex].Id;
  if Odd(APart) then
  begin
    if Assigned(FOnMenu) then
    begin
      FOnMenu(mId, ClientToScreen(Point(FRects[mIndex].Left, FRects[mIndex].Bottom)));
    end;
  end
  else if Assigned(FOnCommand) then
  begin
    FOnCommand(mId);
  end;
end;

procedure TAtlasDesignerBar.Paint;
var
  mIndex, mX: Integer;
begin
  Layout;
  PaintChrome(False);
  for mIndex := 0 to High(FButtons) do
  begin
    if FButtons[mIndex].GapBefore then
    begin
      mX := FRects[mIndex].Left - Scale(cSeparatorOffset);
      Canvas.Pen.Color := TColor(Colors.Line);
      Canvas.MoveTo(mX, Scale(cSeparatorInset));
      Canvas.LineTo(mX, ClientHeight - Scale(cSeparatorInset));
    end;
    DrawButton(mIndex);
  end;
end;

procedure TAtlasDesignerBar.Resize;
begin
  inherited Resize;
  Layout;
end;

procedure TAtlasDesignerBar.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited ChangeScale(M, D, isDpiChange);
  Layout;
end;

procedure TAtlasDesignerBar.Layout;
var
  mIndex, mX, mSize, mArrow: Integer;
begin
  SetLength(FRects, Length(FButtons));
  SetLength(FArrows, Length(FButtons));
  // ClientHeight holt ein Fenster; vor dem Einhängen (SetButtons in CreateBar) gibt es keine Eltern.
  if HandleAllocated then
  begin
    mSize := ClientHeight;
  end
  else
  begin
    mSize := Height;
  end;
  mSize := mSize - Scale(2);
  mArrow := Scale(10);
  mX := Scale(cIconInset);
  for mIndex := 0 to High(FButtons) do
  begin
    if FButtons[mIndex].GapBefore then
    begin
      Inc(mX, Scale(cGroupGap));
    end;
    FRects[mIndex] := Rect(mX, Scale(1), mX + IconSize + 2 * Scale(cIconInset), Scale(1) + mSize);
    mX := FRects[mIndex].Right;
    if FButtons[mIndex].Menu then
    begin
      FArrows[mIndex] := Rect(mX, Scale(1), mX + mArrow, Scale(1) + mSize);
      mX := FArrows[mIndex].Right;
    end
    else
    begin
      FArrows[mIndex] := TRect.Empty;
    end;
    Inc(mX, Scale(2));
  end;
end;

function TAtlasDesignerBar.IconSize: Integer;
begin
  Result := Scale(cIconSize);
end;

function TAtlasDesignerBar.ButtonOf(APart: Integer): Integer;
begin
  Result := -1;
  if (APart >= 0) and (APart div 2 <= High(FButtons)) then
  begin
    Result := APart div 2;
  end;
end;

procedure TAtlasDesignerBar.DrawButton(AIndex: Integer);
var
  mButton: TAtlasDesignerButton;
  mArea, mIcon: TRect;
  mBack, mFore: TColor;
  mRadius, mMid, mHalf: Integer;
  mHot: Boolean;
begin
  mButton := FButtons[AIndex];
  mArea := FRects[AIndex];
  if mButton.Menu then
  begin
    mArea.Right := FArrows[AIndex].Right;
  end;
  mHot := (Hot = 2 * AIndex) or (Hot = 2 * AIndex + 1);
  mBack := TColor(Colors.Gutter);
  mFore := TColor(Colors.Text);
  mRadius := Scale(cCornerRadius);
  Canvas.Brush.Style := bsSolid;
  if mButton.Pressed then
  begin
    mBack := TColor(Colors.AccentSoft);
    mFore := TColor(Colors.Accent);
    Canvas.Brush.Color := mBack;
    Canvas.Pen.Color := TColor(Colors.Accent);
    Canvas.RoundRect(mArea.Left + Scale(1), mArea.Top + Scale(1), mArea.Right - Scale(1), mArea.Bottom - Scale(1),
      mRadius, mRadius);
  end
  else if mHot and mButton.Enabled then
  begin
    mBack := TColor(Colors.Selection);
    Canvas.Brush.Color := mBack;
    Canvas.Pen.Color := TColor(Colors.Line);
    Canvas.RoundRect(mArea.Left + Scale(1), mArea.Top + Scale(1), mArea.Right - Scale(1), mArea.Bottom - Scale(1),
      mRadius, mRadius);
  end;
  if not mButton.Enabled then
  begin
    mFore := TColor(Colors.Muted);
  end;
  mIcon := FRects[AIndex];
  mIcon := Rect(mIcon.Left + Scale(cIconInset), mIcon.Top + (mIcon.Height - IconSize) div 2,
    mIcon.Left + Scale(cIconInset) + IconSize, mIcon.Top + (mIcon.Height - IconSize) div 2 + IconSize);
  TAtlasGlyphPainter.Draw(Canvas, mButton.Icon, mIcon, mFore, mBack, mButton.Id);
  if mButton.Menu then
  begin
    // Kleines Dreieck nach unten.
    mMid := (FArrows[AIndex].Left + FArrows[AIndex].Right) div 2;
    mHalf := Scale(cArrowHalf);
    Canvas.Brush.Color := mFore;
    Canvas.Pen.Color := mFore;
    Canvas.Polygon([Point(mMid - mHalf, FArrows[AIndex].CenterPoint.Y - Scale(1)),
      Point(mMid + mHalf, FArrows[AIndex].CenterPoint.Y - Scale(1)),
      Point(mMid, FArrows[AIndex].CenterPoint.Y + Scale(2))]);
  end;
end;

procedure TAtlasDesignerBar.ApplyColors(const AColors: TAtlasColors);
begin
  SetColors(AColors);
end;

procedure TAtlasDesignerBar.SetButtons(const AButtons: TArray<TAtlasDesignerButton>);
var
  mIndex: Integer;
  mSame: Boolean;
begin
  mSame := Length(AButtons) = Length(FButtons);
  if mSame then
  begin
    for mIndex := 0 to High(AButtons) do
    begin
      if not AButtons[mIndex].SameAs(FButtons[mIndex]) then
      begin
        mSame := False;
        Break;
      end;
    end;
  end;
  if mSame then
  begin
    Exit;
  end;
  FButtons := Copy(AButtons);
  Layout;
  SetHot(cPartNone);
  Invalidate;
end;

function TAtlasDesignerBar.ButtonRect(const AId: string): TRect;
var
  mIndex: Integer;
begin
  Layout;
  for mIndex := 0 to High(FButtons) do
  begin
    if SameText(FButtons[mIndex].Id, AId) then
    begin
      Exit(FRects[mIndex]);
    end;
  end;
  Result := TRect.Empty;
end;

function TAtlasDesignerBar.ArrowRect(const AId: string): TRect;
var
  mIndex: Integer;
begin
  Layout;
  for mIndex := 0 to High(FButtons) do
  begin
    if SameText(FButtons[mIndex].Id, AId) then
    begin
      Exit(FArrows[mIndex]);
    end;
  end;
  Result := TRect.Empty;
end;

function TAtlasDesignerBar.HintAt(AX, AY: Integer): string;
begin
  Layout;
  Result := PartHint(PartAt(AX, AY));
end;

procedure TAtlasDesignerBar.ClickAt(AX, AY: Integer);
begin
  Layout;
  PartClicked(PartAt(AX, AY), [], AX, AY);
end;

end.
