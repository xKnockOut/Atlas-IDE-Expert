/// <summary>Basis für Popup, Parameter-Hint und Tooltip (#410): selbst gezeichnetes Fenster, das dem Editor nie den
/// Fokus nimmt.</summary>
/// <remarks>
/// Basis für Popup, Parameter-Hint und Tooltip von Atlas (#410): eigenes,
/// selbst gezeichnetes Fenster, das dem Editor nie den Fokus nimmt. Caret, IME
/// und Undo bleiben so beim Editor.
///   - WS_POPUP mit WS_EX_NOACTIVATE und WS_EX_TOOLWINDOW, Besitzer ist das
///     Hauptfenster der IDE; Schatten über CS_DROPSHADOW.
///   - WM_MOUSEACTIVATE liefert MA_NOACTIVATE: Klicks wählen, ohne zu aktivieren.
///   - Zeigen über SetWindowPos mit SWP_NOACTIVATE (wie THintWindow), nicht über Visible.
/// Aussehen nach dem Entwurf (#411): Farben aus TAtlasColors, Rahmen in
/// Akzentfarbe. Ohne eigene Farben (Colors) folgt das Fenster bei jedem Zeigen
/// dem Themendienst (TAtlasUiTheme.Colors, in der IDE deren Thema); der globale
/// VCL-Stil ist in der IDE nicht ihr Thema, das Fenster wäre im dunklen Editor
/// hell. Rahmen abgerundete Ecken (ab Windows 11 vom Fenstermanager mit
/// Kantenglättung, sonst über eine Fensterregion). Code (Namen, Signaturen)
/// steht in der Editorschrift (Font), Beschriftungen in der UI-Schrift (UIFont).
/// Maße (#412, #445): alle in logischen Pixeln (96 dpi), umgerechnet mit PPI =
/// DPI des Monitors am Caret mal Zoom des Editors (SetScaling). So wachsen Schrift,
/// Zeilen, Badges und Abstände gemeinsam.
/// Barrierefreiheit (#447): Jedes Fenster ist ein UI-Automation-Element mit
/// Rolle und Name; Announce lässt die Sprachausgabe einen Text vorlesen.
/// Tasten bekommt das Fenster nie; der Editor leitet sie über den Tastatur-Hook
/// weiter (Atlas.ToolsApi.Keys).</remarks>
unit Atlas.Vcl.Popup.Window;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Graphics,
  Vcl.Controls,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Popup.Accessibility,
  Atlas.Plugin.Diagnostics.Guard;

type
  TAtlasPopupWindow = class(TCustomControl)
  private type
    /// <summary>UI-Automation-Element des Fensters (#447).</summary>
    TAccess = record
      Provider: IAtlasRawElementProvider;
      /// <summary>Objekt hinter Provider, für Detach beim Schließen.</summary>
      Element: TAtlasAccessibleElement;
      Role: Integer;
      Name: string;
      /// <summary>Zuletzt vorgelesener Text.</summary>
      Announced: string;
    end;

    /// <summary>Wer die Ecken rundet: der Fenstermanager (Windows 11) oder eine Fensterregion.</summary>
    TCorners = record
      ByWindowManager: Boolean;
      /// <summary>CreateWnd hat entschieden, wer die Ecken rundet; vorher keine Region setzen.</summary>
      Known: Boolean;
    end;

    /// <summary>Farben und Rahmen des Fensters.</summary>
    TLook = record
      Colors: TAtlasColors;
      Border: TAtlasColor;
      /// <summary>Farben über Colors gesetzt; sonst folgt das Fenster beim Zeigen dem Themendienst.</summary>
      Own: Boolean;
    end;
  private
    FLook: TLook;
    FUIFont: TFont;
    FCorners: TCorners;
    FPPI: Integer;
    FAccess: TAccess;
    FGuardFeature: TAtlasFeature;
    /// <summary>Element für UI Automation, beim ersten Bedarf über CreateAccessible angelegt; nil ohne Rolle
    /// (SetAccessible) oder ohne Fenster.</summary>
    function Accessible: IAtlasRawElementProvider;
    /// <summary>WM_GETOBJECT, WM_MOUSEACTIVATE (MA_NOACTIVATE) und WM_NCHITTEST (HTCLIENT); False für alle
    /// übrigen Nachrichten.</summary>
    function HandleOwnMessage(var AMessage: TMessage): Boolean;
    /// <summary>Neue Editorschrift: UIFont folgt in Größe und Zeichensatz, in der Schriftart der IDE-Meldungen und
    /// etwas kleiner.</summary>
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
    /// <summary>Setzt eigene Farben (das Fenster folgt dann nicht mehr dem Themendienst) und die Rahmenfarbe auf deren
    /// Akzent; zeichnet neu.</summary>
    procedure SetColors(const AValue: TAtlasColors);
    /// <summary>Setzt die Rahmenfarbe, auch beim Fenstermanager, und zeichnet neu; gleiche Farbe ändert
    /// nichts.</summary>
    procedure SetBorderColor(AValue: TAtlasColor);
    /// <summary>Runde Ecken anwenden: ab Windows 11 Rahmenfarbe beim Fenstermanager, sonst eine Fensterregion in der
    /// aktuellen Größe. Ohne Fenster oder bevor die Art feststeht, nichts.</summary>
    procedure UpdateCorners;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    /// <summary>Alle Nachrichten geschützt (#493): Zeichnen, Maus, Tasten des Fensters.</summary>
    procedure WndProc(var Message: TMessage); override;
    procedure CreateWnd; override;
    procedure DestroyWnd; override;
    procedure Resize; override;
    /// <summary>Rahmen in BorderColor, sofern nicht der Fenstermanager ihn zeichnet.</summary>
    procedure PaintBorder;
    /// <summary>Logische Pixel (96 dpi) auf den Monitor des Fensters umrechnen.</summary>
    function Scale(AValue: Integer): Integer;
    /// <summary>Gefülltes Rechteck mit abgerundeten Ecken (ARadius logisch).</summary>
    procedure FillRounded(const ARect: TRect; AColor: TAtlasColor; ARadius: Integer);
    /// <summary>Umrandetes Rechteck mit abgerundeten Ecken, innen AFill (clNone = durchsichtig).</summary>
    procedure FrameRounded(const ARect: TRect; ALine: TAtlasColor; ARadius: Integer; AFill: TColor); overload;
    /// <summary>Wie oben, innen durchsichtig (AFill = clNone).</summary>
    procedure FrameRounded(const ARect: TRect; ALine: TAtlasColor; ARadius: Integer); overload;
    /// <summary>Rolle (cUiaListControlType, cUiaToolTipControlType) und Name für Screenreader.</summary>
    procedure SetAccessible(ARole: Integer; const AName: string);
    /// <summary>Element für UI Automation; Listen liefern hier eine TAtlasAccessibleList mit Einträgen.</summary>
    function CreateAccessible(ARole: Integer; const AName: string): TAtlasAccessibleElement; virtual;
    /// <summary>Objekt des Elements; nil, solange UI Automation nicht gefragt hat.</summary>
    property AccessibleObject: TAtlasAccessibleElement read FAccess.Element;
  public
    /// <summary>Feature, dem Fehler des Fensters angerechnet werden (Sicherung, #493); die Randmarken setzen es
    /// je Ebene.</summary>
    property GuardFeature: TAtlasFeature read FGuardFeature write FGuardFeature;
    /// <summary>Lässt einen Screenreader AText vorlesen; derselbe Text zweimal hintereinander nur einmal.</summary>
    procedure Announce(const AText: string);
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Zeigt das Fenster ohne Aktivierung an ABounds (Bildschirmkoordinaten).</summary>
    procedure ShowAt(const ABounds: TRect);
    /// <summary>Blendet das Fenster ohne Aktivierungswechsel aus, falls es sichtbar ist, und vergisst die letzte
    /// Ansage; das Fenster bleibt bestehen.</summary>
    procedure HidePopup;
    /// <summary>True, wenn das Fenster besteht und sichtbar ist.</summary>
    function IsShown: Boolean;
    /// <summary>Zeigt das Fenster in der Größe ASize unter APoint (Bildschirm) mit AGap logischen Pixeln Abstand, wie
    /// TAtlasAreaMonitor.PlaceBelow auf dem Monitor von APoint.</summary>
    procedure ShowBelow(const APoint: TPoint; const ASize: TSize; AGap: Integer);
    /// <summary>Arbeitsbereich des Monitors, auf dem APoint liegt.</summary>
    class function WorkAreaAt(const APoint: TPoint): TRect; static;
    /// <summary>Farben des Fensters; gesetzt bleiben sie fest, ungesetzt folgen sie beim Zeigen dem
    /// Themendienst.</summary>
    property Colors: TAtlasColors read FLook.Colors write SetColors;
    /// <summary>Rahmenfarbe; Standard Akzent, im Fehlerzustand des Hints Fehlerfarbe.</summary>
    property BorderColor: TAtlasColor read FLook.Border write SetBorderColor;
    /// <summary>Wirksame Pixel je Zoll: Monitor-DPI mal Zoom; Schriften in AFontName/AFontSize (Punkt).</summary>
    procedure SetScaling(AMonitorPPI: Integer; AZoom: Double; const AFontName: string; AFontSize: Integer);
    /// <summary>Wirksame Pixel je Zoll (Monitor-DPI mal Zoom).</summary>
    property PPI: Integer read FPPI;
    /// <summary>Schrift für Beschriftungen, folgt Font in der Größe.</summary>
    property UIFont: TFont read FUIFont;
    property Canvas;
    property Font;
  end;

  /// <summary>Monitor, auf dem ein Bereich überwiegend bzw. ein Punkt liegt, und Lage eines
  /// Fensters darauf. Nicht über eine Ecke fragen: Die rechte untere liegt schon außerhalb, bei einem maximierten
  /// Fenster auf dem Monitor daneben.</summary>
  TAtlasAreaMonitor = class
  public
    /// <summary>Arbeitsbereich des Monitors von AArea.</summary>
    class function WorkArea(const AArea: TRect): TRect; static;
    /// <summary>Pixel je Zoll des Monitors von AArea.</summary>
    class function PPI(const AArea: TRect): Integer; static;
    /// <summary>Pixel je Zoll des Monitors, auf dem APoint liegt.</summary>
    class function PPIAt(const APoint: TPoint): Integer; static;
    /// <summary>Lage für AWidth × AHeight unter APoint; ist darunter kein Platz, darüber, sonst nach links und oben
    /// in AWorkArea geschoben.</summary>
    class function PlaceBelow(const APoint: TPoint; AWidth, AHeight, AGap: Integer;
      const AWorkArea: TRect): TRect; static;
  end;

  /// <summary>Popup, das seinen Inhalt in Layout misst und zeichnet: Paint füllt die Fläche in Colors.Surface,
  /// zeichnet Layout und den Rahmen.</summary>
  TAtlasLayoutPopupWindow = class(TAtlasPopupWindow)
  protected
    /// <summary>Inhalt messen (ADraw = False) oder zeichnen; Ergebnis: benötigte Größe.</summary>
    function Layout(ADraw: Boolean): TSize; virtual; abstract;
    procedure Paint; override;
    /// <summary>AText ab AX, AY in AColor, nur wenn ADraw (sonst wird nur gemessen).</summary>
    procedure PutText(ADraw: Boolean; AX, AY: Integer; const AText: string; AColor: TAtlasColor);
    /// <summary>Wie PutText; AX rückt danach um die Breite von AText weiter (Text in Folge).</summary>
    procedure PutRun(ADraw: Boolean; var AX: Integer; AY: Integer; const AText: string; AColor: TAtlasColor);
  end;

  /// <summary>Auswahl über dem Editor (Entpacken, Einfügen, Hineinspringen): Dismiss blendet aus, Cancel blendet
  /// aus und meldet OnCancel; RowRect liefert die beim Anordnen gemerkte Fläche einer Zeile.</summary>
  TAtlasPickPopupWindow = class(TAtlasLayoutPopupWindow)
  private
    FOnCancel: TProc;
  protected
    /// <summary>Flächen der Zeilen, beim Anordnen gefüllt; leer ohne Zeilenliste.</summary>
    FRowRects: TArray<TRect>;
  public
    /// <summary>Blendet die Auswahl aus, ohne OnCancel zu melden (etwa nach einer Wahl).</summary>
    procedure Dismiss;
    /// <summary>Ausblenden und OnCancel melden.</summary>
    procedure Cancel;
    /// <summary>Fläche der Zeile AIndex; leer, wenn es sie nicht gibt.</summary>
    function RowRect(AIndex: Integer): TRect;
    /// <summary>Gerufen von Cancel, nachdem die Auswahl ausgeblendet ist; nil = keine Reaktion.</summary>
    property OnCancel: TProc read FOnCancel write FOnCancel;
  end;

/// <summary>TAtlasColor als TColor.</summary>
function ToColor(AColor: TAtlasColor): TColor;
/// <summary>Fläche AIndex aus ARects (Zeilen, Einträge eines Popups); leer, wenn es sie nicht gibt.</summary>
function RectAt(const ARects: TArray<TRect>; AIndex: Integer): TRect;

implementation

uses
  Atlas.Vcl.Popup.Draw,
  Winapi.DwmApi,
  System.Math,
  Vcl.Forms,
  Atlas.Vcl.Theme.Service;

const
  // Windows 11 (ab Build 22000); in älteren Winapi.DwmApi nicht deklariert.
  cDWMWA_WINDOW_CORNER_PREFERENCE = 33;
  cDWMWA_BORDER_COLOR = 34;
  cDWMWCP_ROUNDSMALL = 3;
  cCornerRadius = 6;
  /// <summary>UI-Schrift zu Editorschrift wie im Entwurf: 12 zu 13 px.</summary>
  cUIFontPixels = 12;
  cEditorFontPixels = 13;
  /// <summary>Kleinste Dichte (dpi) bei starkem Herauszoomen; darunter wären Ränder und Schrift unlesbar.</summary>
  cMinPPI = 48;

function RectAt(const ARects: TArray<TRect>; AIndex: Integer): TRect;
begin
  Result := TRect.Empty;
  if (AIndex >= 0) and (AIndex <= High(ARects)) then
  begin
    Result := ARects[AIndex];
  end;
end;

function ToColor(AColor: TAtlasColor): TColor;
begin
  // Eine Umwandlung für alle Popups.
  Result := Atlas.Vcl.Popup.Draw.ToColor(AColor);
end;

/// <summary>Ohne eigene Farben die des Themendienstes auf AWindow übernehmen; ein abweichender Rahmen
/// (Fehlerzustand) bleibt.</summary>
procedure FollowTheme(AWindow: TAtlasPopupWindow);
var
  mColors: TAtlasColors;
begin
  if AWindow.FLook.Own then
  begin
    Exit;
  end;
  mColors := TAtlasUiTheme.Colors;
  if AWindow.FLook.Border = AWindow.FLook.Colors.Accent then
  begin
    AWindow.FLook.Border := mColors.Accent;
  end;
  AWindow.FLook.Colors := mColors;
  AWindow.UpdateCorners;
end;

{ TAtlasPopupWindow }

constructor TAtlasPopupWindow.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  Visible := False;
  FUIFont := TFont.Create;
  FPPI := Screen.PixelsPerInch;
  FLook.Colors := TAtlasUiTheme.Colors;
  FLook.Border := FLook.Colors.Accent;
  Perform(CM_FONTCHANGED, 0, 0);
end;

destructor TAtlasPopupWindow.Destroy;
begin
  FUIFont.Free;
  inherited Destroy;
end;

procedure TAtlasPopupWindow.SetColors(const AValue: TAtlasColors);
begin
  FLook.Own := True;
  FLook.Colors := AValue;
  FLook.Border := AValue.Accent;
  UpdateCorners;
  Invalidate;
end;

procedure TAtlasPopupWindow.SetBorderColor(AValue: TAtlasColor);
begin
  if FLook.Border = AValue then
  begin
    Exit;
  end;
  FLook.Border := AValue;
  UpdateCorners;
  Invalidate;
end;

procedure TAtlasPopupWindow.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  Params.Style := WS_POPUP;
  // Nicht TOPMOST: Als Fenster im Besitz der IDE bleibt das Popup über ihr, liegt aber nicht über
  // Dialogen und Fenstern wie „Units suchen“, die danach geöffnet werden.
  Params.ExStyle := WS_EX_NOACTIVATE or WS_EX_TOOLWINDOW;
  Params.WindowClass.Style := Params.WindowClass.Style or CS_DROPSHADOW or CS_SAVEBITS;
  // Besitzer: Hauptfenster der IDE, damit das Popup mit ihr minimiert wird und über ihr bleibt.
  if Application.MainFormHandle <> 0 then
  begin
    Params.WndParent := Application.MainFormHandle;
  end
  else
  begin
    Params.WndParent := Application.Handle;
  end;
end;

procedure TAtlasPopupWindow.WndProc(var Message: TMessage);
begin
  try
    if not HandleOwnMessage(Message) then
    begin
      inherited WndProc(Message);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(FGuardFeature, E);
  end;
end;

procedure TAtlasPopupWindow.CreateWnd;
var
  mPreference: DWORD;
begin
  inherited CreateWnd;
  // Windows 11: runde Ecken mit Kantenglättung und Rahmen vom Fenstermanager.
  mPreference := cDWMWCP_ROUNDSMALL;
  FCorners.ByWindowManager := Succeeded(DwmSetWindowAttribute(Handle, cDWMWA_WINDOW_CORNER_PREFERENCE,
    @mPreference, SizeOf(mPreference)));
  FCorners.Known := True;
  UpdateCorners;
end;

procedure TAtlasPopupWindow.DestroyWnd;
begin
  FCorners.Known := False;
  if FAccess.Provider <> nil then
  begin
    // Erst lösen: Elemente, die UI Automation noch hält, fragen das Fenster dann nicht mehr.
    FAccess.Element.Detach;
    FAccess.Element := nil;
    TAtlasAccessibility.Release(WindowHandle);
    FAccess.Provider := nil;
  end;
  inherited DestroyWnd;
end;

procedure TAtlasPopupWindow.Resize;
begin
  inherited Resize;
  if not FCorners.ByWindowManager then
  begin
    UpdateCorners;
  end;
end;

function TAtlasPopupWindow.Accessible: IAtlasRawElementProvider;
begin
  if (FAccess.Provider = nil) and (FAccess.Role <> 0) and HandleAllocated then
  begin
    FAccess.Element := CreateAccessible(FAccess.Role, FAccess.Name);
    FAccess.Provider := FAccess.Element;
  end;
  Result := FAccess.Provider;
end;

function TAtlasPopupWindow.HandleOwnMessage(var AMessage: TMessage): Boolean;
begin
  Result := True;
  case AMessage.Msg of
    WM_GETOBJECT:
      begin
        AMessage.Result := TAtlasAccessibility.Answer(Handle, AMessage.WParam, AMessage.LParam, Accessible);
        // Nicht für UI Automation: wie bisher die VCL antworten lassen.
        Result := AMessage.Result <> 0;
      end;
    // Klicks wählen, ohne zu aktivieren.
    WM_MOUSEACTIVATE:
      AMessage.Result := MA_NOACTIVATE;
    WM_NCHITTEST:
      AMessage.Result := HTCLIENT;
  else
    Result := False;
  end;
end;

procedure TAtlasPopupWindow.CMFontChanged(var Message: TMessage);
begin
  inherited;
  if FUIFont = nil then
  begin
    Exit;
  end;
  // UI-Schrift der IDE, etwas kleiner als die Editorschrift (Entwurf: cUIFontPixels zu cEditorFontPixels).
  FUIFont.Name := Screen.MessageFont.Name;
  FUIFont.PixelsPerInch := Font.PixelsPerInch;
  FUIFont.Height := MulDiv(Font.Height, cUIFontPixels, cEditorFontPixels);
  FUIFont.Charset := Font.Charset;
end;

procedure TAtlasPopupWindow.UpdateCorners;
var
  mBorder: DWORD;
begin
  // Schon während inherited CreateWnd kommt WM_SIZE; eine Region mit der Größe von dann bliebe sonst stehen.
  if not HandleAllocated or not FCorners.Known then
  begin
    Exit;
  end;
  if FCorners.ByWindowManager then
  begin
    mBorder := DWORD(FLook.Border);
    DwmSetWindowAttribute(Handle, cDWMWA_BORDER_COLOR, @mBorder, SizeOf(mBorder));
  end
  else
  begin
    // Ältere Windows-Versionen: Region mit runden Ecken; das Fenster übernimmt sie.
    SetWindowRgn(Handle, CreateRoundRectRgn(0, 0, Width + 1, Height + 1, Scale(2 * cCornerRadius),
      Scale(2 * cCornerRadius)), IsWindowVisible(Handle));
  end;
end;

procedure TAtlasPopupWindow.PaintBorder;
begin
  // Unter Windows 11 zeichnet der Fenstermanager den Rahmen (DWMWA_BORDER_COLOR).
  if FCorners.ByWindowManager then
  begin
    Exit;
  end;
  FrameRounded(ClientRect, FLook.Border, cCornerRadius);
end;

function TAtlasPopupWindow.Scale(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, FPPI, 96);
end;

procedure TAtlasPopupWindow.FillRounded(const ARect: TRect; AColor: TAtlasColor; ARadius: Integer);
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(AColor);
  Canvas.Pen.Style := psClear;
  // Bei psClear zeichnet RoundRect ein Pixel kleiner; deshalb +1.
  Canvas.RoundRect(ARect.Left, ARect.Top, ARect.Right + 1, ARect.Bottom + 1, Scale(2 * ARadius),
    Scale(2 * ARadius));
  Canvas.Pen.Style := psSolid;
end;

procedure TAtlasPopupWindow.FrameRounded(const ARect: TRect; ALine: TAtlasColor; ARadius: Integer;
  AFill: TColor);
begin
  if AFill = clNone then
  begin
    Canvas.Brush.Style := bsClear;
  end
  else
  begin
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := AFill;
  end;
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Color := ToColor(ALine);
  Canvas.RoundRect(ARect.Left, ARect.Top, ARect.Right, ARect.Bottom, Scale(2 * ARadius), Scale(2 * ARadius));
  Canvas.Brush.Style := bsSolid;
end;

procedure TAtlasPopupWindow.FrameRounded(const ARect: TRect; ALine: TAtlasColor; ARadius: Integer);
begin
  FrameRounded(ARect, ALine, ARadius, clNone);
end;

procedure TAtlasPopupWindow.SetAccessible(ARole: Integer; const AName: string);
begin
  FAccess.Role := ARole;
  FAccess.Name := AName;
end;

function TAtlasPopupWindow.CreateAccessible(ARole: Integer; const AName: string): TAtlasAccessibleElement;
begin
  Result := TAtlasAccessibleElement.Create(Handle, ARole, AName);
end;

procedure TAtlasPopupWindow.Announce(const AText: string);
begin
  if (AText = FAccess.Announced) or not IsShown then
  begin
    Exit;
  end;
  FAccess.Announced := AText;
  TAtlasAccessibility.Announce(Accessible, AText);
end;

procedure TAtlasPopupWindow.ShowAt(const ABounds: TRect);
begin
  HandleNeeded;
  FollowTheme(Self);
  // Erst Größe, dann ohne Aktivierung zeigen; Visible bleibt False wie bei THintWindow.
  SetBounds(ABounds.Left, ABounds.Top, ABounds.Width, ABounds.Height);
  // SWP_NOOWNERZORDER: Ohne das sortiert Windows die ganze Gruppe der Fenster mit demselben Owner (IDE-
  // Hauptfenster) um und schickt dabei jedem ihrer Threads eine Nachricht. Das IME-Fenster des Parser-Threads
  // der IDE gehört dazu; wartet der Thread gerade, hängt die IDE ohne Meldung (Klick in den Editor).
  SetWindowPos(Handle, HWND_TOP, ABounds.Left, ABounds.Top, ABounds.Width, ABounds.Height,
    SWP_NOACTIVATE or SWP_SHOWWINDOW or SWP_NOOWNERZORDER);
  Invalidate;
end;

procedure TAtlasPopupWindow.HidePopup;
begin
  FAccess.Announced := '';
  if HandleAllocated and IsWindowVisible(Handle) then
  begin
    ShowWindow(Handle, SW_HIDE);
  end;
end;

function TAtlasPopupWindow.IsShown: Boolean;
begin
  Result := HandleAllocated and IsWindowVisible(Handle);
end;

/// <summary>Arbeitsbereich von AMonitor; nil: der des Hauptmonitors.</summary>
function WorkAreaOf(AMonitor: TMonitor): TRect;
begin
  if AMonitor <> nil then
  begin
    Result := AMonitor.WorkareaRect;
  end
  else
  begin
    Result := Screen.WorkAreaRect;
  end;
end;

procedure TAtlasPopupWindow.ShowBelow(const APoint: TPoint; const ASize: TSize; AGap: Integer);
begin
  ShowAt(TAtlasAreaMonitor.PlaceBelow(APoint, ASize.cx, ASize.cy, Scale(AGap), WorkAreaAt(APoint)));
end;

class function TAtlasPopupWindow.WorkAreaAt(const APoint: TPoint): TRect;
begin
  Result := WorkAreaOf(Screen.MonitorFromPoint(APoint, mdNearest));
end;

procedure TAtlasPopupWindow.SetScaling(AMonitorPPI: Integer; AZoom: Double; const AFontName: string;
  AFontSize: Integer);
begin
  FPPI := Max(cMinPPI, Round(AMonitorPPI * AZoom));
  if AFontName <> '' then
  begin
    Font.Name := AFontName;
  end;
  Font.PixelsPerInch := FPPI;
  // Erst nach PixelsPerInch: Size rechnet mit der neuen Dichte in die Höhe um.
  Font.Size := AFontSize;
  UpdateCorners;
end;

/// <summary>Pixel je Zoll von AMonitor; nil: die des Bildschirms.</summary>
function PixelsOf(AMonitor: TMonitor): Integer;
begin
  if AMonitor <> nil then
  begin
    Result := AMonitor.PixelsPerInch;
  end
  else
  begin
    Result := Screen.PixelsPerInch;
  end;
end;

{ TAtlasAreaMonitor }

class function TAtlasAreaMonitor.WorkArea(const AArea: TRect): TRect;
begin
  Result := WorkAreaOf(Screen.MonitorFromRect(AArea, mdNearest));
end;

class function TAtlasAreaMonitor.PPI(const AArea: TRect): Integer;
begin
  Result := PixelsOf(Screen.MonitorFromRect(AArea, mdNearest));
end;

class function TAtlasAreaMonitor.PPIAt(const APoint: TPoint): Integer;
begin
  Result := PixelsOf(Screen.MonitorFromPoint(APoint, mdNearest));
end;

class function TAtlasAreaMonitor.PlaceBelow(const APoint: TPoint; AWidth, AHeight, AGap: Integer;
  const AWorkArea: TRect): TRect;
var
  mLeft, mTop: Integer;
begin
  mLeft := Max(Min(APoint.X, AWorkArea.Right - AWidth), AWorkArea.Left);
  mTop := APoint.Y + AGap;
  // Unten kein Platz: über die Stelle.
  if mTop + AHeight > AWorkArea.Bottom then
  begin
    mTop := APoint.Y - AGap - AHeight;
  end;
  mTop := Max(mTop, AWorkArea.Top);
  Result := Rect(mLeft, mTop, mLeft + AWidth, mTop + AHeight);
end;

{ TAtlasLayoutPopupWindow }

procedure TAtlasLayoutPopupWindow.Paint;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Surface);
  Canvas.FillRect(ClientRect);
  Layout(True);
  PaintBorder;
end;

procedure TAtlasLayoutPopupWindow.PutText(ADraw: Boolean; AX, AY: Integer; const AText: string; AColor: TAtlasColor);
begin
  if ADraw then
  begin
    Canvas.Font.Color := ToColor(AColor);
    Canvas.TextOut(AX, AY, AText);
  end;
end;

procedure TAtlasLayoutPopupWindow.PutRun(ADraw: Boolean; var AX: Integer; AY: Integer; const AText: string;
  AColor: TAtlasColor);
begin
  PutText(ADraw, AX, AY, AText, AColor);
  Inc(AX, Canvas.TextWidth(AText));
end;

{ TAtlasPickPopupWindow }

procedure TAtlasPickPopupWindow.Dismiss;
begin
  HidePopup;
end;

procedure TAtlasPickPopupWindow.Cancel;
begin
  Dismiss;
  if Assigned(FOnCancel) then
  begin
    FOnCancel();
  end;
end;

function TAtlasPickPopupWindow.RowRect(AIndex: Integer): TRect;
begin
  Result := RectAt(FRowRects, AIndex);
end;

end.
