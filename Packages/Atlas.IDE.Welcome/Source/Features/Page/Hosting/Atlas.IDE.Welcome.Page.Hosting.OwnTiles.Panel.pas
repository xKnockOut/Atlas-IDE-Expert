/// <summary>Grundlage der Ansichten eigener Kacheln: Meldung, Knopfreihe, Maus, Höhe nach dem Inhalt.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807). Jede Art hat ihre Ableitung (Atlas.IDE.Welcome.Page.Hosting.
/// OwnTiles.Query, .Note, .Links, .Numbers); gemeinsam sind:
/// - von oben Meldung (umbrechend, gedämpft oder in der Fehlerfarbe), Knopfreihe (TButton, bricht um) und der
///   gezeichnete Inhalt der Art. Alles liegt auf einer Zeichenfläche (TAtlasWelcomeCanvas), Farben kommen beim
///   Zeichnen aus dem Thema.
/// - Die Lage wird bei neuem Inhalt und neuer Breite gerechnet (Rearrange), gemessen auf einer Bitmap: Die Kachel hat
///   beim Anlegen noch kein Fenster. Aus demselben Grund Width statt ClientWidth (es gibt keinen Rand).
/// - Ändert sich dabei die Höhe, meldet sie OnHeightChanged, damit die Seite ihre Spalten neu ordnet.
/// - Ein gesperrter Knopf bekommt keine Mausereignisse; Windows gibt sie der Fläche, die dann seinen Hinweis zeigt.
/// Klicks gehen an die Quelle, die sie erst nach dem Ereignis ausführt.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Panel;

interface

uses
  System.Classes,
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Layout,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Lines;

type
  /// <summary>Was alle Ansichten gleich zeichnen.</summary>
  TAtlasOwnTilePaint = class
  public
    /// <summary>AText einzeilig in ARect zeichnen, senkrecht mittig, zu langer mit „…“; ARight: rechtsbündig.</summary>
    class procedure Line(ACanvas: TCanvas; const ARect: TRect; const AText: string; AColor: TColor; ARight: Boolean);
      static;
    /// <summary>Farbe des gedämpften Texts auf AControl.</summary>
    class function Muted(AControl: TControl): TColor; static;
    /// <summary>Farbe des normalen Texts auf AControl.</summary>
    class function Plain(AControl: TControl): TColor; static;
  end;

  /// <summary>Inhalt einer eigenen Kachel; die Ableitung liest ihre Angaben und zeichnet sie.</summary>
  TAtlasOwnTilePanel = class(TCustomPanel)
  public const
    /// <summary>Abstand des Inhalts zum linken und rechten Rand (Maße hier und unten in 96 dpi).</summary>
    cIndent = 8;
    /// <summary>Abstand des Inhalts oben und unten.</summary>
    cEdge = 8;
    /// <summary>Abstand zwischen zwei Teilen und zwischen zwei Knöpfen.</summary>
    cGap = 6;
    /// <summary>Höhe eines Knopfs.</summary>
    cButtonHeight = 24;
  private
    FSource: IAtlasOwnTileSource;
    FBox: TAtlasWelcomeCanvas;
    FMessage: TAtlasOwnTileMessage;
    FMessageRect: TRect;
    FMessageCut: Boolean;
    FInfos: TArray<TAtlasOwnTileButtonInfo>;
    FButtons: TArray<TButton>;
    FButtonRects: TArray<TRect>;
    FContentHeight: Integer;
    FOnHeightChanged: TProc;
    /// <summary>Setzt die Quelle und liest sie.</summary>
    procedure SetSource(const AValue: IAtlasOwnTileSource);
    /// <summary>Zeichnet Meldung und Inhalt.</summary>
    procedure BoxPaint(Sender: TObject);
    /// <summary>Maus über der Fläche: Zeiger und Hinweis nachführen.</summary>
    procedure BoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    /// <summary>Maus hat die Fläche verlassen: Hervorhebung lösen.</summary>
    procedure BoxMouseLeave(Sender: TObject);
    /// <summary>Klick auf die Fläche an der Stelle AX, AY.</summary>
    procedure BoxLeftClick(Sender: TObject; AX, AY: Integer);
    /// <summary>Klick auf einen Knopf.</summary>
    procedure ButtonClick(Sender: TObject);
    /// <summary>Meldung ab ATop auf ACanvas messen; nächste freie Oberkante.</summary>
    function PlaceMessage(ACanvas: TCanvas; ATop: Integer): Integer;
    /// <summary>Knöpfe ab ATop anordnen, Breiten auf ACanvas gemessen; nächste freie Oberkante.</summary>
    function PlaceButtons(ACanvas: TCanvas; ATop: Integer): Integer;
  protected
    procedure Resize; override;
    /// <summary>Angaben der Quelle lesen; ruft SetMessage und SetButtons.</summary>
    procedure ReadSource; virtual; abstract;
    /// <summary>Inhalt ab ATop anordnen, Text auf ACanvas gemessen; nächste freie Oberkante samt Abstand, ATop ohne
    /// Inhalt.</summary>
    function PlaceContent(ACanvas: TCanvas; ATop: Integer): Integer; virtual;
    /// <summary>Inhalt auf ACanvas zeichnen.</summary>
    procedure PaintContent(ACanvas: TCanvas); virtual;
    /// <summary>Hinweis zur Stelle AX, AY; '' ohne.</summary>
    function HintAt(AX, AY: Integer): string; virtual;
    /// <summary>Lässt sich die Stelle AX, AY anklicken?</summary>
    function IsLinkAt(AX, AY: Integer): Boolean; virtual;
    /// <summary>Klick an der Stelle AX, AY.</summary>
    procedure ClickAt(AX, AY: Integer); virtual;
    /// <summary>Knopf AIndex gedrückt.</summary>
    procedure ButtonPressed(AIndex: Integer); virtual;
    /// <summary>Die Maus steht an AX, AY; -1, -1: Sie ist nicht mehr da.</summary>
    procedure PointAt(AX, AY: Integer); virtual;
    /// <summary>Meldung über dem Inhalt; mit leerem Text keine.</summary>
    procedure SetMessage(const AMessage: TAtlasOwnTileMessage);
    /// <summary>Knöpfe unter der Meldung.</summary>
    procedure SetButtons(const AButtons: TArray<TAtlasOwnTileButtonInfo>);
    /// <summary>Fläche für Elemente der Höhe AHeight ab ATop mit den Abständen AGapX, AGapY (96 dpi).</summary>
    function AreaAt(ATop, AHeight, AGapX, AGapY: Integer): TAtlasOwnTileArea;
    /// <summary>Zeichenfläche des Inhalts.</summary>
    property Box: TAtlasWelcomeCanvas read FBox;
  public
    /// <summary>Leere Kachel; der Inhalt kommt mit Source.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Quelle neu lesen und zeichnen.</summary>
    procedure UpdateContent;
    /// <summary>Lage neu rechnen (andere Breite, Schrift oder Skalierung).</summary>
    procedure Rearrange;
    /// <summary>Höhe des Inhalts in Pixeln.</summary>
    function BodyHeight: Integer;
    /// <summary>Zusatz rechts in der Titelzeile; '' ohne.</summary>
    function TitleNote: string; virtual;
    /// <summary>Gezeigte Meldung.</summary>
    property Message: TAtlasOwnTileMessage read FMessage;
    /// <summary>Knöpfe in ihrer Reihenfolge.</summary>
    property Buttons: TArray<TButton> read FButtons;
    /// <summary>Quelle der Kachel.</summary>
    property Source: IAtlasOwnTileSource read FSource write SetSource;
    /// <summary>Die Seite ordnet daraufhin ihre Spalten neu; nil ohne Seite.</summary>
    property OnHeightChanged: TProc read FOnHeightChanged write FOnHeightChanged;
  end;

  /// <summary>Klasse einer Ansicht.</summary>
  TAtlasOwnTilePanelClass = class of TAtlasOwnTilePanel;

implementation

uses
  System.Math,
  System.UITypes,
  Vcl.Forms,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Ein Knopf ist so viel breiter als sein Text (96 dpi) …</summary>
  cButtonPadding = 32;
  /// <summary>… und mindestens so breit.</summary>
  cMinButtonWidth = 75;
  /// <summary>Eine Meldung zeigt höchstens so viele Zeilen; der Rest steht im Hinweis.</summary>
  cMaxMessageLines = 6;

/// <summary>AText als Beschriftung eines Knopfs: „&amp;“ ist kein Kürzel, sondern Text.</summary>
function PlainCaption(const AText: string): string;
begin
  Result := AText.Replace('&', '&&');
end;

/// <summary>AText als Hinweis: Hinter „|“ stünde für die VCL der lange Hinweis der Statuszeile.</summary>
function PlainHint(const AText: string): string;
begin
  Result := AText.Replace('|', '¦');
end;

{ TAtlasOwnTilePaint }

class procedure TAtlasOwnTilePaint.Line(ACanvas: TCanvas; const ARect: TRect; const AText: string; AColor: TColor;
  ARight: Boolean);
var
  mText: string;
  mRect: TRect;
  mFormat: TTextFormat;
begin
  mFormat := [tfSingleLine, tfVerticalCenter, tfEndEllipsis, tfNoPrefix];
  if ARight then
  begin
    Include(mFormat, tfRight);
  end;
  mText := AText;
  mRect := ARect;
  ACanvas.Font.Color := AColor;
  ACanvas.TextRect(mRect, mText, mFormat);
end;

class function TAtlasOwnTilePaint.Muted(AControl: TControl): TColor;
begin
  Result := TAtlasUiTheme.SystemColor(AControl, clGrayText);
end;

class function TAtlasOwnTilePaint.Plain(AControl: TControl): TColor;
begin
  Result := TAtlasUiTheme.SystemColor(AControl, clWindowText);
end;

{ TAtlasOwnTilePanel }

constructor TAtlasOwnTilePanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ShowCaption := False;
  FBox := TAtlasWelcomeCanvas.Create(Self);
  // Mit WS_CLIPCHILDREN übermalt die Fläche ihre Knöpfe nicht.
  FBox.ControlStyle := FBox.ControlStyle + [csAcceptsControls];
  FBox.Parent := Self;
  FBox.Align := alClient;
  FBox.ShowHint := True;
  FBox.OnPaint := BoxPaint;
  FBox.OnMouseMove := BoxMouseMove;
  FBox.OnMouseLeave := BoxMouseLeave;
  FBox.OnLeftClick := BoxLeftClick;
end;

procedure TAtlasOwnTilePanel.SetSource(const AValue: IAtlasOwnTileSource);
begin
  FSource := AValue;
  UpdateContent;
end;

procedure TAtlasOwnTilePanel.UpdateContent;
begin
  if FSource = nil then
  begin
    Exit;
  end;
  ReadSource;
  Rearrange;
end;

procedure TAtlasOwnTilePanel.Resize;
begin
  inherited Resize;
  // Schon der geerbte Konstruktor setzt eine Größe.
  if (FBox <> nil) and (FSource <> nil) then
  begin
    Rearrange;
  end;
end;

procedure TAtlasOwnTilePanel.Rearrange;
var
  mMeasure: TBitmap;
  mTop: Integer;
begin
  mTop := ScaleValue(cEdge);
  mMeasure := TBitmap.Create;
  try
    mMeasure.Canvas.Font.Assign(Font);
    mTop := PlaceMessage(mMeasure.Canvas, mTop);
    mTop := PlaceButtons(mMeasure.Canvas, mTop);
    mMeasure.Canvas.Font.Assign(Font);
    mTop := PlaceContent(mMeasure.Canvas, mTop);
  finally
    mMeasure.Free;
  end;
  FBox.Invalidate;
  // Der letzte Teil hat schon seinen Abstand nach unten.
  TAtlasControls.Remeasure(FContentHeight, mTop - ScaleValue(cGap) + ScaleValue(cEdge), FOnHeightChanged);
end;

function TAtlasOwnTilePanel.PlaceMessage(ACanvas: TCanvas; ATop: Integer): Integer;
var
  mRect: TRect;
  mText: string;
  mHighest: Integer;
begin
  Result := ATop;
  FMessageRect := TRect.Empty;
  FMessageCut := False;
  if FMessage.Text = '' then
  begin
    Exit;
  end;
  mRect := TRect.Create(ScaleValue(cIndent), ATop, Max(ScaleValue(cIndent) + 1, Width - ScaleValue(cIndent)), ATop);
  FMessageRect := mRect;
  mText := FMessage.Text;
  ACanvas.TextRect(mRect, mText, [tfWordBreak, tfEditControl, tfNoPrefix, tfCalcRect]);
  mHighest := cMaxMessageLines * ACanvas.TextHeight('Wg');
  FMessageCut := mRect.Bottom - ATop > mHighest;
  FMessageRect.Bottom := ATop + Min(mRect.Bottom - ATop, mHighest);
  Result := FMessageRect.Bottom + ScaleValue(cGap);
end;

function TAtlasOwnTilePanel.PlaceButtons(ACanvas: TCanvas; ATop: Integer): Integer;
var
  mWidths: TArray<Integer>;
  mIndex: Integer;
begin
  Result := ATop;
  mWidths := nil;
  SetLength(mWidths, Length(FButtons));
  for mIndex := 0 to High(FButtons) do
  begin
    mWidths[mIndex] := Max(ACanvas.TextWidth(FInfos[mIndex].Caption) + ScaleValue(cButtonPadding),
      ScaleValue(cMinButtonWidth));
  end;
  FButtonRects := TAtlasOwnTileLayout.Flow(mWidths, AreaAt(ATop, ScaleValue(cButtonHeight), cGap, cGap));
  for mIndex := 0 to High(FButtons) do
  begin
    FButtons[mIndex].BoundsRect := FButtonRects[mIndex];
  end;
  if FButtons <> nil then
  begin
    Result := TAtlasOwnTileLayout.BottomOf(FButtonRects, ATop) + ScaleValue(cGap);
  end;
end;

function TAtlasOwnTilePanel.PlaceContent(ACanvas: TCanvas; ATop: Integer): Integer;
begin
  Result := ATop;
end;

procedure TAtlasOwnTilePanel.PaintContent(ACanvas: TCanvas);
begin
  // Arten ohne gezeichneten Inhalt (Knöpfe).
end;

procedure TAtlasOwnTilePanel.BoxPaint(Sender: TObject);
var
  mText: string;
  mRect: TRect;
begin
  FBox.Canvas.Font.Assign(Font);
  FBox.Canvas.Brush.Style := bsClear;
  if FMessage.Text <> '' then
  begin
    FBox.Canvas.Font.Color := TAtlasOwnTilePaint.Muted(Self);
    if FMessage.Failed then
    begin
      FBox.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
    end;
    mText := FMessage.Text;
    mRect := FMessageRect;
    FBox.Canvas.TextRect(mRect, mText, [tfWordBreak, tfEditControl, tfNoPrefix, tfEndEllipsis]);
  end;
  PaintContent(FBox.Canvas);
end;

function TAtlasOwnTilePanel.AreaAt(ATop, AHeight, AGapX, AGapY: Integer): TAtlasOwnTileArea;
begin
  Result.Left := ScaleValue(cIndent);
  Result.Top := ATop;
  Result.Right := Width - ScaleValue(cIndent);
  Result.ItemHeight := AHeight;
  Result.GapX := ScaleValue(AGapX);
  Result.GapY := ScaleValue(AGapY);
end;

procedure TAtlasOwnTilePanel.SetMessage(const AMessage: TAtlasOwnTileMessage);
begin
  FMessage := AMessage;
end;

procedure TAtlasOwnTilePanel.SetButtons(const AButtons: TArray<TAtlasOwnTileButtonInfo>);
var
  mIndex: Integer;
begin
  FInfos := AButtons;
  // Vorhandene Knöpfe weiterverwenden: Der Fokus bleibt, wo er ist.
  for mIndex := High(FButtons) downto Length(AButtons) do
  begin
    FreeAndNil(FButtons[mIndex]);
  end;
  mIndex := Length(FButtons);
  SetLength(FButtons, Length(AButtons));
  while mIndex < Length(FButtons) do
  begin
    FButtons[mIndex] := TButton.Create(Self);
    FButtons[mIndex].Parent := FBox;
    FButtons[mIndex].Tag := mIndex;
    FButtons[mIndex].ShowHint := True;
    FButtons[mIndex].OnClick := ButtonClick;
    Inc(mIndex);
  end;
  for mIndex := 0 to High(AButtons) do
  begin
    FButtons[mIndex].Caption := PlainCaption(AButtons[mIndex].Caption);
    FButtons[mIndex].Hint := PlainHint(AButtons[mIndex].Target);
    FButtons[mIndex].Enabled := AButtons[mIndex].Known;
  end;
end;

procedure TAtlasOwnTilePanel.ButtonClick(Sender: TObject);
begin
  ButtonPressed((Sender as TButton).Tag);
end;

procedure TAtlasOwnTilePanel.ButtonPressed(AIndex: Integer);
begin
  // Arten ohne Knöpfe.
end;

procedure TAtlasOwnTilePanel.BoxLeftClick(Sender: TObject; AX, AY: Integer);
begin
  if FSource <> nil then
  begin
    ClickAt(AX, AY);
  end;
end;

procedure TAtlasOwnTilePanel.ClickAt(AX, AY: Integer);
begin
  // Arten ohne anklickbaren Inhalt.
end;

procedure TAtlasOwnTilePanel.PointAt(AX, AY: Integer);
begin
  // Arten ohne Hervorhebung.
end;

procedure TAtlasOwnTilePanel.BoxMouseLeave(Sender: TObject);
begin
  PointAt(-1, -1);
end;

procedure TAtlasOwnTilePanel.BoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  mHint: string;
begin
  if IsLinkAt(X, Y) then
  begin
    FBox.Cursor := crHandPoint;
  end
  else
  begin
    FBox.Cursor := crDefault;
  end;
  mHint := PlainHint(HintAt(X, Y));
  if FBox.Hint <> mHint then
  begin
    FBox.Hint := mHint;
    Application.CancelHint;
  end;
  PointAt(X, Y);
end;

function TAtlasOwnTilePanel.HintAt(AX, AY: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := TAtlasOwnTileLayout.IndexAt(FButtonRects, AX, AY);
  if mIndex >= 0 then
  begin
    Result := FInfos[mIndex].Target;
  end
  else if FMessageCut and FMessageRect.Contains(TPoint.Create(AX, AY)) then
  begin
    Result := FMessage.Text;
  end;
end;

function TAtlasOwnTilePanel.IsLinkAt(AX, AY: Integer): Boolean;
begin
  Result := False;
end;

function TAtlasOwnTilePanel.BodyHeight: Integer;
begin
  Result := FContentHeight;
end;

function TAtlasOwnTilePanel.TitleNote: string;
begin
  Result := '';
end;

end.
