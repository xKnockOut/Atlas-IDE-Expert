/// <summary>Vervollständigungs-Popup, Stufe Zeichnen: Zeilen, Chips, Warnleiste, Fußzeile, Panel und Tooltip.</summary>
/// <remarks>
/// Vervollständigungs-Popup (#410), Stufe Zeichnen: Chips, Warnleiste, Überschriften, Zeilen mit Badge, Name,
/// Tags und Detail, Scrollleiste, Fußzeile, leerer Zustand, Detailpanel und Griff; dazu der Tooltip für gekürzte
/// Zeilen (#420). Kette und Aussehen: Atlas.IDE.Editor.Completion.Hosting.Popup.</remarks>
unit Atlas.IDE.Editor.Completion.Hosting.PopupPainter;

interface

uses
  Vcl.Controls,
  Winapi.Messages,
  System.Classes,
  System.Types,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Completion.Contract,
  Atlas.Plugin.Completion.Presentation,
  Atlas.IDE.Editor.Completion.Hosting.PopupState,
  Atlas.IDE.Editor.Completion.Hosting.PopupLayout;

type
  /// <summary>Stufe Zeichnen des Vervollständigungs-Popups.</summary>
  TAtlasCompletionPopupPainter = class(TAtlasCompletionPopupLayout)
  protected
    /// <summary>AColor gedämpft, wenn die laufende Zeile abgeschwächt wird; sonst unverändert.</summary>
    function Dim(AColor: TAtlasColor): TAtlasColor;
    /// <summary>Zeichnet die Chip-Leiste und merkt die Klickflächen.</summary>
    procedure DrawChips;
    /// <summary>Zeichnet die Warnleiste bei unvollständigem Code und merkt die Fläche der Zeilenangabe.</summary>
    procedure DrawSyntax;
    /// <summary>Zeichnet die Gruppenüberschrift an APosition in der sichtbaren Zeile ARow.</summary>
    procedure DrawHeader(ARow, APosition: Integer);
    /// <summary>Marke ▸ links in der gewählten Zeile (#447).</summary>
    procedure DrawMarker(const ARow: TRect);
    /// <summary>Zeichnet das Badge der Art von AItem; ARight ist sein rechter Rand.</summary>
    procedure DrawBadge(const ARow: TRect; const AItem: TAtlasCompletionItem; out ARight: Integer);
    /// <summary>Zeichnet das Kontrollkästchen des Mengenmodus, angehakt mit AChecked.</summary>
    procedure DrawCheck(const ARow: TRect; AChecked: Boolean);
    /// <summary>Stern der Favoriten (#458) links in ARow: gefüllt = angeheftet, sonst nur der Umriss.</summary>
    procedure DrawStar(const ARow: TRect; AFilled: Boolean);
    /// <summary>Zeichnet AName zwischen ALeft und ARight mit hervorgehobenen Treffern; gekürzt ohne
    /// Hervorhebung.</summary>
    procedure DrawName(const AName: string; ALeft, ARight: Integer; const ARow: TRect; ATruncated: Boolean);
    /// <summary>Zeichnet die umrandete Marke ATag ab ALeft in ARow.</summary>
    procedure DrawTag(const ATag: TAtlasTag; ALeft: Integer; const ARow: TRect);
    /// <summary>Zeichnet den Eintrag an APosition in der sichtbaren Zeile ARow.</summary>
    procedure DrawRow(ARow, APosition: Integer);
    /// <summary>Auswahl (#447), Stern (#458) und Kontrollkästchen (#448) links; ARow.Left rückt dahinter.
    /// </summary>
    procedure DrawRowMarks(var ARow: TRect; const AItem: TAtlasCompletionItem; APosition: Integer);
    /// <summary>Detail ganz rechts, Tags davor; liefert den linken Rand der Tags. ATruncated, wenn Detail oder
    /// Tags nicht ganz passen.</summary>
    function DrawRowTail(const ARow: TRect; const AItem: TAtlasCompletionItem; ANameLeft, ANameWidth: Integer;
      out ATruncated: Boolean): Integer;
    /// <summary>Merkt für den Tooltip (#420), ob die sichtbare Zeile ARow gekürzt ist.</summary>
    procedure MarkTruncated(ARow: Integer; ATruncated: Boolean);
    /// <summary>Zeichnet die Scrollleiste, wenn nicht alle Zeilen passen.</summary>
    procedure DrawScrollBar;
    /// <summary>Zeichnet die Fußzeile unter der Liste mit ALeft links und ARight rechts.</summary>
    procedure DrawFooter(const ALeft, ARight: string);
    /// <summary>Chips, Warnleiste, sichtbare Zeilen, Scrollleiste und Fußzeile.</summary>
    procedure DrawList;
    /// <summary>Zeichnet den leeren Zustand.</summary>
    procedure PaintEmpty;
    /// <summary>Zeichnet den Panelbereich mit den Details.</summary>
    procedure PaintPanel;
    /// <summary>Zeichnet den Griff zum Ziehen der Breite unten rechts.</summary>
    procedure DrawGrip;
    procedure Paint; override;
    /// <summary>Sichtbare Zeile unter der Maus, wenn sie ein gekürzter Eintrag ist.</summary>
    function TipRow(out ARow: Integer): Boolean;
    /// <summary>Zeigt nach kurzer Ruhe den Tooltip zur gekürzten Zeile unter der Maus.</summary>
    procedure TipTimer(Sender: TObject);
    /// <summary>Blendet den Tooltip aus.</summary>
    procedure HideTip;
    /// <summary>Maus verlässt das Fenster: Tooltip und Stern beim Überfahren ausblenden.</summary>
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Sternspalte der Favoriten (#458) zeigen.</summary>
    property FavoritesEnabled: Boolean read FOptions.FavoritesEnabled write FOptions.FavoritesEnabled;
    /// <summary>Gezeigter Hinweis der Fußzeile; '' ohne.</summary>
    property Notice: string read FNotice;
    /// <summary>Gewählte Zeile mit Rahmen und Marke ▸ statt nur farbig (#447, completion.selectionMarker).</summary>
    property SelectionMarker: Boolean read FOptions.SelectionMarker write FOptions.SelectionMarker;
    /// <summary>Gezeigter Hinweis bei unvollständigem Code (#457).</summary>
    property Syntax: TAtlasSyntaxNotice read FSyntax;
    /// <summary>Gezogene Breite der Liste in logischen Pixeln, 0 = automatisch (#416).</summary>
    property ManualListWidth: Integer read FManualListWidth write FManualListWidth;
    /// <summary>Breite des Panels in logischen Pixeln (#416).</summary>
    property PanelWidthSetting: Integer read FPanel.Width write FPanel.Width;
    /// <summary>Panel eingeklappt (#428).</summary>
    property PanelCollapsed: Boolean read FPanel.Collapsed write FPanel.Collapsed;
    /// <summary>Breite von Liste oder Panel geändert; der Aufrufer speichert sie.</summary>
    property OnWidthsChanged: TAtlasWidthsEvent read FEvents.OnWidthsChanged write FEvents.OnWidthsChanged;
    /// <summary>Panel ein- oder ausgeklappt; der Aufrufer speichert den Zustand.</summary>
    property OnPanelToggled: TAtlasPanelEvent read FEvents.OnPanelToggled write FEvents.OnPanelToggled;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Math,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Editor.Framework.CompletionList.Ranking,
  Atlas.Plugin.Completion.Favorites,
  Atlas.Plugin.Diagnostics.Timing,
  Atlas.Vcl.Popup.Draw,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Completion.Hosting.Texts,
  Atlas.IDE.Editor.Completion.Hosting.PopupTexts,
  Atlas.IDE.Editor.Completion.Hosting.Details,
  Atlas.IDE.Editor.Completion.Contract;

const
  cTextFlags = DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX;
  /// <summary>Gedämpfte Zeilen (#419, #476, #497, #2108): Anteil der Farbe über der Fläche, 62 % Deckkraft.</summary>
  cDimShare = 0.62;
  /// <summary>Punktmuster des Griffs: Anteil von Muted über der Fläche.</summary>
  cGripShare = 0.6;
  /// <summary>Innerer Radius des Sterns als Anteil des äußeren; fünf Zacken.</summary>
  cStarInnerShare = 0.45;
  cStarTips = 5;
  /// <summary>Logische Bildpunkte bei 96 dpi. Chips: Einzug, Höhe über der Schrift, Breite über dem Text,
  /// Eckenradius, Abstand.</summary>
  cChipInset = 4;
  cChipLeading = 4;
  cChipPadding = 14;
  cChipRoundness = 9;
  cChipGap = 6;
  /// <summary>Warnleiste: Einzug des Textes.</summary>
  cSyntaxTextInset = 8;
  /// <summary>Überschrift: Versatz nach unten.</summary>
  cHeaderDrop = 4;
  /// <summary>Marke der gewählten Zeile: halbe Höhe und Breite.</summary>
  cMarkerHalf = 4;
  cMarkerWidth = 3;
  /// <summary>Eckenradien von Badge, Auswahl und Kontrollkästchen; Größe des Kästchens.</summary>
  cBadgeRadius = 4;
  cSelectionRadius = 4;
  cCheckRadius = 3;
  cCheckSize = 13;
  /// <summary>Stern: Einzug und äußerer Radius.</summary>
  cStarInset = 4;
  cStarRadius = 6;
  /// <summary>Scrollleiste: Abstand vom rechten Rand, kleinste Daumenhöhe.</summary>
  cScrollBarInset = 5;
  cMinThumb = 16;
  /// <summary>Fußzeile: Einzug links und rechts.</summary>
  cFooterInset = 9;
  /// <summary>Zugeklapptes Panel: Abstand des Pfeils von oben.</summary>
  cArrowTop = 6;
  /// <summary>Griff unten rechts: Abstand vom Rand und Raster der Punkte.</summary>
  cGripInset = 4;
  cGripStep = 4;
  /// <summary>Haken im Kontrollkästchen auf einem Raster von cCheckSize Punkten.</summary>
  cCheckMark: array[0..2] of TPoint = ((X: 3; Y: 7), (X: 5; Y: 10), (X: 10; Y: 3));

{ TAtlasCompletionPopupPainter }

constructor TAtlasCompletionPopupPainter.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FTipTimer.OnTimer := TipTimer;
end;

procedure TAtlasCompletionPopupPainter.Paint;
var
  mTimings: TAtlasQueryTimings;
  mStamp: Int64;
begin
  mTimings := nil;
  mStamp := 0;
  if TAtlasQueryTimings.Enabled then
  begin
    mTimings := TAtlasQueryTimings.Shared;
    mStamp := TAtlasQueryTimings.Stamp;
  end;
  Canvas.Font := Font;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Surface);
  Canvas.FillRect(ClientRect);
  if FEmpty.Showing then
  begin
    PaintEmpty;
  end
  else
  begin
    DrawList;
  end;
  if FPanel.Shown then
  begin
    PaintPanel;
  end;
  DrawGrip;
  PaintBorder;
  if mTimings <> nil then
  begin
    mTimings.Drawn(TAtlasQueryTimings.MsSince(mStamp));
  end;
end;

function TAtlasCompletionPopupPainter.Dim(AColor: TAtlasColor): TAtlasColor;
begin
  if FDimRow then
  begin
    Result := TAtlasColorMath.Mix(AColor, Colors.Surface, cDimShare);
  end
  else
  begin
    Result := AColor;
  end;
end;

procedure TAtlasCompletionPopupPainter.DrawChips;
var
  mChip: TAtlasChip;
  mText: string;
  X, mTop, mHeight: Integer;
  mBox, mTextRect: TRect;
begin
  FChips.Rects := nil;
  FChips.Kinds := nil;
  if ChipsHeight = 0 then
  begin
    Exit;
  end;
  Canvas.Font := UIFont;
  mHeight := Canvas.TextHeight('Wg') + Scale(cChipLeading);
  mTop := Pad + (ChipsHeight - mHeight) div 2;
  X := ListLeft + Pad + Scale(cChipInset);
  for mChip := Low(TAtlasChip) to High(TAtlasChip) do
  begin
    if (mChip <> TAtlasChip.All) and (FChips.Counts[mChip] = 0) then
    begin
      Continue;
    end;
    mText := Format('%s %d', [TAtlasStrings.Text(TAtlasTextId(Ord(TAtlasTextId.ChipAll) + Ord(mChip))),
      FChips.Counts[mChip]]);
    Canvas.Font := UIFont;
    mBox := Rect(X, mTop, X + Canvas.TextWidth(mText) + Scale(cChipPadding), mTop + mHeight);
    if mBox.Right > ListRight - Pad then
    begin
      Break;
    end;
    if mChip = FChips.Active then
    begin
      FrameRounded(mBox, Colors.Accent, cChipRoundness, ToColor(Colors.AccentSoft));
      Canvas.Font.Color := ToColor(Colors.Accent);
    end
    else
    begin
      FrameRounded(mBox, Colors.Line, cChipRoundness);
      Canvas.Font.Color := ToColor(Colors.Muted);
    end;
    Canvas.Brush.Style := bsClear;
    mTextRect := mBox;
    DrawText(Canvas.Handle, PChar(mText), -1, mTextRect, DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
    FChips.Rects := FChips.Rects + [mBox];
    FChips.Kinds := FChips.Kinds + [mChip];
    X := mBox.Right + Scale(cChipGap);
  end;
  Canvas.Brush.Style := bsSolid;
  Canvas.Font := Font;
end;

procedure TAtlasCompletionPopupPainter.DrawSyntax;
var
  mBar, mText: TRect;
  mLead, mLineText: string;
  mLeft: Integer;
begin
  FSyntaxLink := Rect(0, 0, 0, 0);
  if SyntaxHeight = 0 then
  begin
    Exit;
  end;
  mBar := Rect(ListLeft + Pad + Scale(cChipInset), Pad + ChipsHeight + Scale(2), ListRight - Pad - Scale(cChipInset),
    Pad + ChipsHeight + SyntaxHeight - Scale(2));
  FillRounded(mBar, Colors.WarnSoft, TAtlasDraw.cChipRadius);
  mLead := TAtlasCompletionTexts.SyntaxLead(FSyntax.Trust);
  mLineText := TAtlasCompletionTexts.SyntaxLineText(FSyntax.Line);
  Canvas.Font := UIFont;
  Canvas.Font.Color := ToColor(Colors.Warn);
  Canvas.Brush.Style := bsClear;
  mText := Rect(mBar.Left + Scale(cSyntaxTextInset), mBar.Top, mBar.Right - Scale(cSyntaxTextInset), mBar.Bottom);
  DrawText(Canvas.Handle, PChar(mLead), -1, mText, cTextFlags or DT_END_ELLIPSIS);
  // Zeilenangabe unterstrichen dahinter; nur sie ist anklickbar.
  mLeft := mText.Left + Canvas.TextWidth(mLead);
  if mLeft + Canvas.TextWidth(mLineText) <= mText.Right then
  begin
    Canvas.Font.Style := [fsUnderline];
    mText.Left := mLeft;
    DrawText(Canvas.Handle, PChar(mLineText), -1, mText, cTextFlags);
    FSyntaxLink := Rect(mLeft, mBar.Top, mLeft + Canvas.TextWidth(mLineText), mBar.Bottom);
    Canvas.Font.Style := [];
  end;
  Canvas.Brush.Style := bsSolid;
  Canvas.Font := Font;
end;

procedure TAtlasCompletionPopupPainter.DrawHeader(ARow, APosition: Integer);
var
  mRow: TRect;
  mText: string;
begin
  mText := TAtlasCompletionTexts.HeaderText(FItems, FOrder, APosition);
  mRow := RowRect(ARow);
  Inc(mRow.Left, Scale(cRowInset));
  Canvas.Font := UIFont;
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Color := ToColor(Colors.Muted);
  Canvas.Brush.Style := bsClear;
  mRow.Top := mRow.Top + Scale(cHeaderDrop);
  DrawText(Canvas.Handle, PChar(mText), -1, mRow, cTextFlags or DT_END_ELLIPSIS);
  Canvas.Font.Style := [];
  Canvas.Brush.Style := bsSolid;
  Canvas.Font := Font;
  if ARow >= Length(FTruncated) then
  begin
    SetLength(FTruncated, ARow + 1);
  end;
  FTruncated[ARow] := False;
end;

procedure TAtlasCompletionPopupPainter.DrawMarker(const ARow: TRect);
var
  mLeft, mMiddle, mHalf: Integer;
begin
  // Schmales Dreieck im Rand vor dem Badge bzw. Stern; passt auch neben die Sternspalte.
  mLeft := ARow.Left + Scale(1);
  mMiddle := (ARow.Top + ARow.Bottom) div 2;
  mHalf := Scale(cMarkerHalf);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Accent);
  Canvas.Pen.Color := ToColor(Colors.Accent);
  Canvas.Polygon([Point(mLeft, mMiddle - mHalf), Point(mLeft + Scale(cMarkerWidth), mMiddle),
    Point(mLeft, mMiddle + mHalf)]);
end;

procedure TAtlasCompletionPopupPainter.DrawBadge(const ARow: TRect; const AItem: TAtlasCompletionItem;
  out ARight: Integer);
var
  mBadge: TAtlasBadge;
  mBox, mText: TRect;
  mTop: Integer;
begin
  mBadge := TAtlasItemPresentation.Badge(AItem);
  mTop := ARow.Top + (ARow.Height - Scale(cBadgeHeight)) div 2;
  mBox := Rect(ARow.Left + Scale(cRowInset), mTop, ARow.Left + Scale(cRowInset + cBadgeWidth),
    mTop + Scale(cBadgeHeight));
  FillRounded(mBox, Dim(Colors.Badges[mBadge.Kind].Background), cBadgeRadius);
  Canvas.Font := Font;
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Height := -Round(mBox.Height * cAtlasBadgeFontShare);
  Canvas.Font.Color := ToColor(Dim(Colors.Badges[mBadge.Kind].Text));
  Canvas.Brush.Style := bsClear;
  mText := mBox;
  DrawText(Canvas.Handle, PChar(mBadge.Code), -1, mText, DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
  Canvas.Font := Font;
  ARight := mBox.Right;
end;

/// <summary>Je Zeichen von AName (1-basiert), ob es zum Getippten APattern gehört.</summary>
function NameMarks(const APattern, AName: string): TArray<Boolean>;
var
  mPosition: Integer;
begin
  SetLength(Result, Length(AName) + 1);
  for mPosition in TAtlasItemPresentation.Highlights(APattern, AName) do
  begin
    if (mPosition >= 1) and (mPosition <= Length(AName)) then
    begin
      Result[mPosition] := True;
    end;
  end;
end;

/// <summary>Letztes Zeichen des Laufs gleicher Hervorhebung ab AStart.</summary>
function RunEnd(const AMarks: TArray<Boolean>; AStart, ALength: Integer): Integer;
begin
  Result := AStart;
  while (Result < ALength) and (AMarks[Result + 1] = AMarks[AStart]) do
  begin
    Inc(Result);
  end;
end;

procedure TAtlasCompletionPopupPainter.DrawCheck(const ARow: TRect; AChecked: Boolean);
var
  mBox: TRect;
  mSize, mTop: Integer;
  mPoints: array[0..2] of TPoint;
  mIndex: Integer;
begin
  mSize := Scale(cCheckSize);
  mTop := ARow.Top + (ARow.Height - mSize) div 2;
  mBox := Rect(ARow.Left + Scale(cRowInset), mTop, ARow.Left + Scale(cRowInset) + mSize, mTop + mSize);
  if not AChecked then
  begin
    FrameRounded(mBox, Colors.Muted, cCheckRadius);
    Exit;
  end;
  FillRounded(mBox, Colors.Accent, cCheckRadius);
  // Haken in der Flächenfarbe.
  for mIndex := Low(mPoints) to High(mPoints) do
  begin
    mPoints[mIndex] := Point(mBox.Left + MulDiv(mSize, cCheckMark[mIndex].X, cCheckSize),
      mBox.Top + MulDiv(mSize, cCheckMark[mIndex].Y, cCheckSize));
  end;
  Canvas.Pen.Color := ToColor(Colors.Surface);
  Canvas.Pen.Width := Max(1, Scale(2));
  Canvas.Polyline(mPoints);
  Canvas.Pen.Width := 1;
end;

procedure TAtlasCompletionPopupPainter.DrawStar(const ARow: TRect; AFilled: Boolean);
var
  mPoints: array[0..2 * cStarTips - 1] of TPoint;
  mIndex, mRadius, mOuter, mInner, mCenterX, mCenterY: Integer;
  mAngle: Double;
begin
  // Fünfzackiger Stern, Spitze oben: abwechselnd äußerer und innerer Radius.
  mOuter := Scale(cStarRadius);
  mInner := Max(1, Round(mOuter * cStarInnerShare));
  mCenterX := ARow.Left + Scale(cStarInset) + mOuter;
  mCenterY := ARow.Top + ARow.Height div 2;
  for mIndex := Low(mPoints) to High(mPoints) do
  begin
    if Odd(mIndex) then
    begin
      mRadius := mInner;
    end
    else
    begin
      mRadius := mOuter;
    end;
    mAngle := -Pi / 2 + mIndex * Pi / cStarTips;
    mPoints[mIndex] := Point(mCenterX + Round(mRadius * Cos(mAngle)), mCenterY + Round(mRadius * Sin(mAngle)));
  end;
  Canvas.Pen.Width := 1;
  if AFilled then
  begin
    Canvas.Pen.Color := ToColor(Dim(Colors.Accent));
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := ToColor(Dim(Colors.Accent));
  end
  else
  begin
    Canvas.Pen.Color := ToColor(Colors.Muted);
    Canvas.Brush.Style := bsClear;
  end;
  Canvas.Polygon(mPoints);
  Canvas.Brush.Style := bsSolid;
end;

procedure TAtlasCompletionPopupPainter.DrawName(const AName: string; ALeft, ARight: Integer; const ARow: TRect;
  ATruncated: Boolean);
var
  mMarks: TArray<Boolean>;
  mIndex, mRun, mX: Integer;
  mPart: TRect;
  mText: string;
begin
  Canvas.Font := Font;
  Canvas.Brush.Style := bsClear;
  if ATruncated or (FPattern = '') or FActionRow then
  begin
    // Gekürzt ohne Hervorhebung: Die Positionen passen nicht mehr zur Ellipse.
    if FActionRow then
    begin
      Canvas.Font.Color := ToColor(Colors.Accent);
    end
    else
    begin
      Canvas.Font.Color := ToColor(Dim(Colors.Text));
    end;
    mPart := Rect(ALeft, ARow.Top, ARight, ARow.Bottom);
    DrawText(Canvas.Handle, PChar(AName), -1, mPart, cTextFlags or DT_END_ELLIPSIS);
    Exit;
  end;
  mMarks := NameMarks(FPattern, AName);
  // Läufe gleicher Hervorhebung nacheinander zeichnen.
  mX := ALeft;
  mIndex := 1;
  while mIndex <= Length(AName) do
  begin
    mRun := RunEnd(mMarks, mIndex, Length(AName));
    mText := Copy(AName, mIndex, mRun - mIndex + 1);
    if mMarks[mIndex] then
    begin
      Canvas.Font.Style := [fsBold];
      Canvas.Font.Color := ToColor(Dim(Colors.Accent));
    end
    else
    begin
      Canvas.Font.Style := [];
      Canvas.Font.Color := ToColor(Dim(Colors.Text));
    end;
    mPart := Rect(mX, ARow.Top, ARight, ARow.Bottom);
    DrawText(Canvas.Handle, PChar(mText), -1, mPart, cTextFlags);
    Inc(mX, Canvas.TextWidth(mText));
    mIndex := mRun + 1;
  end;
  Canvas.Font.Style := [];
end;

procedure TAtlasCompletionPopupPainter.DrawTag(const ATag: TAtlasTag; ALeft: Integer; const ARow: TRect);
var
  mBox, mText: TRect;
  mLine, mTextColor: TAtlasColor;
  mHeight: Integer;
begin
  case ATag.Kind of
    TAtlasTagKind.Accent: begin mLine := Colors.Accent; mTextColor := Colors.Accent; end;
    TAtlasTagKind.Add: begin mLine := Colors.Add; mTextColor := Colors.Add; end;
    TAtlasTagKind.Warn: begin mLine := Colors.Warn; mTextColor := Colors.Warn; end;
    TAtlasTagKind.Error: begin mLine := Colors.Error; mTextColor := Colors.Error; end;
  else
    mLine := Colors.Line;
    mTextColor := Colors.Muted;
  end;
  Canvas.Font := UIFont;
  mHeight := Canvas.TextHeight('Wg') + Scale(2);
  mBox := Rect(ALeft, ARow.Top + (ARow.Height - mHeight) div 2, ALeft + TagWidth(ATag), 0);
  mBox.Bottom := mBox.Top + mHeight;
  Canvas.Font := UIFont;
  // Warnfläche (#481): „verdeckt …“ fällt auch ohne Farbsehen auf.
  if ATag.Filled and (ATag.Kind = TAtlasTagKind.Warn) then
  begin
    FillRounded(mBox, Colors.WarnSoft, TAtlasDraw.cChipRadius);
  end;
  FrameRounded(mBox, mLine, TAtlasDraw.cChipRadius);
  Canvas.Font.Color := ToColor(mTextColor);
  Canvas.Brush.Style := bsClear;
  mText := mBox;
  DrawText(Canvas.Handle, PChar(TAtlasCompletionTexts.TagText(ATag)), -1, mText, DT_CENTER or DT_VCENTER or
    DT_SINGLELINE or DT_NOPREFIX);
  Canvas.Brush.Style := bsSolid;
  Canvas.Font := Font;
end;

procedure TAtlasCompletionPopupPainter.DrawRow(ARow, APosition: Integer);
var
  mItem: TAtlasCompletionItem;
  mRow: TRect;
  mNameLeft, mNameWidth, mGap, mX: Integer;
  mTruncated: Boolean;
begin
  mItem := FItems[FOrder[APosition]];
  mRow := RowRect(ARow);
  // Geerbte Member mit 62 % Deckkraft (#419); die gewählte Zeile bleibt voll lesbar.
  // Geerbt (#419) bzw. in der aktiven Konfiguration nicht vorhanden (#476): 62 % Deckkraft.
  // Rest ohne Treffer (#497) ebenso.
  // Nicht sichtbare Mitglieder (#2108) ebenso.
  // Typen, die zum erwarteten Typ nicht passen (#3233), ebenso.
  FDimRow := ((FOptions.DimInherited and (mItem.Depth > 0)) or mItem.Unavailable or (mItem.Inaccessible <> '') or
    TAtlasRanking.UnfitType(mItem, FAnyTypeFits) or ((FRestFrom >= 0) and (APosition > FRestFrom))) and
    (APosition <> FSelected);
  DrawRowMarks(mRow, mItem, APosition);
  DrawBadge(mRow, mItem, mNameLeft);
  Inc(mNameLeft, Scale(cNameGap));
  mGap := Scale(cTailGap);
  // Breiten: Name, Tags, Detail; zu lang: erst das Detail kürzen bzw. weglassen, dann den Namen.
  Canvas.Font := Font;
  mNameWidth := Canvas.TextWidth(mItem.Name);
  mX := DrawRowTail(mRow, mItem, mNameLeft, mNameWidth, mTruncated);
  // Aktionen (#444, #471) und Hinweise (#466) in Akzentfarbe.
  FActionRow := mItem.IsAction or mItem.Hint;
  DrawName(mItem.Name, mNameLeft, Max(mNameLeft, mX - mGap), mRow, mNameLeft + mNameWidth > mX - mGap);
  FActionRow := False;
  Canvas.Brush.Style := bsSolid;
  MarkTruncated(ARow, mTruncated or (mNameLeft + mNameWidth > mX - mGap));
  FDimRow := False;
end;

procedure TAtlasCompletionPopupPainter.DrawRowMarks(var ARow: TRect; const AItem: TAtlasCompletionItem;
  APosition: Integer);
begin
  if APosition = FSelected then
  begin
    FillRounded(ARow, Colors.Selection, cSelectionRadius);
    // Nicht nur Farbe (#447): Rahmen in Akzentfarbe und Marke im Rand vor dem Badge.
    if FOptions.SelectionMarker then
    begin
      FrameRounded(ARow, Colors.Accent, cSelectionRadius);
      DrawMarker(ARow);
    end;
  end;
  // Favoriten (#458): gefüllter Stern bei angehefteten Einträgen, leerer beim Überfahren.
  if FOptions.FavoritesEnabled then
  begin
    if AItem.Favorite then
    begin
      DrawStar(ARow, True);
    end
    else if (APosition = FHoverPosition) and TAtlasFavorites.CanPin(AItem) then
    begin
      DrawStar(ARow, False);
    end;
    Inc(ARow.Left, Scale(cStarWidth));
  end;
  // Mengenmodus (#448): Kontrollkästchen vor dem Badge.
  if AItem.SetOf <> '' then
  begin
    DrawCheck(ARow, AItem.Checked);
    Inc(ARow.Left, Scale(cCheckWidth));
  end;
end;

function TAtlasCompletionPopupPainter.DrawRowTail(const ARow: TRect; const AItem: TAtlasCompletionItem;
  ANameLeft, ANameWidth: Integer; out ATruncated: Boolean): Integer;
var
  mTags: TAtlasTags;
  mTag: TAtlasTag;
  mDetail: string;
  mPart: TRect;
  mRight, mGap, mTagsWidth, mDetailWidth: Integer;
begin
  mRight := ARow.Right - Scale(cRowInset);
  mGap := Scale(cTailGap);
  mTags := ItemTags(AItem);
  mTagsWidth := 0;
  for mTag in mTags do
  begin
    Inc(mTagsWidth, TagWidth(mTag) + mGap);
  end;
  mDetail := TAtlasCompletionTexts.DetailText(AItem);
  Canvas.Font := Font;
  mDetailWidth := 0;
  if mDetail <> '' then
  begin
    mDetailWidth := Min(Canvas.TextWidth(mDetail), mRight - ANameLeft - ANameWidth - mTagsWidth - Scale(cDetailGap));
    if mDetailWidth < Scale(cMinDetailWidth) then
    begin
      mDetailWidth := 0;
    end;
  end;
  ATruncated := (mDetail <> '') and (mDetailWidth < Canvas.TextWidth(mDetail));
  // Rechts: Detail ganz außen, Tags davor.
  Result := mRight;
  if mDetailWidth > 0 then
  begin
    mPart := Rect(Result - mDetailWidth, ARow.Top, Result, ARow.Bottom);
    Canvas.Font.Color := ToColor(Dim(Colors.Muted));
    Canvas.Brush.Style := bsClear;
    DrawText(Canvas.Handle, PChar(mDetail), -1, mPart, cTextFlags or DT_END_ELLIPSIS);
    Dec(Result, mDetailWidth + mGap);
  end;
  for mTag in mTags do
  begin
    Dec(Result, TagWidth(mTag));
    if Result < ANameLeft + Scale(cMinDetailWidth) then
    begin
      ATruncated := True;
      Break;
    end;
    DrawTag(mTag, Result, ARow);
    Dec(Result, mGap);
  end;
end;

procedure TAtlasCompletionPopupPainter.MarkTruncated(ARow: Integer; ATruncated: Boolean);
begin
  if ARow >= Length(FTruncated) then
  begin
    SetLength(FTruncated, ARow + 1);
  end;
  FTruncated[ARow] := ATruncated;
end;

procedure TAtlasCompletionPopupPainter.DrawScrollBar;
var
  mTrack, mThumb: TRect;
  mTotal, mVisible, mThumbHeight, mThumbTop: Integer;
begin
  mTotal := Length(FOrder);
  mVisible := RowCount;
  if mTotal <= mVisible then
  begin
    Exit;
  end;
  mTrack := Rect(ListRight - Pad - Scale(cScrollBarInset), ListTop + Scale(2), ListRight - Pad - Scale(1),
    ListTop + mVisible * RowHeight - Scale(2));
  mThumbHeight := Max(Scale(cMinThumb), mTrack.Height * mVisible div mTotal);
  mThumbTop := mTrack.Top + (mTrack.Height - mThumbHeight) * FTop div Max(1, mTotal - mVisible);
  mThumb := Rect(mTrack.Left, mThumbTop, mTrack.Right, mThumbTop + mThumbHeight);
  TAtlasDraw.Thumb(Canvas, mThumb, Colors, Scale(2));
end;

procedure TAtlasCompletionPopupPainter.DrawFooter(const ALeft, ARight: string);
var
  mFooter, mText: TRect;
begin
  // Nur unter der Liste; das Panel reicht bis unten.
  mFooter := Rect(ListLeft, ClientHeight - FooterHeight, ListRight, ClientHeight);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Gutter);
  Canvas.FillRect(mFooter);
  Canvas.Pen.Color := ToColor(Colors.Line);
  Canvas.MoveTo(mFooter.Left, mFooter.Top);
  Canvas.LineTo(mFooter.Right, mFooter.Top);
  Canvas.Font := UIFont;
  Canvas.Font.Color := ToColor(Colors.Muted);
  Canvas.Brush.Style := bsClear;
  mText := Rect(mFooter.Left + Scale(cFooterInset), mFooter.Top + 1, mFooter.Right - Scale(cFooterInset),
    mFooter.Bottom);
  DrawText(Canvas.Handle, PChar(ARight), -1, mText, cTextFlags or DT_RIGHT);
  mText.Right := mText.Right - Canvas.TextWidth(ARight) - Scale(10);
  DrawText(Canvas.Handle, PChar(ALeft), -1, mText, cTextFlags or DT_END_ELLIPSIS);
  Canvas.Brush.Style := bsSolid;
  Canvas.Font := Font;
end;

procedure TAtlasCompletionPopupPainter.DrawList;
var
  mRow: Integer;
  mFooter: TAtlasCompletionFooter;
begin
  DrawChips;
  DrawSyntax;
  for mRow := 0 to RowCount - 1 do
  begin
    if FTop + mRow < Length(FOrder) then
    begin
      if TAtlasRanking.IsHeader(FOrder[FTop + mRow]) then
      begin
        DrawHeader(mRow, FTop + mRow);
      end
      else
      begin
        DrawRow(mRow, FTop + mRow);
      end;
    end;
  end;
  DrawScrollBar;
  mFooter := TAtlasCompletionTexts.Footer(ListState);
  DrawFooter(mFooter.Left, mFooter.Right);
end;

procedure TAtlasCompletionPopupPainter.PaintEmpty;
var
  mLine: TRect;
  mLeft: string;

  procedure DrawLine(AIndex: Integer; const AText: string; AColor: TAtlasColor);
  begin
    mLine := Rect(ListLeft + Pad + Scale(cRowInset), ListTop + AIndex * RowHeight,
      ListRight - Pad - Scale(cRowInset), ListTop + (AIndex + 1) * RowHeight);
    Canvas.Font := UIFont;
    Canvas.Font.Color := ToColor(AColor);
    Canvas.Brush.Style := bsClear;
    DrawText(Canvas.Handle, PChar(AText), -1, mLine, cTextFlags or DT_END_ELLIPSIS);
  end;

begin
  DrawSyntax;
  if FEmpty.Prefix <> '' then
  begin
    DrawLine(0, TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.NoMatchesFor, [FEmpty.Prefix]), Colors.Text);
  end
  else
  begin
    DrawLine(0, TAtlasCompletionStrings.Text(TAtlasCompletionTextId.NoSuggestions), Colors.Text);
  end;
  // Unvollständiger Code (#457): statt des Tipps zur Rücktaste der Fehler.
  if (FSyntax.Trust <> TAtlasSyntaxTrust.Sure) and (FSyntax.Message <> '') then
  begin
    DrawLine(1, FSyntax.Message, Colors.Muted);
  end
  else if FEmpty.Prefix <> '' then
  begin
    DrawLine(1, TAtlasCompletionStrings.Text(TAtlasCompletionTextId.BackspaceWidens), Colors.Muted);
  end;
  Canvas.Brush.Style := bsSolid;
  // Nur wegen der Sichtbarkeit fehlende Treffer (#2108) statt des Tipps zu Esc.
  mLeft := TAtlasCompletionTexts.InaccessibleText(FInaccessible);
  if mLeft = '' then
  begin
    mLeft := TAtlasCompletionStrings.Text(TAtlasCompletionTextId.EscCloses);
  end;
  DrawFooter(mLeft, TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.CountOf, [0, FEmpty.Total]));
end;

procedure TAtlasCompletionPopupPainter.PaintPanel;
var
  mPanel, mBar: TRect;
  mEdge: Integer;
  mArrow: string;
begin
  mPanel := PanelRect;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Gutter);
  Canvas.FillRect(mPanel);
  // Trennlinie zur Liste.
  if FPanel.Left then
  begin
    mEdge := mPanel.Right - 1;
  end
  else
  begin
    mEdge := mPanel.Left;
  end;
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Color := ToColor(Colors.Line);
  Canvas.MoveTo(mEdge, 0);
  Canvas.LineTo(mEdge, ClientHeight);
  if Collapsed then
  begin
    // Schmale Leiste (#428): Pfeil zeigt, wohin das Panel aufklappt.
    Canvas.Font := UIFont;
    Canvas.Font.Style := [fsBold];
    Canvas.Font.Color := ToColor(Colors.Muted);
    Canvas.Brush.Style := bsClear;
    mBar := Rect(mPanel.Left, Scale(cArrowTop), mPanel.Right, Scale(cArrowTop) + Canvas.TextHeight('Wg'));
    if FPanel.Left then
    begin
      mArrow := '‹';
    end
    else
    begin
      mArrow := '›';
    end;
    DrawText(Canvas.Handle, PChar(mArrow), -1, mBar, DT_CENTER or DT_SINGLELINE or DT_NOPREFIX);
    Canvas.Font.Style := [];
  end
  else
  begin
    // Höher als das Popup: nur die Doku scrollt (#654).
    FDetailView.MaxHeight := ClientHeight;
    FDetailView.Render(TAtlasDetailSurface.Create(Canvas, Colors, Font, UIFont, PPI), mPanel, True);
  end;
  Canvas.Font := Font;
  Canvas.Brush.Style := bsSolid;
end;

procedure TAtlasCompletionPopupPainter.DrawGrip;
var
  mRow, mColumn, mSize, mStep, mRight, mBottom: Integer;
begin
  // Punktmuster unten rechts (#416): drei Reihen, nach unten rechts dichter.
  mSize := Max(1, Scale(2));
  mStep := Scale(cGripStep);
  mRight := ClientWidth - Scale(cGripInset);
  mBottom := ClientHeight - Scale(cGripInset);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(TAtlasColorMath.Mix(Colors.Muted, Colors.Surface, cGripShare));
  for mRow := 0 to 2 do
  begin
    for mColumn := 0 to 2 - mRow do
    begin
      Canvas.FillRect(Rect(mRight - (mColumn + 1) * mStep + mStep - mSize, mBottom - (mRow + 1) * mStep + mStep - mSize,
        mRight - mColumn * mStep, mBottom - mRow * mStep));
    end;
  end;
end;

function TAtlasCompletionPopupPainter.TipRow(out ARow: Integer): Boolean;
begin
  ARow := FHoverPosition - FTop;
  Result := IsShown and (FHoverPosition >= 0) and (FHoverPosition < Length(FOrder)) and (ARow >= 0) and
    (ARow < Length(FTruncated));
  Result := Result and FTruncated[ARow] and not TAtlasRanking.IsHeader(FOrder[FHoverPosition]);
end;

procedure TAtlasCompletionPopupPainter.TipTimer(Sender: TObject);
var
  mRow: Integer;
  mItem: TAtlasCompletionItem;
  mArea: TRect;
begin
  FTipTimer.Enabled := False;
  if not TipRow(mRow) then
  begin
    Exit;
  end;
  mItem := FItems[FOrder[FHoverPosition]];
  FTip.Colors := Colors;
  FTip.SetScaling(PPI, 1, Font.Name, Font.Size);
  mArea := RowRect(mRow);
  FTip.ShowText(TAtlasCompletionTexts.TipText(mItem, ItemTags(mItem)),
    ClientToScreen(Point(mArea.Left, mArea.Bottom + Scale(2))));
end;

procedure TAtlasCompletionPopupPainter.HideTip;
begin
  FTipTimer.Enabled := False;
  FTip.HidePopup;
end;

procedure TAtlasCompletionPopupPainter.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  HideTip;
  if FOptions.FavoritesEnabled and (FHoverPosition >= 0) then
  begin
    Invalidate;
  end;
  FHoverPosition := -1;
end;

end.
