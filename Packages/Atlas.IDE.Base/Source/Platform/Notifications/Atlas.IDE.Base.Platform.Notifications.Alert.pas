/// <summary>Meldung „langer Build fertig“ außerhalb der IDE: Taskleistenknopf blinkt, Windows zeigt eine
/// Benachrichtigung.</summary>
/// <remarks>
/// Meldung „langer Build fertig“ außerhalb der IDE (#535): Taskleistenknopf der IDE blinkt, bis sie wieder im
/// Vordergrund ist, und Windows zeigt eine Benachrichtigung (Sprechblase eines Taskleistensymbols, die Windows 10/11
/// als Benachrichtigung darstellt). Ein Klick darauf holt die IDE nach vorn und führt die Aktion aus (Sprung zur
/// ersten Fehlermeldung). Ob und wann gemeldet wird, entscheidet TAtlasLongBuild (Atlas.Plugin.Build.LongBuild);
/// diese Unit setzt es um. Das Symbol steht nur für die Dauer der Benachrichtigung (höchstens cLifetimeMs) in der
/// Taskleiste; der Aufruf kommt im Hauptthread.</remarks>
unit Atlas.IDE.Base.Platform.Notifications.Alert;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Notifications.Contract;

type
  TAtlasIdeBuildAlert = class
  public
    /// <summary>Ist ein Fenster dieses Prozesses (die IDE) im Vordergrund?</summary>
    class function IdeInForeground: Boolean; static;
    /// <summary>Meldet das Ende von AProject mit ATitle und AText, wenn build.notifyAfterSeconds überschritten ist
    /// und die IDE nicht im Vordergrund steht; AOnClick läuft nach einem Klick auf die Benachrichtigung (nil
    /// erlaubt), nachdem die IDE im Vordergrund ist.</summary>
    class procedure Offer(const AProject: TAtlasCompileProject; ASeverity: TAtlasNotificationSeverity;
      const ATitle, AText: string; const AOnClick: TProc); static;
    /// <summary>Symbol und Wartende freigeben (Abmelden des Moduls).</summary>
    class procedure Shutdown; static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.Messages,
  Winapi.ShellAPI,
  System.Classes,
  Vcl.Forms,
  Atlas.Plugin.Build.LongBuild,
  Atlas.Plugin.Notifications.Strings,
  Atlas.Plugin.Settings.Access;

const
  /// <summary>Nachricht des Taskleistensymbols an das Fenster und ihre Ereignisse (Winapi: NIN_BALLOON*).</summary>
  cCallbackMessage = WM_APP + 535;
  cBalloonTimeout = WM_USER + 4;
  cBalloonUserClick = WM_USER + 5;
  cBalloonHide = WM_USER + 3;
  cIconId = 535;
  cCleanupTimer = 1;
  /// <summary>Spätestens danach verschwindet das Symbol, auch ohne Ereignis von Windows.</summary>
  cLifetimeMs = 30000;
  cMaxTitle = 63;
  cMaxText = 255;

type
  /// <summary>Unsichtbares Fenster, das die Ereignisse des Taskleistensymbols empfängt.</summary>
  TBalloon = class
  private
    FWindow: HWND;
    FOnClick: TProc;
    FVisible: Boolean;
    procedure WndProc(var AMessage: TMessage);
    procedure Remove;
    procedure Activate;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Show(ASeverity: TAtlasNotificationSeverity; const ATitle, AText: string; const AOnClick: TProc);
  end;

var
  GBalloon: TBalloon;

function IdeHandle: HWND;
begin
  Result := Application.MainFormHandle;
  if Result = 0 then
  begin
    Result := Application.Handle;
  end;
end;

function InfoFlag(ASeverity: TAtlasNotificationSeverity): DWORD;
begin
  case ASeverity of
    TAtlasNotificationSeverity.Error:
      Result := NIIF_ERROR;
    TAtlasNotificationSeverity.Warning:
      Result := NIIF_WARNING;
  else
    Result := NIIF_INFO;
  end;
end;

{ TBalloon }

constructor TBalloon.Create;
begin
  inherited Create;
  FWindow := AllocateHWnd(WndProc);
end;

destructor TBalloon.Destroy;
begin
  Remove;
  DeallocateHWnd(FWindow);
  inherited Destroy;
end;

procedure TBalloon.Remove;
var
  mData: TNotifyIconData;
begin
  KillTimer(FWindow, cCleanupTimer);
  FOnClick := nil;
  if FVisible then
  begin
    mData := Default(TNotifyIconData);
    mData.cbSize := SizeOf(mData);
    mData.Wnd := FWindow;
    mData.uID := cIconId;
    Shell_NotifyIcon(NIM_DELETE, @mData);
    FVisible := False;
  end;
end;

procedure TBalloon.Show(ASeverity: TAtlasNotificationSeverity; const ATitle, AText: string; const AOnClick: TProc);
var
  mData: TNotifyIconData;
begin
  Remove;
  mData := Default(TNotifyIconData);
  mData.cbSize := SizeOf(mData);
  mData.Wnd := FWindow;
  mData.uID := cIconId;
  mData.uFlags := NIF_MESSAGE or NIF_ICON or NIF_TIP or NIF_INFO;
  mData.uCallbackMessage := cCallbackMessage;
  mData.hIcon := LoadIcon(0, IDI_APPLICATION);
  StrLCopy(mData.szTip, PChar(ATitle), High(mData.szTip));
  StrLCopy(mData.szInfoTitle, PChar(ATitle), cMaxTitle);
  StrLCopy(mData.szInfo, PChar(AText), cMaxText);
  mData.dwInfoFlags := InfoFlag(ASeverity);
  if Shell_NotifyIcon(NIM_ADD, @mData) then
  begin
    FVisible := True;
    FOnClick := AOnClick;
    SetTimer(FWindow, cCleanupTimer, cLifetimeMs, nil);
  end;
end;

procedure TBalloon.Activate;
var
  mWindow: HWND;
begin
  mWindow := IdeHandle;
  if mWindow <> 0 then
  begin
    if IsIconic(mWindow) then
    begin
      ShowWindow(mWindow, SW_RESTORE);
    end;
    SetForegroundWindow(mWindow);
  end;
end;

procedure TBalloon.WndProc(var AMessage: TMessage);
var
  mOnClick: TProc;
begin
  if AMessage.Msg = WM_TIMER then
  begin
    Remove;
  end
  else if AMessage.Msg = cCallbackMessage then
  begin
    case Integer(AMessage.LParam and $FFFF) of
      cBalloonUserClick:
        begin
          mOnClick := FOnClick;
          Remove;
          Activate;
          if Assigned(mOnClick) then
          begin
            mOnClick();
          end;
        end;
      cBalloonTimeout, cBalloonHide:
        Remove;
    end;
  end
  else
  begin
    AMessage.Result := DefWindowProc(FWindow, AMessage.Msg, AMessage.WParam, AMessage.LParam);
  end;
end;

{ TAtlasIdeBuildAlert }

class function TAtlasIdeBuildAlert.IdeInForeground: Boolean;
var
  mWindow: HWND;
  mProcess: DWORD;
begin
  mWindow := GetForegroundWindow;
  mProcess := 0;
  if mWindow <> 0 then
  begin
    GetWindowThreadProcessId(mWindow, @mProcess);
  end;
  Result := (mWindow <> 0) and (mProcess = GetCurrentProcessId);
end;

class procedure TAtlasIdeBuildAlert.Offer(const AProject: TAtlasCompileProject;
  ASeverity: TAtlasNotificationSeverity; const ATitle, AText: string; const AOnClick: TProc);
var
  mFlash: TFlashWInfo;
  mText: string;
begin
  if not TAtlasLongBuild.ShouldAlert(AProject, TAtlasSettings.Current.BuildNotifyAfterSeconds, IdeInForeground) then
  begin
    Exit;
  end;
  mFlash := Default(TFlashWInfo);
  mFlash.cbSize := SizeOf(mFlash);
  mFlash.hwnd := IdeHandle;
  mFlash.dwFlags := FLASHW_ALL or FLASHW_TIMERNOFG;
  mFlash.uCount := High(UINT);
  if mFlash.hwnd <> 0 then
  begin
    FlashWindowEx(mFlash);
  end;
  mText := AText + ' · ' + TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsLongBuildDuration,
    [TAtlasLongBuild.FormatDuration(TAtlasLongBuild.DurationMs(AProject))]);
  if GBalloon = nil then
  begin
    GBalloon := TBalloon.Create;
  end;
  GBalloon.Show(ASeverity, ATitle, mText, AOnClick);
end;

class procedure TAtlasIdeBuildAlert.Shutdown;
begin
  FreeAndNil(GBalloon);
end;

end.
