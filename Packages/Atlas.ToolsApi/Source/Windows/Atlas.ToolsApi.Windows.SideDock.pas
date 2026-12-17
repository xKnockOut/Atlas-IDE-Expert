/// <summary>Dockt ein Fenster auf der Seite einer Aktivitätsleiste im linken oder rechten Dockbereich des
/// Editorfensters an (#3055).</summary>
/// <remarks>
/// Fenster auf der Seite einer Aktivitätsleiste andocken (#3055): im linken bzw. rechten Dockbereich des
/// Editorfensters (DockLeftPanel/DockRightPanel in EditWindow_0, Probe im Issue). Ob das Fenster schon dort liegt,
/// entscheidet TAtlasActivityDocking aus den Namen seiner Gastgeber. Liegt im Bereich schon ein Reiterfenster, kommt
/// das Fenster als weiterer Reiter dazu (wie TAtlasIdeDockWindow.PresentBesideProjectManager); sonst unter das erste
/// Fenster des Bereichs bzw. allein hinein. Danach gilt der Desktop der IDE: Wohin der Nutzer das Fenster zieht, dort
/// bleibt es. Gilt für Fenster der IDE (Objektinspektor, Projekte …) wie für Atlas-Fenster. Fehler beim Andocken
/// landen im Protokoll; das Fenster bleibt dann, wo es war. Ein Fenster, das der Nutzer als nicht andockbar
/// eingestellt hat (Fenstermenü „Andockbar“), wird nie angedockt. Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Windows.SideDock;

interface

uses
  Vcl.Controls,
  Vcl.Forms,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.Plugin.ActivityBar.Docking;

type
  TAtlasIdeSideDock = class
  public
    /// <summary>Steuerelement AName unter AParent bis zur Tiefe ADepth (0 = nur direkte Kinder); nil ohne.
    /// </summary>
    class function FindChild(AParent: TWinControl; const AName: string; ADepth: Integer): TWinControl; static;
    /// <summary>Lage von AForm; None ohne Form.</summary>
    class function PlaceOf(AForm: TCustomForm): TAtlasActivityDockPlace; static;
    /// <summary>Ob der Nutzer das Fenster andocken lassen will (Eintrag „Andockbar“ im Fenstermenü, Eigenschaft
    /// Dockable von TDockableForm, per RTTI gelesen: die Unit DockForm ist nicht im Quelltext der IDE); True, wenn
    /// die Form die Eigenschaft nicht hat.</summary>
    class function IsDockable(AForm: TCustomForm): Boolean; static;
    /// <summary>Dockbereich der Seite ASide im Hauptfenster; nil ohne angedockten Editor.</summary>
    class function Panel(ASide: TAtlasActivitySide): TWinControl; static;
    /// <summary>AForm auf der Seite ASide andocken, wenn sie nicht schon dort liegt; True, wenn angedockt.</summary>
    class function DockTo(AForm: TCustomForm; ASide: TAtlasActivitySide): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.TypInfo,
  Vcl.ComCtrls,
  Atlas.Plugin.Diagnostics.Guard;

const
  /// <summary>Tiefe, bis zu der EditWindow_0 unter dem Hauptfenster gesucht wird (PanelFrame, DockBottomPanel).
  /// </summary>
  cEditWindowDepth = 3;

/// <summary>Reiterfenster im Bereich APanel, das Fenster als Reiter aufnimmt; nil ohne.</summary>
function TabSite(APanel: TWinControl): TWinControl;
var
  mIndex: Integer;
  mControl: TControl;
begin
  Result := nil;
  for mIndex := 0 to APanel.ControlCount - 1 do
  begin
    mControl := APanel.Controls[mIndex];
    if (mControl is TCustomTabControl) and TWinControl(mControl).DockSite then
    begin
      Exit(TWinControl(mControl));
    end;
    if mControl is TWinControl then
    begin
      Result := TabSite(TWinControl(mControl));
      if Result <> nil then
      begin
        Exit;
      end;
    end;
  end;
end;

class function TAtlasIdeSideDock.FindChild(AParent: TWinControl; const AName: string;
  ADepth: Integer): TWinControl;
var
  mIndex: Integer;
begin
  Result := nil;
  if (AParent = nil) or (ADepth < 0) then
  begin
    Exit;
  end;
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    if AParent.Controls[mIndex] is TWinControl then
    begin
      Result := TWinControl(AParent.Controls[mIndex]);
      if SameText(Result.Name, AName) then
      begin
        Exit;
      end;
      Result := FindChild(Result, AName, ADepth - 1);
      if Result <> nil then
      begin
        Exit;
      end;
    end;
  end;
end;

class function TAtlasIdeSideDock.PlaceOf(AForm: TCustomForm): TAtlasActivityDockPlace;
var
  mNames: TArray<string>;
  mHost: TWinControl;
begin
  if AForm = nil then
  begin
    Exit(TAtlasActivityDockPlace.None);
  end;
  mNames := nil;
  mHost := AForm.Parent;
  while mHost <> nil do
  begin
    mNames := mNames + [mHost.Name];
    mHost := mHost.Parent;
  end;
  Result := TAtlasActivityDocking.PlaceOf(mNames);
end;

class function TAtlasIdeSideDock.IsDockable(AForm: TCustomForm): Boolean;
var
  mInfo: PPropInfo;
begin
  Result := True;
  if AForm = nil then
  begin
    Exit;
  end;
  mInfo := GetPropInfo(AForm, 'Dockable');
  if mInfo <> nil then
  begin
    Result := GetOrdProp(AForm, mInfo) <> 0;
  end;
end;

class function TAtlasIdeSideDock.Panel(ASide: TAtlasActivitySide): TWinControl;
begin
  Result := FindChild(FindChild(Application.MainForm, TAtlasActivityDocking.cEditWindow, cEditWindowDepth),
    TAtlasActivityDocking.PanelName(ASide), 0);
end;

class function TAtlasIdeSideDock.DockTo(AForm: TCustomForm; ASide: TAtlasActivitySide): Boolean;
var
  mPanel, mTabs: TWinControl;
begin
  Result := False;
  if not TAtlasActivityDocking.NeedsDock(PlaceOf(AForm), ASide, IsDockable(AForm)) then
  begin
    Exit;
  end;
  mPanel := Panel(ASide);
  if mPanel = nil then
  begin
    Exit;
  end;
  try
    mTabs := TabSite(mPanel);
    if mTabs <> nil then
    begin
      AForm.ManualDock(mTabs, nil, alClient);
    end
    else if mPanel.DockClientCount > 0 then
    begin
      AForm.ManualDock(mPanel, mPanel.DockClients[0], alBottom);
    end
    else
    begin
      AForm.ManualDock(mPanel, nil, alClient);
    end;
    Result := True;
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('Atlas-Aktivitätsleisten: Andocken von ' + AForm.Name + ': ' + // german-ok Protokoll
        TAtlasGuard.ErrorText(E));
    end;
  end;
end;

end.
