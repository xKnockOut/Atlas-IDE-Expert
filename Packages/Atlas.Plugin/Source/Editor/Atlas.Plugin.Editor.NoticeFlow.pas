/// <summary>Ablauf der Hinweisleisten im Editor ohne Steuerelement: wartenden Klick ausführen, Leiste zeigen oder
/// wegnehmen.</summary>
/// <remarks>
/// Gehört zum Takt von Atlas.ToolsApi.EditorBars.Notices (#3855), der Zeitgeber, Editorfenster und Leisten stellt. Ein
/// Klick wartet bis zum nächsten Takt und läuft dann genau einmal, auch wenn der Befehl mit einer Rückfrage weitere
/// Takte zulässt. Ob die Leiste steht, entscheidet bei jedem Takt die Quelle zur Datei vorn. Nur im Hauptthread.
/// </remarks>
unit Atlas.Plugin.Editor.NoticeFlow;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.NoticeBar;

type
  /// <summary>Hinweis zur Datei AFileName; False: keine Leiste. Läuft bei jedem Takt, darf also nichts Langsames tun.
  /// </summary>
  TAtlasNoticeSource = reference to function(const AFileName: string; out AView: TAtlasNoticeView): Boolean;

  /// <summary>Zeigt AView in der Leiste des vordersten Editorfensters.</summary>
  TAtlasNoticeShow = reference to procedure(const AView: TAtlasNoticeView);

  /// <summary>Wartender Klick und Inhalt der Hinweisleisten einer Funktion.</summary>
  TAtlasNoticeFlow = class
  private
    /// <summary>Hinweis zur Datei vorn.</summary>
    FSource: TAtlasNoticeSource;
    /// <summary>Führt einen Klick aus.</summary>
    FClick: TAtlasNoticeClick;
    /// <summary>Schlüssel des wartenden Klicks.</summary>
    FClickedKey: string;
    /// <summary>Knopf des wartenden Klicks; TAtlasNoticeLayout.cNoPart ohne.</summary>
    FClickedButton: Integer;
  public
    /// <summary>ASource liefert den Hinweis, AClick führt Klicks aus.</summary>
    constructor Create(const ASource: TAtlasNoticeSource; const AClick: TAtlasNoticeClick);
    /// <summary>Merkt den Klick auf AButton der Leiste mit dem Schlüssel AKey vor.</summary>
    procedure Clicked(const AKey: string; AButton: Integer);
    /// <summary>Führt den vorgemerkten Klick einmal aus.</summary>
    procedure RunClick;
    /// <summary>AShow mit dem Hinweis zu AFileName, ohne Hinweis AHide.</summary>
    procedure Refresh(const AFileName: string; const AShow: TAtlasNoticeShow; const AHide: TProc);
  end;

implementation

{ TAtlasNoticeFlow }

constructor TAtlasNoticeFlow.Create(const ASource: TAtlasNoticeSource; const AClick: TAtlasNoticeClick);
begin
  inherited Create;
  FSource := ASource;
  FClick := AClick;
  FClickedButton := TAtlasNoticeLayout.cNoPart;
end;

procedure TAtlasNoticeFlow.Clicked(const AKey: string; AButton: Integer);
begin
  FClickedKey := AKey;
  FClickedButton := AButton;
end;

procedure TAtlasNoticeFlow.RunClick;
var
  mButton: Integer;
begin
  mButton := FClickedButton;
  // Vor dem Ausführen vergessen: Eine Rückfrage lässt weitere Takte zu.
  FClickedButton := TAtlasNoticeLayout.cNoPart;
  if mButton <> TAtlasNoticeLayout.cNoPart then
  begin
    FClick(FClickedKey, mButton);
  end;
end;

procedure TAtlasNoticeFlow.Refresh(const AFileName: string; const AShow: TAtlasNoticeShow; const AHide: TProc);
var
  mView: TAtlasNoticeView;
begin
  if FSource(AFileName, mView) then
  begin
    AShow(mView);
  end
  else
  begin
    AHide();
  end;
end;

end.
