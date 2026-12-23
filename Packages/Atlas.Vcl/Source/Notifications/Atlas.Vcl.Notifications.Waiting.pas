/// <summary>Hinweis unten rechts, der sich erst einblendet, wenn die IDE vorn liegt.</summary>
/// <remarks>
/// Für Meldungen, die kommen, während der Benutzer in einem anderen Programm sein kann (Branch-Wechsel #513, Prüfung
/// vor dem Commit #2585): TAtlasNoticeWindow blendet sich nach einer Weile selbst aus, sonst sähe er sie nicht. Es
/// wartet höchstens ein Hinweis; ein neuer ersetzt ihn. Das Fenster gehört diesem Objekt und geht mit ihm, danach kommt
/// keine Antwort mehr (ADR 0017, Regel 3). Nur im Hauptthread.</remarks>
unit Atlas.Vcl.Notifications.Waiting;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Notifications.Notice;

type
  /// <summary>Ein Hinweis mit Antworten, der auf die IDE wartet.</summary>
  TAtlasWaitingNotice = class
  private
    FColors: TFunc<TAtlasColors>;
    FActive: TFunc<Boolean>;
    FOnAction: TProc<Integer>;
    FToast: TAtlasNoticeWindow;
    FTitle: string;
    /// <summary>Text, der noch nicht zu sehen war; '' ohne.</summary>
    FText: string;
    FActions: TArray<string>;
  public
    /// <summary>Hinweis mit den jetzigen Farben aus AColors; AActive sagt, ob die IDE vorn liegt, AOnAction bekommt die
    /// Nummer der angeklickten Antwort.</summary>
    constructor Create(const AColors: TFunc<TAtlasColors>; const AActive: TFunc<Boolean>;
      const AOnAction: TProc<Integer>);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Zeigt ATitle, AText und die Antworten AActions, sobald die IDE vorn liegt.</summary>
    procedure Show(const ATitle, AText: string; const AActions: TArray<string>);
    /// <summary>Blendet einen wartenden Hinweis ein, wenn die IDE jetzt vorn liegt.</summary>
    procedure ShowWaiting;
    /// <summary>Nimmt den Hinweis weg, auch einen wartenden, ohne zu antworten.</summary>
    procedure Dismiss;
    /// <summary>Fenster des Hinweises; nil, solange keiner eingeblendet wurde.</summary>
    property Toast: TAtlasNoticeWindow read FToast;
  end;

implementation

uses
  System.Types,
  Atlas.Vcl.Popup.Area,
  Atlas.Vcl.Popup.Window;

const
  /// <summary>Schriftgröße des Hinweises in Punkt.</summary>
  cFontSize = 10;

{ TAtlasWaitingNotice }

constructor TAtlasWaitingNotice.Create(const AColors: TFunc<TAtlasColors>; const AActive: TFunc<Boolean>;
  const AOnAction: TProc<Integer>);
begin
  inherited Create;
  FColors := AColors;
  FActive := AActive;
  FOnAction := AOnAction;
end;

destructor TAtlasWaitingNotice.Destroy;
begin
  FreeAndNil(FToast);
  inherited Destroy;
end;

procedure TAtlasWaitingNotice.Show(const ATitle, AText: string; const AActions: TArray<string>);
begin
  FTitle := ATitle;
  FText := AText;
  FActions := AActions;
  ShowWaiting;
end;

procedure TAtlasWaitingNotice.ShowWaiting;
var
  mArea: TRect;
begin
  if (FText = '') or not FActive() then
  begin
    Exit;
  end;
  if FToast = nil then
  begin
    FToast := TAtlasNoticeWindow.Create(nil);
    FToast.OnAction := FOnAction;
  end;
  mArea := TAtlasPopupArea.Area;
  FToast.Colors := FColors();
  FToast.SetScaling(TAtlasPopupWindow.MonitorPPI(mArea.BottomRight), 1, '', cFontSize);
  FToast.ShowNotice(FTitle, FText, FActions, mArea);
  FText := '';
end;

procedure TAtlasWaitingNotice.Dismiss;
begin
  FText := '';
  if FToast <> nil then
  begin
    FToast.Dismiss;
  end;
end;

end.
