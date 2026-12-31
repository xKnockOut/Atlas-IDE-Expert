/// <summary>Bausteine für „Seite anpassen“: gezeichnete Leisten, Griffe und Werkzeuge der Bereiche.</summary>
/// <remarks>
/// Bausteine für „Seite anpassen“ (#767), ohne Open Tools API:
/// - IAtlasWelcomeArrangeSource: was die IDE-Schicht anbietet (Layouts,
///   Katalog der Bereiche, Ein- und Ausblenden über die Einstellungen,
///   Speichern). Die Tafel ruft sie über die Nachrichtenschleife, weil ein
///   Aufruf die Tafel neu aufbaut und damit das klickende Element freigeben
///   kann.
/// - TAtlasArrangeStrip: gezeichnete Leiste aus Knöpfen und Chips mit Hover,
///   Klick und Ziehen; daraus die Leiste im Kopf (Stift „Seite anpassen“,
///   Layout-Umschalter, Spalten, „Bereich hinzufügen“, „Zurücksetzen“) und die
///   Leiste „Ausgeblendet“ am Ende.
/// - TAtlasWelcomeGrip: Griff in der Titelzeile eines Bereichs; fokussierbar
///   (Tab), Strg+Pfeiltasten verschieben, Ziehen mit der Maus.
/// - TAtlasWelcomeSectionTools: Breite (ein-/zweispaltig) und Auge rechts in
///   der Titelzeile.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.Arrange;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Page.Contract;

type
  TAtlasWelcomeCatalogEntry = Atlas.IDE.Welcome.Page.Contract.Sources.TAtlasWelcomeCatalogEntry;

{$SCOPEDENUMS ON}
  /// <summary>Teile der gezeichneten Leisten.</summary>
  TAtlasArrangePartKind = (Text, Edit, Layout, Column, Add, Reset, Hidden);
{$SCOPEDENUMS OFF}

  TAtlasArrangePart = record
    Kind: TAtlasArrangePartKind;
    /// <summary>Spalte (Column) bzw. Kennung des Bereichs (Hidden).</summary>
    Value: string;
    Caption: string;
    Hint: string;
    /// <summary>Aktiv dargestellt (z. B. gewählte Spaltenzahl, „Fertig“).</summary>
    Down: Boolean;
    Rect: TRect;
    /// <summary>Teil der Leiste mit Art, Wert, Text, Hinweis und gedrücktem Zustand; die Lage rechnet
    /// Measure.</summary>
    class function Create(AKind: TAtlasArrangePartKind; const AValue, ACaption, AHint: string;
      ADown: Boolean): TAtlasArrangePart; static;
  end;

  TAtlasArrangePartEvent = reference to procedure(const APart: TAtlasArrangePart);

  /// <summary>Gezeichnete Leiste aus Knöpfen; Text-Teile sind nur Beschriftung.</summary>
  TAtlasArrangeStrip = class(TAtlasWelcomeCanvas)
  public const
    cPartHeight = 22;
    cPartPadding = 8;
    cPartGap = 6;
    /// <summary>So viele Pixel Bewegung mit gedrückter Taste machen aus dem Klick ein Ziehen.</summary>
    cDragDistance = 5;
  private
    FParts: TArray<TAtlasArrangePart>;
    FHot: Integer;
    FPressed: Integer;
    FPressPoint: TPoint;
    FDragging: Boolean;
    FOnClick: TAtlasArrangePartEvent;
    FOnDragStart: TAtlasArrangePartEvent;
    FOnDragMove: TProc<TPoint>;
    FOnDragEnd: TProc<Boolean>;
    /// <summary>Legt die Teile von links nach rechts an; was nicht mehr passt, beginnt eine neue Zeile.</summary>
    procedure Measure;
    /// <summary>Stelle des klickbaren Teils unter AX, AY; -1 ohne.</summary>
    function PartAt(AX, AY: Integer): Integer;
    /// <summary>Maus verlässt die Leiste: Hervorhebung entfernen.</summary>
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Setzt die Teile der Leiste, misst sie neu und zeichnet.</summary>
    procedure SetParts(const AParts: TArray<TAtlasArrangePart>);
    /// <summary>Stelle des ersten Teils der Art AKind mit dem Wert AValue ('' = beliebig); -1 ohne.</summary>
    function IndexOf(AKind: TAtlasArrangePartKind; const AValue: string): Integer;
    /// <summary>Wie ein Klick auf Teil AIndex (auch für Tests).</summary>
    procedure ClickPart(AIndex: Integer);
    /// <summary>Höhe für die Teile bei der aktuellen Breite (Umbruch in Zeilen).</summary>
    function PreferredHeight: Integer;
    /// <summary>Teile der Leiste.</summary>
    property Parts: TArray<TAtlasArrangePart> read FParts;
    /// <summary>Klick auf einen Teil.</summary>
    property OnPartClick: TAtlasArrangePartEvent read FOnClick write FOnClick;
    /// <summary>Ziehen eines Hidden-Teils beginnt; danach OnDragMove (Bildschirm) und OnDragEnd (abgelegt?).
    /// </summary>
    property OnDragStart: TAtlasArrangePartEvent read FOnDragStart write FOnDragStart;
    /// <summary>Ziehen eines Chips: Mauslage auf dem Bildschirm.</summary>
    property OnDragMove: TProc<TPoint> read FOnDragMove write FOnDragMove;
    /// <summary>Ende des Ziehens; True beim Ablegen.</summary>
    property OnDragEnd: TProc<Boolean> read FOnDragEnd write FOnDragEnd;
  end;

  TAtlasWelcomeMoveEvent = reference to function(const AId: string; ADirection: TAtlasWelcomeMove): Boolean;

  /// <summary>Griff eines Bereichs im Bearbeitungsmodus: Tab erreicht ihn, Strg+Pfeiltasten verschieben,
  /// Ziehen mit der Maus (Escape bricht ab).</summary>
  TAtlasWelcomeGrip = class(TAtlasWelcomeKeyControl)
  public const
    cGripWidth = 16;
  private
    FSectionId: string;
    FPressed: Boolean;
    FDragging: Boolean;
    FPressPoint: TPoint;
    FOnMove: TAtlasWelcomeMoveEvent;
    FOnDragStart: TProc<string>;
    FOnDragMove: TProc<TPoint>;
    FOnDragEnd: TProc<Boolean>;
    /// <summary>Will die Pfeiltasten selbst bekommen.</summary>
    procedure WMGetDlgCode(var Message: TWMGetDlgCode); message WM_GETDLGCODE;
    /// <summary>Beendet das Ziehen; ADrop: an der Einfügelinie ablegen.</summary>
    procedure EndDrag(ADrop: Boolean);
  protected
    procedure Paint; override;
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    function HandleKey(AKey: Word; AShift: TShiftState): Boolean; override;
    /// <summary>Kennung des Bereichs, den der Griff bewegt.</summary>
    property SectionId: string read FSectionId write FSectionId;
    /// <summary>Zieht gerade; nicht „Dragging“, das verdeckte TControl.Dragging (W1009).</summary>
    property IsDragging: Boolean read FDragging;
    /// <summary>Verschieben mit den Pfeiltasten.</summary>
    property OnMove: TAtlasWelcomeMoveEvent read FOnMove write FOnMove;
    /// <summary>Beginn des Ziehens mit der Kennung des Bereichs.</summary>
    property OnDragStart: TProc<string> read FOnDragStart write FOnDragStart;
    /// <summary>Ziehen: Mauslage auf dem Bildschirm.</summary>
    property OnDragMove: TProc<TPoint> read FOnDragMove write FOnDragMove;
    /// <summary>Ende des Ziehens; True beim Ablegen.</summary>
    property OnDragEnd: TProc<Boolean> read FOnDragEnd write FOnDragEnd;
  end;

{$SCOPEDENUMS ON}
  TAtlasWelcomeTool = (None, Width, Eye);
{$SCOPEDENUMS OFF}

  /// <summary>Breite und Auge rechts in der Titelzeile.</summary>
  TAtlasWelcomeSectionTools = class(TCustomControl)
  public const
    cToolWidth = 22;
  private
    FSectionId: string;
    FWide: Boolean;
    FHot: TAtlasWelcomeTool;
    FOnTool: TProc<string, TAtlasWelcomeTool>;
    /// <summary>Werkzeug unter der X-Lage AX: links Breite, rechts Auge; None außerhalb.</summary>
    function ToolAt(AX: Integer): TAtlasWelcomeTool;
    /// <summary>Maus verlässt die Werkzeuge: Hervorhebung entfernen.</summary>
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    procedure Paint; override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Wie ein Klick auf das Werkzeug (auch für Tests).</summary>
    procedure Click(ATool: TAtlasWelcomeTool); reintroduce;
    /// <summary>Kennung des Bereichs, zu dem die Werkzeuge gehören.</summary>
    property SectionId: string read FSectionId write FSectionId;
    /// <summary>Bereich zweispaltig? Bestimmt das Symbol der Breite.</summary>
    property Wide: Boolean read FWide write FWide;
    /// <summary>Klick auf ein Werkzeug mit der Kennung des Bereichs.</summary>
    property OnTool: TProc<string, TAtlasWelcomeTool> read FOnTool write FOnTool;
  end;

implementation

uses
  Vcl.Forms,
  Vcl.Themes,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Vcl.Controls.Helpers,
  Atlas.IDE.Welcome.Page.Hosting.Texts,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Rand der Leiste über und unter den Knöpfen zusammen (logische Pixel bei 96 dpi).</summary>
  cStripBorder = 8;
  /// <summary>Radius der Ecken der Knöpfe.</summary>
  cPartRadius = 6;
  /// <summary>Abstand der Knöpfe zum Rand der Leiste.</summary>
  cStripMargin = 4;
  /// <summary>Punkte des Griffs (⠿): Spalten und Zeilen, je ein Punkt Abstand dazwischen.</summary>
  cGripColumns = 2;
  cGripRows = 3;
  /// <summary>Größe des Symbols für die Breite und das Auge.</summary>
  cToolSymbolSize = 12;
  /// <summary>Das Auge ist so hoch wie ein Drittel (nach oben und unten) seiner Breite.</summary>
  cEyeHeightDivisor = 3;

{ TAtlasArrangePart }

class function TAtlasArrangePart.Create(AKind: TAtlasArrangePartKind; const AValue, ACaption, AHint: string;
  ADown: Boolean): TAtlasArrangePart;
begin
  Result.Kind := AKind;
  Result.Value := AValue;
  Result.Caption := ACaption;
  Result.Hint := AHint;
  Result.Down := ADown;
  Result.Rect := TRect.Empty;
end;

{ TAtlasArrangeStrip }

constructor TAtlasArrangeStrip.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FHot := -1;
  FPressed := -1;
  ShowHint := True;
  Height := ScaleValue(cPartHeight) + ScaleValue(cStripBorder);
end;

procedure TAtlasArrangeStrip.Paint;
var
  mIndex, mRadius: Integer;
  mPart: TAtlasArrangePart;
  mTextColor, mMutedColor, mLineColor, mAccentColor, mAccentText: TColor;
begin
  inherited;
  Measure;
  mTextColor := TAtlasUiTheme.SystemColor(Self, clWindowText);
  mMutedColor := TAtlasUiTheme.SystemColor(Self, clGrayText);
  mLineColor := TAtlasUiTheme.SystemColor(Self, clBtnShadow);
  mAccentColor := TAtlasUiTheme.SystemColor(Self, clHighlight);
  mAccentText := TAtlasUiTheme.SystemColor(Self, clHighlightText);
  mRadius := ScaleValue(cPartRadius);
  Canvas.Font := Font;
  for mIndex := 0 to High(FParts) do
  begin
    mPart := FParts[mIndex];
    Canvas.Brush.Style := bsClear;
    if mPart.Kind = TAtlasArrangePartKind.Text then
    begin
      Canvas.Font.Color := mMutedColor;
      Canvas.TextOut(mPart.Rect.Left, mPart.Rect.Top + (mPart.Rect.Height - Canvas.TextHeight(mPart.Caption)) div 2,
        mPart.Caption);
      Continue;
    end;
    if mPart.Down then
    begin
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := mAccentColor;
      Canvas.Pen.Color := mAccentColor;
      Canvas.Font.Color := mAccentText;
    end
    else
    begin
      if mIndex = FHot then
      begin
        Canvas.Pen.Color := mAccentColor;
      end
      else
      begin
        Canvas.Pen.Color := mLineColor;
      end;
      Canvas.Font.Color := mTextColor;
    end;
    Canvas.RoundRect(mPart.Rect.Left, mPart.Rect.Top, mPart.Rect.Right, mPart.Rect.Bottom, mRadius, mRadius);
    Canvas.Brush.Style := bsClear;
    Canvas.TextOut(mPart.Rect.Left + (mPart.Rect.Width - Canvas.TextWidth(mPart.Caption)) div 2,
      mPart.Rect.Top + (mPart.Rect.Height - Canvas.TextHeight(mPart.Caption)) div 2, mPart.Caption);
  end;
end;

procedure TAtlasArrangeStrip.Resize;
begin
  inherited;
  if HandleAllocated then
  begin
    Measure;
  end;
end;

procedure TAtlasArrangeStrip.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if Button <> mbLeft then
  begin
    Exit;
  end;
  FPressed := PartAt(X, Y);
  FPressPoint := Point(X, Y);
  FDragging := False;
end;

procedure TAtlasArrangeStrip.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mHot: Integer;
begin
  inherited;
  if (FPressed >= 0) and (ssLeft in Shift) then
  begin
    // Nur ausgeblendete Bereiche lassen sich auf die Seite ziehen.
    if not FDragging and (FParts[FPressed].Kind = TAtlasArrangePartKind.Hidden) and
      ((Abs(X - FPressPoint.X) > ScaleValue(cDragDistance)) or
        (Abs(Y - FPressPoint.Y) > ScaleValue(cDragDistance))) then
    begin
      FDragging := True;
      Screen.Cursor := crDrag;
      if Assigned(FOnDragStart) then
      begin
        FOnDragStart(FParts[FPressed]);
      end;
    end;
    if FDragging and Assigned(FOnDragMove) then
    begin
      FOnDragMove(ClientToScreen(Point(X, Y)));
    end;
    Exit;
  end;
  mHot := PartAt(X, Y);
  if mHot <> FHot then
  begin
    FHot := mHot;
    Hint := '';
    if mHot >= 0 then
    begin
      Hint := FParts[mHot].Hint;
    end;
    Application.CancelHint;
    Invalidate;
  end;
end;

procedure TAtlasArrangeStrip.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mPressed: Integer;
  mDragging: Boolean;
begin
  inherited;
  if Button <> mbLeft then
  begin
    Exit;
  end;
  mPressed := FPressed;
  mDragging := FDragging;
  FPressed := -1;
  FDragging := False;
  if mDragging then
  begin
    Screen.Cursor := crDefault;
    if Assigned(FOnDragEnd) then
    begin
      FOnDragEnd(not PtInRect(ClientRect, Point(X, Y)));
    end;
    Exit;
  end;
  if (mPressed >= 0) and (mPressed = PartAt(X, Y)) then
  begin
    ClickPart(mPressed);
  end;
end;

procedure TAtlasArrangeStrip.Measure;
var
  mIndex, X, Y, W, mLine, mPad, mGap, mMargin: Integer;
begin
  // Teile von links nach rechts; was nicht mehr passt, beginnt eine neue Zeile.
  Canvas.Font := Font;
  mLine := ScaleValue(cPartHeight);
  mPad := ScaleValue(cPartPadding);
  mGap := ScaleValue(cPartGap);
  mMargin := ScaleValue(cStripMargin);
  X := mMargin + mGap;
  Y := mMargin;
  for mIndex := 0 to High(FParts) do
  begin
    W := Canvas.TextWidth(FParts[mIndex].Caption);
    if FParts[mIndex].Kind <> TAtlasArrangePartKind.Text then
    begin
      Inc(W, 2 * mPad);
    end;
    if (X + W > ClientWidth - mGap) and (X > mMargin + mGap) then
    begin
      X := mMargin + mGap;
      Inc(Y, mLine + mMargin);
    end;
    FParts[mIndex].Rect := TRect.Create(X, Y, X + W, Y + mLine);
    Inc(X, W + mGap);
  end;
end;

function TAtlasArrangeStrip.PartAt(AX, AY: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FParts) do
  begin
    if (FParts[mIndex].Kind <> TAtlasArrangePartKind.Text) and FParts[mIndex].Rect.Contains(Point(AX, AY)) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

procedure TAtlasArrangeStrip.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  TAtlasControls.ClearHot(Self, FHot);
end;

procedure TAtlasArrangeStrip.SetParts(const AParts: TArray<TAtlasArrangePart>);
begin
  FParts := Copy(AParts);
  FHot := -1;
  FPressed := -1;
  FDragging := False;
  if HandleAllocated then
  begin
    Measure;
  end;
  Invalidate;
end;

function TAtlasArrangeStrip.IndexOf(AKind: TAtlasArrangePartKind; const AValue: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FParts) do
  begin
    if (FParts[mIndex].Kind = AKind) and ((AValue = '') or SameText(FParts[mIndex].Value, AValue)) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

procedure TAtlasArrangeStrip.ClickPart(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(FParts)) or (FParts[AIndex].Kind = TAtlasArrangePartKind.Text) then
  begin
    Exit;
  end;
  if Assigned(FOnClick) then
    try
      FOnClick(FParts[AIndex]);
    except
      on E: Exception do
        TAtlasGuard.Report(TAtlasFeature.WelcomePage, E);
    end;
end;

function TAtlasArrangeStrip.PreferredHeight: Integer;
var
  mPart: TAtlasArrangePart;
begin
  Result := ScaleValue(cPartHeight + cStripBorder);
  if not HandleAllocated then
  begin
    Exit;
  end;
  Measure;
  for mPart in FParts do
  begin
    if mPart.Rect.Bottom + ScaleValue(cStripMargin) > Result then
    begin
      Result := mPart.Rect.Bottom + ScaleValue(cStripMargin);
    end;
  end;
end;

{ TAtlasWelcomeGrip }

constructor TAtlasWelcomeGrip.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  TabStop := True;
  ParentColor := True;
  Width := ScaleValue(cGripWidth);
  Cursor := crSizeAll;
  ShowHint := True;
  Hint := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeGrip);
end;

procedure TAtlasWelcomeGrip.Paint;
var
  mRow, mColumn, mSize, mLeft, mTop: Integer;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := TAtlasWelcomeCanvas.BackgroundOf(Self);
  Canvas.FillRect(ClientRect);
  // Sechs Punkte wie ein Griff (⠿).
  mSize := ScaleValue(2);
  mLeft := (ClientWidth - (2 * cGripColumns - 1) * mSize) div 2;
  mTop := (ClientHeight - (2 * cGripRows - 1) * mSize) div 2;
  if Focused then
  begin
    Canvas.Brush.Color := TAtlasUiTheme.SystemColor(Self, clHighlight);
  end
  else
  begin
    Canvas.Brush.Color := TAtlasUiTheme.SystemColor(Self, clGrayText);
  end;
  for mRow := 0 to cGripRows - 1 do
  begin
    for mColumn := 0 to cGripColumns - 1 do
    begin
      Canvas.FillRect(TRect.Create(mLeft + mColumn * 2 * mSize, mTop + mRow * 2 * mSize,
        mLeft + mColumn * 2 * mSize + mSize, mTop + mRow * 2 * mSize + mSize));
    end;
  end;
  if Focused then
  begin
    Canvas.DrawFocusRect(ClientRect);
  end;
end;

procedure TAtlasWelcomeGrip.DoEnter;
begin
  inherited;
  Invalidate;
end;

procedure TAtlasWelcomeGrip.DoExit;
begin
  inherited;
  Invalidate;
end;

procedure TAtlasWelcomeGrip.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if Button <> mbLeft then
  begin
    Exit;
  end;
  if CanFocus and (GetParentForm(Self) <> nil) and GetParentForm(Self).Visible then
  begin
    SetFocus;
  end;
  FPressed := True;
  FDragging := False;
  FPressPoint := Point(X, Y);
end;

procedure TAtlasWelcomeGrip.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if not FPressed or not (ssLeft in Shift) then
  begin
    Exit;
  end;
  if not FDragging and ((Abs(X - FPressPoint.X) > ScaleValue(TAtlasArrangeStrip.cDragDistance)) or
    (Abs(Y - FPressPoint.Y) > ScaleValue(TAtlasArrangeStrip.cDragDistance))) then
  begin
    FDragging := True;
    if Assigned(FOnDragStart) then
    begin
      FOnDragStart(FSectionId);
    end;
  end;
  if FDragging and Assigned(FOnDragMove) then
  begin
    FOnDragMove(ClientToScreen(Point(X, Y)));
  end;
end;

procedure TAtlasWelcomeGrip.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if Button = mbLeft then
  begin
    EndDrag(True);
  end;
end;

procedure TAtlasWelcomeGrip.WMGetDlgCode(var Message: TWMGetDlgCode);
begin
  inherited;
  Message.Result := Message.Result or DLGC_WANTARROWS;
end;

procedure TAtlasWelcomeGrip.EndDrag(ADrop: Boolean);
var
  mWas: Boolean;
begin
  mWas := FDragging;
  FPressed := False;
  FDragging := False;
  if MouseCapture then
  begin
    MouseCapture := False;
  end;
  if mWas and Assigned(FOnDragEnd) then
  begin
    FOnDragEnd(ADrop);
  end;
end;

function TAtlasWelcomeGrip.HandleKey(AKey: Word; AShift: TShiftState): Boolean;
var
  mDirection: TAtlasWelcomeMove;
begin
  Result := False;
  if (AKey = VK_ESCAPE) and FDragging then
  begin
    EndDrag(False);
    Exit(True);
  end;
  if not (ssCtrl in AShift) or (ssAlt in AShift) or not Assigned(FOnMove) then
  begin
    Exit;
  end;
  case AKey of
    VK_UP:
      mDirection := TAtlasWelcomeMove.Up;
    VK_DOWN:
      mDirection := TAtlasWelcomeMove.Down;
    VK_LEFT:
      mDirection := TAtlasWelcomeMove.Left;
    VK_RIGHT:
      mDirection := TAtlasWelcomeMove.Right;
  else
    Exit;
  end;
  try
    FOnMove(FSectionId, mDirection);
  except
    // Keine Exception an die IDE (#493).
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.WelcomePage, E);
  end;
  // Auch am Rand verarbeitet: Strg+Pfeil soll dann nicht den Fokus wandern lassen.
  Result := True;
end;

{ TAtlasWelcomeSectionTools }

constructor TAtlasWelcomeSectionTools.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ParentColor := True;
  Width := 2 * cToolWidth;
  ShowHint := True;
end;

procedure TAtlasWelcomeSectionTools.Paint;
var
  mHalf, mSize, mMid, mLeft, mTop: Integer;
  mArea: TRect;
  mColor_: TColor;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := TAtlasWelcomeCanvas.BackgroundOf(Self);
  Canvas.FillRect(ClientRect);
  mHalf := ClientWidth div 2;
  mSize := ScaleValue(cToolSymbolSize);
  // Breite: ein bzw. zwei Rechtecke nebeneinander; gefüllt, was der Bereich gerade belegt.
  if FHot = TAtlasWelcomeTool.Width then
  begin
    mColor_ := TAtlasUiTheme.SystemColor(Self, clHighlight);
  end
  else
  begin
    mColor_ := TAtlasUiTheme.SystemColor(Self, clWindowText);
  end;
  Canvas.Pen.Color := mColor_;
  Canvas.Brush.Color := mColor_;
  mLeft := (mHalf - mSize) div 2;
  mTop := (ClientHeight - mSize div 2) div 2;
  mArea := TRect.Create(mLeft, mTop, mLeft + mSize div 2 - ScaleValue(1), mTop + mSize div 2);
  Canvas.FillRect(mArea);
  mArea.Offset(mSize div 2 + ScaleValue(1), 0);
  if FWide then
  begin
    Canvas.FillRect(mArea);
  end
  else
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Rectangle(mArea);
  end;
  // Auge: Ellipse mit Pupille.
  if FHot = TAtlasWelcomeTool.Eye then
  begin
    mColor_ := TAtlasUiTheme.SystemColor(Self, clHighlight);
  end
  else
  begin
    mColor_ := TAtlasUiTheme.SystemColor(Self, clWindowText);
  end;
  Canvas.Pen.Color := mColor_;
  Canvas.Brush.Style := bsClear;
  mMid := mHalf + mHalf div 2;
  mTop := ClientHeight div 2;
  Canvas.Ellipse(mMid - mSize div 2, mTop - mSize div cEyeHeightDivisor, mMid + mSize div 2,
    mTop + mSize div cEyeHeightDivisor);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := mColor_;
  Canvas.Ellipse(mMid - ScaleValue(2), mTop - ScaleValue(2), mMid + ScaleValue(2), mTop + ScaleValue(2));
end;

procedure TAtlasWelcomeSectionTools.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mHot: TAtlasWelcomeTool;
begin
  inherited;
  mHot := ToolAt(X);
  if mHot = FHot then
  begin
    Exit;
  end;
  FHot := mHot;
  case mHot of
    TAtlasWelcomeTool.Width:
      if FWide then
      begin
        Hint := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeNarrow);
      end
      else
      begin
        Hint := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeWide);
      end;
    TAtlasWelcomeTool.Eye:
      Hint := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeEye);
  else
    Hint := '';
  end;
  Application.CancelHint;
  Invalidate;
end;

procedure TAtlasWelcomeSectionTools.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if Button = mbLeft then
  begin
    Click(ToolAt(X));
  end;
end;

function TAtlasWelcomeSectionTools.ToolAt(AX: Integer): TAtlasWelcomeTool;
begin
  if (AX < 0) or (AX >= ClientWidth) then
  begin
    Result := TAtlasWelcomeTool.None;
  end
  else if AX < ClientWidth div 2 then
  begin
    Result := TAtlasWelcomeTool.Width;
  end
  else
  begin
    Result := TAtlasWelcomeTool.Eye;
  end;
end;

procedure TAtlasWelcomeSectionTools.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  if FHot <> TAtlasWelcomeTool.None then
  begin
    FHot := TAtlasWelcomeTool.None;
    Invalidate;
  end;
end;

procedure TAtlasWelcomeSectionTools.Click(ATool: TAtlasWelcomeTool);
begin
  if (ATool = TAtlasWelcomeTool.None) or not Assigned(FOnTool) then
  begin
    Exit;
  end;
  try
    FOnTool(FSectionId, ATool);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.WelcomePage, E);
  end;
end;

end.
