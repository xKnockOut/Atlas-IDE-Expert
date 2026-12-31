/// <summary>Rechte Seite des Fensters „Atlas-Doku“: rollbare Doku-Ansicht mit Verweisen und Auswahl.</summary>
/// <remarks>
/// Rechte Seite des Fensters „Atlas-Doku“ (#2430): gesetzte Doku wie im Hover (TAtlasDocView) in voller Breite, mit
/// Mausrad und Bildtasten zu rollen, Links (Verweise und Adressen) per Klick, Auswahl mit Strg+C. Ohne Doku steht ein
/// Leertext da. Anders als die Doku-Box des Trackers wächst sie nicht mit dem Text, sondern rollt (Einzellösung).
/// </remarks>
unit Atlas.IDE.Help.DocBrowser.Hosting.DocBox;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Vcl.Documentation.View;

type
  TAtlasDocBrowserBox = class(TCustomControl)
  private
    FView: TAtlasDocView;
    FDoc: TAtlasDoc;
    FSignature: TAtlasDocSignature;
    FHasDoc: Boolean;
    FColors: TAtlasColors;
    FMono: TFont;
    FBuiltWidth: Integer;
    FEmptyText: string;
    FOnReference: TProc<TAtlasDocTarget>;
    FOnUrl: TProc<string>;
    FIssueUrl: TAtlasDocIssueUrl;
    /// <summary>Setzt die Doku für die aktuelle Breite neu (Zeilenumbruch) und zeichnet neu.</summary>
    procedure Rebuild;
    /// <summary>Will die Pfeil- und Bildtasten selbst, damit sie den Inhalt rollen statt den Fokus zu
    /// wechseln.</summary>
    procedure WMGetDlgCode(var AMessage: TWMGetDlgCode); message WM_GETDLGCODE;
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure CreateWnd; override;
    procedure ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>ADoc zeigen, oben beginnend; ASignature ordnet die Parameter.</summary>
    procedure SetDoc(const ADoc: TAtlasDoc; const ASignature: TAtlasDocSignature);
    /// <summary>Keine Doku: Leertext zeigen.</summary>
    procedure ClearDoc;
    /// <summary>Farben des Themas für Text, Verweise und Hintergrund; zeichnet neu.</summary>
    procedure SetColors(const AColors: TAtlasColors);
    /// <summary>Ausgewählter Text als Klartext ('' ohne Auswahl), für Strg+C.</summary>
    function SelectedText: string;
    /// <summary>Ansicht, die die Doku setzt und zeichnet; gehört der Box.</summary>
    property View: TAtlasDocView read FView;
    /// <summary>Text ohne Doku, etwa „Kein Element gewählt“.</summary>
    property EmptyText: string read FEmptyText write FEmptyText;
    /// <summary>Klick auf einen Verweis (Lauf Ref mit Fundort).</summary>
    property OnReference: TProc<TAtlasDocTarget> read FOnReference write FOnReference;
    /// <summary>Klick auf eine Adresse.</summary>
    property OnUrl: TProc<string> read FOnUrl write FOnUrl;
    /// <summary>Tracker für Issue-Links in Begründungen (#1123); nil: sie bleiben Text.</summary>
    property IssueUrl: TAtlasDocIssueUrl read FIssueUrl write FIssueUrl;
    /// <summary>Tasten im Textfeld (Fenster setzt die Navigation).</summary>
    property OnKeyDown;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  Vcl.Clipbrd,
  Atlas.Plugin.Documentation.Layout,
  Atlas.Plugin.Documentation.Typeset;

const
  /// <summary>Rand um die Doku bei 96 dpi.</summary>
  cInset = 6;
  cMonoName = 'Consolas';
  cMonoSize = 10;
  /// <summary>Pfeiltasten rollen ein Drittel eines Mausradschritts.</summary>
  cArrowSteps = 3;

{ TAtlasDocBrowserBox }

constructor TAtlasDocBrowserBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FView := TAtlasDocView.Create;
  FMono := TFont.Create;
  FMono.Name := cMonoName;
  FMono.Size := cMonoSize;
  FColors := TAtlasColors.Light;
  TabStop := True;
  DoubleBuffered := True;
end;

destructor TAtlasDocBrowserBox.Destroy;
begin
  FView.Free;
  FMono.Free;
  inherited Destroy;
end;

procedure TAtlasDocBrowserBox.Paint;
var
  mRect: TRect;
  mText: string;
begin
  Canvas.Brush.Color := TColor(FColors.Surface);
  Canvas.FillRect(ClientRect);
  if FHasDoc then
  begin
    FView.Paint(Canvas, FColors, ScaleValue(cInset), ScaleValue(cInset));
    Exit;
  end;
  // Leertext in gedämpfter Farbe, umbrochen.
  mRect := ClientRect;
  InflateRect(mRect, -ScaleValue(cInset), -ScaleValue(cInset));
  Canvas.Font := Font;
  Canvas.Font.Color := TColor(FColors.Muted);
  mText := FEmptyText;
  Canvas.TextRect(mRect, mText, [tfWordBreak, tfNoPrefix]);
end;

procedure TAtlasDocBrowserBox.Resize;
begin
  inherited Resize;
  Rebuild;
end;

procedure TAtlasDocBrowserBox.CreateWnd;
begin
  inherited CreateWnd;
  // Messen braucht ein Fenster.
  FBuiltWidth := -1;
  Rebuild;
end;

procedure TAtlasDocBrowserBox.ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean);
begin
  inherited ChangeScale(AM, AD, AIsDpiChange);
  FBuiltWidth := -1;
  Rebuild;
end;

procedure TAtlasDocBrowserBox.Rebuild;
var
  mWidth: Integer;
  mContent: TAtlasDocContent;
begin
  mWidth := ClientWidth - 2 * ScaleValue(cInset);
  if not HandleAllocated or (mWidth <= 0) or (ClientWidth = FBuiltWidth) then
  begin
    Exit;
  end;
  FBuiltWidth := ClientWidth;
  if not FHasDoc then
  begin
    FView.Clear;
    Invalidate;
    Exit;
  end;
  Canvas.Font := Font;
  mContent := TAtlasDocContent.Create(FDoc, FSignature, True);
  mContent.IssueUrl := FIssueUrl;
  FView.Build(Canvas, mContent, mWidth, TAtlasDocFonts.Create(FMono, Font, CurrentPPI), TAtlasDocLabelTexts.Current);
  FView.FitHeight(0, Max(ClientHeight - 2 * ScaleValue(cInset), 1));
  Invalidate;
end;

procedure TAtlasDocBrowserBox.SetDoc(const ADoc: TAtlasDoc; const ASignature: TAtlasDocSignature);
begin
  FDoc := ADoc;
  FSignature := ASignature;
  FHasDoc := True;
  FBuiltWidth := -1;
  Rebuild;
end;

procedure TAtlasDocBrowserBox.ClearDoc;
begin
  FDoc := Default(TAtlasDoc);
  FHasDoc := False;
  FBuiltWidth := -1;
  Rebuild;
  Invalidate;
end;

procedure TAtlasDocBrowserBox.SetColors(const AColors: TAtlasColors);
begin
  FColors := AColors;
  Invalidate;
end;

function TAtlasDocBrowserBox.SelectedText: string;
begin
  Result := FView.SelectedText;
end;

procedure TAtlasDocBrowserBox.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mLink: Integer;
  mX, mY: Integer;
begin
  inherited MouseDown(Button, Shift, X, Y);
  if (Button <> mbLeft) or not FHasDoc then
  begin
    Exit;
  end;
  if CanFocus and Showing then
  begin
    SetFocus;
  end;
  mX := X - ScaleValue(cInset);
  mY := Y - ScaleValue(cInset);
  mLink := FView.LinkAt(mX, mY);
  if mLink < 0 then
  begin
    FView.StartSelection(Canvas, mX, mY);
    Invalidate;
    Exit;
  end;
  case FView.Link(mLink).Kind of
    TAtlasDocLinkKind.Ref:
      if Assigned(FOnReference) then
      begin
        FOnReference(FView.Link(mLink).Target);
      end;
    TAtlasDocLinkKind.Url:
      if Assigned(FOnUrl) then
      begin
        FOnUrl(FView.Link(mLink).Url);
      end;
    TAtlasDocLinkKind.Toggle:
      begin
        FView.Toggle(Canvas);
        FView.FitHeight(0, Max(ClientHeight - 2 * ScaleValue(cInset), 1));
        Invalidate;
      end;
  end;
end;

procedure TAtlasDocBrowserBox.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mLink: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  if not FHasDoc then
  begin
    Exit;
  end;
  if FView.Selecting then
  begin
    FView.ExtendSelection(Canvas, X - ScaleValue(cInset), Y - ScaleValue(cInset));
    Invalidate;
    Exit;
  end;
  mLink := FView.LinkAt(X - ScaleValue(cInset), Y - ScaleValue(cInset));
  if mLink >= 0 then
  begin
    Cursor := crHandPoint;
  end
  else
  begin
    Cursor := crIBeam;
  end;
  if mLink <> FView.HotLink then
  begin
    FView.HotLink := mLink;
    Invalidate;
  end;
end;

procedure TAtlasDocBrowserBox.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  if FView.Selecting then
  begin
    FView.EndSelection;
    Invalidate;
  end;
end;

function TAtlasDocBrowserBox.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if not Result and FHasDoc then
  begin
    if FView.ScrollBy(-Sign(WheelDelta) * FView.WheelStep) then
    begin
      Invalidate;
    end;
    Result := True;
  end;
end;

procedure TAtlasDocBrowserBox.KeyDown(var Key: Word; Shift: TShiftState);
var
  mDelta: Integer;
begin
  inherited KeyDown(Key, Shift);
  if (ssCtrl in Shift) and ((Key = Ord('C')) or (Key = VK_INSERT)) and FView.HasSelection then
  begin
    Clipboard.AsText := FView.SelectedText;
    Key := 0;
    Exit;
  end;
  mDelta := 0;
  case Key of
    VK_UP:
      mDelta := -FView.WheelStep div cArrowSteps;
    VK_DOWN:
      mDelta := FView.WheelStep div cArrowSteps;
    VK_PRIOR:
      mDelta := -Max(ClientHeight - FView.WheelStep, FView.WheelStep);
    VK_NEXT:
      mDelta := Max(ClientHeight - FView.WheelStep, FView.WheelStep);
  end;
  if (mDelta <> 0) and FView.ScrollBy(mDelta) then
  begin
    Invalidate;
    Key := 0;
  end;
end;

procedure TAtlasDocBrowserBox.WMGetDlgCode(var AMessage: TWMGetDlgCode);
begin
  inherited;
  AMessage.Result := AMessage.Result or DLGC_WANTARROWS;
end;

end.
