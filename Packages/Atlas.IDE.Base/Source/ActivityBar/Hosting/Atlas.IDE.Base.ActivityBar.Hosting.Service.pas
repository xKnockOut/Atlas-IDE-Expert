/// <summary>Gastgeber der Aktivitätsleisten links und rechts am IDE-Hauptfenster: Einhängen, Einträge, Menüs und
/// Ziehen.</summary>
/// <remarks>
/// Aktivitätsleisten links und rechts am IDE-Hauptfenster (#3055), Gastgeber:
/// - Einhängen: je Seite eine TAtlasActivityDragBar im Panel PanelFrame des Hauptfensters, links mit alLeft vor
///   PanelLeft, rechts mit alRight hinter PanelRight, beide unter der ControlBar1 und außerhalb von EditWindow_0 (Probe
///   im Issue). Ohne angedockten Editor (schwebendes Layout: EditWindow_0 liegt nicht in PanelFrame) bleiben beide
///   aus. Gibt die IDE das Panel frei (Desktop-Wechsel, Beenden), meldet FreeNotification das; der nächste Takt hängt
///   neu ein. Die IDE speichert die Leisten nicht im Desktop.
/// - Einträge: alle IAtlasActivityItem aus der Registry (Module und Base). Auf jede Änderung der Registry hin
///   vergisst der Dienst sofort alle Einträge (Modulregel 3) und liest sie neu; Seite, Reihenfolge und Ausblenden
///   aus ui.activityBar.items über TAtlasActivityLayout. Die rechte Leiste ohne Einträge ist ausgeblendet, die linke
///   trägt unten Atlas-Server und Zahnrad.
/// - Kontext: Designer, Editor oder Debugger (Debug-Sitzung läuft, hat Vorrang), je Takt aus der IDE gelesen. Jeder
///   Kontext hat seine eigene Belegung (Abschnitt in ui.activityBar.items); beim Wechsel tauschen die Leisten ihre
///   Einträge. Ohne Wahl des Nutzers gilt je Eintrag Info.HiddenIn. Menüs ändern die Belegung des Kontexts, in dem
///   sie geöffnet wurden.
/// - Takt (300 ms): Kontext, IsShown und Badge je Eintrag; die Leiste zeichnet nur bei geändertem Inhalt.
/// - Klick: TAtlasActivityLayout.Click nach ui.activityBar.mode, nach dem Klick ausgeführt (die IDE holt beim
///   Drücken den Fokus). Gezeigt wird das Fenster, wo es liegt; beim ersten Zeigen über die Leiste je Seite und
///   Sitzung (Modus Switch: jedes Mal) dockt es danach im Dockbereich der Seite der Leiste an (DockTo).
/// - Modus Switch (ui.activityBar.mode): Alle Fenster einer Seite teilen sich deren Dockbereich, gezeigt ist je Seite
///   höchstens eins. Beim Wechsel nach Switch gehen die übrigen gezeigten Fenster einer Seite aus. Umschalten im
///   Zahnradmenü unter „Klickverhalten“.
/// - Ziehen: Während ein Eintrag gezogen wird, sind beide Leisten zu sehen; die Leiste unter der Maus zeigt die
///   Einfügestelle. Loslassen über einer Leiste legt den Eintrag dorthin (TAtlasActivityLayout.MoveTo), anderswo
///   bleibt alles, wie es war. Rechtsklick: In linke/rechte Leiste, Nach oben/unten, Ausblenden, Ausgeblendete zeigen,
///   Vorgabe wiederherstellen, Aktivitätsleisten ausblenden; Zahnrad: Atlas- und IDE-Optionen, Anpassen, Ausblenden.
///   Jede Änderung schreibt ui.activityBar.items bzw. ui.activityBar.enabled.
/// - Fehler in Einträgen oder Leisten zählt die Sicherung TAtlasFeature.ActivityBar; löst sie aus, verschwinden die
///   Leisten.
/// - TAtlasActivityBarSources bietet Base über die Registry den Befehl „Toggle Activity Bars“ (Palette, Ansicht ›
///   Atlas) und hört auf Einstellungen und Thema.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.ActivityBar.Hosting.Service;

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
  Atlas.Plugin.ActivityBar.Layout,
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

  /// <summary>Ablegen eines gezogenen Eintrags: Kennung, und ob er über einer Leiste losgelassen wurde (Seite,
  /// Einfügestelle).</summary>
  TAtlasActivityDropEvent = reference to procedure(const AId: string; AHit: Boolean; ASide: TAtlasActivitySide;
    AIndex: Integer);

  /// <summary>Ziehen zwischen den Leisten (#3055): Leiste unter der Maus, Einfügestrich, Ablegen. ABar liefert die
  /// Leiste einer Seite (nil ohne).</summary>
  TAtlasActivityDrops = class
  private
    FBar: TFunc<TAtlasActivitySide, TAtlasActivityDragBar>;
    FOnDrop: TAtlasActivityDropEvent;
    /// <summary>Leiste und Einfügestelle unter dem Bildschirmpunkt APoint; False, wenn er über keiner Leiste
    /// liegt.</summary>
    function Target(const APoint: TPoint; out ASide: TAtlasActivitySide; out AIndex: Integer): Boolean;
    /// <summary>Setzt den Einfügestrich in der Leiste ATarget bei AIndex und löscht ihn in der anderen; ohne AHit in
    /// beiden.</summary>
    procedure Mark(AHit: Boolean; ATarget: TAtlasActivitySide; AIndex: Integer);
  public
    /// <summary>Ziehen zwischen den Leisten; ABar liefert die Leiste einer Seite, AOnDrop meldet das Ablegen.</summary>
    constructor Create(const ABar: TFunc<TAtlasActivitySide, TAtlasActivityDragBar>;
      const AOnDrop: TAtlasActivityDropEvent);
    /// <summary>Maus beim Ziehen über APoint (Bildschirm): beide Leisten zeigen, Einfügestrich setzen.</summary>
    procedure Moved(const APoint: TPoint);
    /// <summary>Losgelassen über APoint (Bildschirm): Strich weg, OnDrop melden.</summary>
    procedure Dropped(const AId: string; const APoint: TPoint);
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
      /// <inheritdoc/>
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
    FBars: array[TAtlasActivitySide] of TAtlasActivityDragBar;
    FWatch: TWatch;
    FTimer: TTimer;
    FMenu: TAtlasActivityMenu;
    /// <summary>Über die Leiste schon angedockte Fenster dieser Sitzung.</summary>
    FDocked: TAtlasActivityDockMemory;
    FDrops: TAtlasActivityDrops;
    /// <summary>Zuletzt angewandter Modus; ein Wechsel nach Switch räumt die Seiten auf.</summary>
    FMode: TAtlasActivityMode;
    /// <summary>Kontext beim letzten Takt; nach ihm richtet sich die Belegung.</summary>
    FContext: TAtlasActivityContext;
    /// <summary>Takt des Zeitgebers: frischt die Leisten auf; Fehler gehen an den Schutz des Features.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Liest die Einträge neu aus den Quellen der Gastgeber.</summary>
    procedure ReadItems;
    /// <summary>Hängt die Leisten ins Hauptfenster ein, falls nötig; False, wenn das Hauptfenster oder der Rahmen
    /// fehlt.</summary>
    function EnsureBars: Boolean;
    /// <summary>Neue Leiste für die Seite ASide im Rahmen AFrame, mit Farben und Ereignissen.</summary>
    function NewBar(AFrame: TWinControl; ASide: TAtlasActivitySide): TAtlasActivityDragBar;
    /// <summary>Gibt beide Leisten frei.</summary>
    procedure RemoveBars;
    /// <summary>Zeigt oder entfernt die Leisten nach Einstellung und füllt sie mit dem aktuellen Inhalt.</summary>
    procedure Refresh;
    /// <summary>Inhalt der Leiste der Seite ASide: sichtbare Einträge mit Zustand und Plakette, links mit
    /// Fußteil.</summary>
    function ViewOf(ASide: TAtlasActivitySide): TAtlasActivityBarView;
    /// <summary>Meldet AError an den Schutz des Features; ist es danach abgeschaltet, hält der Zeitgeber an und die
    /// Leisten gehen.</summary>
    procedure Failed(AError: Exception);
    /// <summary>Führt AAction später im Hauptthread aus, nach dem Schließen eines Menüs.</summary>
    procedure Later(const AAction: TProc);
    /// <summary>Klick auf den Eintrag AId: zeigt sein Fenster nach dem Klickverhalten und dockt es an, oder blendet es
    /// aus.</summary>
    procedure ItemClicked(const AId: string);
    /// <summary>Fügt die Befehle zum Eintrag AId ins Menü ein, etwa auf die andere Seite verschieben.</summary>
    procedure AddItemCommands(const AId: string);
    /// <summary>Fügt die Befehle der Leiste ein: ausgeblendete Einträge zeigen, zurücksetzen, Leisten
    /// ausblenden.</summary>
    procedure AddBarCommands;
    /// <summary>Fügt das Untermenü „Anpassen“ mit den Haken für den aktuellen Kontext ein.</summary>
    procedure AddCustomizeMenu;
    /// <summary>Öffnet das Kontextmenü zum Eintrag AId am Bildschirmpunkt APoint.</summary>
    procedure ShowItemMenu(const AId: string; const APoint: TPoint);
    /// <summary>Öffnet das Menü des Zahnrads am Bildschirmpunkt APoint.</summary>
    procedure ShowSettingsMenu(const APoint: TPoint);
    /// <summary>Öffnet das Menü „Weitere …“ der Seite ASide mit den nicht gezeigten Einträgen.</summary>
    procedure ShowMoreMenu(ASide: TAtlasActivitySide; const APoint: TPoint);
    /// <summary>Verbindet die Ereignisse der Leiste ABar mit dem Gastgeber.</summary>
    procedure WireBar(ABar: TAtlasActivityDragBar);
    /// <summary>Fügt das Untermenü zum Klickverhalten ein: Umschalten oder Wechseln.</summary>
    procedure AddModeMenu;
    /// <summary>Übernimmt das Klickverhalten aus den Einstellungen; beim Wechseln bleibt je Seite nur das oberste
    /// Fenster offen.</summary>
    procedure ApplyMode;
    /// <summary>Die Komponente AComponent wurde freigegeben; ist sie eine der Leisten, vergisst der Gastgeber
    /// sie.</summary>
    procedure BarFreed(AComponent: TComponent);
  public
    /// <summary>Gastgeber mit den Rückrufen AHooks für Einträge, Optionen und Kontext.</summary>
    constructor Create(const AHooks: TAtlasActivityBarHooks);
    destructor Destroy; override;
    /// <summary>ui.activityBar.* neu anwenden: Leisten an oder aus, Inhalt neu.</summary>
    procedure ApplySettings;
    /// <summary>Übernimmt die Farben des IDE-Themas in beide Leisten.</summary>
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
    /// <inheritdoc/>
    function Commands: TArray<TAtlasModuleCommand>;
    /// <inheritdoc/>
    function MenuEntries: TArray<TAtlasMenuEntry>;
    /// <inheritdoc/>
    procedure ApplySettings;
    /// <inheritdoc/>
    procedure ThemeChanged;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  ToolsAPI,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Windows.SideDock,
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

{ Freie Hilfen }

/// <summary>Die Leisten sollen zu sehen sein: eingeschaltet und Sicherung nicht ausgelöst.</summary>
function Wanted: Boolean;
begin
  Result := TAtlasSettings.Current.ActivityBar and not TAtlasGuard.Disabled(TAtlasFeature.ActivityBar);
end;

/// <summary>Die IDE wird beendet (Application.Terminate bzw. Hauptfenster im Abbau): keine Fragen mehr an die IDE.
/// </summary>
function IdeClosing: Boolean;
begin
  Result := Application.Terminated or (Application.MainForm = nil) or
    (csDestroying in Application.MainForm.ComponentState);
end;

/// <summary>Kontext der IDE: Debug-Sitzung läuft, sonst Formular-Designer vorn, sonst Editor.</summary>
function IdeContext: TAtlasActivityContext;
var
  mDebugger: IOTADebuggerServices;
  mModules: IOTAModuleServices;
  mModule: IOTAModule;
  mDesigner: Boolean;
begin
  mDesigner := False;
  if Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    mModule := mModules.CurrentModule;
    mDesigner := (mModule <> nil) and Supports(mModule.CurrentEditor, IOTAFormEditor);
  end;
  Result := TAtlasActivityLayout.ContextOf(Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) and
    (mDebugger.ProcessCount > 0), mDesigner);
end;

/// <summary>Belegung des Kontexts AContext aus ui.activityBar.items.</summary>
function StoredPlacements(AContext: TAtlasActivityContext): TAtlasActivityPlacements;
begin
  Result := TAtlasActivityLayout.ContextPlacements(TAtlasSettings.Current.ActivityBarItems, AContext);
end;

/// <summary>Belegung des Kontexts AContext nach ui.activityBar.items schreiben (nil = Vorgabe); die übrigen
/// Kontexte bleiben.</summary>
procedure StorePlacements(AContext: TAtlasActivityContext; const APlacements: TAtlasActivityPlacements);
var
  mNext: TAtlasPluginSettings;
begin
  mNext := TAtlasSettings.Stored;
  mNext.ActivityBarItems := TAtlasActivityLayout.WithContext(mNext.ActivityBarItems, AContext, APlacements);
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

/// <summary>Bekannte Einträge mit ihrer Vorgabe im Kontext AContext.</summary>
function EntriesOf(const AItems: TArray<IAtlasActivityItem>; AContext: TAtlasActivityContext): TAtlasActivityEntries;
var
  mItem: IAtlasActivityItem;
  mInfo: TAtlasActivityItemInfo;
begin
  Result := nil;
  for mItem in AItems do
  begin
    mInfo := mItem.Info;
    Result := Result + [TAtlasActivityEntry.CreateHidden(mInfo.Id, mInfo.DefaultSide, mInfo.Order,
      AContext in mInfo.HiddenIn)];
  end;
end;

/// <summary>Kennungen der Einträge auf der Seite ASide im Kontext AContext, deren Fenster zu sehen ist.</summary>
function ShownOn(const AItems: TArray<IAtlasActivityItem>; AContext: TAtlasActivityContext;
  ASide: TAtlasActivitySide): TArray<string>;
var
  mId: string;
  mItem: IAtlasActivityItem;
begin
  Result := nil;
  for mId in TAtlasActivityLayout.Visible(EntriesOf(AItems, AContext), StoredPlacements(AContext), ASide) do
  begin
    mItem := ItemIn(AItems, mId);
    if (mItem <> nil) and mItem.IsShown then
    begin
      Result := Result + [mId];
    end;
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

/// <summary>AId im Kontext AContext aus- (AHide) bzw. einblenden; eigene Routine, damit jede Aktion ihre Kennung
/// behält. AEntries sind die Einträge beim Öffnen des Menüs.</summary>
function HiddenAction(const AEntries: TAtlasActivityEntries; AContext: TAtlasActivityContext; const AId: string;
  AHide: Boolean): TProc;
var
  mEntries: TAtlasActivityEntries;
  mId: string;
begin
  mEntries := Copy(AEntries);
  mId := AId;
  Result :=
    procedure
    begin
      StorePlacements(AContext, TAtlasActivityLayout.SetHidden(mEntries, StoredPlacements(AContext), mId, AHide));
    end;
end;

/// <summary>Belegung des Kontexts AContext auf die Vorgabe; eigene Routine, damit die Aktion ihren Kontext behält.
/// </summary>
function ResetAction(AContext: TAtlasActivityContext): TProc;
begin
  Result :=
    procedure
    begin
      StorePlacements(AContext, nil);
    end;
end;

function ContextCaption(AContext: TAtlasActivityContext): string;
const
  cIds: array[TAtlasActivityContext] of TAtlasActivityBarTextId = (TAtlasActivityBarTextId.ContextDesigner,
    TAtlasActivityBarTextId.ContextEditor, TAtlasActivityBarTextId.ContextDebugger);
begin
  Result := TAtlasActivityBarStrings.Fmt(TAtlasActivityBarTextId.ContextHeader, [Texts(cIds[AContext])]);
end;

/// <summary>Klick auf AId wie in der Leiste (Menü „Weitere …“).</summary>
function ClickAction(const AClicked: TAtlasActivityIdEvent; const AId: string): TProc;
var
  mId: string;
begin
  mId := AId;
  Result :=
    procedure
    begin
      AClicked(mId);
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
  // Beim Beenden der IDE melden sich Module beim Entladen ab; die IDE ist dann halb abgebaut, CurrentModule
  // greift ins Leere (Zugriffsverletzung, Delphi hing beim Schließen). Dann nichts mehr neu aufbauen.
  if IdeClosing then
  begin
    Exit;
  end;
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
  FDrops := TAtlasActivityDrops.Create(
    function(ASide: TAtlasActivitySide): TAtlasActivityDragBar
    begin
      Result := mOwner.FBars[ASide];
    end,
    procedure(const AId: string; AHit: Boolean; ASide: TAtlasActivitySide; AIndex: Integer)
    begin
      if AHit then
      begin
        StorePlacements(mOwner.FContext, TAtlasActivityLayout.MoveTo(EntriesOf(mOwner.FItems, mOwner.FContext),
          StoredPlacements(mOwner.FContext), AId, ASide, AIndex));
      end;
      mOwner.Refresh;
    end);
  FMode := TAtlasActivityLayout.ModeOf(TAtlasSettings.Current.ActivityBarMode);
  FContext := TAtlasActivityContext.Editor;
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
  FDocked := Default(TAtlasActivityDockMemory);
  FreeAndNil(FDrops);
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
    for mId in TAtlasActivityLayout.SwitchExtras(ShownOn(FItems, FContext, mSide)) do
    begin
      mItem := ItemIn(FItems, mId);
      if mItem <> nil then
      begin
        mItem.Hide;
      end;
    end;
  end;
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

function TAtlasActivityBars.NewBar(AFrame: TWinControl; ASide: TAtlasActivitySide): TAtlasActivityDragBar;
begin
  Result := TAtlasActivityDragBar.Create(nil);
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
  mFrame := TAtlasIdeSideDock.FindChild(Application.MainForm, cFrameName, 0);
  // Schwebendes Layout: Der Editor liegt nicht im Hauptfenster.
  if (mFrame = nil) or (TAtlasIdeSideDock.FindChild(mFrame, cEditWindowName, cEditWindowDepth) = nil) then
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
  mBar: TAtlasActivityDragBar;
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
  for mId in TAtlasActivityLayout.Visible(EntriesOf(FItems, FContext), StoredPlacements(FContext), ASide) do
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
  FContext := IdeContext;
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
  if (mItem = nil) or not TAtlasActivityLayout.Find(EntriesOf(FItems, FContext), StoredPlacements(FContext), AId,
    mPlacement) then
  begin
    Exit;
  end;
  mKey := TAtlasActivityLayout.DockKey(AId, mPlacement.Side);
  mClick := TAtlasActivityLayout.Click(TAtlasActivityLayout.ModeOf(TAtlasSettings.Current.ActivityBarMode), AId,
    mItem.IsShown, FDocked.Has(mKey), ShownOn(FItems, FContext, mPlacement.Side));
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
    FDocked.Add(mKey);
    mItem.Show;
  end;
end;

procedure TAtlasActivityBars.WireBar(ABar: TAtlasActivityDragBar);
var
  mOwner: TAtlasActivityBars;
  mSide: TAtlasActivitySide;
begin
  mOwner := Self;
  mSide := ABar.Side;
  ABar.OnItem :=
    procedure(const AId: string)
    begin
      mOwner.Later(ClickAction(mOwner.ItemClicked, AId));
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
        mOwner.FDrops.Moved(APoint);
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
        mOwner.FDrops.Dropped(AId, APoint);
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

{ TAtlasActivityDrops }

constructor TAtlasActivityDrops.Create(const ABar: TFunc<TAtlasActivitySide, TAtlasActivityDragBar>;
  const AOnDrop: TAtlasActivityDropEvent);
begin
  inherited Create;
  FBar := ABar;
  FOnDrop := AOnDrop;
end;

function TAtlasActivityDrops.Target(const APoint: TPoint; out ASide: TAtlasActivitySide;
  out AIndex: Integer): Boolean;
var
  mSide: TAtlasActivitySide;
  mBar: TAtlasActivityDragBar;
  mLocal: TPoint;
begin
  Result := False;
  ASide := TAtlasActivitySide.Left;
  AIndex := -1;
  for mSide := Low(TAtlasActivitySide) to High(TAtlasActivitySide) do
  begin
    mBar := FBar(mSide);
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

procedure TAtlasActivityDrops.Mark(AHit: Boolean; ATarget: TAtlasActivitySide; AIndex: Integer);
var
  mSide: TAtlasActivitySide;
  mBar: TAtlasActivityDragBar;
begin
  for mSide := Low(TAtlasActivitySide) to High(TAtlasActivitySide) do
  begin
    mBar := FBar(mSide);
    if mBar = nil then
    begin
      Continue;
    end;
    if AHit and (mSide = ATarget) then
    begin
      mBar.SetDropMark(AIndex);
    end
    else
    begin
      mBar.SetDropMark(-1);
    end;
  end;
end;

procedure TAtlasActivityDrops.Moved(const APoint: TPoint);
var
  mSide, mTarget: TAtlasActivitySide;
  mIndex: Integer;
  mBar: TAtlasActivityDragBar;
begin
  // Auch eine leere Leiste nimmt Einträge auf: Während des Ziehens sind beide zu sehen.
  for mSide := Low(TAtlasActivitySide) to High(TAtlasActivitySide) do
  begin
    mBar := FBar(mSide);
    if (mBar <> nil) and not mBar.Visible then
    begin
      mBar.Visible := True;
    end;
  end;
  Mark(Target(APoint, mTarget, mIndex), mTarget, mIndex);
end;

procedure TAtlasActivityDrops.Dropped(const AId: string; const APoint: TPoint);
var
  mSide: TAtlasActivitySide;
  mIndex: Integer;
  mHit: Boolean;
begin
  Mark(False, TAtlasActivitySide.Left, -1);
  mHit := Target(APoint, mSide, mIndex);
  FOnDrop(AId, mHit, mSide, mIndex);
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
  mContext: TAtlasActivityContext;
begin
  mContext := FContext;
  mEntries := EntriesOf(FItems, mContext);
  mPlacements := StoredPlacements(mContext);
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
      StorePlacements(mContext, TAtlasActivityLayout.MoveToSide(mEntries, StoredPlacements(mContext), mId, mOther));
    end);
  FMenu.AddState(nil, Texts(TAtlasActivityBarTextId.MoveUp),
    procedure
    begin
      StorePlacements(mContext, TAtlasActivityLayout.MoveBy(mEntries, StoredPlacements(mContext), mId, -1));
    end, TAtlasActivityLayout.CanMove(mEntries, mPlacements, mId, -1), False);
  FMenu.AddState(nil, Texts(TAtlasActivityBarTextId.MoveDown),
    procedure
    begin
      StorePlacements(mContext, TAtlasActivityLayout.MoveBy(mEntries, StoredPlacements(mContext), mId, 1));
    end, TAtlasActivityLayout.CanMove(mEntries, mPlacements, mId, 1), False);
  FMenu.Add(nil, Texts(TAtlasActivityBarTextId.Hide), HiddenAction(mEntries, mContext, mId, True));
  FMenu.AddLine;
end;

procedure TAtlasActivityBars.AddBarCommands;
var
  mEntries: TAtlasActivityEntries;
  mHidden: TArray<string>;
  mParent: TMenuItem;
  mIndex: Integer;
  mContext: TAtlasActivityContext;
begin
  mContext := FContext;
  mEntries := EntriesOf(FItems, mContext);
  mHidden := TAtlasActivityLayout.Hidden(mEntries, StoredPlacements(mContext));
  if mHidden <> nil then
  begin
    mParent := FMenu.AddSub(Texts(TAtlasActivityBarTextId.ShowHidden));
    for mIndex := 0 to High(mHidden) do
    begin
      FMenu.Add(mParent, ItemIn(FItems, mHidden[mIndex]).Info.Caption, HiddenAction(mEntries, mContext,
        mHidden[mIndex], False));
    end;
  end;
  FMenu.Add(nil, Texts(TAtlasActivityBarTextId.Reset), ResetAction(mContext));
  FMenu.Add(nil, Texts(TAtlasActivityBarTextId.HideBars), ToggleEnabled);
end;

procedure TAtlasActivityBars.AddCustomizeMenu;
var
  mEntries: TAtlasActivityEntries;
  mParent: TMenuItem;
  mItem: IAtlasActivityItem;
  mPlacement: TAtlasActivityPlacement;
  mShown: Boolean;
  mContext: TAtlasActivityContext;
begin
  mContext := FContext;
  mEntries := EntriesOf(FItems, mContext);
  mParent := FMenu.AddSub(Texts(TAtlasActivityBarTextId.Customize));
  // Kopfzeile: Die Haken gelten nur für den Kontext, in dem das Menü offen ist.
  FMenu.AddState(mParent, ContextCaption(mContext), nil, False, False);
  for mItem in FItems do
  begin
    mShown := TAtlasActivityLayout.Find(mEntries, StoredPlacements(mContext), mItem.Info.Id, mPlacement) and
      not mPlacement.Hidden;
    FMenu.AddState(mParent, mItem.Info.Caption, HiddenAction(mEntries, mContext, mItem.Info.Id, mShown), True,
      mShown);
  end;
end;

/// <summary>ui.activityBar.mode auf AMode setzen und mit AApply anwenden; eigene Routine, damit jede Aktion ihren
/// Modus behält.</summary>
function ModeAction(AMode: TAtlasActivityMode; const AApply: TProc): TProc;
begin
  Result :=
    procedure
    var
      mNext: TAtlasPluginSettings;
    begin
      mNext := TAtlasSettings.Stored;
      mNext.ActivityBarMode := TAtlasActivityLayout.ModeText(AMode);
      TAtlasSettings.Update(mNext);
      AApply();
    end;
end;

procedure TAtlasActivityBars.AddModeMenu;
var
  mParent: TMenuItem;
  mMode: TAtlasActivityMode;
  mOwner: TAtlasActivityBars;
  mApply: TProc;
begin
  mOwner := Self;
  mApply :=
    procedure
    begin
      mOwner.ApplyMode;
    end;
  mMode := TAtlasActivityLayout.ModeOf(TAtlasSettings.Current.ActivityBarMode);
  mParent := FMenu.AddSub(Texts(TAtlasActivityBarTextId.ClickBehavior));
  FMenu.AddState(mParent, Texts(TAtlasActivityBarTextId.ModeToggle), ModeAction(TAtlasActivityMode.Toggle, mApply),
    True, mMode = TAtlasActivityMode.Toggle);
  FMenu.AddState(mParent, Texts(TAtlasActivityBarTextId.ModeSwitch), ModeAction(TAtlasActivityMode.Switch, mApply),
    True, mMode = TAtlasActivityMode.Switch);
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
      FMenu.AddState(nil, mItem.Info.Caption, ClickAction(ItemClicked, mId), True, mItem.IsShown);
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
