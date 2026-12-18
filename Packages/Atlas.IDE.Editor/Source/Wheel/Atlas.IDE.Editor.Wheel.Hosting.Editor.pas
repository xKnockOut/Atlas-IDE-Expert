/// <summary>Mausrad im Editor, Teil mit Fenstern und Open Tools API.</summary>
/// <remarks>
/// Mausrad im Editor (#3412), Teil mit Fenstern und Open Tools API:
/// - Umschalt+Mausrad (editor.shiftWheelHScroll): Atlas verschiebt die erste sichtbare Spalte statt der Zeilen, um so
///   viele Zeichen je Raste, wie Windows vorgibt (SPI_GETWHEELSCROLLCHARS); nach unten = nach rechts.
/// - Mausrad bei gedrückter linker Maustaste (editor.selectWhileWheel): Atlas scrollt die Zeilen (Windows-Einstellung
///   SPI_GETWHEELSCROLLLINES) und schickt dem Editor danach eine Mausbewegung an der Stelle des Zeigers; die IDE
///   erweitert die Markierung selbst, auch als Spaltenblock.
/// Abgefangen wird WM_MOUSEWHEEL über Application.OnMessage, nur über dem Editorfenster und nur, wenn eine der beiden
/// Funktionen greift; Strg+Mausrad, Alt+Mausrad und das Neigerad (WM_MOUSEHWHEEL) bleiben der IDE. Was geschieht,
/// rechnet IAtlasWheelRules. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Wheel.Hosting.Editor;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  Vcl.AppEvnts,
  Atlas.IDE.Editor.Wheel.Contract;

type
  TAtlasIdeWheel = class
  private class var
    FInstance: TAtlasIdeWheel;
  private
    FRules: IAtlasWheelRules;
    FMessages: TApplicationEvents;
    /// <summary>Bruchteile feiner Räder, je Richtung.</summary>
    FColumnRest: Integer;
    FRowRest: Integer;
    /// <summary>Nachrichten der Anwendung: Mausrad im Editor übernehmen, wenn Atlas es behandelt.</summary>
    procedure AppMessage(var Msg: TMsg; var Handled: Boolean);
    /// <summary>True, wenn Atlas die Drehung übernommen hat.</summary>
    function Wheel(const AMsg: TMsg): Boolean;
    /// <summary>Erste sichtbare Spalte der obersten Ansicht um ADelta verschieben; False ohne Ansicht.</summary>
    function ScrollHorizontal(ADelta: Integer): Boolean;
    /// <summary>Oberste Ansicht um ADelta scrollen und die Markierung mit der gedrückten Maustaste mitwachsen
    /// lassen.</summary>
    function ScrollAndSelect(AWnd: HWND; ADelta: Integer; AKeys: Word): Boolean;
  public
    /// <summary>ARules rechnet Schritte und Ziel; hängt sich an die Nachrichten der Anwendung.</summary>
    constructor Create(const ARules: IAtlasWheelRules);
    destructor Destroy; override;
    /// <summary>Mausrad im Editor anmelden (ARules: Rechnungen).</summary>
    class procedure Install(const ARules: IAtlasWheelRules); static;
    /// <summary>Abmelden; danach erreicht keine Nachricht mehr das Feature.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Buffer;

const
  // Fehlt in älteren Fassungen von Winapi.Windows.
  cSpiGetWheelScrollChars = $006C;
  /// <summary>Lage der y-Koordinate im lParam einer Mausnachricht (obere 16 Bit).</summary>
  cHighWordShift = 16;
  cWordMask = $FFFF;

/// <summary>Wert aus SystemParametersInfo; 0, wenn Windows ihn nicht liefert.</summary>
function SystemValue(AAction: UINT): Cardinal;
var
  mValue: UINT;
begin
  mValue := 0;
  if not SystemParametersInfo(AAction, 0, @mValue, 0) then
  begin
    mValue := 0;
  end;
  Result := mValue;
end;

/// <summary>Bildschirmpunkt als lParam einer Mausnachricht in Fensterkoordinaten von AWnd (auch negativ).</summary>
function ClientParam(AWnd: HWND; const AScreen: TPoint): LPARAM;
var
  mPoint: TPoint;
begin
  mPoint := AScreen;
  Winapi.Windows.ScreenToClient(AWnd, mPoint);
  Result := LPARAM((Cardinal(mPoint.Y and cWordMask) shl cHighWordShift) or Cardinal(mPoint.X and cWordMask));
end;

{ TAtlasIdeWheel }

constructor TAtlasIdeWheel.Create(const ARules: IAtlasWheelRules);
begin
  inherited Create;
  FRules := ARules;
  FMessages := TApplicationEvents.Create(nil);
  FMessages.OnMessage := AppMessage;
end;

destructor TAtlasIdeWheel.Destroy;
begin
  // Erst abmelden, dann freigeben (#493).
  if FMessages <> nil then
  begin
    FMessages.OnMessage := nil;
  end;
  FreeAndNil(FMessages);
  FRules := nil;
  inherited;
end;

class procedure TAtlasIdeWheel.Install(const ARules: IAtlasWheelRules);
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeWheel.Create(ARules);
  end;
end;

class procedure TAtlasIdeWheel.Uninstall;
begin
  FreeAndNil(FInstance);
end;

procedure TAtlasIdeWheel.AppMessage(var Msg: TMsg; var Handled: Boolean);
begin
  if (Msg.message <> WM_MOUSEWHEEL) or TAtlasGuard.Disabled(TAtlasFeature.MouseWheel) then
  begin
    Exit;
  end;
  try
    Handled := Wheel(Msg);
  except
    // Keine Exception an die IDE (#493); die Nachricht geht dann normal weiter.
    on E: Exception do
    begin
      Handled := False;
      TAtlasGuard.Report(TAtlasFeature.MouseWheel, E);
    end;
  end;
end;

function TAtlasIdeWheel.Wheel(const AMsg: TMsg): Boolean;
var
  mSettings: TAtlasPluginSettings;
  mInput: TAtlasWheelInput;
  mKeys: Word;
  mDelta: Integer;
begin
  Result := False;
  if not TAtlasEditorBuffer.IsEditorWindow(AMsg.hwnd) then
  begin
    Exit;
  end;
  mSettings := TAtlasSettings.Current;
  mKeys := LoWord(AMsg.wParam);
  mDelta := SmallInt(HiWord(AMsg.wParam));
  mInput := Default(TAtlasWheelInput);
  mInput.Shift := (mKeys and MK_SHIFT) <> 0;
  mInput.Ctrl := (mKeys and MK_CONTROL) <> 0;
  mInput.Alt := GetKeyState(VK_MENU) < 0;
  // Ziehen einer Markierung: Der Editor hält die Maus fest.
  mInput.LeftButton := ((mKeys and MK_LBUTTON) <> 0) and (GetCapture = AMsg.hwnd);
  mInput.HorizontalEnabled := mSettings.ShiftWheelHScroll;
  mInput.SelectEnabled := mSettings.SelectWhileWheel;
  case FRules.Action(mInput) of
    TAtlasWheelAction.Horizontal:
      Result := ScrollHorizontal(mDelta);
    TAtlasWheelAction.ExtendSelection:
      Result := ScrollAndSelect(AMsg.hwnd, mDelta, mKeys);
  end;
end;

function TAtlasIdeWheel.ScrollHorizontal(ADelta: Integer): Boolean;
var
  mView: IOTAEditView;
  mSteps: Integer;
begin
  mView := TAtlasEditorBuffer.TopView;
  Result := mView <> nil;
  if not Result then
  begin
    Exit;
  end;
  FRowRest := 0;
  mSteps := FRules.Steps(FColumnRest, ADelta, FRules.CharsPerNotch(SystemValue(cSpiGetWheelScrollChars)));
  if mSteps <> 0 then
  begin
    mView.SetTopLeft(mView.TopRow, FRules.LeftColumn(mView.LeftColumn, mSteps));
  end;
end;

function TAtlasIdeWheel.ScrollAndSelect(AWnd: HWND; ADelta: Integer; AKeys: Word): Boolean;
var
  mView: IOTAEditView;
  mSteps: Integer;
  mCursor: TPoint;
begin
  mView := TAtlasEditorBuffer.TopView;
  Result := (mView <> nil) and (mView.Buffer <> nil);
  if not Result then
  begin
    Exit;
  end;
  FColumnRest := 0;
  mSteps := FRules.Steps(FRowRest, ADelta,
    FRules.LinesPerNotch(SystemValue(SPI_GETWHEELSCROLLLINES), mView.ViewSize.cy));
  if mSteps = 0 then
  begin
    Exit;
  end;
  mView.SetTopLeft(FRules.TopRow(mView.TopRow, mSteps, mView.Buffer.GetLinesInBuffer), mView.LeftColumn);
  // Die IDE erweitert die Markierung bei einer Mausbewegung mit gedrückter Taste selbst.
  if GetCursorPos(mCursor) then
  begin
    PostMessage(AWnd, WM_MOUSEMOVE, WPARAM(AKeys), ClientParam(AWnd, mCursor));
  end;
end;

end.
