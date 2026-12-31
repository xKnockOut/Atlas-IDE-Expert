/// <summary>Tasten der Schnellaktionen (Strg+B, Strg+T), abgenommen vor den Tasten der IDE.</summary>
/// <remarks>
/// Tasten der Schnellaktionen (#764): Strg+B und Strg+T (einstellbar) nimmt
/// TAtlasQuickActionKeys über TApplicationEvents vor den Tasten der IDE ab,
/// solange die unsichtbare Tastatur-Steuerung einer Leiste
/// (TAtlasQuickKeySink) den Fokus hat. Ob eine Taste gilt, entscheidet der
/// Besitzer (OnAccept); er merkt sich dabei auch den Zeitpunkt (eine Taste
/// zählt nicht als Mausklick, #600). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.QuickActionKeys;

interface

uses
  Winapi.Windows,
  Vcl.AppEvnts,
  Atlas.IDE.Welcome.Page.Contract.QuickActions;

type
  TAtlasQuickActionKeys = class
  private
    FEvents: TApplicationEvents;
    FOnAccept: TAtlasQuickKeyAccept;
    /// <summary>Nachrichten der Anwendung: Tasten an der Tastatur-Steuerung einer Leiste abfangen.</summary>
    procedure AppMessage(var Msg: TMsg; var Handled: Boolean);
  public
    /// <summary>Meldet die Beobachtung an; AOnAccept prüft jedes Kürzel in einer Leiste mit Fokus.</summary>
    constructor Create(const AOnAccept: TAtlasQuickKeyAccept);
    /// <summary>Meldet ab; danach kommt keine Taste mehr an.</summary>
    destructor Destroy; override;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Welcome.Page.Hosting.QuickActions;

{ TAtlasQuickActionKeys }

constructor TAtlasQuickActionKeys.Create(const AOnAccept: TAtlasQuickKeyAccept);
begin
  inherited Create;
  FOnAccept := AOnAccept;
  FEvents := TApplicationEvents.Create(nil);
  FEvents.OnMessage := AppMessage;
end;

destructor TAtlasQuickActionKeys.Destroy;
begin
  FreeAndNil(FEvents);
  FOnAccept := nil;
  inherited;
end;

procedure TAtlasQuickActionKeys.AppMessage(var Msg: TMsg; var Handled: Boolean);
var
  mControl: TWinControl;
  mShift: TShiftState;
  mPressed: TShortCut;
begin
  if (Msg.message <> WM_KEYDOWN) and (Msg.message <> WM_SYSKEYDOWN) then
  begin
    Exit;
  end;
  try
    mControl := FindControl(Msg.hwnd);
    if not (mControl is TAtlasQuickKeySink) then
    begin
      Exit;
    end;
    mShift := KeyDataToShiftState(Msg.lParam);
    mPressed := ShortCut(Word(Msg.wParam), mShift);
    // Vor den Tasten der IDE (Strg+B, Strg+T im Editor): nur in der Zeile mit dem Fokus.
    if (mPressed <> 0) and FOnAccept(Integer(mPressed)) then
    begin
      Handled := TAtlasQuickKeySink(mControl).HandleKey(Word(Msg.wParam), mShift);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.WelcomePage, E);
  end;
end;

end.
