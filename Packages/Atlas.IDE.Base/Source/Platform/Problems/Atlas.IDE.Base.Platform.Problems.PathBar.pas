/// <summary>Leiste des Wegs zu einem Datenflussbefund im Editorfenster: Schritt, Beschriftung und Knöpfe.</summary>
/// <remarks>
/// Leiste des Wegs zu einem Datenflussbefund (#2574) im Editorfenster: links „Schritt n von m“ und die Beschriftung
/// des Schritts, rechts ◀ (voriger Schritt), ▶ (nächster) und ✕ (ausblenden). Gezeichnet wie die übrigen
/// Editorleisten (TAtlasEditorBar: Höhe nach DPI, Klick beim Loslassen, Tooltips). Stand und Klicks setzt
/// Atlas.IDE.Base.Platform.Problems.PathBarHost.</remarks>
unit Atlas.IDE.Base.Platform.Problems.PathBar;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Atlas.Vcl.Controls.EditorBar;

type
  {$SCOPEDENUMS ON}
  TAtlasPathBarButton = (Previous, Next, Close);
  {$SCOPEDENUMS OFF}

  /// <summary>Stand der Leiste: Schritt (ab 1) von Count, seine Beschriftung, welche Pfeile gelten.</summary>
  TAtlasPathBarView = record
    Step: Integer;
    Count: Integer;
    Text: string;
    CanPrevious: Boolean;
    CanNext: Boolean;
  end;

  TAtlasPathBar = class(TAtlasEditorBar)
  private
    FView: TAtlasPathBarView;
    FButtons: array[TAtlasPathBarButton] of TRect;
    FOnButton: TProc<TAtlasPathBarButton>;
    /// <summary>Verteilt Text und Knöpfe; ohne Fenster holen Resize und Paint das nach.</summary>
    procedure Layout;
    /// <summary>Zeichnet „Schritt n von m“ und die Beschriftung bis vor ARight.</summary>
    procedure PaintText(ARight: Integer);
  protected
    function PartAt(AX, AY: Integer): Integer; override;
    function PartHint(APart: Integer): string; override;
    function PartEnabled(APart: Integer): Boolean; override;
    procedure PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer); override;
    procedure Paint; override;
    procedure Resize; override;
  public
    /// <summary>Zeigt den Stand AView.</summary>
    procedure SetView(const AView: TAtlasPathBarView);
    /// <summary>Zeichen auf dem Knopf: ◀ ▶ ✕.</summary>
    class function Caption(AButton: TAtlasPathBarButton): string; static;
    /// <summary>„Schritt n von m“.</summary>
    class function Heading(const AView: TAtlasPathBarView): string; static;
    /// <summary>Kann der Knopf zum Stand AView gedrückt werden? (◀ nicht beim ersten, ▶ nicht beim letzten
    /// Schritt.)</summary>
    class function CanPress(const AView: TAtlasPathBarView; AButton: TAtlasPathBarButton): Boolean; static;
    /// <summary>Tooltip über dem Text: „Schritt n von m: Beschriftung“ (die Beschriftung wird in der Leiste
    /// abgeschnitten).</summary>
    class function TextTip(const AView: TAtlasPathBarView): string; static;
    /// <summary>Fläche eines Knopfs (Client); leer ohne Fenster.</summary>
    function ButtonRect(AButton: TAtlasPathBarButton): TRect;
    /// <summary>Wie ein Klick am Punkt (Client): meldet OnButton, wenn dort ein freigegebener Knopf ist.</summary>
    procedure ClickAt(AX, AY: Integer);
    /// <summary>Gezeigter Stand.</summary>
    property View: TAtlasPathBarView read FView;
    /// <summary>Klick auf einen Knopf der Leiste.</summary>
    property OnButton: TProc<TAtlasPathBarButton> read FOnButton write FOnButton;
  end;

implementation

uses
  Vcl.Graphics,
  Atlas.IDE.Base.Platform.Problems.Texts;

const
  cPad = 8;
  cGap = 6;
  cInset = 3;
  /// <summary>Mindestbreite eines Knopfs, damit die Pfeile gleich breit stehen.</summary>
  cButtonWidth = 28;
  cGlyphs: array[TAtlasPathBarButton] of Char = (#$25C0, #$25B6, #$2715);
  cHints: array[TAtlasPathBarButton] of TAtlasProblemsTextId = (TAtlasProblemsTextId.PathPreviousHint,
    TAtlasProblemsTextId.PathNextHint, TAtlasProblemsTextId.PathCloseHint);

{ TAtlasPathBar }

class function TAtlasPathBar.Caption(AButton: TAtlasPathBarButton): string;
begin
  Result := cGlyphs[AButton];
end;

class function TAtlasPathBar.Heading(const AView: TAtlasPathBarView): string;
begin
  Result := TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.PathStep, [AView.Step, AView.Count]);
end;

class function TAtlasPathBar.TextTip(const AView: TAtlasPathBarView): string;
begin
  Result := Heading(AView) + ': ' + AView.Text;
end;

class function TAtlasPathBar.CanPress(const AView: TAtlasPathBarView; AButton: TAtlasPathBarButton): Boolean;
begin
  case AButton of
    TAtlasPathBarButton.Previous:
      Result := AView.CanPrevious;
    TAtlasPathBarButton.Next:
      Result := AView.CanNext;
  else
    Result := True;
  end;
end;

procedure TAtlasPathBar.Layout;
var
  mButton: TAtlasPathBarButton;
  mRight, mWidth: Integer;
begin
  // Text messen braucht ein Fenster; Resize und Paint holen es nach.
  if not HandleAllocated then
  begin
    Exit;
  end;
  Canvas.Font := Font;
  mRight := ClientWidth - Scale(cPad);
  for mButton := High(TAtlasPathBarButton) downto Low(TAtlasPathBarButton) do
  begin
    mWidth := Canvas.TextWidth(Caption(mButton)) + Scale(2 * cPad);
    if mWidth < Scale(cButtonWidth) then
    begin
      mWidth := Scale(cButtonWidth);
    end;
    FButtons[mButton] := TRect.Create(mRight - mWidth, Scale(cInset), mRight, ClientHeight - Scale(cInset));
    mRight := mRight - mWidth - Scale(cGap);
  end;
end;

procedure TAtlasPathBar.SetView(const AView: TAtlasPathBarView);
begin
  FView := AView;
  Hint := TextTip(AView);
  Layout;
  Invalidate;
end;

function TAtlasPathBar.ButtonRect(AButton: TAtlasPathBarButton): TRect;
begin
  Result := FButtons[AButton];
end;

procedure TAtlasPathBar.ClickAt(AX, AY: Integer);
begin
  PartClicked(PartAt(AX, AY), [], AX, AY);
end;

procedure TAtlasPathBar.Resize;
begin
  inherited Resize;
  Layout;
end;

function TAtlasPathBar.PartAt(AX, AY: Integer): Integer;
var
  mButton: TAtlasPathBarButton;
begin
  for mButton := Low(TAtlasPathBarButton) to High(TAtlasPathBarButton) do
  begin
    if not FButtons[mButton].IsEmpty and FButtons[mButton].Contains(TPoint.Create(AX, AY)) then
    begin
      Exit(Ord(mButton));
    end;
  end;
  Result := cPartNone;
end;

function TAtlasPathBar.PartEnabled(APart: Integer): Boolean;
begin
  Result := (APart >= Ord(Low(TAtlasPathBarButton))) and (APart <= Ord(High(TAtlasPathBarButton))) and
    CanPress(FView, TAtlasPathBarButton(APart));
end;

function TAtlasPathBar.PartHint(APart: Integer): string;
begin
  if (APart >= Ord(Low(TAtlasPathBarButton))) and (APart <= Ord(High(TAtlasPathBarButton))) then
  begin
    Exit(TAtlasProblemsStrings.Text(cHints[TAtlasPathBarButton(APart)]));
  end;
  Result := TextTip(FView);
end;

procedure TAtlasPathBar.PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer);
begin
  if not PartEnabled(APart) or not Assigned(FOnButton) then
  begin
    Exit;
  end;
  FOnButton(TAtlasPathBarButton(APart));
end;

procedure TAtlasPathBar.PaintText(ARight: Integer);
var
  mRect: TRect;
  mText: string;
begin
  // „Schritt n von m“ in Akzentfarbe, dahinter die Beschriftung des Schritts; beides vor den Knöpfen abgeschnitten.
  mRect := TRect.Create(Scale(cPad), 0, ARight - Scale(cGap), ClientHeight);
  if mRect.Right <= mRect.Left then
  begin
    Exit;
  end;
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Color := TColor(Colors.Accent);
  mText := Heading(FView);
  Canvas.TextRect(mRect, mText, [tfSingleLine, tfVerticalCenter, tfEndEllipsis, tfNoPrefix]);
  mRect.Left := mRect.Left + Canvas.TextWidth(mText) + Scale(2 * cGap);
  if mRect.Right <= mRect.Left then
  begin
    Exit;
  end;
  Canvas.Font.Color := TColor(Colors.Text);
  Canvas.TextRect(mRect, FView.Text, [tfSingleLine, tfVerticalCenter, tfEndEllipsis, tfNoPrefix]);
end;

procedure TAtlasPathBar.Paint;
var
  mButton: TAtlasPathBarButton;
  mRight: Integer;
begin
  Layout;
  PaintChrome(True);
  Canvas.Font := Font;
  mRight := ClientWidth;
  for mButton := Low(TAtlasPathBarButton) to High(TAtlasPathBarButton) do
  begin
    if FButtons[mButton].IsEmpty then
    begin
      Continue;
    end;
    if FButtons[mButton].Left < mRight then
    begin
      mRight := FButtons[mButton].Left;
    end;
    PaintButtonFace(FButtons[mButton], Caption(mButton), Ord(mButton), CanPress(FView, mButton));
  end;
  PaintText(mRight);
end;

end.
