unit Atlas.IDE.Base.ActivityBar.Hosting.Service;

// Aktivitätsleisten links und rechts am IDE-Hauptfenster (#3055), Gastgeber:
// - Einhängen: je Seite eine TAtlasActivityBar im Panel PanelFrame des Hauptfensters, links mit alLeft vor
//   PanelLeft, rechts mit alRight hinter PanelRight, beide unter der ControlBar1 und außerhalb von EditWindow_0 (Probe
//   im Issue). Ohne angedockten Editor (schwebendes Layout: EditWindow_0 liegt nicht in PanelFrame) bleiben beide
//   aus. Gibt die IDE das Panel frei (Desktop-Wechsel, Beenden), meldet FreeNotification das; der nächste Takt hängt
//   neu ein. Die IDE speichert die Leisten nicht im Desktop.
// - Einträge: alle IAtlasActivityItem aus der Registry (Module und Base). Auf jede Änderung der Registry hin
//   vergisst der Dienst sofort alle Einträge (Modulregel 3) und liest sie neu; Seite, Reihenfolge und Ausblenden
//   aus ui.activityBar.items über TAtlasActivityLayout. Die rechte Leiste ohne Einträge ist ausgeblendet, die linke
//   trägt unten Atlas-Server und Zahnrad.
// - Takt (300 ms): IsShown und Badge je Eintrag; die Leiste zeichnet nur bei geändertem Inhalt.
// - Klick: TAtlasActivityLayout.Click nach ui.activityBar.mode, nach dem Klick ausgeführt (die IDE holt beim
//   Drücken den Fokus). Gezeigt wird das Fenster, wo es liegt; beim ersten Zeigen über die Leiste je Seite und
//   Sitzung (Modus Switch: jedes Mal) dockt es danach im Dockbereich der Seite der Leiste an (DockTo).
// - Modus Switch (ui.activityBar.mode): Alle Fenster einer Seite teilen sich deren Dockbereich, gezeigt ist je Seite
//   höchstens eins. Beim Wechsel nach Switch gehen die übrigen gezeigten Fenster einer Seite aus. Umschalten im
//   Zahnradmenü unter „Klickverhalten“.
// - Ziehen: Während ein Eintrag gezogen wird, sind beide Leisten zu sehen; die Leiste unter der Maus zeigt die
//   Einfügestelle. Loslassen über einer Leiste legt den Eintrag dorthin (TAtlasActivityLayout.MoveTo), anderswo
//   bleibt alles, wie es war. Rechtsklick: In linke/rechte Leiste, Nach oben/unten, Ausblenden, Ausgeblendete zeigen,
//   Vorgabe wiederherstellen, Aktivitätsleisten ausblenden; Zahnrad: Atlas- und IDE-Optionen, Anpassen, Ausblenden.
//   Jede Änderung schreibt ui.activityBar.items bzw. ui.activityBar.enabled.
// - Fehler in Einträgen oder Leisten zählt die Sicherung TAtlasFeature.ActivityBar; löst sie aus, verschwinden die
//   Leisten.
// - TAtlasActivityBarSources bietet Base über die Registry den Befehl „Toggle Activity Bars“ (Palette, Ansicht ›
//   Atlas) und hört auf Einstellungen und Thema.
// Nur im Hauptthread.

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Base.ActivityBar.Hosting.Bar,
  Atlas.IDE.Base.ActivityBar.Hosting.Menu;

type
  /// <summary>Auf Änderungen der Registry hören, bis Revoke der Anmeldung.</summary>
  TAtlasActivitySubscribe = reference to function(const AListener: IAtlasRegistryListener): IAtlasRegistration;

  /// <summary>Was die Leisten von außen brauchen; jedes Feld darf fehlen.</summary>
  TAtlasActivityBarHooks = record
    /// <summary>Bereitgestellte IAtlasActivityItem laufender Module und von Base.</summary>
    Items: TFunc<TArray<IInterface>>;
    Subscribe: TAtlasActivitySubscribe;
    ServerState: TFunc<TAtlasStatusState>;
    ServerHint: TFunc<string>;
    ShowServer: TProc;
    AtlasOptions: TProc;
  end;

  TAtlasActivityBars = class
  public const
    cTickMs = 300;
    cToggleCommandId = 'Atlas.ToggleActivityBars';
  private type
    TListener = class(TInterfacedObject, IAtlasRegistryListener)
    private
      FOwner: TAtlasActivityBars;
    public
      procedure RegistryChanged(const AChange: TAtlasRegistryChange);
    end;

    /// <summary>Meldet die Freigabe der Leisten durch die IDE (Elternteil freigegeben).</summary>
    TWatch = class(TComponent)
    private
      FOwner: TAtlasActivityBars;
    protected
      procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    end;
  private class var
    FCurrent: TAtlasActivityBars;
  private
    FHooks: TAtlasActivityBarHooks;
    FListener: TListener;
    FListenerRef: IAtlasRegistryListener;
    FSubscription: IAtlasRegistration;
    FItems: TArray<IAtlasActivityItem>;
    FDirty: Boolean;
    FBars: array[TAtlasActivitySide] of TAtlasActivityBar;
    FWatch: TWatch;
    FTimer: TTimer;
    FMenu: TAtlasActivityMenu;
    /// <summary>Über die Leiste schon angedockte Fenster dieser Sitzung (TAtlasActivityLayout.DockKey).</summary>
    FDocked: TArray<string>;
    /// <summary>Zuletzt angewandter Modus; ein Wechsel nach Switch räumt die Seiten auf.</summary>
    FMode: TAtlasActivityMode;
    procedure Tick(Sender: TObject);
    procedure ReadItems;
    function EnsureBars: Boolean;
    function NewBar(AFrame: TWinControl; ASide: TAtlasActivitySide): TAtlasActivityBar;
    procedure RemoveBars;
    procedure Refresh;
    function ViewOf(ASide: TAtlasActivitySide): TAtlasActivityBarView;
    function ShownOn(ASide: TAtlasActivitySide): TArray<string>;
    procedure Failed(AError: Exception);
    procedure Later(const AAction: TProc);
    procedure ItemClicked(const AId: string);
    procedure AddItemCommands(const AId: string);
    procedure AddBarCommands;
    procedure AddCustomizeMenu;
    procedure ShowItemMenu(const AId: string; const APoint: TPoint);
    procedure ShowSettingsMenu(const APoint: TPoint);
    procedure ShowMoreMenu(ASide: TAtlasActivitySide; const APoint: TPoint);
    procedure WireBar(ABar: TAtlasActivityBar);
    procedure AddModeMenu;
    procedure ApplyMode;
    function WasDocked(const AKey: string): Boolean;
    /// <summary>Leiste unter APoint (Bildschirm) und die Einfügestelle dort; False außerhalb beider Leisten.</summary>
    function DropTarget(const APoint: TPoint; out ASide: TAtlasActivitySide; out AIndex: Integer): Boolean;
    procedure DragMoved(const AId: string; const APoint: TPoint);
    procedure DragDropped(const AId: string; const APoint: TPoint);
    procedure BarFreed(AComponent: TComponent);
  public
    constructor Create(const AHooks: TAtlasActivityBarHooks);
    destructor Destroy; override;
    /// <summary>ui.activityBar.* neu anwenden: Leisten an oder aus, Inhalt neu.</summary>
    procedure ApplySettings;
    procedure ThemeChanged;
    /// <summary>ui.activityBar.enabled umschalten (Befehl „Toggle Activity Bars“).</summary>
    class procedure ToggleEnabled; static;
  end;

  /// <summary>Beiträge der Leisten für Base über die Registry: Befehl, Eintrag unter Ansicht › Atlas, Einstellungen
  /// und Thema.</summary>
  TAtlasActivityBarSources = class(TInterfacedObject, IAtlasCommandSource, IAtlasMenuSource, IAtlasAppliesSettings,
    IAtlasFollowsTheme)
  private
    FBars: TFunc<TAtlasActivityBars>;
  public
    /// <summary>ABars liefert die laufenden Leisten (nil ohne).</summary>
    constructor Create(const ABars: TFunc<TAtlasActivityBars>);
    function Commands: TArray<TAtlasModuleCommand>;
    function MenuEntries: TArray<TAtlasMenuEntry>;
    procedure ApplySettings;
    procedure ThemeChanged;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Plugin.ActivityBar.Layout,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.Base.ActivityBar.Hosting.Items,
  Atlas.IDE.Base.ActivityBar.Hosting.Texts;

const
  cFrameName = 'PanelFrame';
  cEditWindowName = 'EditWindow_0';
  /// <summary>Tiefe, bis zu der EditWindow_0 unter PanelFrame gesucht wird (DockBottomPanel liegt dazwischen).
  /// </summary>
  cEditWindowDepth = 3;
  cIdeOptionsAction = 'ToolsOptionsCommand';
  cLogPrefix = 'Atlas-Aktivitätsleisten: '; // german-ok Protokoll

function Texts(AId: TAtlasActivityBarTextId): string;
begin
  Result := TAtlasActivityBarStrings.Text(AId);
end;

function FindChild(AParent: TWinControl; const AName: string; ADepth: Integer): TWinControl;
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

{ Freie Hilfen }

/// <summary>Die Leisten sollen zu sehen sein: eingeschaltet und Sicherung nicht ausgelöst.</summary>
function Wanted: Boolean;
begin
  Result := TAtlasSettings.Current.ActivityBar and not TAtlasGuard.Disabled(TAtlasFeature.ActivityBar);
end;

/// <summary>Belegung aus ui.activityBar.items.</summary>
function StoredPlacements: TAtlasActivityPlacements;
begin
  Result := TAtlasActivityLayout.Parse(TAtlasSettings.Current.ActivityBarItems);
end;

/// <summary>Belegung nach ui.activityBar.items schreiben; nil = Vorgabe.</summary>
procedure StorePlacements(const APlacements: TAtlasActivityPlacements);
var
  mNext: TAtlasPluginSettings;
begin
  mNext := TAtlasSettings.Stored;
  mNext.ActivityBarItems := TAtlasActivityLayout.Format(APlacements);
  TAtlasSettings.Update(mNext);
end;

function ItemIn(const AItems: TArray<IAtlasActivityItem>; const AId: string): IAtlasActivityItem;
var
  mItem: IAtlasActivityItem;
begin
  for mItem in AItems do
  begin
    if SameText(mItem.Info.Id, AId) then
    begin
      Exit(mItem);
    end;
  end;
  Result := nil;
end;

function EntriesOf(const AItems: TArray<IAtlasActivityItem>): TAtlasActivityEntries;
var
  mItem: IAtlasActivityItem;
  mInfo: TAtlasActivityItemInfo;
begin
  Result := nil;
  for mItem in AItems do
  begin
    mInfo := mItem.Info;
    Result := Result + [TAtlasActivityEntry.Create(mInfo.Id, mInfo.DefaultSide, mInfo.Order)];
  end;
end;

function CellOf(const AItem: IAtlasActivityItem): TAtlasActivityCell;
var
  mInfo: TAtlasActivityItemInfo;
  mHint, mBadge: string;
begin
  mInfo := AItem.Info;
  mHint := mInfo.Caption;
  if mInfo.Shortcut <> '' then
  begin
    mHint := TAtlasActivityBarStrings.Fmt(TAtlasActivityBarTextId.HintShortcut, [mHint, mInfo.Shortcut]);
  end;
  mBadge := '';
  if TAtlasSettings.Current.ActivityBarBadges then
  begin
    mBadge := TAtlasActivityLayout.BadgeText(AItem.Badge);
  end;
  Result := TAtlasActivityCell.Create(mInfo.Id, mInfo.Glyph,
    TAtlasActivityBarStrings.Fmt(TAtlasActivityBarTextId.HintClick, [mHint]), AItem.IsShown, mBadge);
end;

/// <summary>AId aus- (AHide) bzw. einblenden; eigene Routine, damit jede Aktion ihre Kennung behält. AEntries sind
/// die Einträge beim Öffnen des Menüs.</summary>
function HiddenAction(const AEntries: TAtlasActivityEntries; const AId: string; AHide: Boolean): TProc;
var
  mEntries: TAtlasActivityEntries;
  mId: string;
begin
  mEntries := Copy(AEntries);
  mId := AId;
  Result :=
    procedure
    begin
      StorePlacements(TAtlasActivityLayout.SetHidden(mEntries, StoredPlacements, mId, AHide));
    end;
end;

/// <summary>Klick auf AId wie in der Leiste (Menü „Weitere …“).</summary>
function ClickAction(AOwner: TAtlasActivityBars; const AId: string): TProc;
var
  mId: string;
begin
  mId := AId;
  Result :=
    procedure
    begin
      AOwner.ItemClicked(mId);
    end;
end;

{ TAtlasActivityBars.TListener }

procedure TAtlasActivityBars.TListener.RegistryChanged(const AChange: TAtlasRegistryChange);
begin
  if FOwner = nil then
  begin
    Exit;
  end;
  // Sofort vergessen (Regel 3); neu gelesen im Hauptthread.
  FOwner.FItems := nil;
  FOwner.FDirty := True;
  if GetCurrentThreadId = MainThreadID then
  begin
    FOwner.Tick(nil);
  end;
end;

{ TAtlasActivityBars.TWatch }

procedure TAtlasActivityBars.TWatch.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (FOwner <> nil) then
  begin
    FOwner.BarFreed(AComponent);
  end;
end;

{ TAtlasActivityBars }

constructor TAtlasActivityBars.Create(const AHooks: TAtlasActivityBarHooks);
var
  mListener: TListener;
  mOwner: TAtlasActivityBars;
begin
  inherited Create;
  FHooks := AHooks;
  FWatch := TWatch.Create(nil);
  FWatch.FOwner := Self;
  FTimer := TTimer.Create(FWatch);
  FTimer.Enabled := False;
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  mOwner := Self;
  FMenu := TAtlasActivityMenu.Create(
    procedure(AAction: TProc)
    begin
      mOwner.Later(AAction);
    end);
  mListener := TListener.Create;
  mListener.FOwner := Self;
  FListener := mListener;
  FListenerRef := mListener;
  FDirty := True;
  FMode := TAtlasActivityLayout.ModeOf(TAtlasSettings.Current.ActivityBarMode);
  if Assigned(FHooks.Subscribe) then
  begin
    FSubscription := FHooks.Subscribe(FListenerRef);
  end;
  FCurrent := Self;
  ApplySettings;
end;

destructor TAtlasActivityBars.Destroy;
begin
  if FCurrent = Self then
  begin
    FCurrent := nil;
  end;
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  if FSubscription <> nil then
  begin
    FSubscription.Revoke;
  end;
  FSubscription := nil;
  if FListener <> nil then
  begin
    FListener.FOwner := nil;
  end;
  FListener := nil;
  FListenerRef := nil;
  RemoveBars;
  FItems := nil;
  FDocked := nil;
  FreeAndNil(FMenu);
  if FWatch <> nil then
  begin
    FWatch.FOwner := nil;
  end;
  FreeAndNil(FWatch);
  inherited Destroy;
end;

procedure TAtlasActivityBars.ApplySettings;
begin
  FTimer.Enabled := Wanted;
  if Wanted then
  begin
    Refresh;
    ApplyMode;
  end
  else
  begin
    RemoveBars;
  end;
end;

procedure TAtlasActivityBars.ApplyMode;
var
  mMode: TAtlasActivityMode;
  mSide: TAtlasActivitySide;
  mId: string;
  mItem: IAtlasActivityItem;
begin
  mMode := TAtlasActivityLayout.ModeOf(TAtlasSettings.Current.ActivityBarMode);
  if mMode = FMode then
  begin
    Exit;
  end;
  FMode := mMode;
  if mMode <> TAtlasActivityMode.Switch then
  begin
    Exit;
  end;
  // Ein Bereich je Seite: Von den gezeigten Fenstern einer Seite bleibt das oberste.
  for mSide := Low(TAtlasActivitySide) to High(TAtlasActivitySide) do
  begin
    for mId in TAtlasActivityLayout.SwitchExtras(ShownOn(mSide)) do
    begin
      mItem := ItemIn(FItems, mId);
      if mItem <> nil then
      begin
        mItem.Hide;
      end;
    end;
  end;
end;

function TAtlasActivityBars.WasDocked(const AKey: string): Boolean;
var
  mKey: string;
begin
  for mKey in FDocked do
  begin
    if mKey = AKey then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TAtlasActivityBars.ThemeChanged;
var
  mSide: TAtlasActivitySide;
begin
  for mSide := Low(TAtlasActivitySide) to High(TAtlasActivitySide) do
  begin
    if FBars[mSide] <> nil then
    begin
      FBars[mSide].SetColors(TAtlasIdeStyle.ChromeColors);
    end;
  end;
end;

class procedure TAtlasActivityBars.ToggleEnabled;
var
  mNext: TAtlasPluginSettings;
begin
  mNext := TAtlasSettings.Stored;
  mNext.ActivityBar := not mNext.ActivityBar;
  TAtlasSettings.Update(mNext);
  if FCurrent <> nil then
  begin
    FCurrent.ApplySettings;
  end;
end;

procedure TAtlasActivityBars.Failed(AError: Exception);
begin
  TAtlasGuard.Report(TAtlasFeature.ActivityBar, AError);
  if TAtlasGuard.Disabled(TAtlasFeature.ActivityBar) then
  begin
    TAtlasGuard.Log(cLogPrefix + 'abgeschaltet');
    FTimer.Enabled := False;
    RemoveBars;
  end;
end;

procedure TAtlasActivityBars.Tick(Sender: TObject);
begin
  try
    Refresh;
  except
    on E: Exception do
    begin
      Failed(E);
    end;
  end;
end;

procedure TAtlasActivityBars.ReadItems;
var
  mObject: IInterface;
  mItem: IAtlasActivityItem;
begin
  FItems := nil;
  FDirty := False;
  if not Assigned(FHooks.Items) then
  begin
    Exit;
  end;
  for mObject in FHooks.Items() do
  begin
    if Supports(mObject, IAtlasActivityItem, mItem) and (mItem.Info.Id <> '') and
      (ItemIn(FItems, mItem.Info.Id) = nil) then
    begin
      FItems := FItems + [mItem];
    end;
  end;
end;

function TAtlasActivityBars.NewBar(AFrame: TWinControl; ASide: TAtlasActivitySide): TAtlasActivityBar;
begin
  Result := TAtlasActivityBar.Create(nil);
  Result.Side := ASide;
  Result.SetColors(TAtlasIdeStyle.ChromeColors);
  WireBar(Result);
  // Lage vor Align und Parent: links vor PanelLeft (Left 0), rechts hinter PanelRight.
  if ASide = TAtlasActivitySide.Left then
  begin
    Result.Left := -1;
    Result.Align := alLeft;
  end
  else
  begin
    Result.Left := AFrame.ClientWidth + 1;
    Result.Align := alRight;
  end;
  Result.FreeNotification(FWatch);
  Result.Parent := AFrame;
end;
function TAtlasActivityBars.EnsureBars: Boolean;
var
  mFrame: TWinControl;
  mSide: TAtlasActivitySide;
begin
  Result := False;
  if Application.MainForm = nil then
  begin
    Exit;
  end;
  mFrame := FindChild(Application.MainForm, cFrameName, 0);
  // Schwebendes Layout: Der Editor liegt nicht im Hauptfenster.
  if (mFrame = nil) or (FindChild(mFrame, cEditWindowName, cEditWindowDepth) = nil) then
  begin
    RemoveBars;
    Exit;
  end;
  for mSide := Low(TAtlasActivitySide) to High(TAtlasActivitySide) do
  begin
    if (FBars[mSide] <> nil) and (FBars[mSide].Parent <> mFrame) then
    begin
      FreeAndNil(FBars[mSide]);
    end;
    if FBars[mSide] = nil then
    begin
      FBars[mSide] := NewBar(mFrame, mSide);
    end;
  end;
  Result := True;
end;

procedure TAtlasActivityBars.BarFreed(AComponent: TComponent);
var
  mSide: TAtlasActivitySide;
begin
  for mSide := Low(TAtlasActivitySide) to High(TAtlasActivitySide) do
  begin
    if FBars[mSide] = AComponent then
    begin
      FBars[mSide] := nil;
    end;
  end;
end;

procedure TAtlasActivityBars.RemoveBars;
var
  mSide: TAtlasActivitySide;
  mBar: TAtlasActivityBar;
begin
  for mSide := Low(TAtlasActivitySide) to High(TAtlasActivitySide) do
  begin
    mBar := FBars[mSide];
    FBars[mSide] := nil;
    mBar.Free;
  end;
end;

function TAtlasActivityBars.ViewOf(ASide: TAtlasActivitySide): TAtlasActivityBarView;
var
  mId, mServerHint: string;
  mItem: IAtlasActivityItem;
begin
  Result := Default(TAtlasActivityBarView);
  for mId in TAtlasActivityLayout.Visible(EntriesOf(FItems), StoredPlacements, ASide) do
  begin
    mItem := ItemIn(FItems, mId);
    if mItem <> nil then
    begin
      Result.Items := Result.Items + [CellOf(mItem)];
    end;
  end;
  Result.Footer := ASide = TAtlasActivitySide.Left;
  Result.MoreHint := Texts(TAtlasActivityBarTextId.More);
  Result.SettingsHint := Texts(TAtlasActivityBarTextId.Settings);
  mServerHint := Texts(TAtlasActivityBarTextId.Server);
  if Assigned(FHooks.ServerHint) then
  begin
    mServerHint := mServerHint + ' · ' + FHooks.ServerHint();
  end;
  Result.ServerHint := TAtlasActivityBarStrings.Fmt(TAtlasActivityBarTextId.ServerHint, [mServerHint]);
  if Assigned(FHooks.ServerState) then
  begin
    Result.ServerState := FHooks.ServerState();
  end;
end;

procedure TAtlasActivityBars.Refresh;
var
  mSide: TAtlasActivitySide;
  mView: TAtlasActivityBarView;
begin
  if not Wanted then
  begin
    RemoveBars;
    Exit;
  end;
  if FDirty then
  begin
    ReadItems;
  end;
  if not EnsureBars then
  begin
    Exit;
  end;
  for mSide := Low(TAtlasActivitySide) to High(TAtlasActivitySide) do
  begin
    mView := ViewOf(mSide);
    FBars[mSide].SetView(mView);
    FBars[mSide].Visible := mView.Footer or (Length(mView.Items) > 0);
  end;
end;

function TAtlasActivityBars.ShownOn(ASide: TAtlasActivitySide): TArray<string>;
var
  mId: string;
  mItem: IAtlasActivityItem;
begin
  Result := nil;
  for mId in TAtlasActivityLayout.Visible(EntriesOf(FItems), StoredPlacements, ASide) do
  begin
    mItem := ItemIn(FItems, mId);
    if (mItem <> nil) and mItem.IsShown then
    begin
      Result := Result + [mId];
    end;
  end;
end;

procedure TAtlasActivityBars.Later(const AAction: TProc);
var
  mOwner: TAtlasActivityBars;
  mAction: TProc;
begin
  mOwner := Self;
  mAction := AAction;
  TAtlasMainThread.ForceQueue(TAtlasFeature.ActivityBar,
    procedure
    begin
      if FCurrent <> mOwner then
      begin
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.ActivityBar, mAction);
      if FCurrent = mOwner then
      begin
        mOwner.Refresh;
      end;
    end);
end;

procedure TAtlasActivityBars.ItemClicked(const AId: string);
var
  mItem, mOther: IAtlasActivityItem;
  mPlacement: TAtlasActivityPlacement;
  mClick: TAtlasActivityClick;
  mId, mKey: string;
begin
  mItem := ItemIn(FItems, AId);
  if (mItem = nil) or not TAtlasActivityLayout.Find(EntriesOf(FItems), StoredPlacements, AId, mPlacement) then
  begin
    Exit;
  end;
  mKey := TAtlasActivityLayout.DockKey(AId, mPlacement.Side);
  mClick := TAtlasActivityLayout.Click(TAtlasActivityLayout.ModeOf(TAtlasSettings.Current.ActivityBarMode), AId,
    mItem.IsShown, WasDocked(mKey), ShownOn(mPlacement.Side));
  for mId in mClick.HideOthers do
  begin
    mOther := ItemIn(FItems, mId);
    if mOther <> nil then
    begin
      mOther.Hide;
    end;
  end;
  if not mClick.Show then
  begin
    mItem.Hide;
    Exit;
  end;
  // Erst zeigen (legt ein neues Fenster an), dann andocken, dann erneut zeigen (Reiter wählen, Gastgeber zeigen).
  mItem.Show;
  if mClick.Dock then
  begin
    mItem.DockTo(mPlacement.Side);
    if not WasDocked(mKey) then
    begin
      FDocked := FDocked + [mKey];
    end;
    mItem.Show;
  end;
end;

function TAtlasActivityBars.DropTarget(const APoint: TPoint; out ASide: TAtlasActivitySide;
  out AIndex: Integer): Boolean;
var
  mSide: TAtlasActivitySide;
  mBar: TAtlasActivityBar;
  mLocal: TPoint;
begin
  Result := False;
  ASide := TAtlasActivitySide.Left;
  AIndex := -1;
  for mSide := Low(TAtlasActivitySide) to High(TAtlasActivitySide) do
  begin
    mBar := FBars[mSide];
    if (mBar = nil) or not mBar.Visible or not mBar.HandleAllocated then
    begin
      Continue;
    end;
    mLocal := mBar.ScreenToClient(APoint);
    if mBar.ClientRect.Contains(mLocal) then
    begin
      ASide := mSide;
      AIndex := mBar.DropIndexAt(mLocal.Y);
      Exit(True);
    end;
  end;
end;

procedure TAtlasActivityBars.DragMoved(const AId: string; const APoint: TPoint);
var
  mSide, mTarget: TAtlasActivitySide;
  mIndex: Integer;
  mHit: Boolean;
begin
  // Auch eine leere Leiste nimmt Einträge auf: Während des Ziehens sind beide zu sehen.
  for mSide := Low(TAtlasActivitySide) to High(TAtlasActivitySide) do
  begin
    if (FBars[mSide] <> nil) and not FBars[mSide].Visible then
    begin
      FBars[mSide].Visible := True;
    end;
  end;
  mHit := DropTarget(APoint, mTarget, mIndex);
  for mSide := Low(TAtlasActivitySide) to High(TAtlasActivitySide) do
  begin
    if FBars[mSide] <> nil then
    begin
      if mHit and (mSide = mTarget) then
      begin
        FBars[mSide].SetDropMark(mIndex);
      end
      else
      begin
        FBars[mSide].SetDropMark(-1);
      end;
    end;
  end;
end;

procedure TAtlasActivityBars.DragDropped(const AId: string; const APoint: TPoint);
var
  mSide: TAtlasActivitySide;
  mIndex: Integer;
begin
  for mSide := Low(TAtlasActivitySide) to High(TAtlasActivitySide) do
  begin
    if FBars[mSide] <> nil then
    begin
      FBars[mSide].SetDropMark(-1);
    end;
  end;
  if DropTarget(APoint, mSide, mIndex) then
  begin
    StorePlacements(TAtlasActivityLayout.MoveTo(EntriesOf(FItems), StoredPlacements, AId, mSide, mIndex));
  end;
  Refresh;
end;

procedure TAtlasActivityBars.WireBar(ABar: TAtlasActivityBar);
var
  mOwner: TAtlasActivityBars;
  mSide: TAtlasActivitySide;
begin
  mOwner := Self;
  mSide := ABar.Side;
  ABar.OnItem :=
    procedure(const AId: string)
    begin
      mOwner.Later(ClickAction(mOwner, AId));
    end;
  ABar.OnItemMenu :=
    procedure(const AId: string; const APoint: TPoint)
    begin
      mOwner.ShowItemMenu(AId, APoint);
    end;
  ABar.OnMore :=
    procedure(APoint: TPoint)
    begin
      mOwner.ShowMoreMenu(mSide, APoint);
    end;
  ABar.OnDragMove :=
    procedure(const AId: string; const APoint: TPoint)
    begin
      try
        mOwner.DragMoved(AId, APoint);
      except
        on E: Exception do
        begin
          mOwner.Failed(E);
        end;
      end;
    end;
  ABar.OnDragDrop :=
    procedure(const AId: string; const APoint: TPoint)
    begin
      try
        mOwner.DragDropped(AId, APoint);
      except
        on E: Exception do
        begin
          mOwner.Failed(E);
        end;
      end;
    end;
  ABar.OnServer := FHooks.ShowServer;
  ABar.OnSettings :=
    procedure(APoint: TPoint)
    begin
      mOwner.ShowSettingsMenu(APoint);
    end;
end;

{ Menüs }

procedure TAtlasActivityBars.AddItemCommands(const AId: string);
var
  mEntries: TAtlasActivityEntries;
  mPlacements: TAtlasActivityPlacements;
  mPlacement: TAtlasActivityPlacement;
  mId: string;
  mOther: TAtlasActivitySide;
  mText: TAtlasActivityBarTextId;
begin
  mEntries := EntriesOf(FItems);
  mPlacements := StoredPlacements;
  if not TAtlasActivityLayout.Find(mEntries, mPlacements, AId, mPlacement) then
  begin
    Exit;
  end;
  mId := AId;
  mOther := TAtlasActivitySide.Left;
  mText := TAtlasActivityBarTextId.MoveLeft;
  if mPlacement.Side = TAtlasActivitySide.Left then
  begin
    mOther := TAtlasActivitySide.Right;
    mText := TAtlasActivityBarTextId.MoveRight;
  end;
  FMenu.Add(nil, Texts(mText),
    procedure
    begin
      StorePlacements(TAtlasActivityLayout.MoveToSide(mEntries, StoredPlacements, mId, mOther));
    end);
  FMenu.AddState(nil, Texts(TAtlasActivityBarTextId.MoveUp),
    procedure
    begin
      StorePlacements(TAtlasActivityLayout.MoveBy(mEntries, StoredPlacements, mId, -1));
    end, TAtlasActivityLayout.CanMove(mEntries, mPlacements, mId, -1), False);
  FMenu.AddState(nil, Texts(TAtlasActivityBarTextId.MoveDown),
    procedure
    begin
      StorePlacements(TAtlasActivityLayout.MoveBy(mEntries, StoredPlacements, mId, 1));
    end, TAtlasActivityLayout.CanMove(mEntries, mPlacements, mId, 1), False);
  FMenu.Add(nil, Texts(TAtlasActivityBarTextId.Hide), HiddenAction(mEntries, mId, True));
  FMenu.AddLine;
end;

procedure TAtlasActivityBars.AddBarCommands;
var
  mEntries: TAtlasActivityEntries;
  mHidden: TArray<string>;
  mParent: TMenuItem;
  mIndex: Integer;
begin
  mEntries := EntriesOf(FItems);
  mHidden := TAtlasActivityLayout.Hidden(mEntries, StoredPlacements);
  if mHidden <> nil then
  begin
    mParent := FMenu.AddSub(Texts(TAtlasActivityBarTextId.ShowHidden));
    for mIndex := 0 to High(mHidden) do
    begin
      FMenu.Add(mParent, ItemIn(FItems, mHidden[mIndex]).Info.Caption, HiddenAction(mEntries, mHidden[mIndex], False));
    end;
  end;
  FMenu.Add(nil, Texts(TAtlasActivityBarTextId.Reset),
    procedure
    begin
      StorePlacements(nil);
    end);
  FMenu.Add(nil, Texts(TAtlasActivityBarTextId.HideBars), ToggleEnabled);
end;

procedure TAtlasActivityBars.AddCustomizeMenu;
var
  mEntries: TAtlasActivityEntries;
  mParent: TMenuItem;
  mItem: IAtlasActivityItem;
  mPlacement: TAtlasActivityPlacement;
  mShown: Boolean;
begin
  mEntries := EntriesOf(FItems);
  mParent := FMenu.AddSub(Texts(TAtlasActivityBarTextId.Customize));
  for mItem in FItems do
  begin
    mShown := TAtlasActivityLayout.Find(mEntries, StoredPlacements, mItem.Info.Id, mPlacement) and
      not mPlacement.Hidden;
    FMenu.AddState(mParent, mItem.Info.Caption, HiddenAction(mEntries, mItem.Info.Id, mShown), True, mShown);
  end;
end;

/// <summary>ui.activityBar.mode auf AMode setzen; eigene Routine, damit jede Aktion ihren Modus behält.</summary>
function ModeAction(AMode: TAtlasActivityMode): TProc;
begin
  Result :=
    procedure
    var
      mNext: TAtlasPluginSettings;
    begin
      mNext := TAtlasSettings.Stored;
      mNext.ActivityBarMode := TAtlasActivityLayout.ModeText(AMode);
      TAtlasSettings.Update(mNext);
      if TAtlasActivityBars.FCurrent <> nil then
      begin
        TAtlasActivityBars.FCurrent.ApplyMode;
      end;
    end;
end;

procedure TAtlasActivityBars.AddModeMenu;
var
  mParent: TMenuItem;
  mMode: TAtlasActivityMode;
begin
  mMode := TAtlasActivityLayout.ModeOf(TAtlasSettings.Current.ActivityBarMode);
  mParent := FMenu.AddSub(Texts(TAtlasActivityBarTextId.ClickBehavior));
  FMenu.AddState(mParent, Texts(TAtlasActivityBarTextId.ModeToggle), ModeAction(TAtlasActivityMode.Toggle), True,
    mMode = TAtlasActivityMode.Toggle);
  FMenu.AddState(mParent, Texts(TAtlasActivityBarTextId.ModeSwitch), ModeAction(TAtlasActivityMode.Switch), True,
    mMode = TAtlasActivityMode.Switch);
end;

procedure TAtlasActivityBars.ShowItemMenu(const AId: string; const APoint: TPoint);
begin
  FMenu.Start;
  if AId <> '' then
  begin
    AddItemCommands(AId);
  end;
  AddBarCommands;
  FMenu.Popup(APoint);
end;

procedure TAtlasActivityBars.ShowSettingsMenu(const APoint: TPoint);
begin
  FMenu.Start;
  FMenu.AddState(nil, Texts(TAtlasActivityBarTextId.AtlasOptions), FHooks.AtlasOptions,
    Assigned(FHooks.AtlasOptions), False);
  FMenu.Add(nil, Texts(TAtlasActivityBarTextId.IdeOptions),
    procedure
    begin
      TAtlasIdeWindowItem.RunIdeAction(cIdeOptionsAction);
    end);
  FMenu.AddLine;
  AddCustomizeMenu;
  AddModeMenu;
  FMenu.Add(nil, Texts(TAtlasActivityBarTextId.HideBars), ToggleEnabled);
  FMenu.Popup(APoint);
end;

procedure TAtlasActivityBars.ShowMoreMenu(ASide: TAtlasActivitySide; const APoint: TPoint);
var
  mId: string;
  mItem: IAtlasActivityItem;
begin
  if FBars[ASide] = nil then
  begin
    Exit;
  end;
  FMenu.Start;
  for mId in FBars[ASide].OverflowIds do
  begin
    mItem := ItemIn(FItems, mId);
    if mItem <> nil then
    begin
      FMenu.AddState(nil, mItem.Info.Caption, ClickAction(Self, mId), True, mItem.IsShown);
    end;
  end;
  FMenu.Popup(APoint);
end;

{ TAtlasActivityBarSources }

constructor TAtlasActivityBarSources.Create(const ABars: TFunc<TAtlasActivityBars>);
begin
  inherited Create;
  FBars := ABars;
end;

function TAtlasActivityBarSources.Commands: TArray<TAtlasModuleCommand>;
begin
  SetLength(Result, 1);
  Result[0] := Default(TAtlasModuleCommand);
  Result[0].Id := TAtlasActivityBars.cToggleCommandId;
  Result[0].Caption := TAtlasActivityBarStrings.Text(TAtlasActivityBarTextId.ToggleCommand);
  Result[0].Run := TAtlasActivityBars.ToggleEnabled;
end;

function TAtlasActivityBarSources.MenuEntries: TArray<TAtlasMenuEntry>;
begin
  SetLength(Result, 1);
  Result[0] := Default(TAtlasMenuEntry);
  Result[0].CommandId := TAtlasActivityBars.cToggleCommandId;
  Result[0].Place := TAtlasMenuPlace.ViewMenu;
  Result[0].Caption := TAtlasActivityBarStrings.Text(TAtlasActivityBarTextId.ViewMenu);
end;

procedure TAtlasActivityBarSources.ApplySettings;
var
  mBars: TAtlasActivityBars;
begin
  mBars := FBars();
  if mBars <> nil then
  begin
    mBars.ApplySettings;
  end;
end;

procedure TAtlasActivityBarSources.ThemeChanged;
var
  mBars: TAtlasActivityBars;
begin
  mBars := FBars();
  if mBars <> nil then
  begin
    mBars.ThemeChanged;
  end;
end;

end.
