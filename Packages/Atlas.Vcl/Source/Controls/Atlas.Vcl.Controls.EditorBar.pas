/// <summary>Gemeinsamer Vorfahr der gezeichneten Editorleisten (Editorleiste, Statusleiste, Brotkrumen, #1248): Höhe
/// nach DPI, Farben, Fläche und Zeichnen an einer Stelle.</summary>
/// <remarks>
/// Gemeinsamer Vorfahr der gezeichneten Editorleisten (#1248): Editorleiste,
/// Statusleiste, Brotkrumen. Was jede von ihnen gleich braucht, steht hier
/// einmal, damit ein Fehler nicht je Kopie behoben werden muss.
/// - Höhe nur nach DPI (BaseHeight bei 96 DPI), nie nach dem Inhalt;
///   FixedHeight := False gibt die Höhe frei (Editorleiste in der
///   Brotkrumenzeile).
/// - Farben (SetColors), Fläche und Trennlinie zum Editor (PaintChrome).
/// - Hervorhebung beim Überfahren: Die Leiste fragt PartAt; ändert sich das
///   Element, setzt sie Hot, Mauszeiger (PartEnabled), Tooltip (PartHint) und
///   zeichnet neu. Das Verlassen löscht Hot. Außerhalb der Elemente gilt
///   PartHint(cPartNone), auch gleich nach dem Betreten.
/// - Klick erst beim Loslassen über dem Element (#1101): Nur wer auf einem
///   anderen Element gedrückt hat, bricht ab. Das Verlassen der Leiste
///   zwischen Drücken und Loslassen bricht nicht ab: In der IDE kommt es bei
///   jedem Klick (Mausfang, die IDE holt den Fokus in den Editor). Das
///   Loslassen nach einem Doppelklick ist kein zweiter Klick. PartClicked
///   meldet den Klick.
/// - Kontextmenü (Rechtsklick, Menütaste): WM_CONTEXTMENU behandelt die
///   Leiste selbst (ContextMenu); es geht nie an das Editorfenster der IDE
///   weiter, sonst öffnete sich dessen Menü über der Leiste.
/// - Gesperrt wird eine Leiste nur von außen (die IDE beim Schließen aller
///   Editoren). OnDisabled meldet das im Moment des Sperrens, über die VCL
///   (Enabled := False, der Aufrufer steht noch auf dem Stapel) wie an ihr
///   vorbei (EnableWindow, WM_ENABLE).
/// - DockOrder: Platz unter bzw. über dem Editor, wenn die Leiste neben dem
///   EditorPanel steht (TAtlasIdeEditorBarDock).
/// Teile sind Ganzzahlen; PartNone heißt keins. Jede Leiste legt fest, was
/// eine Zahl bedeutet.</remarks>
unit Atlas.Vcl.Controls.EditorBar;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette;

type
  TAtlasEditorBar = class(TCustomControl)
  public const
    cPartNone = -1;
  private
    FColors: TAtlasColors;
    FHot: Integer;
    FDown: Integer;
    FSkipUp: Boolean;
    FFixedHeight: Boolean;
    FOnDisabled: TProc<TObject>;
    FDockOrder: Integer;
    /// <summary>Schaltet die feste Höhe nach DPI ein bzw. aus und setzt Höhe und Grenzen sofort neu; gleicher Wert
    /// ändert nichts.</summary>
    procedure SetFixedHeight(AValue: Boolean);
    /// <summary>Mit FixedHeight Höhe und Grenzen auf BarHeight(APPI) festlegen; sonst die Grenzen lösen, damit das
    /// Elternteil die Höhe bestimmt.</summary>
    procedure FixHeight(APPI: Integer);
    /// <summary>Maus betritt die Leiste: Tooltip außerhalb der Elemente setzen; dort ändert sich Hot nicht, MouseMove
    /// setzt ihn also nicht. Meldet ein Steuerelement in der Leiste sein Betreten, bleibt der des Elements.</summary>
    procedure CMMouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    /// <summary>Maus verlässt die Leiste: Hervorhebung aufheben und HotChanged melden; ein gedrückter Knopf bleibt
    /// gedrückt, weil die IDE das Verlassen auch mitten im Klick schickt.</summary>
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    /// <summary>Ruft ContextMenu mit der Stelle (über die Tastatur ein Punkt an der Leiste, sonst die Maus) und dem
    /// Element darunter; die Nachricht geht nicht an das Editorfenster der IDE weiter.</summary>
    procedure WMContextMenu(var Message: TWMContextMenu); message WM_CONTEXTMENU;
    /// <summary>Meldet OnDisabled, wenn das Fenster an der VCL vorbei (EnableWindow) gesperrt wird.</summary>
    procedure WMEnable(var Message: TWMEnable); message WM_ENABLE;
  protected
    /// <summary>Höhe bei 96 DPI.</summary>
    class function BaseHeight: Integer; virtual;
    /// <summary>Rechnet AValue von logischen Pixeln (96 DPI) auf die aktuelle DPI um, nie kleiner als bei 96
    /// DPI.</summary>
    function Scale(AValue: Integer): Integer;
    /// <summary>Element unter dem Punkt (Client); PartNone = keins.</summary>
    function PartAt(AX, AY: Integer): Integer; virtual;
    /// <summary>Tooltip des Elements, mit cPartNone der außerhalb der Elemente; '' = keiner.</summary>
    function PartHint(APart: Integer): string; virtual;
    /// <summary>Handzeiger über dem Element?</summary>
    function PartEnabled(APart: Integer): Boolean; virtual;
    /// <summary>Klick auf das Element (beim Loslassen, linke Taste).</summary>
    procedure PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer); virtual;
    /// <summary>Kontextmenü an APoint (Client); APart ist das Element dort.</summary>
    procedure ContextMenu(const APoint: TPoint; APart: Integer); virtual;
    /// <summary>Ort des Kontextmenüs von der Tastatur (Client).</summary>
    function KeyboardMenuPoint: TPoint; virtual;
    /// <summary>Hot hat sich geändert; zeichnet neu.</summary>
    procedure HotChanged; virtual;
    /// <summary>Fläche in Gutter, Trennlinie in Line oben (ALineAtTop) bzw. unten.</summary>
    procedure PaintChrome(ALineAtTop: Boolean);
    /// <summary>Knopf mit abgerundeten Ecken und zentriertem Text in ARect (Client); APart ist das Element, das
    /// bei Hot hervorgehoben wird (nur wenn AEnabled), ohne AEnabled steht der Text gedämpft.</summary>
    procedure PaintButtonFace(const ARect: TRect; const AText: string; APart: Integer; AEnabled: Boolean);
    /// <summary>Hervorhebung von außen setzen (Inhalt geändert); zeichnet neu, wenn sie sich ändert.</summary>
    procedure SetHot(APart: Integer);
    procedure SetEnabled(Value: Boolean); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
    /// <summary>Element unter der Maus (Bedeutung bestimmt der Nachfahre); cPartNone (-1) ohne.</summary>
    property Hot: Integer read FHot;
    /// <summary>Höhe nach DPI fest (Vorgabe); False: Höhe vom Elternteil (Align).</summary>
    property FixedHeight: Boolean read FFixedHeight write SetFixedHeight;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Übernimmt die Farben AColors (etwa nach einem Themenwechsel) und zeichnet neu.</summary>
    procedure SetColors(const AColors: TAtlasColors);
    /// <summary>Höhe der Leiste bei APPI (eine Zeile).</summary>
    class function BarHeight(APPI: Integer): Integer;
    /// <summary>Farben, in denen die Leiste zeichnet; aus dem letzten SetColors.</summary>
    property Colors: TAtlasColors read FColors;
    /// <summary>Jemand sperrt die Leiste; gerufen, bevor sie gesperrt ist (VCL) bzw. sobald ihr Fenster gesperrt
    /// ist (EnableWindow).</summary>
    property OnDisabled: TProc<TObject> read FOnDisabled write FOnDisabled;
    /// <summary>Platz neben dem Editor (TAtlasIdeEditorBarDock): kleiner = näher am Editor; -1 (Vorgabe) = die
    /// Leiste steht nicht dort.</summary>
    property DockOrder: Integer read FDockOrder write FDockOrder;
  end;

implementation

uses
  System.Math,
  Vcl.Forms;

const
  /// <summary>Bildschirmauflösung, auf die sich alle Maße beziehen, und Höhe einer Leiste dort.</summary>
  cDefaultPpi = 96;
  cBaseHeight = 22;
  /// <summary>Rundung der Knopfecken (PaintButtonFace).</summary>
  cButtonRound = 4;

{ TAtlasEditorBar }

constructor TAtlasEditorBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque] - [csSetCaption];
  DoubleBuffered := True;
  TabStop := False;
  ShowHint := True;
  FColors := TAtlasColors.Light;
  FHot := cPartNone;
  FDown := cPartNone;
  FFixedHeight := True;
  FDockOrder := -1;
  // Bei 96 DPI anlegen; das Elternteil skaliert beim Einhängen auf seine DPI (ChangeScale).
  FixHeight(cDefaultPpi);
end;

procedure TAtlasEditorBar.SetFixedHeight(AValue: Boolean);
begin
  if AValue = FFixedHeight then
  begin
    Exit;
  end;
  FFixedHeight := AValue;
  FixHeight(CurrentPPI);
end;

procedure TAtlasEditorBar.SetEnabled(Value: Boolean);
begin
  // Vor dem Sperren melden: Der Aufrufer steht dann noch auf dem Stapel.
  if not Value and Enabled and Assigned(FOnDisabled) then
  begin
    FOnDisabled(Self);
  end;
  inherited SetEnabled(Value);
end;

procedure TAtlasEditorBar.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if Button <> mbLeft then
  begin
    Exit;
  end;
  FSkipUp := ssDouble in Shift;
  FDown := PartAt(X, Y);
end;

procedure TAtlasEditorBar.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mReleased: Integer;
begin
  inherited MouseUp(Button, Shift, X, Y);
  if Button <> mbLeft then
  begin
    Exit;
  end;
  if FSkipUp then
  begin
    FSkipUp := False;
    FDown := cPartNone;
    Exit;
  end;
  // Erst beim Loslassen: Die IDE holt beim Drücken den Fokus in den Editor. Ein Drücken muss die Leiste dafür nicht
  // gesehen haben; nur ein Drücken auf einem anderen Element bricht ab.
  mReleased := PartAt(X, Y);
  if (mReleased <> cPartNone) and ((FDown = cPartNone) or (FDown = mReleased)) then
  begin
    FDown := cPartNone;
    PartClicked(mReleased, Shift, X, Y);
    Exit;
  end;
  FDown := cPartNone;
end;

procedure TAtlasEditorBar.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mHot: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  mHot := PartAt(X, Y);
  if mHot = FHot then
  begin
    Exit;
  end;
  FHot := mHot;
  if (mHot <> cPartNone) and PartEnabled(mHot) then
  begin
    Cursor := crHandPoint;
  end
  else
  begin
    Cursor := crDefault;
  end;
  Application.CancelHint;
  Hint := PartHint(mHot);
  HotChanged;
end;

procedure TAtlasEditorBar.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  Constraints.MinHeight := 0;
  Constraints.MaxHeight := 0;
  inherited ChangeScale(M, D, isDpiChange);
  FixHeight(CurrentPPI);
end;

procedure TAtlasEditorBar.FixHeight(APPI: Integer);
begin
  Constraints.MinHeight := 0;
  Constraints.MaxHeight := 0;
  if not FFixedHeight then
  begin
    Exit;
  end;
  Height := BarHeight(APPI);
  Constraints.MinHeight := Height;
  Constraints.MaxHeight := Height;
end;

procedure TAtlasEditorBar.CMMouseEnter(var Message: TMessage);
begin
  inherited;
  if FHot = cPartNone then
  begin
    Hint := PartHint(cPartNone);
  end;
end;

procedure TAtlasEditorBar.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  // FDown bleibt: Das Verlassen kommt in der IDE zwischen Drücken und Loslassen jedes Klicks (siehe oben).
  if FHot = cPartNone then
  begin
    Exit;
  end;
  FHot := cPartNone;
  Hint := PartHint(cPartNone);
  HotChanged;
end;

procedure TAtlasEditorBar.WMContextMenu(var Message: TWMContextMenu);
var
  mPosition: TPoint;
begin
  // Nicht inherited: Sonst ginge das Kontextmenü an das Editorfenster der IDE weiter.
  Message.Result := 1;
  if (Message.XPos = -1) and (Message.YPos = -1) then
  begin
    mPosition := KeyboardMenuPoint;
  end
  else
  begin
    mPosition := ScreenToClient(SmallPointToPoint(Message.Pos));
  end;
  ContextMenu(mPosition, PartAt(mPosition.X, mPosition.Y));
end;

procedure TAtlasEditorBar.WMEnable(var Message: TWMEnable);
begin
  inherited;
  // An der VCL vorbei gesperrt (EnableWindow): Die VCL hält die Leiste noch für frei. Über SetEnabled kam die
  // Meldung schon; dann ist Enabled hier bereits False.
  if not Message.Enabled and Enabled and Assigned(FOnDisabled) then
  begin
    FOnDisabled(Self);
  end;
end;

class function TAtlasEditorBar.BaseHeight: Integer;
begin
  Result := cBaseHeight;
end;

function TAtlasEditorBar.Scale(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, Max(CurrentPPI, cDefaultPpi), cDefaultPpi);
end;

function TAtlasEditorBar.PartAt(AX, AY: Integer): Integer;
begin
  Result := cPartNone;
end;

function TAtlasEditorBar.PartHint(APart: Integer): string;
begin
  Result := '';
end;

function TAtlasEditorBar.PartEnabled(APart: Integer): Boolean;
begin
  Result := APart <> cPartNone;
end;

procedure TAtlasEditorBar.PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer);
begin
  // Ohne Elemente nichts zu tun.
end;

procedure TAtlasEditorBar.ContextMenu(const APoint: TPoint; APart: Integer);
begin
  // Vorgabe: kein Menü; das des Editors darf trotzdem nicht kommen (siehe WMContextMenu).
end;

function TAtlasEditorBar.KeyboardMenuPoint: TPoint;
begin
  Result := Point(0, ClientHeight);
end;

procedure TAtlasEditorBar.HotChanged;
begin
  Invalidate;
end;

procedure TAtlasEditorBar.PaintChrome(ALineAtTop: Boolean);
var
  mLine: Integer;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := TColor(FColors.Gutter);
  Canvas.FillRect(ClientRect);
  Canvas.Pen.Color := TColor(FColors.Line);
  mLine := ClientHeight - 1;
  if ALineAtTop then
  begin
    mLine := 0;
  end;
  Canvas.MoveTo(0, mLine);
  Canvas.LineTo(ClientWidth, mLine);
end;

procedure TAtlasEditorBar.PaintButtonFace(const ARect: TRect; const AText: string; APart: Integer;
  AEnabled: Boolean);
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Pen.Color := TColor(FColors.Line);
  Canvas.Brush.Color := TColor(FColors.Surface);
  if (FHot = APart) and AEnabled then
  begin
    Canvas.Brush.Color := TColor(FColors.AccentSoft);
  end;
  Canvas.RoundRect(ARect.Left, ARect.Top, ARect.Right, ARect.Bottom, Scale(cButtonRound), Scale(cButtonRound));
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Color := TColor(FColors.Text);
  if not AEnabled then
  begin
    Canvas.Font.Color := TColor(FColors.Muted);
  end;
  Canvas.TextOut(ARect.Left + (ARect.Width - Canvas.TextWidth(AText)) div 2,
    ARect.Top + (ARect.Height - Canvas.TextHeight(AText)) div 2, AText);
end;

procedure TAtlasEditorBar.SetHot(APart: Integer);
begin
  if APart = FHot then
  begin
    Exit;
  end;
  FHot := APart;
  HotChanged;
end;

procedure TAtlasEditorBar.SetColors(const AColors: TAtlasColors);
begin
  FColors := AColors;
  Invalidate;
end;

class function TAtlasEditorBar.BarHeight(APPI: Integer): Integer;
begin
  Result := MulDiv(BaseHeight, Max(APPI, cDefaultPpi), cDefaultPpi);
end;

end.
