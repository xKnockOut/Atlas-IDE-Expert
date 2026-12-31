/// <summary>Scrollen der Tafel mit Mausrad, Bild auf/ab, Pos1/Ende und am Rand beim Ziehen.</summary>
/// <remarks>
/// Scrollen der Tafel (#1440, #3096): Die VCL-Scrollbox scrollt
/// nicht selbst mit dem Mausrad, und WM_MOUSEWHEEL landet beim Fenster unter dem
/// Zeiger bzw. beim fokussierten Steuerelement. Der Scroller nimmt das Rad über
/// Application.OnMessage für alle Bereiche ab (innerste Fläche, die noch scrollen
/// kann, zuerst), dazu Bild auf/ab und Pos1/Ende und das Scrollen am Rand beim
/// Ziehen. Die Schritte rechnen die Regeln (IAtlasWelcomeScrollRules).</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.Board.Scroller;

interface

uses
  Winapi.Windows,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Vcl.AppEvnts,
  Atlas.IDE.Welcome.Page.Contract.Rules,
  Atlas.IDE.Welcome.Page.Hosting.Board.Shared;

type
  /// <summary>Scrollen der Tafel (#1440): Mausrad über allen Bereichen, Bild auf/ab und Pos1/Ende, Scrollen am
  /// Rand beim Ziehen eines Bereichs.</summary>
  TAtlasWelcomeBoardScroller = class(TComponent)
  private
    FBoard: TAtlasWelcomeBoardBase;
    FEvents: TApplicationEvents;
    FWheelRest: Integer;
    FEdgeTimer: TTimer;
    FEdgePoint: TPoint;
    /// <summary>Nachrichten der Anwendung: Mausrad und Scrolltasten über der Tafel abfangen.</summary>
    procedure AppMessage(var Msg: TMsg; var Handled: Boolean);
    /// <summary>Mausrad über der Tafel; True = die Nachricht gehört ihr.</summary>
    function WheelMessage(const AMsg: TMsg): Boolean;
    /// <summary>Scrolltaste über der Tafel; False, wenn das Steuerelement die Taste selbst braucht.</summary>
    function KeyMessage(const AMsg: TMsg): Boolean;
    /// <summary>Scrollt die Fläche AControl um AWheelDelta; False, wenn sie nicht weiter kann.</summary>
    function ScrollArea(AControl: TWinControl; AWheelDelta: Integer): Boolean;
    /// <summary>Scrollt eine Scrollbox oder einen Frame um AWheelDelta; False, wenn sie nicht weiter kann.</summary>
    function ScrollBoxArea(AControl: TScrollingWinControl; AWheelDelta: Integer): Boolean;
    /// <summary>Scrollt ein Fenster mit eigener senkrechter Leiste zeilenweise; False, wenn es nicht weiter
    /// kann.</summary>
    function ScrollWindowArea(AControl: TWinControl; AWheelDelta: Integer): Boolean;
    /// <summary>Schritt beim Ziehen am oberen oder unteren Rand; 0 ohne Ziehen oder außerhalb des Randes.</summary>
    function EdgeStep: Integer;
    /// <summary>Zeitgeber beim Ziehen am Rand: einen Schritt scrollen, am Ende anhalten.</summary>
    procedure EdgeTick(Sender: TObject);
  public
    /// <summary>Legt den Zeitgeber für das Scrollen am Rand an und hängt sich an die Nachrichten der
    /// Anwendung.</summary>
    constructor Create(ABoard: TAtlasWelcomeBoardBase); reintroduce;
    destructor Destroy; override;
    /// <summary>Keine Nachrichten und kein Takt mehr (vor dem Abbau der Bereiche).</summary>
    procedure Stop;
    /// <summary>Beim Ziehen: Zeiger an AScreen; scrollt am oberen und unteren Rand der Seite.</summary>
    procedure UpdateEdgeScroll(const AScreen: TPoint);
    /// <summary>Mausrad über AControl (#1440): die innerste Fläche, die in die Richtung noch scrollen kann, sonst
    /// die Seite. AWheelDelta wie WM_MOUSEWHEEL (positiv = nach oben). False = AControl liegt nicht in der Tafel
    /// oder nichts kann sich mehr bewegen.</summary>
    function ScrollWheel(AControl: TControl; AWheelDelta: Integer): Boolean;
    /// <summary>Seite mit Bild auf/ab bzw. Pos1/Ende scrollen; False = Position unverändert.</summary>
    function ScrollKey(AKey: TAtlasWelcomeScrollKey): Boolean;
    /// <summary>Taste der Seite zu AKey (VK_PRIOR, VK_NEXT, VK_HOME, VK_END ohne Alt); None = keine.</summary>
    class function ScrollKeyOf(AKey: Word; AShift: TShiftState): TAtlasWelcomeScrollKey; static;
    /// <summary>Behält AControl Bild auf/ab und Pos1/Ende für sich (Eingabefeld, Liste, Auswahlfeld)?</summary>
    class function OwnsScrollKeys(AControl: TControl): Boolean; static;
    /// <summary>Takt für das Scrollen am Rand beim Ziehen; läuft nur, solange gescrollt wird.</summary>
    property EdgeTimer: TTimer read FEdgeTimer;
  end;

implementation

uses
  Winapi.Messages,
  System.SysUtils,
  Vcl.StdCtrls,
  Atlas.IDE.Welcome.Page.Hosting.Rules,
  Atlas.Plugin.Diagnostics.Guard;

const
  /// <summary>Takt des Rollens am Rand beim Ziehen (ms).</summary>
  cEdgeScrollInterval = 40;
  /// <summary>Höhe einer Zeile beim Mausrad in logischen Pixeln (96 dpi).</summary>
  cLineHeight = 20;
  /// <summary>Breite des Randstreifens, in dem beim Ziehen gescrollt wird (logische Pixel).</summary>
  cEdgeWidth = 32;
  /// <summary>Größter Schritt je Takt beim Scrollen am Rand (logische Pixel).</summary>
  cEdgeStep = 24;

{ TAtlasWelcomeBoardScroller }

constructor TAtlasWelcomeBoardScroller.Create(ABoard: TAtlasWelcomeBoardBase);
begin
  inherited Create(ABoard);
  FBoard := ABoard;
  FEdgeTimer := TTimer.Create(Self);
  FEdgeTimer.Enabled := False;
  FEdgeTimer.Interval := cEdgeScrollInterval;
  FEdgeTimer.OnTimer := EdgeTick;
  FEvents := TApplicationEvents.Create(nil);
  FEvents.OnMessage := AppMessage;
end;

destructor TAtlasWelcomeBoardScroller.Destroy;
begin
  Stop;
  inherited;
end;

procedure TAtlasWelcomeBoardScroller.AppMessage(var Msg: TMsg; var Handled: Boolean);
begin
  if Handled or not FBoard.Showing then
  begin
    Exit;
  end;
  try
    case Msg.message of
      WM_MOUSEWHEEL:
        Handled := WheelMessage(Msg);
      WM_KEYDOWN:
        Handled := KeyMessage(Msg);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.WelcomePage, E);
  end;
end;

function TAtlasWelcomeBoardScroller.WheelMessage(const AMsg: TMsg): Boolean;
var
  mControl: TControl;
begin
  // Strg (Zoom) und Umschalt (waagerecht) bleiben beim Fenster. Unter Win64 kann wParam vorzeichenerweitert über
  // 32 Bit reichen: erst auf Cardinal kürzen, sonst ERangeError im Debug-Build.
  Result := False;
  if (LoWord(Cardinal(AMsg.wParam)) and (MK_CONTROL or MK_SHIFT)) <> 0 then
  begin
    Exit;
  end;
  mControl := FindDragTarget(AMsg.pt, True);
  if not FBoard.Contains(mControl) then
  begin
    Exit;
  end;
  ScrollWheel(mControl, SmallInt(HiWord(Cardinal(AMsg.wParam))));
  // Auch am Ende: Über der Seite gehört das Rad ihr, sonst scrollte das fokussierte Fenster (der Editor).
  Result := True;
end;

function TAtlasWelcomeBoardScroller.KeyMessage(const AMsg: TMsg): Boolean;
var
  mControl: TControl;
  mKey: TAtlasWelcomeScrollKey;
begin
  Result := False;
  mControl := FindControl(AMsg.hwnd);
  if not FBoard.Contains(mControl) or OwnsScrollKeys(mControl) then
  begin
    Exit;
  end;
  mKey := ScrollKeyOf(Word(AMsg.wParam), KeyDataToShiftState(AMsg.lParam));
  if mKey <> TAtlasWelcomeScrollKey.None then
  begin
    ScrollKey(mKey);
    Result := True;
  end;
end;

function TAtlasWelcomeBoardScroller.ScrollArea(AControl: TWinControl; AWheelDelta: Integer): Boolean;
begin
  if AControl is TScrollingWinControl then
  begin
    Result := ScrollBoxArea(TScrollingWinControl(AControl), AWheelDelta);
  end
  else
  begin
    Result := ScrollWindowArea(AControl, AWheelDelta);
  end;
end;

function TAtlasWelcomeBoardScroller.ScrollBoxArea(AControl: TScrollingWinControl; AWheelDelta: Integer): Boolean;
var
  mBar: TControlScrollBar;
  mMax, mPixels: Integer;
begin
  // Scrollbox und Frames: Die VCL scrollt sie nicht selbst mit dem Mausrad.
  Result := False;
  mBar := AControl.VertScrollBar;
  if not mBar.Visible or not mBar.IsScrollBarVisible then
  begin
    Exit;
  end;
  mMax := TAtlasWelcomeRules.Scroll.MaxPosition(mBar.Range, AControl.ClientHeight);
  if not TAtlasWelcomeRules.Scroll.CanScroll(mBar.Position, mMax, AWheelDelta) then
  begin
    Exit;
  end;
  mPixels := TAtlasWelcomeRules.Scroll.WheelPixels(FWheelRest, AWheelDelta, Mouse.WheelScrollLines,
    WelcomeScaled(FBoard, cLineHeight), AControl.ClientHeight);
  mBar.Position := TAtlasWelcomeRules.Scroll.Clamp(mBar.Position + mPixels, mMax);
  Result := True;
end;

function TAtlasWelcomeBoardScroller.ScrollWindowArea(AControl: TWinControl; AWheelDelta: Integer): Boolean;
var
  mMax, mLines, mIndex: Integer;
  mInfo: TScrollInfo;
  mCode: WPARAM;
begin
  // Fenster mit eigener senkrechter Leiste (Listen, Mehrzeiler): zeilenweise, wie ihr eigenes Mausrad.
  Result := False;
  if not AControl.HandleAllocated or ((GetWindowLongPtr(AControl.Handle, GWL_STYLE) and WS_VSCROLL) = 0) then
  begin
    Exit;
  end;
  mInfo := Default(TScrollInfo);
  mInfo.cbSize := SizeOf(mInfo);
  mInfo.fMask := SIF_ALL;
  if not GetScrollInfo(AControl.Handle, SB_VERT, mInfo) then
  begin
    Exit;
  end;
  mMax := TAtlasWelcomeRules.Scroll.MaxPosition(mInfo.nMax - mInfo.nMin + 1, Integer(mInfo.nPage));
  if not TAtlasWelcomeRules.Scroll.CanScroll(mInfo.nPos - mInfo.nMin, mMax, AWheelDelta) then
  begin
    Exit;
  end;
  mLines := TAtlasWelcomeRules.Scroll.WheelLines(FWheelRest, AWheelDelta, Mouse.WheelScrollLines);
  mCode := SB_LINEDOWN;
  if mLines < 0 then
  begin
    mCode := SB_LINEUP;
  end;
  for mIndex := 1 to Abs(mLines) do
  begin
    AControl.Perform(WM_VSCROLL, mCode, 0);
  end;
  if mLines <> 0 then
  begin
    AControl.Perform(WM_VSCROLL, SB_ENDSCROLL, 0);
  end;
  Result := True;
end;

function TAtlasWelcomeBoardScroller.EdgeStep: Integer;
var
  mScroll: TScrollBox;
  mLocal: TPoint;
begin
  Result := 0;
  mScroll := FBoard.ScrollBox;
  if (FBoard.DraggedId = '') or not mScroll.HandleAllocated then
  begin
    Exit;
  end;
  mLocal := mScroll.ScreenToClient(FEdgePoint);
  // Nur über der Seite: Der Zug aus der Leiste „Ausgeblendet“ unten soll nicht gleich losscrollen.
  if PtInRect(mScroll.ClientRect, mLocal) then
  begin
    Result := TAtlasWelcomeRules.Scroll.EdgeScroll(mLocal.Y, mScroll.ClientHeight,
      WelcomeScaled(FBoard, cEdgeWidth), WelcomeScaled(FBoard, cEdgeStep));
  end;
end;

procedure TAtlasWelcomeBoardScroller.EdgeTick(Sender: TObject);
var
  mBar: TControlScrollBar;
  mStep, mMax: Integer;
begin
  mStep := EdgeStep;
  mBar := FBoard.ScrollBox.VertScrollBar;
  mMax := TAtlasWelcomeRules.Scroll.MaxPosition(mBar.Range, FBoard.ScrollBox.ClientHeight);
  if (mStep = 0) or not TAtlasWelcomeRules.Scroll.CanScroll(mBar.Position, mMax, -mStep) then
  begin
    FEdgeTimer.Enabled := False;
    Exit;
  end;
  mBar.Position := TAtlasWelcomeRules.Scroll.Clamp(mBar.Position + mStep, mMax);
  // Einfügelinie zum neuen Inhalt unter dem stehenden Zeiger nachführen.
  FBoard.DragMove(FEdgePoint);
end;

procedure TAtlasWelcomeBoardScroller.Stop;
begin
  FreeAndNil(FEvents);
  if FEdgeTimer <> nil then
  begin
    FEdgeTimer.Enabled := False;
  end;
end;

procedure TAtlasWelcomeBoardScroller.UpdateEdgeScroll(const AScreen: TPoint);
begin
  FEdgePoint := AScreen;
  FEdgeTimer.Enabled := (EdgeStep <> 0) and FBoard.ScrollBox.VertScrollBar.IsScrollBarVisible;
end;

function TAtlasWelcomeBoardScroller.ScrollWheel(AControl: TControl; AWheelDelta: Integer): Boolean;
var
  mControl: TControl;
begin
  Result := False;
  if (AWheelDelta = 0) or not FBoard.Contains(AControl) then
  begin
    Exit;
  end;
  // Von innen nach außen: Eine Liste mit eigener Leiste scrollt zuerst selbst, an ihrem Ende die Seite.
  mControl := AControl;
  while (mControl <> nil) and (mControl <> FBoard.ScrollBox) and (mControl <> FBoard) do
  begin
    if (mControl is TWinControl) and ScrollArea(TWinControl(mControl), AWheelDelta) then
    begin
      Exit(True);
    end;
    mControl := mControl.Parent;
  end;
  Result := ScrollArea(FBoard.ScrollBox, AWheelDelta);
end;

function TAtlasWelcomeBoardScroller.ScrollKey(AKey: TAtlasWelcomeScrollKey): Boolean;
var
  mScroll: TScrollBox;
  mOld, mNew: Integer;
begin
  mScroll := FBoard.ScrollBox;
  mOld := mScroll.VertScrollBar.Position;
  mNew := TAtlasWelcomeRules.Scroll.KeyPosition(AKey, mOld,
    TAtlasWelcomeRules.Scroll.MaxPosition(mScroll.VertScrollBar.Range, mScroll.ClientHeight), mScroll.ClientHeight,
    WelcomeScaled(FBoard, cLineHeight));
  Result := mNew <> mOld;
  if Result then
  begin
    mScroll.VertScrollBar.Position := mNew;
  end;
end;

class function TAtlasWelcomeBoardScroller.ScrollKeyOf(AKey: Word; AShift: TShiftState): TAtlasWelcomeScrollKey;
begin
  Result := TAtlasWelcomeScrollKey.None;
  if ssAlt in AShift then
  begin
    Exit;
  end;
  case AKey of
    VK_PRIOR:
      Result := TAtlasWelcomeScrollKey.PageUp;
    VK_NEXT:
      Result := TAtlasWelcomeScrollKey.PageDown;
    VK_HOME:
      Result := TAtlasWelcomeScrollKey.Top;
    VK_END:
      Result := TAtlasWelcomeScrollKey.Bottom;
  else
    // Übrige Tasten bleiben beim Steuerelement.
  end;
end;

class function TAtlasWelcomeBoardScroller.OwnsScrollKeys(AControl: TControl): Boolean;
begin
  // Eingabefelder (Suchfeld #760) bewegen den Cursor, Listen und Auswahlfelder ihre Auswahl.
  Result := (AControl is TCustomEdit) or (AControl is TCustomListControl);
end;

end.
