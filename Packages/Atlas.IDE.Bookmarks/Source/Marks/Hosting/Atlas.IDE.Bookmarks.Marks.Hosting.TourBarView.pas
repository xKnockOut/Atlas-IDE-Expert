unit Atlas.IDE.Bookmarks.Marks.Hosting.TourBarView;

// Leiste eines Code-Rundgangs (#2551) im Editorfenster: links „Rundgang „Name“ · Schritt n von m“ und der
// Erklärtext (nicht gefunden in Warnfarbe), rechts Zurück, Weiter, Früher, Text…, Entfernen und ✕. Gezeichnet wie
// die übrigen Editorleisten (TAtlasEditorBar: Höhe nach DPI, Klick beim Loslassen, Tooltips). Stand und Klicks setzt
// Atlas.IDE.Bookmarks.Marks.Hosting.TourBar.

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Atlas.Vcl.Controls.EditorBar,
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  TAtlasTourBar = class(TAtlasEditorBar)
  private
    FView: TAtlasTourBarView;
    FButtons: array[TAtlasTourButton] of TRect;
    FOnButton: TProc<TAtlasTourButton>;
    procedure Layout;
    procedure PaintButton(AButton: TAtlasTourButton);
    procedure PaintText(ARight: Integer);
  protected
    function PartAt(AX, AY: Integer): Integer; override;
    function PartHint(APart: Integer): string; override;
    function PartEnabled(APart: Integer): Boolean; override;
    procedure PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer); override;
    procedure Paint; override;
    procedure Resize; override;
  public
    procedure SetView(const AView: TAtlasTourBarView);
    /// <summary>Beschriftung eines Knopfs.</summary>
    class function Caption(AButton: TAtlasTourButton): string; static;
    /// <summary>Kann der Knopf zum Stand AView gedrückt werden? (Zurück und Früher nicht beim ersten, Weiter nicht
    /// beim letzten Schritt.)</summary>
    class function CanPress(const AView: TAtlasTourBarView; AButton: TAtlasTourButton): Boolean; static;
    /// <summary>Fläche eines Knopfs (Client); leer ohne Fenster.</summary>
    function ButtonRect(AButton: TAtlasTourButton): TRect;
    /// <summary>Wie ein Klick am Punkt (Client): meldet OnButton, wenn dort ein freigegebener Knopf ist.</summary>
    procedure ClickAt(AX, AY: Integer);
    property View: TAtlasTourBarView read FView;
    property OnButton: TProc<TAtlasTourButton> read FOnButton write FOnButton;
  end;

implementation

uses
  Vcl.Graphics,
  Atlas.IDE.Bookmarks.Marks.Hosting.Texts;

const
  cPad = 8;
  cGap = 6;
  cInset = 3;
  /// <summary>Rundung der Knopfecken.</summary>
  cRound = 4;
  cCaptions: array[TAtlasTourButton] of TAtlasMarksViewTextId = (TAtlasMarksViewTextId.TourBarPrevious,
    TAtlasMarksViewTextId.TourBarNext, TAtlasMarksViewTextId.TourBarEarlier, TAtlasMarksViewTextId.TourBarEdit,
    TAtlasMarksViewTextId.TourBarRemove, TAtlasMarksViewTextId.TourBarClose);
  cHints: array[TAtlasTourButton] of TAtlasMarksViewTextId = (TAtlasMarksViewTextId.TourBarPreviousHint,
    TAtlasMarksViewTextId.TourBarNextHint, TAtlasMarksViewTextId.TourBarEarlierHint,
    TAtlasMarksViewTextId.TourBarEditHint, TAtlasMarksViewTextId.TourBarRemoveHint,
    TAtlasMarksViewTextId.TourBarCloseHint);

{ TAtlasTourBar }

class function TAtlasTourBar.Caption(AButton: TAtlasTourButton): string;
begin
  Result := TAtlasMarksViewTexts.Text(cCaptions[AButton]);
end;

class function TAtlasTourBar.CanPress(const AView: TAtlasTourBarView; AButton: TAtlasTourButton): Boolean;
begin
  case AButton of
    TAtlasTourButton.Previous, TAtlasTourButton.Earlier:
      Result := AView.CanPrevious;
    TAtlasTourButton.Next:
      Result := AView.CanNext;
  else
    Result := True;
  end;
end;

procedure TAtlasTourBar.Layout;
var
  mButton: TAtlasTourButton;
  mRight, mWidth: Integer;
begin
  // Text messen braucht ein Fenster; Resize und Paint holen es nach.
  if not HandleAllocated then
  begin
    Exit;
  end;
  Canvas.Font := Font;
  mRight := ClientWidth - Scale(cPad);
  for mButton := High(TAtlasTourButton) downto Low(TAtlasTourButton) do
  begin
    mWidth := Canvas.TextWidth(Caption(mButton)) + Scale(2 * cPad);
    FButtons[mButton] := TRect.Create(mRight - mWidth, Scale(cInset), mRight, ClientHeight - Scale(cInset));
    mRight := mRight - mWidth - Scale(cGap);
  end;
end;

procedure TAtlasTourBar.SetView(const AView: TAtlasTourBarView);
begin
  FView := AView;
  Hint := FView.Text;
  Layout;
  Invalidate;
end;

function TAtlasTourBar.ButtonRect(AButton: TAtlasTourButton): TRect;
begin
  Result := FButtons[AButton];
end;

procedure TAtlasTourBar.ClickAt(AX, AY: Integer);
begin
  PartClicked(PartAt(AX, AY), [], AX, AY);
end;

procedure TAtlasTourBar.Resize;
begin
  inherited Resize;
  Layout;
end;

function TAtlasTourBar.PartAt(AX, AY: Integer): Integer;
var
  mButton: TAtlasTourButton;
begin
  for mButton := Low(TAtlasTourButton) to High(TAtlasTourButton) do
  begin
    if not FButtons[mButton].IsEmpty and FButtons[mButton].Contains(TPoint.Create(AX, AY)) then
    begin
      Exit(Ord(mButton));
    end;
  end;
  Result := cPartNone;
end;

function TAtlasTourBar.PartEnabled(APart: Integer): Boolean;
begin
  Result := (APart >= Ord(Low(TAtlasTourButton))) and (APart <= Ord(High(TAtlasTourButton))) and
    CanPress(FView, TAtlasTourButton(APart));
end;

function TAtlasTourBar.PartHint(APart: Integer): string;
begin
  if (APart >= Ord(Low(TAtlasTourButton))) and (APart <= Ord(High(TAtlasTourButton))) then
  begin
    Exit(TAtlasMarksViewTexts.Text(cHints[TAtlasTourButton(APart)]));
  end;
  Result := FView.Text;
end;

procedure TAtlasTourBar.PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer);
begin
  if not PartEnabled(APart) or not Assigned(FOnButton) then
  begin
    Exit;
  end;
  FOnButton(TAtlasTourButton(APart));
end;

procedure TAtlasTourBar.PaintButton(AButton: TAtlasTourButton);
var
  mRect: TRect;
  mText: string;
begin
  mRect := FButtons[AButton];
  Canvas.Brush.Style := bsSolid;
  Canvas.Pen.Color := TColor(Colors.Line);
  Canvas.Brush.Color := TColor(Colors.Surface);
  if (Hot = Ord(AButton)) and CanPress(FView, AButton) then
  begin
    Canvas.Brush.Color := TColor(Colors.AccentSoft);
  end;
  Canvas.RoundRect(mRect.Left, mRect.Top, mRect.Right, mRect.Bottom, Scale(cRound), Scale(cRound));
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Color := TColor(Colors.Text);
  if not CanPress(FView, AButton) then
  begin
    Canvas.Font.Color := TColor(Colors.Muted);
  end;
  mText := Caption(AButton);
  Canvas.TextOut(mRect.Left + (mRect.Width - Canvas.TextWidth(mText)) div 2,
    mRect.Top + (mRect.Height - Canvas.TextHeight(mText)) div 2, mText);
end;

procedure TAtlasTourBar.PaintText(ARight: Integer);
var
  mRect: TRect;
  mText: string;
begin
  // Titel in Akzentfarbe, dahinter der Erklärtext; beides vor den Knöpfen abgeschnitten.
  mRect := TRect.Create(Scale(cPad), 0, ARight - Scale(cGap), ClientHeight);
  if mRect.Right <= mRect.Left then
  begin
    Exit;
  end;
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Color := TColor(Colors.Accent);
  mText := FView.Title;
  Canvas.TextRect(mRect, mText, [tfSingleLine, tfVerticalCenter, tfEndEllipsis, tfNoPrefix]);
  mRect.Left := mRect.Left + Canvas.TextWidth(FView.Title) + Scale(2 * cGap);
  if mRect.Right <= mRect.Left then
  begin
    Exit;
  end;
  Canvas.Font.Color := TColor(Colors.Text);
  if FView.Lost then
  begin
    Canvas.Font.Color := TColor(Colors.Warn);
  end;
  // Mehrzeilige Erklärtexte stehen in der Leiste in einer Zeile (ganz im Tooltip).
  mText := FView.Text.Replace(#13#10, ' ').Replace(#10, ' ').Replace(#13, ' ');
  Canvas.TextRect(mRect, mText, [tfSingleLine, tfVerticalCenter, tfEndEllipsis, tfNoPrefix]);
end;

procedure TAtlasTourBar.Paint;
var
  mButton: TAtlasTourButton;
  mRight: Integer;
begin
  Layout;
  PaintChrome(True);
  Canvas.Font := Font;
  mRight := ClientWidth;
  for mButton := Low(TAtlasTourButton) to High(TAtlasTourButton) do
  begin
    if FButtons[mButton].IsEmpty then
    begin
      Continue;
    end;
    if FButtons[mButton].Left < mRight then
    begin
      mRight := FButtons[mButton].Left;
    end;
    PaintButton(mButton);
  end;
  PaintText(mRight);
end;

end.
