/// <summary>Hinweis „Zwei Minimaps sichtbar“, wenn neben der Atlas-Minimap eine weitere angezeigt wird.</summary>
/// <remarks>
/// Hinweis „Zwei Minimaps sichtbar“ der Minimap (#873): Ist neben der
/// Atlas-Minimap ein sichtbares Steuerelement mit „Minimap“ im Klassennamen im
/// Editorfenster, kommt einmal (gemerkt in MinimapNoticeShown) der Hinweis mit
/// „IDE-Minimap ausblenden“ (für diese Sitzung) und „Atlas-Minimap aus“. Eine
/// Schnittstelle zum Abfragen oder Abschalten bietet die Open Tools API nicht.
/// Was die beiden Knöpfe tun, gibt die Minimap als Methodenreferenzen mit; sie
/// prüfen selbst, ob die Minimap noch läuft (die Benachrichtigungszentrale
/// hält sie länger). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Overview.Hosting.MinimapNotice;

interface

uses
  System.SysUtils,
  Vcl.Controls,
  Atlas.Vcl.Notifications.Notice;

type
  TAtlasIdeMinimapNotice = class
  private
    FNotice: TAtlasNoticeWindow;
    FHideIde: Boolean;
    FOnHideIde: TProc;
    FOnTurnOff: TProc;
    /// <summary>Hinweis mit Titel, Text und der Aktion „Minimap der IDE ausblenden“ zeigen.</summary>
    procedure Notify;
    /// <summary>Hinweisfenster mit ATitle und AText zeigen; legt es beim ersten Mal an.</summary>
    procedure ShowWindow(const ATitle, AText: string);
  public
    /// <summary>AOnHideIde: IDE-Minimap ausblenden; AOnTurnOff: Atlas-Minimap ausschalten.</summary>
    constructor Create(const AOnHideIde, AOnTurnOff: TProc);
    destructor Destroy; override;
    /// <summary>Sichtbare Minimap der IDE im Formular von AParent (bis MaxSearchDepth tief) oder nil.</summary>
    class function IdeMinimap(AParent: TWinControl): TControl; static;
    /// <summary>Nach jedem Takt mit der Atlas-Minimap AMinimap: ausblenden, wenn gewünscht, sonst einmal den
    /// Hinweis zeigen.</summary>
    procedure Check(AMinimap: TControl);
    /// <summary>Für diese Sitzung die IDE-Minimap neben jeder Atlas-Minimap ausblenden.</summary>
    property HideIde: Boolean read FHideIde write FHideIde;
  end;

implementation

uses
  System.Types,
  Vcl.Forms,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.IDE.Editor.Overview.Hosting.MinimapModel,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Overview.Hosting.Texts,
  Atlas.Vcl.Popup.Window,
  Atlas.IDE.Editor.Overview.Hosting.MinimapView,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Editor.Settings;

const
  /// <summary>So tief sucht der Hinweis die Minimap der IDE im Editorfenster.</summary>
  cMaxSearchDepth = 6;

function FindIn(AControl: TWinControl; ADepth: Integer): TControl;
var
  mIndex: Integer;
  mChild: TControl;
begin
  Result := nil;
  if ADepth > cMaxSearchDepth then
  begin
    Exit;
  end;
  for mIndex := 0 to AControl.ControlCount - 1 do
  begin
    mChild := AControl.Controls[mIndex];
    if (mChild is TAtlasMinimapView) or not mChild.Visible then
    begin
      Continue;
    end;
    if Pos('MINIMAP', UpperCase(mChild.ClassName)) > 0 then
    begin
      Exit(mChild);
    end;
    if mChild is TWinControl then
    begin
      Result := FindIn(TWinControl(mChild), ADepth + 1);
      if Result <> nil then
      begin
        Exit;
      end;
    end;
  end;
end;

{ TAtlasIdeMinimapNotice }

constructor TAtlasIdeMinimapNotice.Create(const AOnHideIde, AOnTurnOff: TProc);
begin
  inherited Create;
  FOnHideIde := AOnHideIde;
  FOnTurnOff := AOnTurnOff;
end;

destructor TAtlasIdeMinimapNotice.Destroy;
begin
  FreeAndNil(FNotice);
  FOnHideIde := nil;
  FOnTurnOff := nil;
  inherited Destroy;
end;

procedure TAtlasIdeMinimapNotice.Notify;
var
  mActions: TArray<TAtlasNotificationAction>;
  mAction: TAtlasNotificationAction;
  mTitle, mText: string;
begin
  mTitle := TAtlasStrings.Text(TAtlasTextId.MinimapNoticeTitle);
  mText := TAtlasOverviewTexts.Text(TAtlasOverviewTextId.MinimapNoticeText);
  mAction.Caption := TAtlasOverviewTexts.Text(TAtlasOverviewTextId.MinimapHideIde);
  mAction.Run := FOnHideIde;
  mActions := [mAction];
  mAction.Caption := TAtlasOverviewTexts.Text(TAtlasOverviewTextId.MinimapTurnOff);
  mAction.Run := FOnTurnOff;
  mActions := mActions + [mAction];
  if TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cMinimap, TAtlasNotificationSeverity.Info,
    mTitle, mText, mActions) = TAtlasNotificationMode.Show then
  begin
    ShowWindow(mTitle, mText);
  end;
end;

procedure TAtlasIdeMinimapNotice.ShowWindow(const ATitle, AText: string);
var
  mArea: TRect;
begin
  if FNotice = nil then
  begin
    FNotice := TAtlasNoticeWindow.Create(nil);
  end;
  FNotice.OnAction :=
    procedure(AIndex: Integer)
    begin
      if AIndex = 0 then
      begin
        FOnHideIde();
      end
      else if AIndex = 1 then
      begin
        FOnTurnOff();
      end;
    end;
  mArea := Screen.WorkAreaRect;
  if Application.MainForm <> nil then
  begin
    mArea := Application.MainForm.BoundsRect;
  end;
  FNotice.Colors := TAtlasIdeStyle.Colors;
  FNotice.SetScaling(TAtlasPopupWindow.MonitorPPI(mArea.BottomRight), 1, '', 10);
  FNotice.ShowNotice(ATitle, AText, [TAtlasOverviewTexts.Text(TAtlasOverviewTextId.MinimapHideIde),
    TAtlasOverviewTexts.Text(TAtlasOverviewTextId.MinimapTurnOff)], mArea);
end;

class function TAtlasIdeMinimapNotice.IdeMinimap(AParent: TWinControl): TControl;
var
  mForm: TCustomForm;
begin
  Result := nil;
  if AParent = nil then
  begin
    Exit;
  end;
  mForm := GetParentForm(AParent);
  if mForm <> nil then
  begin
    Result := FindIn(mForm, 0);
  end
  else
  begin
    Result := FindIn(AParent, 0);
  end;
end;

procedure TAtlasIdeMinimapNotice.Check(AMinimap: TControl);
var
  mIde: TControl;
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasEditorSettings.Stored;
  // Schon gezeigt und nichts auszublenden: den Fensterbaum nicht durchsuchen.
  if mSettings.MinimapNoticeShown and not FHideIde then
  begin
    Exit;
  end;
  mIde := IdeMinimap(AMinimap.Parent);
  if (mIde <> nil) and FHideIde then
  begin
    mIde.Visible := False;
    Exit;
  end;
  if TAtlasMinimap.ShouldNotice(AMinimap.Visible, mIde <> nil, mSettings.MinimapNoticeShown) then
  begin
    // Nur einmal: gleich merken, auch wenn der Hinweis nur gesammelt wird.
    mSettings.MinimapNoticeShown := True;
    TAtlasEditorSettings.Update(mSettings);
    Notify;
  end;
end;

end.
