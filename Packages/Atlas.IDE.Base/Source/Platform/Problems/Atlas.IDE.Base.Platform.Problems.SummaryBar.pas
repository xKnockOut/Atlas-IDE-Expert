/// <summary>Leiste mit den Befundzahlen einer Unit oben im Editorfenster.</summary>
/// <remarks>
/// Leiste mit den Befundzahlen einer Unit oben im Editorfenster (#2571): links „2 Fehler · 7 Warnungen · 12 Hinweise
/// – 9 automatisch behebbar · 31 in der Baseline“, rechts „Alle behebbaren beheben“ und ✕. Die drei Zahlen der Arten
/// sind Knöpfe (Fenster „Atlas-Prüfung“ mit dieser Art), der Rest ist Text. Arten ohne Befunde fehlen, die Zahlen des
/// Servers erst, wenn sie bekannt und nicht null sind. Gezeichnet wie die übrigen Editorleisten (TAtlasEditorBar:
/// Höhe nach DPI, Klick beim Loslassen, Tooltips). Stand und Klicks setzt
/// Atlas.IDE.Base.Platform.Problems.SummaryBarHost.</remarks>
unit Atlas.IDE.Base.Platform.Problems.SummaryBar;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.UnitSummary,
  Atlas.Vcl.Controls.EditorBar;

type
  {$SCOPEDENUMS ON}
  /// <summary>Was in der Leiste anzuklicken ist: die Zahlen der drei Arten (in der Reihenfolge von
  /// TAtlasFindingKind), „Alle behebbaren beheben“ und ✕.</summary>
  TAtlasSummaryPart = (Errors, Warnings, Hints, FixAll, Close);
  /// <summary>Stück des Texts links: Zahl einer Art (Knopf), Trenner „ · “ bzw. „ – “, Zahl des Servers.</summary>
  TAtlasSummaryKind = (Count, Dot, Dash, Info);
  {$SCOPEDENUMS OFF}

  TAtlasSummarySegment = record
    Kind: TAtlasSummaryKind;
    /// <summary>Bei Count die Art; sonst ohne Bedeutung.</summary>
    Part: TAtlasSummaryPart;
    Text: string;
    /// <summary>Fläche in der Leiste (Client); leer, solange sie nicht ausgelegt ist.</summary>
    Rect: TRect;
  end;

  TAtlasSummaryBar = class(TAtlasEditorBar)
  private
    FView: TAtlasUnitSummaryView;
    FSegments: TArray<TAtlasSummarySegment>;
    FButtons: array[TAtlasSummaryPart] of TRect;
    FOnPart: TProc<TAtlasSummaryPart>;
    /// <summary>Verteilt Abschnitte und Knöpfe; ohne Fenster holen Resize und Paint das nach.</summary>
    procedure Layout;
    /// <summary>Index des Abschnitts mit der Zahl für APart oder -1.</summary>
    function SegmentOf(APart: TAtlasSummaryPart): Integer;
    /// <summary>Zeichnet den Abschnitt ASegment.</summary>
    procedure PaintSegment(const ASegment: TAtlasSummarySegment);
  protected
    function PartAt(AX, AY: Integer): Integer; override;
    function PartHint(APart: Integer): string; override;
    function PartEnabled(APart: Integer): Boolean; override;
    procedure PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer); override;
    procedure Paint; override;
    procedure Resize; override;
  public
    /// <summary>Zeigt den Stand AView.</summary>
    procedure SetView(const AView: TAtlasUnitSummaryView);
    /// <summary>Stücke des Texts links zu AView, ohne Auslegung.</summary>
    class function SegmentsOf(const AView: TAtlasUnitSummaryView): TArray<TAtlasSummarySegment>; static;
    /// <summary>Der Text links in einem Stück: „2 Fehler · 7 Warnungen – 9 automatisch behebbar“.</summary>
    class function Caption(const AView: TAtlasUnitSummaryView): string; static;
    /// <summary>Art, die die Zahl des Teils meint; nur für Errors, Warnings und Hints.</summary>
    class function KindOf(APart: TAtlasSummaryPart): TAtlasFindingKind; static;
    /// <summary>Fläche eines Teils (Client): Zahl einer Art oder Knopf; leer, wenn es ihn nicht gibt.</summary>
    function PartRect(APart: TAtlasSummaryPart): TRect;
    /// <summary>Wie ein Klick am Punkt (Client): meldet OnPart, wenn dort ein Teil ist.</summary>
    procedure ClickAt(AX, AY: Integer);
    /// <summary>Gezeigter Stand.</summary>
    property View: TAtlasUnitSummaryView read FView;
    /// <summary>Klick auf einen Teil der Leiste.</summary>
    property OnPart: TProc<TAtlasSummaryPart> read FOnPart write FOnPart;
  end;

implementation

uses
  Vcl.Graphics,
  Atlas.IDE.Base.Platform.Problems.Texts;

const
  cPad = 8;
  cGap = 6;
  cInset = 3;
  /// <summary>Innenabstand der Knöpfe rechts.</summary>
  cButtonPad = 10;
  cCloseWidth = 28;
  cDot = ' ' + #$00B7 + ' ';
  cDash = ' ' + #$2013 + ' ';
  cCloseGlyph = #$2715;
  cKinds: array[TAtlasSummaryPart] of TAtlasFindingKind = (TAtlasFindingKind.Error, TAtlasFindingKind.Warning,
    TAtlasFindingKind.Info, TAtlasFindingKind.Info, TAtlasFindingKind.Info);
  cOne: array[TAtlasFindingKind] of TAtlasProblemsTextId = (TAtlasProblemsTextId.SummaryError,
    TAtlasProblemsTextId.SummaryWarning, TAtlasProblemsTextId.SummaryHint);
  cMany: array[TAtlasFindingKind] of TAtlasProblemsTextId = (TAtlasProblemsTextId.SummaryErrors,
    TAtlasProblemsTextId.SummaryWarnings, TAtlasProblemsTextId.SummaryHints);

function Segment(AKind: TAtlasSummaryKind; APart: TAtlasSummaryPart; const AText: string): TAtlasSummarySegment;
begin
  Result := Default(TAtlasSummarySegment);
  Result.Kind := AKind;
  Result.Part := APart;
  Result.Text := AText;
end;

/// <summary>AList mit einem Trenner davor, wenn schon etwas darin steht.</summary>
procedure AddSeparated(var AList: TArray<TAtlasSummarySegment>; const ASegment: TAtlasSummarySegment;
  ASeparator: TAtlasSummaryKind);
begin
  if Length(AList) > 0 then
  begin
    AList := AList + [Segment(ASeparator, TAtlasSummaryPart.Errors, '')];
  end;
  AList := AList + [ASegment];
end;

{ TAtlasSummaryBar }

class function TAtlasSummaryBar.KindOf(APart: TAtlasSummaryPart): TAtlasFindingKind;
begin
  Result := cKinds[APart];
end;

class function TAtlasSummaryBar.SegmentsOf(const AView: TAtlasUnitSummaryView): TArray<TAtlasSummarySegment>;
var
  mPart: TAtlasSummaryPart;
  mCount: Integer;
  mId: TAtlasProblemsTextId;
  mInfos: TArray<string>;
  mInfo: string;
  mList: TArray<TAtlasSummarySegment>;
begin
  Result := nil;
  for mPart := TAtlasSummaryPart.Errors to TAtlasSummaryPart.Hints do
  begin
    mCount := TAtlasUnitSummaryPlan.CountOf(AView, KindOf(mPart));
    if mCount <= 0 then
    begin
      Continue;
    end;
    mId := cMany[KindOf(mPart)];
    if mCount = 1 then
    begin
      mId := cOne[KindOf(mPart)];
    end;
    AddSeparated(Result, Segment(TAtlasSummaryKind.Count, mPart, TAtlasProblemsStrings.Fmt(mId, [mCount])),
      TAtlasSummaryKind.Dot);
  end;
  mInfos := nil;
  if AView.Facts.Known and (AView.Facts.Fixable > 0) then
  begin
    mInfos := mInfos + [TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.SummaryFixable, [AView.Facts.Fixable])];
  end;
  if AView.Facts.Known and (AView.Facts.Baselined > 0) then
  begin
    mInfos := mInfos + [TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.SummaryBaseline, [AView.Facts.Baselined])];
  end;
  mList := nil;
  for mInfo in mInfos do
  begin
    AddSeparated(mList, Segment(TAtlasSummaryKind.Info, TAtlasSummaryPart.Errors, mInfo), TAtlasSummaryKind.Dot);
  end;
  if Length(mList) > 0 then
  begin
    if Length(Result) > 0 then
    begin
      Result := Result + [Segment(TAtlasSummaryKind.Dash, TAtlasSummaryPart.Errors, '')];
    end;
    Result := Result + mList;
  end;
end;

class function TAtlasSummaryBar.Caption(const AView: TAtlasUnitSummaryView): string;
var
  mSegment: TAtlasSummarySegment;
begin
  Result := '';
  for mSegment in SegmentsOf(AView) do
  begin
    case mSegment.Kind of
      TAtlasSummaryKind.Dot:
        Result := Result + cDot;
      TAtlasSummaryKind.Dash:
        Result := Result + cDash;
    else
      Result := Result + mSegment.Text;
    end;
  end;
end;

procedure TAtlasSummaryBar.SetView(const AView: TAtlasUnitSummaryView);
begin
  FView := AView;
  FSegments := SegmentsOf(AView);
  Hint := Caption(AView);
  Layout;
  Invalidate;
end;

function TAtlasSummaryBar.SegmentOf(APart: TAtlasSummaryPart): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FSegments) do
  begin
    if (FSegments[mIndex].Kind = TAtlasSummaryKind.Count) and (FSegments[mIndex].Part = APart) then
    begin
      Exit(mIndex);
    end;
  end;
end;

procedure TAtlasSummaryBar.Layout;
var
  mIndex, mX, mRight, mWidth: Integer;
  mText: string;
  mPart: TAtlasSummaryPart;
begin
  // Text messen braucht ein Fenster; Resize und Paint holen es nach.
  if not HandleAllocated then
  begin
    Exit;
  end;
  Canvas.Font := Font;
  for mPart := Low(TAtlasSummaryPart) to High(TAtlasSummaryPart) do
  begin
    FButtons[mPart] := TRect.Empty;
  end;
  mRight := ClientWidth - Scale(cPad);
  mWidth := Scale(cCloseWidth);
  FButtons[TAtlasSummaryPart.Close] := TRect.Create(mRight - mWidth, Scale(cInset), mRight,
    ClientHeight - Scale(cInset));
  mRight := mRight - mWidth - Scale(cGap);
  if TAtlasUnitSummaryPlan.CanFix(FView) then
  begin
    mText := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.SummaryFixAll);
    mWidth := Canvas.TextWidth(mText) + Scale(2 * cButtonPad);
    FButtons[TAtlasSummaryPart.FixAll] := TRect.Create(mRight - mWidth, Scale(cInset), mRight,
      ClientHeight - Scale(cInset));
  end;
  mX := Scale(cPad);
  for mIndex := 0 to High(FSegments) do
  begin
    case FSegments[mIndex].Kind of
      TAtlasSummaryKind.Dot:
        mWidth := Canvas.TextWidth(cDot);
      TAtlasSummaryKind.Dash:
        mWidth := Canvas.TextWidth(cDash);
    else
      mWidth := Canvas.TextWidth(FSegments[mIndex].Text);
    end;
    FSegments[mIndex].Rect := TRect.Create(mX, 0, mX + mWidth, ClientHeight);
    mX := mX + mWidth;
  end;
end;

function TAtlasSummaryBar.PartRect(APart: TAtlasSummaryPart): TRect;
var
  mIndex: Integer;
begin
  Result := FButtons[APart];
  mIndex := SegmentOf(APart);
  if (APart <= TAtlasSummaryPart.Hints) and (mIndex >= 0) then
  begin
    Result := FSegments[mIndex].Rect;
  end;
end;

procedure TAtlasSummaryBar.ClickAt(AX, AY: Integer);
begin
  PartClicked(PartAt(AX, AY), [], AX, AY);
end;

procedure TAtlasSummaryBar.Resize;
begin
  inherited Resize;
  Layout;
end;

function TAtlasSummaryBar.PartAt(AX, AY: Integer): Integer;
var
  mPart: TAtlasSummaryPart;
  mRect: TRect;
begin
  for mPart := Low(TAtlasSummaryPart) to High(TAtlasSummaryPart) do
  begin
    mRect := PartRect(mPart);
    if not mRect.IsEmpty and mRect.Contains(TPoint.Create(AX, AY)) then
    begin
      Exit(Ord(mPart));
    end;
  end;
  Result := cPartNone;
end;

function TAtlasSummaryBar.PartEnabled(APart: Integer): Boolean;
begin
  Result := (APart >= Ord(Low(TAtlasSummaryPart))) and (APart <= Ord(High(TAtlasSummaryPart))) and
    not PartRect(TAtlasSummaryPart(APart)).IsEmpty;
end;

function TAtlasSummaryBar.PartHint(APart: Integer): string;
begin
  Result := Caption(FView);
  if (APart < Ord(Low(TAtlasSummaryPart))) or (APart > Ord(High(TAtlasSummaryPart))) then
  begin
    Exit;
  end;
  case TAtlasSummaryPart(APart) of
    TAtlasSummaryPart.Errors, TAtlasSummaryPart.Warnings, TAtlasSummaryPart.Hints:
      Result := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.SummaryKindHint);
    TAtlasSummaryPart.FixAll:
      Result := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.SummaryFixAllHint);
  else
    Result := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.SummaryCloseHint);
  end;
end;

procedure TAtlasSummaryBar.PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer);
begin
  if not PartEnabled(APart) or not Assigned(FOnPart) then
  begin
    Exit;
  end;
  FOnPart(TAtlasSummaryPart(APart));
end;

procedure TAtlasSummaryBar.PaintSegment(const ASegment: TAtlasSummarySegment);
var
  mText: string;
  mRect: TRect;
begin
  mRect := ASegment.Rect;
  mText := ASegment.Text;
  Canvas.Font.Style := [];
  Canvas.Font.Color := TColor(Colors.Muted);
  case ASegment.Kind of
    TAtlasSummaryKind.Dot:
      mText := cDot;
    TAtlasSummaryKind.Dash:
      mText := cDash;
    TAtlasSummaryKind.Info:
      Canvas.Font.Color := TColor(Colors.Text);
  else
    // Die Zahl einer Art ist ein Knopf: Akzentfarbe, unterstrichen unter dem Zeiger.
    Canvas.Font.Color := TColor(Colors.Accent);
    if Hot = Ord(ASegment.Part) then
    begin
      Canvas.Font.Style := [fsUnderline];
    end;
  end;
  Canvas.TextRect(mRect, mText, [tfSingleLine, tfVerticalCenter, tfNoPrefix]);
end;

procedure TAtlasSummaryBar.Paint;
var
  mSegment: TAtlasSummarySegment;
  mLimit: Integer;
begin
  Layout;
  PaintChrome(True);
  Canvas.Font := Font;
  Canvas.Brush.Style := bsClear;
  mLimit := FButtons[TAtlasSummaryPart.Close].Left;
  if not FButtons[TAtlasSummaryPart.FixAll].IsEmpty then
  begin
    mLimit := FButtons[TAtlasSummaryPart.FixAll].Left;
  end;
  for mSegment in FSegments do
  begin
    if mSegment.Rect.Right <= mLimit then
    begin
      PaintSegment(mSegment);
    end;
  end;
  Canvas.Font := Font;
  if not FButtons[TAtlasSummaryPart.FixAll].IsEmpty then
  begin
    PaintButtonFace(FButtons[TAtlasSummaryPart.FixAll], TAtlasProblemsStrings.Text(TAtlasProblemsTextId.SummaryFixAll),
      Ord(TAtlasSummaryPart.FixAll), True);
  end;
  PaintButtonFace(FButtons[TAtlasSummaryPart.Close], cCloseGlyph, Ord(TAtlasSummaryPart.Close), True);
end;

end.
