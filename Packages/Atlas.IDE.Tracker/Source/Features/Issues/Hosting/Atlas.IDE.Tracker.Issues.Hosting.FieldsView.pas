/// <summary>Feldleiste im Fenster „Atlas-Issue“ (#2434): Raster aus Name und Wert, ein Klick öffnet die
/// Auswahl.</summary>
/// <remarks>
/// Im Reiter „Details“, reine VCL:
///   Priorität          Version            Name klein und gedämpft
///   ■ Hoch         v   Keine          v   Farbfeld und Wert; leer kursiv und gedämpft; Pfeil = änderbar
///   Aufwand
///   3h             #                      Schloss = nur lesen, der Tooltip nennt den Grund
///   Der Tracker hat den Wert abgelehnt.   Meldung in der Fehlerfarbe
/// Ist der Wert genau eine Person, steht vor ihm ihr Kreis mit Bild bzw. Initialen (#2455), so hoch wie die Zeile; bei
/// ausgeschalteten Bildern (issues.avatars) nur der Name. Trifft ein Bild ein, zeichnen sich die Zellen nur neu.
/// Tab geht von Feld zu Feld, Enter, Leertaste oder Klick öffnen die Auswahl (TAtlasIssueFieldPopup) links daneben.
/// Die Leiste rechnet ihre Höhe aus der Breite (Spalten ab 160 logischen Pixeln) und liegt damit in jeder Fläche, die
/// nur die Breite vorgibt; wo, bestimmt TAtlasIssueFieldsPlace.
/// Eine Auswahl öffnet nur zum zuletzt angeklickten Feld und nicht mehr, wenn sie inzwischen zu ist: Werte und
/// Suchtreffer kommen oft erst danach an. Antworten gehen mit einer Nachricht an die Leiste
/// (cWM_ATLAS_ISSUE_FIELD_CLOSED) erst nach der Taste bzw. dem Klick an die Steuerung, weil die einen Dialog öffnen
/// darf. Dieselbe Nachricht beendet die Sperre des Felds, dessen Auswahl der Klick gerade geschlossen hat; sonst
/// öffnete er sie gleich wieder.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.FieldsView;

interface

uses
  Winapi.Messages,
  System.Types,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract.FieldsView,
  Atlas.IDE.Tracker.Issues.Hosting.FieldPopup;

const
  /// <summary>Eine Auswahl wurde geschlossen: Antwort zustellen, Klicks auf ihr Feld wieder annehmen.</summary>
  cWM_ATLAS_ISSUE_FIELD_CLOSED = WM_APP + 2434;

type
  /// <summary>Rechnet das Raster der Leiste, alles in Gerätepixeln.</summary>
  TAtlasIssueFieldsGrid = class
  public
    /// <summary>Spalten, die mit mindestens AColumnWidth in AWidth passen; mindestens eine.</summary>
    class function Columns(AWidth, AColumnWidth: Integer): Integer; static;
    /// <summary>Breite einer von AColumns Spalten mit AGap Abstand.</summary>
    class function CellWidth(AWidth, AColumns, AGap: Integer): Integer; static;
    /// <summary>Flächen der Zellen mit den Höhen AHeights, zeilenweise; in einer Zeile zählt die höchste.</summary>
    class function Rects(AWidth, AColumns, AGap: Integer; const AHeights: TArray<Integer>): TArray<TRect>; static;
    /// <summary>Unterkante der Zellen; 0 ohne.</summary>
    class function Height(const ARects: TArray<TRect>): Integer; static;
  end;

  /// <summary>Ein Feld der Leiste: Name über dem Wert, darunter eine Meldung.</summary>
  TAtlasIssueFieldCell = class(TCustomControl)
  private
    FRow: TAtlasIssueFieldRow;
    FColors: TAtlasColors;
    FFill: TAtlasColor;
    /// <summary>Maus über der Zelle.</summary>
    FHot: Boolean;
    FOpened: Boolean;
    FBlocked: Boolean;
    /// <summary>Der laufende Klick schloss die Auswahl dieses Felds und zählt nicht.</summary>
    FSkipClick: Boolean;
    /// <summary>Höhen der Teile aus Measure.</summary>
    FNameHeight: Integer;
    FValueHeight: Integer;
    FProblemHeight: Integer;
    FOnOpen: TNotifyEvent;
    /// <summary>Schreibzugriff für Opened.</summary>
    procedure SetOpened(AValue: Boolean);
    /// <summary>OnOpen melden, wenn das Feld änderbar ist.</summary>
    procedure OpenField;
    /// <summary>Schriftgrad des Namens.</summary>
    function NameFontHeight: Integer;
    /// <summary>Pfeil (änderbar) bzw. Schloss (nur lesen) in AMark zeichnen.</summary>
    procedure PaintMark(ACanvas: TCanvas; const AMark: TRect);
    /// <summary>Maus kommt: hervorheben.</summary>
    procedure CMMouseEnter(var AMessage: TMessage); message CM_MOUSEENTER;
    /// <summary>Maus geht: nicht mehr hervorheben.</summary>
    procedure CMMouseLeave(var AMessage: TMessage); message CM_MOUSELEAVE;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure Click; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure DoEnter; override;
    procedure DoExit; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Feld ARow zeigen.</summary>
    procedure ShowRow(const ARow: TAtlasIssueFieldRow);
    /// <summary>Farben und Füllfarbe setzen.</summary>
    procedure ApplyColors(const AColors: TAtlasColors; AFill: TAtlasColor);
    /// <summary>Nötige Höhe bei der Breite AWidth, mit der Schrift der Zelle auf ACanvas gemessen.</summary>
    function Measure(ACanvas: TCanvas; AWidth: Integer): Integer;
    /// <summary>Farbfeld, Kreis der Person, Wert und Pfeil bzw. Schloss in ARect zeichnen.</summary>
    procedure PaintValue(ACanvas: TCanvas; const ARect: TRect);
    /// <summary>Änderbar: weder gesperrt noch gerade geschrieben.</summary>
    function Openable: Boolean;
    /// <summary>Gezeigtes Feld.</summary>
    property Row: TAtlasIssueFieldRow read FRow;
    /// <summary>Die Auswahl dieses Felds ist offen: Zelle bleibt hervorgehoben.</summary>
    property Opened: Boolean read FOpened write SetOpened;
    /// <summary>Den nächsten Klick übergehen: Er hat gerade die Auswahl dieses Felds geschlossen.</summary>
    property Blocked: Boolean read FBlocked write FBlocked;
    /// <summary>Klick, Enter oder Leertaste auf einem änderbaren Feld.</summary>
    property OnOpen: TNotifyEvent read FOnOpen write FOnOpen;
    /// <summary>„Name: Wert“ für Vorleseprogramme; gezeichnet wird aus Row.</summary>
    property Caption;
  end;

  /// <summary>Feldleiste: Raster der Felder oder ein Hinweis, dazu die Auswahl zu einem Feld.</summary>
  TAtlasIssueFieldsBar = class(TCustomControl, IAtlasIssueFieldsView)
  private
    /// <summary>Alle je gebrauchten Zellen; ab FCount verborgen.</summary>
    FCells: TArray<TAtlasIssueFieldCell>;
    FCount: Integer;
    FNote: TLabel;
    /// <summary>Offene Auswahl; nil ohne.</summary>
    FPopup: TAtlasIssueFieldPopup;
    FEvents: TAtlasIssueFieldsEvents;
    /// <summary>Antwort bis zur Nachricht; ohne Feld keine.</summary>
    FAnswer: TAtlasIssueFieldAnswer;
    /// <summary>Zuletzt angeklicktes Feld; '' vor dem ersten Klick.</summary>
    FRequested: string;
    /// <summary>Die Auswahl zum letzten Klick ist wieder zu; was noch ankommt, ist zu spät.</summary>
    FStale: Boolean;
    FColors: TAtlasColors;
    FFill: TAtlasColor;
    FArranging: Boolean;
    FOnChanged: TNotifyEvent;
    /// <summary>Zeilen ARows und Hinweis ANote zeigen.</summary>
    procedure ShowContent(const ARows: TArray<TAtlasIssueFieldRow>; const ANote: string);
    /// <summary>Zellen und Hinweis ablegen, Höhe der Leiste setzen.</summary>
    procedure Arrange;
    /// <summary>Zellen ablegen und deren Gesamthöhe liefern.</summary>
    function ArrangeCells: Integer;
    /// <summary>Gezeigte Zelle zum Feld AFieldId; nil ohne.</summary>
    function CellOf(const AFieldId: string): TAtlasIssueFieldCell;
    /// <summary>Zelle zur offenen Auswahl hervorheben, die übrigen nicht.</summary>
    procedure MarkOpened;
    /// <summary>Zelle geöffnet: Wunsch an die Steuerung.</summary>
    procedure CellOpen(Sender: TObject);
    /// <summary>Der Benutzer hat die Auswahl geschlossen.</summary>
    procedure PopupClosed(AFocus: Boolean);
    /// <summary>Antwort der Auswahl bis zur Nachricht merken.</summary>
    procedure PopupAnswer(AAnswer: TAtlasIssueFieldAnswer);
    /// <summary>Lesezugriff für Cells.</summary>
    function GetCells: TArray<TAtlasIssueFieldCell>;
    /// <summary>Nach dem Schließen einer Auswahl: Antwort zustellen.</summary>
    procedure WMFieldClosed(var AMessage: TMessage); message cWM_ATLAS_ISSUE_FIELD_CLOSED;
    /// <summary>Andere Schrift, andere Höhen.</summary>
    procedure CMFontChanged(var AMessage: TMessage); message CM_FONTCHANGED;
  protected
    procedure Resize; override;
    procedure Paint; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure ShowRows(const ARows: TArray<TAtlasIssueFieldRow>);
    /// <inheritdoc/>
    procedure ShowNote(const AText: string);
    /// <inheritdoc/>
    procedure ShowPrompt(const APrompt: TAtlasIssueFieldPrompt);
    /// <inheritdoc/>
    procedure ClosePrompt;
    /// <inheritdoc/>
    function GetEvents: TAtlasIssueFieldsEvents;
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasIssueFieldsEvents);
    /// <summary>Farben AColors und Füllfarbe AFill (die der Fläche darunter) setzen.</summary>
    procedure ApplyColors(const AColors: TAtlasColors; AFill: TAtlasColor);
    /// <summary>Es gibt Felder oder einen Hinweis.</summary>
    function HasContent: Boolean;
    /// <summary>Gezeigte Zellen in der Reihenfolge der Zeilen.</summary>
    property Cells: TArray<TAtlasIssueFieldCell> read GetCells;
    /// <summary>Hinweis statt der Zeilen.</summary>
    property Note: TLabel read FNote;
    /// <summary>Offene Auswahl; nil ohne.</summary>
    property Popup: TAtlasIssueFieldPopup read FPopup;
    /// <summary>Zeilen oder Hinweis gesetzt; danach kann HasContent anders sein.</summary>
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.SysUtils,
  System.UITypes,
  Vcl.Forms,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  /// <summary>Maße bei 96 dpi: Mindestbreite einer Spalte, Abstand der Zellen, Rand in der Zelle.</summary>
  cColumnWidth = 160;
  cGap = 3;
  cPadSide = 6;
  cPadEnd = 3;
  /// <summary>Kante des Farbfelds, des Pfeils und des Schlosses.</summary>
  cSwatchSize = 10;
  cMarkSize = 9;
  /// <summary>Schrift des Namens in Prozent der normalen.</summary>
  cNamePercent = 88;
  cPercent = 100;
  /// <summary>Pfeil und Schloss sind in Vierteln ihrer Kante gezeichnet.</summary>
  cMarkParts = 4;

{ TAtlasIssueFieldsGrid }

class function TAtlasIssueFieldsGrid.Columns(AWidth, AColumnWidth: Integer): Integer;
begin
  Result := Max(1, AWidth div AColumnWidth);
end;

class function TAtlasIssueFieldsGrid.CellWidth(AWidth, AColumns, AGap: Integer): Integer;
begin
  Result := Max(0, (AWidth - (AColumns - 1) * AGap) div AColumns);
end;

class function TAtlasIssueFieldsGrid.Rects(AWidth, AColumns, AGap: Integer;
  const AHeights: TArray<Integer>): TArray<TRect>;
var
  mIndex, mCell, mWidth, mLeft, mTop, mHeight: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AHeights));
  mWidth := CellWidth(AWidth, AColumns, AGap);
  mTop := 0;
  mIndex := 0;
  while mIndex < Length(AHeights) do
  begin
    mHeight := 0;
    for mCell := mIndex to Min(mIndex + AColumns - 1, High(AHeights)) do
    begin
      mHeight := Max(mHeight, AHeights[mCell]);
    end;
    for mCell := mIndex to Min(mIndex + AColumns - 1, High(AHeights)) do
    begin
      mLeft := (mCell - mIndex) * (mWidth + AGap);
      Result[mCell] := TRect.Create(mLeft, mTop, mLeft + mWidth, mTop + mHeight);
    end;
    Inc(mTop, mHeight + AGap);
    Inc(mIndex, AColumns);
  end;
end;

class function TAtlasIssueFieldsGrid.Height(const ARects: TArray<TRect>): Integer;
begin
  Result := 0;
  if Length(ARects) > 0 then
  begin
    Result := ARects[High(ARects)].Bottom;
  end;
end;

{ TAtlasIssueFieldCell }

constructor TAtlasIssueFieldCell.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque] - [csAcceptsControls, csDoubleClicks];
  FColors := TAtlasColors.Light;
  FFill := FColors.Surface;
  DoubleBuffered := True;
  TabStop := True;
  ShowHint := True;
end;

procedure TAtlasIssueFieldCell.ShowRow(const ARow: TAtlasIssueFieldRow);
begin
  FRow := ARow;
  // Der Wert steht in einer Zeile; den vollen zeigt der Tooltip.
  FRow.Text := ARow.Text.Replace(#13#10, ' ').Replace(#10, ' ');
  Caption := FRow.Caption + ': ' + FRow.Text;
  Hint := TAtlasIssueHintText.Whole(FRow.Hint);
  if FRow.Busy then
  begin
    Hint := TAtlasFieldsBarStrings.Text(TAtlasFieldsBarTextId.Saving);
  end;
  Cursor := crDefault;
  if Openable then
  begin
    Cursor := crHandPoint;
  end;
  Invalidate;
end;

procedure TAtlasIssueFieldCell.ApplyColors(const AColors: TAtlasColors; AFill: TAtlasColor);
begin
  FColors := AColors;
  FFill := AFill;
  Invalidate;
end;

function TAtlasIssueFieldCell.Openable: Boolean;
begin
  Result := not FRow.Locked and not FRow.Busy;
end;

procedure TAtlasIssueFieldCell.SetOpened(AValue: Boolean);
begin
  if AValue <> FOpened then
  begin
    FOpened := AValue;
    Invalidate;
  end;
end;

function TAtlasIssueFieldCell.NameFontHeight: Integer;
begin
  Result := MulDiv(Font.Height, cNamePercent, cPercent);
end;

function TAtlasIssueFieldCell.Measure(ACanvas: TCanvas; AWidth: Integer): Integer;
var
  mRect: TRect;
begin
  ACanvas.Font.Assign(Font);
  FValueHeight := Max(ACanvas.TextHeight('Wg'), ScaleValue(cSwatchSize));
  FProblemHeight := 0;
  if FRow.Problem <> '' then
  begin
    mRect := TRect.Create(0, 0, Max(1, AWidth - 2 * ScaleValue(cPadSide)), 0);
    DrawText(ACanvas.Handle, PChar(FRow.Problem), Length(FRow.Problem), mRect, DT_CALCRECT or DT_WORDBREAK or
      DT_NOPREFIX);
    FProblemHeight := mRect.Bottom;
  end;
  ACanvas.Font.Height := NameFontHeight;
  FNameHeight := ACanvas.TextHeight('Wg');
  Result := FNameHeight + FValueHeight + FProblemHeight + 2 * ScaleValue(cPadEnd);
end;

procedure TAtlasIssueFieldCell.PaintMark(ACanvas: TCanvas; const AMark: TRect);
var
  mMiddle, mQuarter: Integer;
begin
  ACanvas.Pen.Color := TColor(FColors.Muted);
  ACanvas.Pen.Width := ScaleValue(1);
  mQuarter := AMark.Height div cMarkParts;
  if FRow.Locked then
  begin
    // Bügel, darüber der gefüllte Körper.
    ACanvas.Brush.Style := bsClear;
    ACanvas.RoundRect(AMark.Left + mQuarter, AMark.Top, AMark.Right - mQuarter, AMark.Bottom, AMark.Width div 2,
      AMark.Width div 2);
    ACanvas.Brush.Style := bsSolid;
    ACanvas.Brush.Color := TColor(FColors.Muted);
    ACanvas.FillRect(TRect.Create(AMark.Left, AMark.Top + 2 * mQuarter, AMark.Right, AMark.Bottom));
  end
  else if Openable then
  begin
    mMiddle := (AMark.Left + AMark.Right) div 2;
    ACanvas.Polyline([TPoint.Create(AMark.Left, AMark.Top + mQuarter), TPoint.Create(mMiddle, AMark.Bottom - mQuarter),
      TPoint.Create(AMark.Right, AMark.Top + mQuarter)]);
  end;
end;

procedure TAtlasIssueFieldCell.PaintValue(ACanvas: TCanvas; const ARect: TRect);
var
  mRest, mMark: TRect;
  mColor: TColor;
begin
  mRest := ARect;
  mMark := mRest;
  mMark.Left := mRest.Right - ScaleValue(cMarkSize);
  PaintMark(ACanvas, TAtlasIssueFieldDraw.Square(mMark, ScaleValue(cMarkSize)));
  mRest.Right := mMark.Left - ScaleValue(cGap);
  if TAtlasIssueFieldDraw.Swatch(ACanvas, TAtlasIssueFieldDraw.Square(mRest, ScaleValue(cSwatchSize)), FRow.Color,
    FColors) then
  begin
    Inc(mRest.Left, ScaleValue(cSwatchSize + cGap));
  end;
  if TAtlasAvatarPainter.Enabled and (FRow.Person.Login <> '') then
  begin
    TAtlasAvatarPainter.Paint(ACanvas, TAtlasIssueFieldDraw.Square(mRest, mRest.Height), FRow.Person, FColors);
    Inc(mRest.Left, mRest.Height + ScaleValue(cGap));
  end;
  mColor := TColor(FColors.Text);
  if FRow.IsEmpty or FRow.Busy then
  begin
    mColor := TColor(FColors.Muted);
  end;
  if FRow.IsEmpty then
  begin
    ACanvas.Font.Style := [fsItalic];
  end;
  TAtlasIssueFieldDraw.Text(ACanvas, mRest, FRow.Text, mColor);
  ACanvas.Font.Style := Font.Style;
end;

procedure TAtlasIssueFieldCell.Paint;
var
  mRest: TRect;
  mName: string;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := TColor(FFill);
  if FOpened or (FHot and Openable) then
  begin
    Canvas.Brush.Color := TColor(FColors.Selection);
  end;
  Canvas.FillRect(ClientRect);
  if Focused then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Pen.Color := TColor(FColors.Accent);
    Canvas.Pen.Width := 1;
    Canvas.Rectangle(ClientRect);
  end;
  mRest := ClientRect;
  mRest.Inflate(-ScaleValue(cPadSide), -ScaleValue(cPadEnd));
  mName := FRow.Caption;
  if FRow.Busy then
  begin
    mName := mName + ' · ' + TAtlasFieldsBarStrings.Text(TAtlasFieldsBarTextId.Saving);
  end;
  Canvas.Font.Assign(Font);
  Canvas.Font.Height := NameFontHeight;
  TAtlasIssueFieldDraw.Text(Canvas, TRect.Create(mRest.Left, mRest.Top, mRest.Right, mRest.Top + FNameHeight), mName,
    TColor(FColors.Muted));
  Canvas.Font.Height := Font.Height;
  Inc(mRest.Top, FNameHeight);
  PaintValue(Canvas, TRect.Create(mRest.Left, mRest.Top, mRest.Right, mRest.Top + FValueHeight));
  if FRow.Problem <> '' then
  begin
    Inc(mRest.Top, FValueHeight);
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Color := TColor(FColors.Error);
    DrawText(Canvas.Handle, PChar(FRow.Problem), Length(FRow.Problem), mRest, DT_WORDBREAK or DT_NOPREFIX);
  end;
end;

procedure TAtlasIssueFieldCell.OpenField;
begin
  if Openable and Assigned(FOnOpen) then
  begin
    FOnOpen(Self);
  end;
end;

procedure TAtlasIssueFieldCell.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  FSkipClick := FBlocked;
  FBlocked := False;
  if (Button = TMouseButton.mbLeft) and Showing and CanFocus then
  begin
    SetFocus;
  end;
end;

procedure TAtlasIssueFieldCell.Click;
begin
  inherited Click;
  if not FSkipClick then
  begin
    OpenField;
  end;
  FSkipClick := False;
end;

procedure TAtlasIssueFieldCell.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if (Key in [VK_RETURN, VK_SPACE]) and (Shift = []) then
  begin
    Key := 0;
    OpenField;
  end;
end;

procedure TAtlasIssueFieldCell.DoEnter;
var
  mParent: TWinControl;
begin
  inherited DoEnter;
  Invalidate;
  mParent := Parent;
  while (mParent <> nil) and not (mParent is TScrollBox) do
  begin
    mParent := mParent.Parent;
  end;
  if mParent <> nil then
  begin
    // Mit Tab kann das nächste Feld außerhalb des sichtbaren Teils liegen.
    TScrollBox(mParent).ScrollInView(Self);
  end;
end;

procedure TAtlasIssueFieldCell.DoExit;
begin
  inherited DoExit;
  Invalidate;
end;

procedure TAtlasIssueFieldCell.CMMouseEnter(var AMessage: TMessage);
begin
  inherited;
  FHot := True;
  Invalidate;
end;

procedure TAtlasIssueFieldCell.CMMouseLeave(var AMessage: TMessage);
begin
  inherited;
  FHot := False;
  Invalidate;
end;

{ TAtlasIssueFieldsBar }

constructor TAtlasIssueFieldsBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FColors := TAtlasColors.Light;
  FFill := FColors.Surface;
  FNote := TAtlasWrapLabel.Create(Self);
  FNote.Visible := False;
  FNote.StyleElements := [];
  FNote.Parent := Self;
  TAtlasAvatarPainter.Listen(Self,
    procedure
    var
      mCell: TAtlasIssueFieldCell;
    begin
      for mCell in FCells do
      begin
        mCell.Invalidate;
      end;
    end);
end;

destructor TAtlasIssueFieldsBar.Destroy;
begin
  // Vor allem anderen: Das Auswahlfenster verliert sonst beim Freigeben den Fokus und meldet sich noch.
  ClosePrompt;
  inherited;
end;

procedure TAtlasIssueFieldsBar.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (AComponent = FPopup) then
  begin
    FPopup := nil;
  end;
end;

procedure TAtlasIssueFieldsBar.ApplyColors(const AColors: TAtlasColors; AFill: TAtlasColor);
var
  mCell: TAtlasIssueFieldCell;
begin
  FColors := AColors;
  FFill := AFill;
  Color := TColor(AFill);
  FNote.Font.Color := TColor(AColors.Muted);
  for mCell in FCells do
  begin
    mCell.ApplyColors(AColors, AFill);
  end;
  Invalidate;
end;

function TAtlasIssueFieldsBar.HasContent: Boolean;
begin
  Result := (FCount > 0) or FNote.Visible;
end;

function TAtlasIssueFieldsBar.GetCells: TArray<TAtlasIssueFieldCell>;
begin
  Result := Copy(FCells, 0, FCount);
end;

function TAtlasIssueFieldsBar.CellOf(const AFieldId: string): TAtlasIssueFieldCell;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to FCount - 1 do
  begin
    if FCells[mIndex].Row.Id = AFieldId then
    begin
      Result := FCells[mIndex];
    end;
  end;
end;

procedure TAtlasIssueFieldsBar.ShowRows(const ARows: TArray<TAtlasIssueFieldRow>);
begin
  ShowContent(ARows, '');
end;

procedure TAtlasIssueFieldsBar.ShowNote(const AText: string);
begin
  ClosePrompt;
  ShowContent(nil, AText);
end;

procedure TAtlasIssueFieldsBar.ShowContent(const ARows: TArray<TAtlasIssueFieldRow>; const ANote: string);
var
  mIndex: Integer;
  mCell: TAtlasIssueFieldCell;
begin
  FNote.Caption := ANote;
  FNote.Visible := ANote <> '';
  FCount := Length(ARows);
  for mIndex := Length(FCells) to High(ARows) do
  begin
    mCell := TAtlasIssueFieldCell.Create(Self);
    mCell.ApplyColors(FColors, FFill);
    mCell.OnOpen := CellOpen;
    mCell.Parent := Self;
    FCells := FCells + [mCell];
  end;
  for mIndex := 0 to High(FCells) do
  begin
    FCells[mIndex].Visible := mIndex < FCount;
    if mIndex < FCount then
    begin
      FCells[mIndex].ShowRow(ARows[mIndex]);
    end;
  end;
  MarkOpened;
  Arrange;
  if Assigned(FOnChanged) then
  begin
    FOnChanged(Self);
  end;
end;

procedure TAtlasIssueFieldsBar.ShowPrompt(const APrompt: TAtlasIssueFieldPrompt);
var
  mCell: TAtlasIssueFieldCell;
  mEvents: TAtlasIssueFieldPopupEvents;
  mField: TRect;
begin
  if (FPopup <> nil) and (FPopup.FieldId = APrompt.FieldId) then
  begin
    FPopup.Refresh(APrompt);
    Exit;
  end;
  mCell := CellOf(APrompt.FieldId);
  if (mCell = nil) or FStale or ((FRequested <> '') and (FRequested <> APrompt.FieldId)) then
  begin
    Exit;
  end;
  ClosePrompt;
  FStale := False;
  mEvents.Search := FEvents.Search;
  mEvents.Check := FEvents.Check;
  mEvents.Closed := PopupClosed;
  mEvents.Answer := PopupAnswer;
  mField := TRect.Create(mCell.ClientToScreen(TPoint.Create(0, 0)), mCell.Width, mCell.Height);
  FPopup := TAtlasIssueFieldPopup.CreateField(Self, TAtlasUiTheme.Colors, mEvents);
  FPopup.Open(APrompt, mField);
  MarkOpened;
end;

procedure TAtlasIssueFieldsBar.ClosePrompt;
var
  mPopup: TAtlasIssueFieldPopup;
begin
  FStale := True;
  FAnswer := Default(TAtlasIssueFieldAnswer);
  mPopup := FPopup;
  FPopup := nil;
  if mPopup <> nil then
  begin
    mPopup.Discard;
  end;
  MarkOpened;
end;

procedure TAtlasIssueFieldsBar.MarkOpened;
var
  mIndex: Integer;
begin
  for mIndex := 0 to FCount - 1 do
  begin
    FCells[mIndex].Opened := (FPopup <> nil) and (FCells[mIndex].Row.Id = FPopup.FieldId);
  end;
end;

procedure TAtlasIssueFieldsBar.CellOpen(Sender: TObject);
begin
  if FPopup <> nil then
  begin
    // Nur eine Eingabe mit geändertem Text ist noch offen: erst übernehmen oder verwerfen.
    FPopup.SetFocus;
    Exit;
  end;
  FRequested := TAtlasIssueFieldCell(Sender).Row.Id;
  FStale := False;
  if Assigned(FEvents.Open) then
  begin
    FEvents.Open(FRequested);
  end;
end;

procedure TAtlasIssueFieldsBar.PopupClosed(AFocus: Boolean);
var
  mCell: TAtlasIssueFieldCell;
begin
  mCell := CellOf(FPopup.FieldId);
  FPopup := nil;
  FStale := True;
  MarkOpened;
  if mCell <> nil then
  begin
    mCell.Blocked := not AFocus;
    if AFocus and mCell.Showing and mCell.CanFocus then
    begin
      mCell.SetFocus;
    end;
  end;
  PostMessage(Handle, cWM_ATLAS_ISSUE_FIELD_CLOSED, 0, 0);
end;

procedure TAtlasIssueFieldsBar.PopupAnswer(AAnswer: TAtlasIssueFieldAnswer);
begin
  FAnswer := AAnswer;
end;

procedure TAtlasIssueFieldsBar.WMFieldClosed(var AMessage: TMessage);
var
  mCell: TAtlasIssueFieldCell;
  mAnswer: TAtlasIssueFieldAnswer;
begin
  for mCell in FCells do
  begin
    mCell.Blocked := False;
  end;
  mAnswer := FAnswer;
  FAnswer := Default(TAtlasIssueFieldAnswer);
  if (mAnswer.FieldId <> '') and Assigned(FEvents.Answer) then
  begin
    FEvents.Answer(mAnswer);
  end;
end;

procedure TAtlasIssueFieldsBar.CMFontChanged(var AMessage: TMessage);
begin
  inherited;
  Arrange;
end;

function TAtlasIssueFieldsBar.GetEvents: TAtlasIssueFieldsEvents;
begin
  Result := FEvents;
end;

procedure TAtlasIssueFieldsBar.SetEvents(const AEvents: TAtlasIssueFieldsEvents);
begin
  FEvents := AEvents;
end;

function TAtlasIssueFieldsBar.ArrangeCells: Integer;
var
  mBitmap: Vcl.Graphics.TBitmap;
  mHeights: TArray<Integer>;
  mRects: TArray<TRect>;
  mIndex, mColumns, mWidth: Integer;
begin
  mColumns := TAtlasIssueFieldsGrid.Columns(Width, ScaleValue(cColumnWidth));
  mWidth := TAtlasIssueFieldsGrid.CellWidth(Width, mColumns, ScaleValue(cGap));
  SetLength(mHeights, FCount);
  // Eigene Zeichenfläche: Die Leiste kann vor ihrem Fenster gefüllt werden.
  mBitmap := Vcl.Graphics.TBitmap.Create;
  try
    for mIndex := 0 to FCount - 1 do
    begin
      mHeights[mIndex] := FCells[mIndex].Measure(mBitmap.Canvas, mWidth);
    end;
  finally
    mBitmap.Free;
  end;
  mRects := TAtlasIssueFieldsGrid.Rects(Width, mColumns, ScaleValue(cGap), mHeights);
  for mIndex := 0 to FCount - 1 do
  begin
    FCells[mIndex].BoundsRect := mRects[mIndex];
  end;
  Result := TAtlasIssueFieldsGrid.Height(mRects);
end;

procedure TAtlasIssueFieldsBar.Arrange;
begin
  // Beim Erzeugen (Schrift, Breite) gibt es den Hinweis noch nicht.
  if FArranging or (FNote = nil) or (Width <= 0) then
  begin
    Exit;
  end;
  FArranging := True;
  DisableAlign;
  try
    if FNote.Visible then
    begin
      FNote.SetBounds(ScaleValue(cPadSide), ScaleValue(cPadEnd), Max(1, Width - 2 * ScaleValue(cPadSide)),
        FNote.Height);
      Height := FNote.Height + 2 * ScaleValue(cPadEnd);
    end
    else
    begin
      Height := ArrangeCells;
    end;
  finally
    EnableAlign;
    FArranging := False;
  end;
end;

procedure TAtlasIssueFieldsBar.Resize;
begin
  inherited Resize;
  Arrange;
end;

procedure TAtlasIssueFieldsBar.Paint;
begin
  Canvas.Brush.Color := TColor(FFill);
  Canvas.FillRect(ClientRect);
end;

end.
