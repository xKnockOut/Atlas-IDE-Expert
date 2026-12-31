/// <summary>Tag-Zeile im Kopf des Fensters „Atlas-Issue“ (#3803).</summary>
/// <remarks>
/// Je Tag ein Chip in den Farben des Trackers, umgebrochen auf die Breite. Klick auf den Chip filtert, „×“ entfernt,
/// „+“ am Ende sucht ein weiteres aus; nur lesend fehlen „×“ und „+“. Beim Speichern ruhen beide, dahinter steht, dass
/// gespeichert wird. Die Zeile meldet jeden Klick über OnClick und legt den Wunsch in Request; was er bewirkt,
/// entscheidet die Steuerung.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Tags;

interface

uses
  System.Classes,
  System.Types,
  Vcl.Controls,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Hosting.TagChips;

type
{$SCOPEDENUMS ON}
  /// <summary>Stelle in der Tag-Zeile: keine, Chip, sein „×“, das „+“ am Ende.</summary>
  TAtlasIssueTagHitKind = (None, Chip, Remove, Add);
{$SCOPEDENUMS OFF}

  /// <summary>Zeile mit den Tags des gezeigten Issues.</summary>
  TAtlasIssueTagBar = class(TCustomControl)
  private
    FTags: TArray<TAtlasIssueTag>;
    FReadOnly: Boolean;
    FBusy: Boolean;
    FColors: TAtlasColors;
    /// <summary>Chips in der Reihenfolge der Tags; dahinter „+“ (leer, wenn es fehlt).</summary>
    FRects: TArray<TRect>;
    FRequest: TAtlasIssueTagRequest;
    /// <summary>Stelle unter der Maus, zu der der Hinweis gehört.</summary>
    FHotKind: TAtlasIssueTagHitKind;
    FHotIndex: Integer;
    /// <summary>Chips und „+“ auf die Breite umbrechen und die Höhe setzen.</summary>
    procedure Arrange;
    /// <summary>Beschriftung des letzten Chips: „+“, ohne Tags „+ Tag“.</summary>
    function AddText: string;
    /// <summary>Schreiben erlaubt?</summary>
    function CanWrite: Boolean;
    /// <summary>Farben des Fensters für Chips ohne eigene.</summary>
    function WindowColors: TAtlasTagChipColors;
    /// <summary>Tag Nummer AIndex zeichnen.</summary>
    procedure PaintTag(AIndex: Integer);
    /// <summary>„+“ und den Hinweis beim Speichern zeichnen.</summary>
    procedure PaintEnd;
    /// <summary>Stelle bei AX, AY; AIndex ist die Nummer des Tags.</summary>
    function HitTest(AX, AY: Integer; out AIndex: Integer): TAtlasIssueTagHitKind;
    /// <summary>Hinweis zur Stelle AKind des Tags AIndex.</summary>
    function HintOf(AKind: TAtlasIssueTagHitKind; AIndex: Integer): string;
    /// <summary>Speichern beginnt oder endet: neu zeichnen.</summary>
    procedure SetBusy(AValue: Boolean);
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure CreateWnd; override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>ATags zeigen; AReadOnly: ohne „×“ und „+“.</summary>
    procedure ShowTags(const ATags: TArray<TAtlasIssueTag>; AReadOnly: Boolean; const AColors: TAtlasColors);
    /// <summary>Fläche der Stelle AKind zum Tag AIndex; leer, wenn es sie nicht gibt.</summary>
    function PlaceOf(AKind: TAtlasIssueTagHitKind; AIndex: Integer): TRect;
    /// <summary>Gezeigte Tags.</summary>
    property Tags: TArray<TAtlasIssueTag> read FTags;
    /// <summary>Es wird gespeichert.</summary>
    property Busy: Boolean read FBusy write SetBusy;
    /// <summary>Wunsch des letzten Klicks.</summary>
    property Request: TAtlasIssueTagRequest read FRequest;
    property OnClick;
  end;

implementation

uses
  System.Math,
  System.UITypes,
  Vcl.Forms,
  Vcl.Graphics,
  Atlas.IDE.Tracker.Issues.Hosting.TagTexts;

const
  // Maße in logischen Pixeln (96 dpi).
  /// <summary>Abstand zwischen Chips und Zeilen.</summary>
  cChipGap = 4;
  /// <summary>Breite von „×“ am rechten Ende eines Chips.</summary>
  cRemoveWidth = 16;
  /// <summary>Höhe ohne Fenster, bis die Schrift gemessen werden kann.</summary>
  cEmptyHeight = 4;
  /// <summary>Zeichen zum Entfernen und Hinzufügen.</summary>
  cRemoveMark = '×';
  cAddMark = '+';

{ TAtlasIssueTagBar }

constructor TAtlasIssueTagBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FColors := TAtlasColors.Light;
  FHotIndex := -1;
  // OnClick meldet MouseUp selbst, erst wenn der Wunsch feststeht; die VCL löste ihn sonst ein zweites Mal aus.
  ControlStyle := ControlStyle - [csClickEvents, csDoubleClicks];
  ShowHint := True;
  Height := ScaleValue(cEmptyHeight);
end;

procedure TAtlasIssueTagBar.ShowTags(const ATags: TArray<TAtlasIssueTag>; AReadOnly: Boolean;
  const AColors: TAtlasColors);
begin
  FTags := ATags;
  FReadOnly := AReadOnly;
  FColors := AColors;
  Arrange;
  Invalidate;
end;

function TAtlasIssueTagBar.AddText: string;
begin
  Result := cAddMark;
  if FTags = nil then
  begin
    Result := cAddMark + ' ' + TAtlasTagStrings.Text(TAtlasTagTextId.Add);
  end;
end;

function TAtlasIssueTagBar.CanWrite: Boolean;
begin
  Result := not FReadOnly and not FBusy;
end;

function TAtlasIssueTagBar.WindowColors: TAtlasTagChipColors;
begin
  Result.Back := FColors.Gutter;
  Result.Text := FColors.Text;
end;

procedure TAtlasIssueTagBar.Arrange;
var
  mIndex, mX, mY, mWidth, mHeight, mGap: Integer;
begin
  FRects := nil;
  if not HandleAllocated then
  begin
    Exit;
  end;
  SetLength(FRects, Length(FTags) + 1);
  Canvas.Font := Font;
  mGap := ScaleValue(cChipGap);
  mHeight := Canvas.TextHeight('Wg') + ScaleValue(TAtlasTagChip.cExtraHeight);
  mX := 0;
  mY := 0;
  for mIndex := 0 to High(FRects) - Ord(FReadOnly) do
  begin
    if mIndex < Length(FTags) then
    begin
      mWidth := Canvas.TextWidth(FTags[mIndex].Name) + ScaleValue(cRemoveWidth) * Ord(not FReadOnly);
    end
    else
    begin
      mWidth := Canvas.TextWidth(AddText);
    end;
    mWidth := Min(mWidth + 2 * ScaleValue(TAtlasTagChip.cPadding), ClientWidth);
    if (mX > 0) and (mX + mWidth > ClientWidth) then
    begin
      mX := 0;
      Inc(mY, mHeight + mGap);
    end;
    FRects[mIndex] := TRect.Create(mX, mY, mX + mWidth, mY + mHeight);
    Inc(mX, mWidth + mGap);
  end;
  if Height <> mY + mHeight + mGap then
  begin
    Height := mY + mHeight + mGap;
  end;
end;

function TAtlasIssueTagBar.PlaceOf(AKind: TAtlasIssueTagHitKind; AIndex: Integer): TRect;
begin
  Result := TRect.Empty;
  if AKind = TAtlasIssueTagHitKind.Add then
  begin
    AIndex := Length(FTags);
  end;
  if (AKind = TAtlasIssueTagHitKind.None) or (AIndex < 0) or (AIndex > High(FRects)) then
  begin
    Exit;
  end;
  Result := FRects[AIndex];
  if FReadOnly and (AKind = TAtlasIssueTagHitKind.Remove) then
  begin
    Result := TRect.Empty;
  end
  else if AKind = TAtlasIssueTagHitKind.Remove then
  begin
    Result.Left := Result.Right - ScaleValue(cRemoveWidth);
  end
  else if (AKind = TAtlasIssueTagHitKind.Chip) and not FReadOnly then
  begin
    Result.Right := Result.Right - ScaleValue(cRemoveWidth);
  end;
end;

function TAtlasIssueTagBar.HitTest(AX, AY: Integer; out AIndex: Integer): TAtlasIssueTagHitKind;
var
  mIndex: Integer;
  mKind: TAtlasIssueTagHitKind;
  mPoint: TPoint;
begin
  Result := TAtlasIssueTagHitKind.None;
  AIndex := -1;
  mPoint := TPoint.Create(AX, AY);
  if PlaceOf(TAtlasIssueTagHitKind.Add, 0).Contains(mPoint) then
  begin
    Exit(TAtlasIssueTagHitKind.Add);
  end;
  for mIndex := 0 to High(FTags) do
  begin
    for mKind := TAtlasIssueTagHitKind.Chip to TAtlasIssueTagHitKind.Remove do
    begin
      if PlaceOf(mKind, mIndex).Contains(mPoint) then
      begin
        Result := mKind;
        AIndex := mIndex;
      end;
    end;
  end;
end;

function TAtlasIssueTagBar.HintOf(AKind: TAtlasIssueTagHitKind; AIndex: Integer): string;
begin
  case AKind of
    TAtlasIssueTagHitKind.Chip:
      Result := TAtlasTagStrings.Fmt(TAtlasTagTextId.FilterHint, [FTags[AIndex].Name]);
    TAtlasIssueTagHitKind.Remove:
      Result := TAtlasTagStrings.Fmt(TAtlasTagTextId.RemoveHint, [FTags[AIndex].Name]);
    TAtlasIssueTagHitKind.Add:
      Result := TAtlasTagStrings.Text(TAtlasTagTextId.AddHint);
  else
    Result := '';
  end;
end;

procedure TAtlasIssueTagBar.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mKind: TAtlasIssueTagHitKind;
  mIndex: Integer;
begin
  inherited;
  mKind := HitTest(X, Y, mIndex);
  if (mKind = FHotKind) and (mIndex = FHotIndex) then
  begin
    Exit;
  end;
  FHotKind := mKind;
  FHotIndex := mIndex;
  Hint := HintOf(mKind, mIndex);
  Cursor := crDefault;
  if mKind <> TAtlasIssueTagHitKind.None then
  begin
    Cursor := crHandPoint;
  end;
  Application.CancelHint;
end;

procedure TAtlasIssueTagBar.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mKind: TAtlasIssueTagHitKind;
  mIndex: Integer;
begin
  inherited;
  mKind := HitTest(X, Y, mIndex);
  if (Button <> TMouseButton.mbLeft) or (mKind = TAtlasIssueTagHitKind.None) then
  begin
    Exit;
  end;
  if (mKind <> TAtlasIssueTagHitKind.Chip) and not CanWrite then
  begin
    Exit;
  end;
  case mKind of
    TAtlasIssueTagHitKind.Chip:
      FRequest := TAtlasIssueTagRequest.Create(TAtlasIssueTagWish.Filter, FTags[mIndex]);
    TAtlasIssueTagHitKind.Remove:
      FRequest := TAtlasIssueTagRequest.Create(TAtlasIssueTagWish.Remove, FTags[mIndex]);
  else
    FRequest := TAtlasIssueTagRequest.Create(TAtlasIssueTagWish.Choose, Default(TAtlasIssueTag));
  end;
  if Assigned(OnClick) then
  begin
    OnClick(Self);
  end;
end;

procedure TAtlasIssueTagBar.SetBusy(AValue: Boolean);
begin
  if FBusy <> AValue then
  begin
    FBusy := AValue;
    Invalidate;
  end;
end;

procedure TAtlasIssueTagBar.CreateWnd;
begin
  inherited CreateWnd;
  // Erst jetzt lässt sich die Schrift messen.
  Arrange;
end;

procedure TAtlasIssueTagBar.Resize;
begin
  inherited;
  Arrange;
end;

procedure TAtlasIssueTagBar.PaintTag(AIndex: Integer);
var
  mColors: TAtlasTagChipColors;
  mRect: TRect;
begin
  mColors := TAtlasTagChipColors.ForTag(FTags[AIndex], WindowColors);
  TAtlasTagChip.Fill(Canvas, FRects[AIndex], mColors);
  mRect := PlaceOf(TAtlasIssueTagHitKind.Chip, AIndex);
  Inc(mRect.Left, ScaleValue(TAtlasTagChip.cPadding));
  if FReadOnly then
  begin
    Dec(mRect.Right, ScaleValue(TAtlasTagChip.cPadding));
  end;
  TAtlasTagChip.DrawName(Canvas, mRect, FTags[AIndex].Name, mColors.Text);
  mRect := PlaceOf(TAtlasIssueTagHitKind.Remove, AIndex);
  if not mRect.IsEmpty then
  begin
    TAtlasTagChip.DrawName(Canvas, mRect, cRemoveMark, mColors.Text);
  end;
end;

procedure TAtlasIssueTagBar.PaintEnd;
var
  mRect: TRect;
begin
  mRect := PlaceOf(TAtlasIssueTagHitKind.Add, 0);
  if mRect.IsEmpty then
  begin
    Exit;
  end;
  TAtlasTagChip.Fill(Canvas, mRect, WindowColors);
  Inc(mRect.Left, ScaleValue(TAtlasTagChip.cPadding));
  TAtlasTagChip.DrawName(Canvas, mRect, AddText, FColors.Text);
  if FBusy then
  begin
    mRect.Left := mRect.Right + ScaleValue(TAtlasTagChip.cPadding);
    mRect.Right := ClientWidth;
    TAtlasTagChip.DrawName(Canvas, mRect, TAtlasTagStrings.Text(TAtlasTagTextId.Busy), FColors.Muted);
  end;
end;

procedure TAtlasIssueTagBar.Paint;
var
  mIndex: Integer;
begin
  Canvas.Brush.Color := TColor(FColors.Surface);
  Canvas.FillRect(ClientRect);
  if Length(FRects) <> Length(FTags) + 1 then
  begin
    Arrange;
  end;
  Canvas.Font := Font;
  for mIndex := 0 to High(FTags) do
  begin
    PaintTag(mIndex);
  end;
  PaintEnd;
end;

end.
