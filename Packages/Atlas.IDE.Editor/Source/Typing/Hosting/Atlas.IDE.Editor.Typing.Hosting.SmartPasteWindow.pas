/// <summary>Einfügen mit uses-Ergänzung, Fensterteil (nur VCL): kleines, nicht modales Fenster an der
/// Einfügestelle.</summary>
/// <remarks>
/// Einfügen mit uses-Ergänzung (#515), Fensterteil (nur VCL): kleines, nicht
/// modales Fenster an der Einfügestelle.
///   3 Units ergänzen: Data.DB, System.JSON, …
///   › TList:  keine · System.Classes · System.Generics.Collections
///   Übernehmen (Enter) · Verwerfen (Esc)
/// Mehrdeutige Bezeichner stehen je in einer Zeile; gewählt ist zuerst
/// „keine“. ↑/↓ wechseln die Zeile, ←/→ die Unit (die IDE-Seite leitet die
/// Tasten weiter, das Fenster bekommt nie den Fokus), ein Klick wählt direkt.
/// Die Überschrift zählt eindeutige und gewählte Units.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.SmartPasteWindow;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Graphics,
  Vcl.Controls,
  Atlas.IDE.Editor.Typing.Contract.SmartPaste,
  Atlas.Vcl.Popup.Window;

type
  TAtlasSmartPasteWindow = class(TAtlasPickPopupWindow)
  public const
    /// <summary>Abstand unter der Einfügestelle, logische Pixel.</summary>
    cGap = 4;
  private
    FAnalysis: TAtlasPasteAnalysis;
    FRules: IAtlasSmartPasteRules;
    FRow: Integer;
    FOptionRects: TArray<TArray<TRect>>;
    FAcceptRect: TRect;
    FCancelRect: TRect;
    FOnAccept: TProc;
    /// <summary>Zeile der Wahl AIndex bei AY; merkt die Flächen der Units und liefert das rechte Ende.</summary>
    function LayoutChoice(ADraw: Boolean; AIndex, AY, ATextHeight: Integer): Integer;
    /// <summary>Fußzeile „Übernehmen · Verwerfen“ bei AY; merkt beide Flächen und liefert das rechte Ende.</summary>
    function LayoutFooter(ADraw: Boolean; AY, ATextHeight: Integer): Integer;
    /// <summary>Überschrift: wie viele bzw. welche Units ergänzt werden.</summary>
    function Title: string;
  protected
    function Layout(ADraw: Boolean): TSize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeigt AAnalysis unter APoint (Bildschirm).</summary>
    procedure ShowFor(const AAnalysis: TAtlasPasteAnalysis; const APoint: TPoint);
    /// <summary>Nächste bzw. vorige Zeile mit Auswahl; False ohne Auswahlzeilen.</summary>
    function MoveRow(ADelta: Integer): Boolean;
    /// <summary>Nächste bzw. vorige Unit der aktuellen Zeile (keine, dann die Units); False ohne
    /// Auswahlzeilen.</summary>
    function MoveChoice(ADelta: Integer): Boolean;
    /// <summary>In Zeile ARow die Unit AOption wählen (-1 = keine).</summary>
    procedure Choose(ARow, AOption: Integer);
    /// <summary>Fläche der Wahl AOption (-1 = keine) in Zeile ARow; leer, wenn es sie nicht gibt.</summary>
    function OptionRect(ARow, AOption: Integer): TRect;
    /// <summary>Schließt das Fenster und meldet OnAccept.</summary>
    procedure Accept;
    /// <summary>Fläche des Links „Übernehmen“.</summary>
    function AcceptRect: TRect;
    /// <summary>Gezeigte Analyse.</summary>
    property Analysis: TAtlasPasteAnalysis read FAnalysis;
    /// <summary>Zeile mit Auswahl, auf der die Tastatur steht.</summary>
    property Row: Integer read FRow;
    /// <summary>Überschrift des Fensters.</summary>
    property Caption: string read Title;
    /// <summary>„Übernehmen“ wurde gewählt.</summary>
    property OnAccept: TProc read FOnAccept write FOnAccept;
    /// <summary>Wählt die Units und bildet die Namen der Überschrift; ohne bleibt die Überschrift leer.</summary>
    property Rules: IAtlasSmartPasteRules read FRules write FRules;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Editor.Typing.Hosting.Texts,
  Atlas.Vcl.Popup.Accessibility;

const
  cPad = 10;
  cRowGap = 4;
  cSeparator = '  ·  ';
  cMarker = '› ';

{ TAtlasSmartPasteWindow }

constructor TAtlasSmartPasteWindow.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  GuardFeature := TAtlasFeature.SmartPaste;
  SetAccessible(cUiaToolTipControlType, TAtlasTypingUiTexts.Text(TAtlasTypingUiTextId.SmartPasteName));
end;

function TAtlasSmartPasteWindow.Title: string;
var
  mUnits: TArray<string>;
begin
  mUnits := nil;
  if FRules <> nil then
  begin
    mUnits := FRules.Selected(FAnalysis);
  end;
  if Length(mUnits) = 0 then
  begin
    Result := TAtlasTypingUiTexts.Text(TAtlasTypingUiTextId.SmartPasteNone);
  end
  else if Length(mUnits) = 1 then
  begin
    Result := TAtlasTypingUiTexts.Fmt(TAtlasTypingUiTextId.SmartPasteOne, [mUnits[0]]);
  end
  else
  begin
    Result := TAtlasTypingUiTexts.Fmt(TAtlasTypingUiTextId.SmartPasteTitle, [Length(mUnits),
      FRules.Named(mUnits)]);
  end;
end;

procedure TAtlasSmartPasteWindow.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mIndex, mOption: Integer;
  mPoint: TPoint;
begin
  inherited;
  if Button <> mbLeft then
  begin
    Exit;
  end;
  mPoint := TPoint.Create(X, Y);
  if PtInRect(FAcceptRect, mPoint) then
  begin
    Accept;
    Exit;
  end;
  if PtInRect(FCancelRect, mPoint) then
  begin
    Cancel;
    Exit;
  end;
  for mIndex := 0 to High(FOptionRects) do
  begin
    for mOption := 0 to High(FOptionRects[mIndex]) do
    begin
      if PtInRect(FOptionRects[mIndex][mOption], mPoint) then
      begin
        Choose(mIndex, mOption - 1);
        Exit;
      end;
    end;
  end;
end;

procedure TAtlasSmartPasteWindow.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mIndex, mOption: Integer;
  mHot: Boolean;
  mPoint: TPoint;
begin
  inherited;
  mPoint := TPoint.Create(X, Y);
  mHot := PtInRect(FAcceptRect, mPoint) or PtInRect(FCancelRect, mPoint);
  for mIndex := 0 to High(FOptionRects) do
  begin
    for mOption := 0 to High(FOptionRects[mIndex]) do
    begin
      if PtInRect(FOptionRects[mIndex][mOption], mPoint) then
      begin
        mHot := True;
      end;
    end;
  end;
  if mHot then
  begin
    Cursor := crHandPoint;
  end
  else
  begin
    Cursor := crDefault;
  end;
end;

function TAtlasSmartPasteWindow.Layout(ADraw: Boolean): TSize;
var
  mX, mY, mTextHeight, mWidth, mIndex: Integer;
begin
  Canvas.Font := UIFont;
  mTextHeight := Canvas.TextHeight('Wg');
  if ADraw then
  begin
    Canvas.Brush.Style := bsClear;
  end;
  mX := Scale(cPad);
  mY := Scale(cPad);
  Canvas.Font.Style := [fsBold];
  PutRun(ADraw, mX, mY, Title, Colors.Text);
  mWidth := mX;
  Canvas.Font.Style := [];
  SetLength(FOptionRects, Length(FAnalysis.Choices));
  for mIndex := 0 to High(FAnalysis.Choices) do
  begin
    mY := mY + mTextHeight + Scale(cRowGap);
    mWidth := Max(mWidth, LayoutChoice(ADraw, mIndex, mY, mTextHeight));
  end;
  // Fußzeile mit den beiden Links.
  mY := mY + mTextHeight + Scale(cRowGap) * 2;
  mWidth := Max(mWidth, LayoutFooter(ADraw, mY, mTextHeight));
  if ADraw then
  begin
    Canvas.Brush.Style := bsSolid;
  end;
  Result.cx := mWidth + Scale(cPad);
  Result.cy := mY + mTextHeight + Scale(cPad);
end;

function TAtlasSmartPasteWindow.LayoutChoice(ADraw: Boolean; AIndex, AY, ATextHeight: Integer): Integer;
var
  mChoice: TAtlasPasteChoice;
  mText: string;
  mOption: Integer;
  mRects: TArray<TRect>;
begin
  mChoice := FAnalysis.Choices[AIndex];
  Result := Scale(cPad);
  mText := mChoice.Name + ':  ';
  if AIndex = FRow then
  begin
    mText := cMarker + mText;
  end
  else
  begin
    Result := Result + Canvas.TextWidth(cMarker);
  end;
  PutRun(ADraw, Result, AY, mText, Colors.Muted);
  mRects := nil;
  for mOption := -1 to High(mChoice.Units) do
  begin
    mText := TAtlasTypingUiTexts.Text(TAtlasTypingUiTextId.SmartPasteNoUnit);
    if mOption >= 0 then
    begin
      PutRun(ADraw, Result, AY, cSeparator, Colors.Muted);
      mText := mChoice.Units[mOption];
    end;
    if mOption = mChoice.Chosen then
    begin
      Canvas.Font.Style := [fsBold];
    end;
    mRects := mRects + [Rect(Result, AY, Result + Canvas.TextWidth(mText), AY + ATextHeight)];
    if mOption = mChoice.Chosen then
    begin
      PutRun(ADraw, Result, AY, mText, Colors.Accent);
    end
    else
    begin
      PutRun(ADraw, Result, AY, mText, Colors.Text);
    end;
    Canvas.Font.Style := [];
  end;
  FOptionRects[AIndex] := mRects;
end;

function TAtlasSmartPasteWindow.LayoutFooter(ADraw: Boolean; AY, ATextHeight: Integer): Integer;
var
  mAccept, mCancel: string;
begin
  mAccept := TAtlasTypingUiTexts.Text(TAtlasTypingUiTextId.SmartPasteAccept);
  mCancel := TAtlasTypingUiTexts.Text(TAtlasTypingUiTextId.SmartPasteCancel);
  Result := Scale(cPad);
  FAcceptRect := Rect(Result, AY, Result + Canvas.TextWidth(mAccept), AY + ATextHeight);
  PutRun(ADraw, Result, AY, mAccept, Colors.Accent);
  PutRun(ADraw, Result, AY, cSeparator, Colors.Muted);
  FCancelRect := Rect(Result, AY, Result + Canvas.TextWidth(mCancel), AY + ATextHeight);
  PutRun(ADraw, Result, AY, mCancel, Colors.Accent);
end;

procedure TAtlasSmartPasteWindow.ShowFor(const AAnalysis: TAtlasPasteAnalysis; const APoint: TPoint);
var
  mSize: TSize;
  mArea: TRect;
  mLeft, mTop: Integer;
begin
  FAnalysis := AAnalysis;
  FRow := 0;
  if Length(FAnalysis.Choices) = 0 then
  begin
    FRow := -1;
  end;
  HandleNeeded;
  mSize := Layout(False);
  mArea := WorkAreaAt(APoint);
  mLeft := Min(APoint.X, mArea.Right - mSize.cx);
  mTop := APoint.Y + Scale(cGap);
  if mTop + mSize.cy > mArea.Bottom then
  begin
    mTop := APoint.Y - Scale(cGap) - mSize.cy;
  end;
  ShowAt(Rect(Max(mLeft, mArea.Left), Max(mTop, mArea.Top), Max(mLeft, mArea.Left) + mSize.cx,
    Max(mTop, mArea.Top) + mSize.cy));
  Announce(Title);
end;

function TAtlasSmartPasteWindow.MoveRow(ADelta: Integer): Boolean;
var
  mCount: Integer;
begin
  mCount := Length(FAnalysis.Choices);
  Result := mCount > 0;
  if not Result then
  begin
    Exit;
  end;
  FRow := ((FRow + ADelta) mod mCount + mCount) mod mCount;
  Invalidate;
end;

function TAtlasSmartPasteWindow.MoveChoice(ADelta: Integer): Boolean;
var
  mCount, mOption: Integer;
begin
  Result := (FRow >= 0) and (FRow <= High(FAnalysis.Choices));
  if not Result then
  begin
    Exit;
  end;
  // Wahl -1 (keine) bis High(Units), ringsum.
  mCount := Length(FAnalysis.Choices[FRow].Units) + 1;
  mOption := ((FAnalysis.Choices[FRow].Chosen + 1 + ADelta) mod mCount + mCount) mod mCount - 1;
  Choose(FRow, mOption);
end;

procedure TAtlasSmartPasteWindow.Choose(ARow, AOption: Integer);
begin
  if (ARow < 0) or (ARow > High(FAnalysis.Choices)) or (AOption < -1) or
    (AOption > High(FAnalysis.Choices[ARow].Units)) then
  begin
    Exit;
  end;
  FRow := ARow;
  FAnalysis.Choices[ARow].Chosen := AOption;
  if IsShown then
  begin
    // Die Überschrift ändert ihre Länge: neu ausmessen.
    ShowFor(FAnalysis, BoundsRect.TopLeft - Point(0, Scale(cGap)));
    FRow := ARow;
    Invalidate;
  end;
end;

function TAtlasSmartPasteWindow.OptionRect(ARow, AOption: Integer): TRect;
begin
  Result := TRect.Empty;
  if (ARow >= 0) and (ARow <= High(FOptionRects)) and (AOption + 1 >= 0) and
    (AOption + 1 <= High(FOptionRects[ARow])) then
  begin
    Result := FOptionRects[ARow][AOption + 1];
  end;
end;

procedure TAtlasSmartPasteWindow.Accept;
begin
  Dismiss;
  if Assigned(FOnAccept) then
  begin
    FOnAccept();
  end;
end;

function TAtlasSmartPasteWindow.AcceptRect: TRect;
begin
  Result := FAcceptRect;
end;

end.
