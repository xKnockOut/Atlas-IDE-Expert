/// <summary>Hinweisleisten über dem Code-Editor: Leiste je Editorfenster zeigen, solange die Datei vorn einen Hinweis
/// hat.</summary>
/// <remarks>
/// Ein Zeitgeber fragt die Quelle nach dem Hinweis zur Datei im vordersten Editor. Mit Hinweis steht eine
/// TAtlasNoticeBar oben neben dem Editor (TAtlasEditorBarHost), ohne verschwindet sie. Klicks laufen erst beim nächsten
/// Takt: Die Leiste steht dann nicht mehr in ihrem MouseUp und darf durch den Klick verschwinden; mit dem Dienst
/// verfällt auch ein wartender Klick. Genutzt von der Leiste über erzeugten Dateien (#3855). Nur im Hauptthread.
/// </remarks>
unit Atlas.ToolsApi.EditorBars.Notices;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.NoticeBar,
  Atlas.Plugin.Editor.NoticeFlow,
  Atlas.Vcl.Controls.NoticeBar,
  Atlas.ToolsApi.EditorBars.Host;

type
  /// <summary>Was die Leisten vom Dienst dahinter brauchen.</summary>
  TAtlasNoticeHooks = record
    /// <summary>Hinweis zur Datei im vordersten Editor.</summary>
    Source: TAtlasNoticeSource;
    /// <summary>Klick auf einen Knopf, mit dem Schlüssel des Hinweises.</summary>
    Click: TAtlasNoticeClick;
    /// <summary>Farben der Leisten nach Thema und Einstellung.</summary>
    Colors: TFunc<TAtlasColors>;
  end;

  /// <summary>Hinweisleisten einer Funktion, eine je Editorfenster.</summary>
  TAtlasNoticeBars = class
  private
    FHooks: TAtlasNoticeHooks;
    FHost: TAtlasEditorBarHost;
    FTimer: TTimer;
    /// <summary>Wartender Klick und Entscheidung, ob eine Leiste steht.</summary>
    FFlow: TAtlasNoticeFlow;
    /// <summary>Neue Leiste mit Farben und Rückrufen.</summary>
    function CreateBar: TControl;
    /// <summary>Takt: wartenden Klick ausführen, dann die Leiste im vordersten Fenster nachführen.</summary>
    procedure Tick(ASender: TObject);
    /// <summary>Klick vormerken und den nächsten Takt vorziehen.</summary>
    procedure Clicked(const AKey: string; AButton: Integer);
    /// <summary>AView in der Leiste des Editorfensters AWindow zeigen.</summary>
    procedure Show(const AWindow: INTAEditWindow; const AView: TAtlasNoticeView);
    /// <summary>Leiste im vordersten Editorfenster zeigen, auffrischen oder entfernen.</summary>
    procedure Refresh;
  public
    /// <summary>AName steht im Protokoll; AFeature ist die Sicherung der Leisten. Beginnt sofort.</summary>
    constructor Create(const AName: string; AFeature: TAtlasFeature; const AHooks: TAtlasNoticeHooks);
    /// <summary>Hält den Takt an und nimmt alle Leisten weg.</summary>
    destructor Destroy; override;
    /// <summary>Farben neu holen und an alle Leisten geben.</summary>
    procedure ApplyTheme;
  end;

implementation

uses
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Windows;

const
  cTickMs = 400;
  /// <summary>Takt nach einem Klick: sobald die Nachrichtenschleife wieder dran ist.</summary>
  cClickMs = 1;
  /// <summary>Platz über dem Editor: weiter weg als Leisten, die nur kurz erscheinen.</summary>
  cDockOrder = 10;

{ TAtlasNoticeBars }

constructor TAtlasNoticeBars.Create(const AName: string; AFeature: TAtlasFeature; const AHooks: TAtlasNoticeHooks);
begin
  inherited Create;
  FHooks := AHooks;
  FFlow := TAtlasNoticeFlow.Create(AHooks.Source, AHooks.Click);
  FHost := TAtlasEditorBarHost.Create(AName, AFeature,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := CreateBar;
    end, nil);
  FHost.Placement.DockTop(cDockOrder);
  FHost.Placement.ShowIn := TAtlasEditorBarView.Code;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
end;

destructor TAtlasNoticeBars.Destroy;
begin
  FreeAndNil(FTimer);
  FreeAndNil(FHost);
  FreeAndNil(FFlow);
  FHooks := Default(TAtlasNoticeHooks);
  inherited Destroy;
end;

function TAtlasNoticeBars.CreateBar: TControl;
var
  mBar: TAtlasNoticeBar;
  mHost: TAtlasEditorBarHost;
begin
  mBar := TAtlasNoticeBar.Create(nil);
  // Beim Abbau ist FHost schon leer, während die Leisten noch fallen.
  mHost := FHost;
  mBar.SetColors(FHooks.Colors());
  mBar.OnButton :=
    procedure(const AKey: string; AButton: Integer)
    begin
      Clicked(AKey, AButton);
    end;
  mBar.OnDisabled :=
    procedure(ASender: TObject)
    begin
      mHost.Disabled(ASender);
    end;
  Result := mBar;
end;

procedure TAtlasNoticeBars.Tick(ASender: TObject);
begin
  FTimer.Interval := cTickMs;
  // Außerhalb von Run: Eine ausgelöste Sicherung blendet die Leisten aus.
  if FHost.Guard then
  begin
    TAtlasGuard.Run(FHost.Feature,
      procedure
      begin
        FFlow.RunClick;
        Refresh;
      end);
  end;
end;

procedure TAtlasNoticeBars.Clicked(const AKey: string; AButton: Integer);
begin
  FFlow.Clicked(AKey, AButton);
  FTimer.Interval := cClickMs;
end;

procedure TAtlasNoticeBars.Show(const AWindow: INTAEditWindow; const AView: TAtlasNoticeView);
var
  mBar: TControl;
begin
  mBar := FHost.EnsureFor(AWindow);
  if mBar is TAtlasNoticeBar then
  begin
    TAtlasNoticeBar(mBar).SetView(AView);
  end;
  // Erst mit aktivem Editor: Während die IDE ihre Editoren schließt, gilt ihre Sperre noch.
  if TAtlasEditorBuffer.ActiveView <> nil then
  begin
    FHost.Enable;
  end;
end;

procedure TAtlasNoticeBars.Refresh;
var
  mWindow: INTAEditWindow;
  mEditor: TWinControl;
begin
  mWindow := TAtlasIdeEditorWindows.TopWindow;
  mEditor := TAtlasIdeEditorWindows.EditorOf(mWindow);
  if mEditor = nil then
  begin
    Exit;
  end;
  FFlow.Refresh(TAtlasEditorBuffer.TopFileName,
    procedure(const AView: TAtlasNoticeView)
    begin
      Show(mWindow, AView);
    end,
    procedure
    begin
      FHost.Release(FHost.BarOf(mEditor.Parent));
    end);
end;

procedure TAtlasNoticeBars.ApplyTheme;
var
  mColors: TAtlasColors;
begin
  mColors := FHooks.Colors();
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasNoticeBar(ABar).SetColors(mColors);
    end);
end;

end.
