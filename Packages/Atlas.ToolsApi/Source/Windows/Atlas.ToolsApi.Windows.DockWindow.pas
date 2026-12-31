/// <summary>Gemeinsame Verwaltung der Atlas-Dockfenster (#879) über INTAServices.CreateDockableForm.</summary>
/// <remarks>Ergebnisfenster, Atlas-Diagnose, Lesezeichen, Atlas-Start.
/// - Die IDE gibt Dockfenster auch selbst frei (Entladen des Packages,
///   Desktop-Wechsel, Beenden). FreeNotification auf Form UND Frame setzt die
///   Zeiger zurück; Show legt dann neu an statt einen toten Frame zu benutzen.
/// - Das X versteckt die Form, angedockt oft samt Dock-Gastgeber (Reiterseite,
///   Dock-Fenster). Form.Show allein bringt sie dann nicht zurück; Reveal macht
///   die ganze Gastgeberkette sichtbar und wählt die Reiterseite.
/// - Persistent: RegisterDockableForm, damit die IDE das Fenster im Desktop
///   speichert und beim Laden selbst anlegt; die Form kommt dann über
///   FrameCreated herein. Registrieren muss früh geschehen (Register des
///   Experten), sonst kennt die IDE beim Laden des Start-Desktops die Kennung
///   noch nicht.
/// - Fester Name: Die IDE merkt sich den Platz angedockter Fenster unter dem
///   Komponentennamen der Form; die Namen OTADockForm_&lt;N&gt; der IDE hängen von
///   der Reihenfolge des Anlegens ab. SetForm benennt die Form nach der Kennung
///   (TAtlasDockPlan.FormName), sonst tauschen Fenster nach dem Neustart Plätze.
/// Die Entscheidungen ohne VCL/OTA liegen in Atlas.ToolsApi.Windows.Internals.DockPlan (getestet).
/// ApplyIdeTheme: Thema der IDE auf den Inhalt eines Atlas-Fensters, beim
/// Anlegen und bei jedem Themenwechsel. ApplyTheme färbt nur Steuerelemente
/// ohne Style-Hook (Labels, Panels); Listen, Felder, Combos und Kästchen
/// zeichnet der VCL-Stil, den sie über StyleName vom Elternteil erben. Die
/// geerbte Kette kann nach einem Themenwechsel noch den alten Stil liefern
/// (Fenster bleiben hell bzw. dunkel). Deshalb steht der Stil der IDE ausdrücklich an der
/// Wurzel des Atlas-Fensters, alle Kinder erben; ein geänderter Name legt die
/// Fenster mit dem neuen Stil neu an. Liefert die Wurzel danach trotzdem einen
/// anderen Stil, steht die Kette im Protokoll.
/// DockToSide legt das Fenster auf die Seite einer Aktivitätsleiste (#3055, TAtlasIdeSideDock).
/// Öffnen und Schließen (Visible der Form, auch über das X) gehen an TAtlasHandleEvents (#4010): Im Diagnosemodus
/// misst Base, wie viele GDI- und USER-Objekte das Fenster zurücklässt. OnHidden meldet nur das Schließen der Form
/// selbst (#2436): Wechselt der Reiter ihres Gastgebers, bleibt Visible der Form stehen.
/// OnFrameCreated meldet jeden neu angelegten Frame mit der Kennung des Fensters; so hängen andere Teile von
/// Base (F1-Hilfe, #1886) etwas an, ohne dass die Grundlage sie kennt.</remarks>
unit Atlas.ToolsApi.Windows.DockWindow;

interface

uses
  Winapi.Messages,
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.Vcl.Controls.WndProcHook;

type
  TAtlasIdeDockWindow = class(TComponent)
  private
    FDock: INTACustomDockableForm;
    FRegistered: Boolean;
    FForm: TCustomForm;
    FFrame: TCustomFrame;
    /// <summary>Eingehängte Fensterprozedur der Form (WM_CREATE beim Ab- und Andocken); nil ohne Form.</summary>
    FWndHook: TAtlasWndProcHook;
    /// <summary>Titel, unter dem das Öffnen gemeldet ist (NoteOpening); '', solange das Fenster zu ist.</summary>
    FOpenName: string;
    /// <summary>Rückruf nach dem Schließen der Form; nil ohne.</summary>
    FOnHidden: TProc;
    /// <summary>Formen aller Atlas-Dockfenster: Nur sie bekommen das Thema auch an der Form (schwebend).
    /// </summary>
    class var FDockForms: TArray<TCustomForm>;
    class var FFrameWatcher: TProc<string, TCustomFrame>;
    /// <summary>Thema der IDE an der Form: Grund per ApplyTheme, bei dunklem Thema eine dunkle Titelleiste von
    /// Windows. Kein VCL-Stil an der Form: Der zeichnete die Titelleiste selbst und verlor beim Ziehen die
    /// Schaltflächen.</summary>
    class procedure ThemeForm(AForm: TCustomForm); static;
    /// <summary>Dunkle Titelleiste (DWM), solange das IDE-Thema dunkel ist; schwebend sichtbar.</summary>
    class procedure ApplyDarkCaption(AForm: TCustomForm); static;
    /// <summary>Eingehängte Fensterprozedur der Form: reicht jede Nachricht an die bisherige Prozedur weiter und färbt
    /// nach WM_CREATE (Ab- oder Andocken legt das Fenster neu an) die Titelleiste wieder dunkel; Fehler dabei nur ins
    /// Protokoll.</summary>
    procedure FormWndProc(var AMessage: TMessage);
    /// <summary>Meldet das Öffnen an TAtlasHandleEvents (#4010), bevor Form und Fenster entstehen; einmal bis
    /// NoteClosed.</summary>
    procedure NoteOpening;
    /// <summary>Meldet, dass die Form versteckt oder freigegeben ist; nichts ohne NoteOpening.</summary>
    procedure NoteClosed;
    /// <summary>Ruft OnHidden; Fehler dabei nur ins Protokoll.</summary>
    procedure ReportHidden;
    /// <summary>Wechselt die beobachtete Form: alte abmelden (FreeNotification, Fensterprozedur, Liste der Dockformen),
    /// neue anmelden und einhaken. nil meldet nur ab.</summary>
    procedure SetForm(AForm: TCustomForm);
    /// <summary>Form nach der Kennung benennen, damit der Desktop sie beim nächsten Start wiederfindet.</summary>
    procedure NameForm;
    /// <summary>Löst Frame und Form vom Fenster und gibt die Form frei, falls sie noch lebt; hat die IDE sie schon
    /// zerstört, geschieht nichts.</summary>
    procedure FreeForm;
    /// <summary>Zeigt die Form samt aller Gastgeber: Reiterseiten werden aktiv, versteckte Dock-Fenster und Leisten
    /// wieder sichtbar. Nichts ohne Form.</summary>
    procedure Reveal;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    /// <summary>APersistent: bei der IDE registrieren (Desktop speichern/laden).</summary>
    constructor Create(const ADock: INTACustomDockableForm; APersistent: Boolean); reintroduce;
    /// <summary>Abmelden und die Form freigeben, falls sie noch lebt.</summary>
    destructor Destroy; override;
    /// <summary>Atlas-Symbol (#751) als Icon der Form von AHost (Fenstertitel, schwebend); nichts ohne Fenster
    /// oder Form.</summary>
    class procedure UpdateIcon(AHost: TAtlasIdeDockWindow); static;
    /// <summary>Projektverwaltung der IDE; nil, wenn sie fehlt.</summary>
    class function ProjectManager: TCustomForm; static;
    /// <summary>Aus INTACustomDockableForm.FrameCreated aufrufen: merkt Frame und Form.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
    /// <summary>Fenster zeigen, bei Bedarf (neu) anlegen, ein neues mit Atlas-Symbol; ACreated: neu angelegt.
    /// False ohne Frame.</summary>
    function Show(out ACreated: Boolean): Boolean;
    /// <summary>Wie Show, ohne zu fragen, ob neu angelegt: Lebt die Form noch (X versteckt nur), wird sie samt
    /// Gastgebern gezeigt; sonst neu angelegt.</summary>
    procedure Present;
    /// <summary>Wie Present; ein neu angelegtes, schwebendes Fenster dockt einmal als Reiter neben die
    /// Projektverwaltung der IDE (Vorgabeplatz rechts, Entscheidung in TAtlasDockPlan.DockToDefault; APlaced:
    /// schon einmal so angedockt). True, wenn es jetzt angedockt hat; der Aufrufer merkt sich das.</summary>
    function PresentBesideProjectManager(APlaced: Boolean): Boolean;
    /// <summary>Gemeinsames Show der Fenster: AHost bei Bedarf mit AMake anlegen, zeigen und den Frame liefern
    /// (nil ohne).</summary>
    class function PresentFrame(var AHost: TAtlasIdeDockWindow;
      const AMake: TFunc<TAtlasIdeDockWindow>): TCustomFrame; static;
    /// <summary>Lebende Form oder nil.</summary>
    function Form: TCustomForm;
    /// <summary>Lebender Frame oder nil (nil auch, wenn die Form schon weg ist).</summary>
    function Frame: TCustomFrame;
    /// <summary>Wirklich zu sehen: Form und alle Gastgeber sichtbar, Reiterseite aktiv.</summary>
    function Shown: Boolean;
    /// <summary>Versteckt die Form, ohne sie freizugeben (wie das X der IDE); nichts ohne Form.</summary>
    procedure Hide;
    /// <summary>Shown von AHost; False ohne AHost (Fenster nie angelegt).</summary>
    class function IsShown(AHost: TAtlasIdeDockWindow): Boolean; static;
    /// <summary>AHost verstecken; nichts ohne AHost.</summary>
    class procedure HideIfAny(AHost: TAtlasIdeDockWindow); static;
    /// <summary>Fenster von AHost auf der Seite ASide einer Aktivitätsleiste andocken, wenn es noch nicht dort liegt
    /// (#3055); nichts ohne AHost oder Form.</summary>
    class procedure DockToSide(AHost: TAtlasIdeDockWindow; ASide: TAtlasActivitySide); static;
    /// <summary>Thema der IDE auf AControl anwenden (beim Anlegen und bei jedem Themenwechsel).</summary>
    class procedure ApplyIdeTheme(AControl: TWinControl); static;
    /// <summary>AForm ist die Form eines Atlas-Dockfensters. Wer Fenster der IDE nach dem Namen sucht
    /// (Ereignisprotokoll, #580), überspringt damit die eigenen; sonst liest Atlas seine eigenen Zeilen wieder ein.
    /// </summary>
    class function IsDockForm(AForm: TCustomForm): Boolean; static;
    /// <summary>Rückruf, wenn die Form geschlossen, also versteckt wird (X, Hide oder die IDE); nicht, wenn sie nur
    /// hinter einem anderen Dock-Reiter verschwindet, und nicht bei ihrer Freigabe.</summary>
    property OnHidden: TProc read FOnHidden write FOnHidden;
    /// <summary>Meldet ab jetzt jeden neuen Frame aller Atlas-Dockfenster an AWatcher (Kennung des Fensters, Frame);
    /// nil beendet das. Nur im Hauptthread.</summary>
    class procedure WatchFrames(const AWatcher: TProc<string, TCustomFrame>); static;
  end;

  /// <summary>Alle Dockfenster von Atlas, auch die noch nie gezeigten. TAtlasIdeDockWindow meldet sich beim Anlegen an
  /// und bei der Freigabe ab.</summary>
  TAtlasIdeDockWindows = class
  private
    class var FWindows: TArray<TAtlasIdeDockWindow>;
  public
    /// <summary>Nimmt AWindow auf.</summary>
    class procedure Add(AWindow: TAtlasIdeDockWindow); static;
    /// <summary>Nimmt AWindow heraus; ohne Wirkung, wenn es nicht dabei ist.</summary>
    class procedure Remove(AWindow: TAtlasIdeDockWindow); static;
    /// <summary>Frame des Dockfensters mit der Kennung AIdentifier (GetIdentifier), wenn es zu sehen ist; sonst nil.
    /// Legt nichts an und zeigt nichts (Prüfpunkt window.rows des Selbsttests, #4381).</summary>
    class function ShownFrame(const AIdentifier: string): TCustomFrame; static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.Dwmapi,
  Vcl.Graphics,
  Vcl.Themes,
  Vcl.ComCtrls,
  Atlas.Plugin.Calls.Optional,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.GuiHandles,
  Atlas.ToolsApi.Windows.Internals.DockPlan,
  Atlas.ToolsApi.Windows.SideDock,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Theme.Symbol;

type
  // Zugriff auf das geschützte Color von TCustomForm.
  TFormAccess = class(TCustomForm);

{ TAtlasIdeDockWindow }

constructor TAtlasIdeDockWindow.Create(const ADock: INTACustomDockableForm; APersistent: Boolean);
var
  mServices: INTAServices;
begin
  inherited Create(nil);
  FDock := ADock;
  TAtlasIdeDockWindows.Add(Self);
  if APersistent and Supports(BorlandIDEServices, INTAServices, mServices) then
  begin
    mServices.RegisterDockableForm(FDock);
    FRegistered := True;
  end;
end;

destructor TAtlasIdeDockWindow.Destroy;
var
  mServices: INTAServices;
begin
  if FRegistered and Supports(BorlandIDEServices, INTAServices, mServices) then
  begin
    mServices.UnregisterDockableForm(FDock);
  end;
  FRegistered := False;
  TAtlasIdeDockWindows.Remove(Self);
  FreeForm;
  FDock := nil;
  inherited;
end;

procedure TAtlasIdeDockWindow.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation <> opRemove then
  begin
    Exit;
  end;
  if AComponent = FFrame then
  begin
    FFrame := nil;
  end;
  if AComponent = FForm then
  begin
    // Die IDE hat die Form freigegeben; ihr Frame ist mit ihr gegangen.
    SetForm(nil);
    FFrame := nil;
    NoteClosed;
  end;
end;

procedure TAtlasIdeDockWindow.NoteOpening;
begin
  if (FOpenName = '') and (FDock <> nil) then
  begin
    FOpenName := FDock.GetCaption;
    TAtlasHandleEvents.Opening(TAtlasHandleOwner.Window, FOpenName);
  end;
end;

procedure TAtlasIdeDockWindow.NoteClosed;
var
  mName: string;
begin
  mName := FOpenName;
  FOpenName := '';
  if mName <> '' then
  begin
    TAtlasHandleEvents.Closed(TAtlasHandleOwner.Window, mName);
  end;
end;

procedure TAtlasIdeDockWindow.ReportHidden;
begin
  try
    TAtlasCalls.Call(FOnHidden);
  except
    // Mitten in einer Nachricht der IDE an ihre Form: Nichts darf hinaus.
    on E: Exception do
    begin
      TAtlasGuard.Log('OnHidden: ' + TAtlasGuard.ErrorText(E));
    end;
  end;
end;

class function TAtlasIdeDockWindow.IsDockForm(AForm: TCustomForm): Boolean;
var
  mForm: TCustomForm;
begin
  Result := False;
  if AForm = nil then
  begin
    Exit;
  end;
  for mForm in FDockForms do
  begin
    if mForm = AForm then
    begin
      Exit(True);
    end;
  end;
end;

class procedure TAtlasIdeDockWindow.ThemeForm(AForm: TCustomForm);
var
  mTheming: IOTAIDEThemingServices;
begin
  if (AForm = nil) or not Supports(BorlandIDEServices, IOTAIDEThemingServices, mTheming) or
    not mTheming.IDEThemingEnabled then
  begin
    Exit;
  end;
  try
    mTheming.ApplyTheme(AForm);
    // Der Frame ist durchsichtig und zeigt den Grund der Form; ApplyTheme setzt ihn nicht (schwebend hellgrau
    // unter weißer Schrift).
    if mTheming.StyleServices <> nil then
    begin
      TFormAccess(AForm).Color := mTheming.StyleServices.GetSystemColor(clBtnFace);
    end;
    ApplyDarkCaption(AForm);
  except
    // Thema ist Kosmetik: ein Fehler darf das Fenster nicht verhindern.
    on E: Exception do
      TAtlasGuard.Log(Format('Thema der Form %s: %s: %s', [AForm.ClassName, E.ClassName,
        TAtlasGuard.MessageText(E.Message)]));
  end;
end;

class procedure TAtlasIdeDockWindow.ApplyDarkCaption(AForm: TCustomForm);
const
  // Helligkeit nach ITU-R BT.601 in Promille
  cRedWeight = 299;
  cGreenWeight = 587;
  cBlueWeight = 114;
  cDarkLimit = 128;
  // Fehlt in Delphi 12 (Winapi.Dwmapi): ab Windows 10 20H1.
  cDWMWA_USE_IMMERSIVE_DARK_MODE = 20;
var
  mTheming: IOTAIDEThemingServices;
  mWindow: TColor;
  mDark: BOOL;
begin
  if (AForm = nil) or not AForm.HandleAllocated or
    not Supports(BorlandIDEServices, IOTAIDEThemingServices, mTheming) or not mTheming.IDEThemingEnabled or
    (mTheming.StyleServices = nil) then
  begin
    Exit;
  end;
  // Dunkel, wenn der Fenstergrund des IDE-Stils dunkel ist (Helligkeit nach Rec. 601).
  mWindow := ColorToRGB(mTheming.StyleServices.GetSystemColor(clWindow));
  mDark := (GetRValue(mWindow) * cRedWeight + GetGValue(mWindow) * cGreenWeight + GetBValue(mWindow) * cBlueWeight)
    div 1000 < cDarkLimit;
  // Ältere Windows-Versionen kennen den Wert nicht und lehnen ihn ab: dann bleibt die Titelleiste hell.
  DwmSetWindowAttribute(AForm.Handle, cDWMWA_USE_IMMERSIVE_DARK_MODE, @mDark, SizeOf(mDark));
end;

procedure TAtlasIdeDockWindow.FormWndProc(var AMessage: TMessage);
var
  mShows, mHides: Boolean;
begin
  mShows := (AMessage.Msg = CM_VISIBLECHANGED) and (AMessage.WParam <> 0);
  mHides := (AMessage.Msg = CM_VISIBLECHANGED) and (AMessage.WParam = 0);
  // Vor der bisherigen Prozedur: Erst sie legt die Fenster an.
  if mShows then
  begin
    NoteOpening;
  end;
  if FWndHook <> nil then
  begin
    FWndHook.CallOld(AMessage);
  end;
  if mHides then
  begin
    NoteClosed;
    ReportHidden;
  end;
  // Neu angelegtes Fenster (Ab- oder Andocken): Titelleiste wieder dunkel.
  if (AMessage.Msg = WM_CREATE) and (FForm <> nil) then
    try
      ApplyDarkCaption(FForm);
    except
      on E: Exception do
        TAtlasGuard.Log('Dunkle Titelleiste: ' + TAtlasGuard.ErrorText(E));
    end;
end;

procedure TAtlasIdeDockWindow.SetForm(AForm: TCustomForm);
var
  mIndex: Integer;
begin
  if AForm = FForm then
  begin
    Exit;
  end;
  if FForm <> nil then
  begin
    FForm.RemoveFreeNotification(Self);
    // Liegt eine fremde Prozedur darüber, bleibt der Haken als Durchreicher in deren Kette; Unhook kennzeichnet
    // das Entladen dann als unsicher (Protokoll, Diagnose, Neustart).
    TAtlasWndProcHook.Unhook(FWndHook);
    for mIndex := High(FDockForms) downto 0 do
    begin
      if FDockForms[mIndex] = FForm then
      begin
        Delete(FDockForms, mIndex, 1);
      end;
    end;
  end;
  FForm := AForm;
  if FForm <> nil then
  begin
    FForm.FreeNotification(Self);
    if not IsDockForm(FForm) then
    begin
      FDockForms := FDockForms + [FForm];
    end;
    // Beim Ab- und Andocken legt die IDE das Fenster neu an; die Titelleiste muss dann neu dunkel werden.
    FWndHook := TAtlasWndProcHook.Create(FForm, FormWndProc);
    NameForm;
    ThemeForm(FForm);
  end;
end;

procedure TAtlasIdeDockWindow.NameForm;
var
  mName: string;
  mCaption: string;
begin
  if (FForm = nil) or (FDock = nil) then
  begin
    Exit;
  end;
  mName := TAtlasDockPlan.FormName(FDock.GetIdentifier, FForm.Name);
  if mName = '' then
  begin
    Exit;
  end;
  // SetName übernimmt den neuen Namen auch als Titel, wenn der Titel noch dem alten Namen glich.
  mCaption := FForm.Caption;
  try
    FForm.Name := mName;
  except
    on E: EComponentError do
    begin
      TAtlasGuard.Log('Dock form name ' + mName + ': ' + TAtlasGuard.ErrorText(E));
    end;
  end;
  FForm.Caption := mCaption;
end;

procedure TAtlasIdeDockWindow.FreeForm;
var
  mOld: TCustomForm;
begin
  mOld := FForm;
  if FFrame <> nil then
  begin
    FFrame.RemoveFreeNotification(Self);
  end;
  FFrame := nil;
  SetForm(nil);
  // Nur freigeben, was noch lebt: Hat die IDE die Form schon zerstört, ist Old hier nil.
  mOld.Free;
  NoteClosed;
end;

procedure TAtlasIdeDockWindow.Reveal;
var
  mHost: TWinControl;
  mSheet: TTabSheet;
begin
  if FForm = nil then
  begin
    Exit;
  end;
  FForm.Visible := True;
  // Angedockt: Reiterseite wählen und versteckte Gastgeber (Dock-Fenster, Leisten) wieder zeigen.
  mHost := FForm.Parent;
  while mHost <> nil do
  begin
    if mHost is TTabSheet then
    begin
      mSheet := TTabSheet(mHost);
      if mSheet.PageControl <> nil then
      begin
        mSheet.PageControl.ActivePage := mSheet;
      end;
    end
    else if not mHost.Visible then
    begin
      mHost.Visible := True;
    end;
    mHost := mHost.Parent;
  end;
  FForm.BringToFront;
end;

class procedure TAtlasIdeDockWindow.UpdateIcon(AHost: TAtlasIdeDockWindow);
var
  mIcon: TIcon;
begin
  if (AHost = nil) or (AHost.Form = nil) then
  begin
    Exit;
  end;
  mIcon := TAtlasSymbolImages.Icon(TAtlasIdeSymbol.Current);
  try
    // Icon ist erst in TForm öffentlich.
    TForm(AHost.Form).Icon.Assign(mIcon);
  finally
    mIcon.Free;
  end;
end;

class procedure TAtlasIdeDockWindow.WatchFrames(const AWatcher: TProc<string, TCustomFrame>);
begin
  FFrameWatcher := AWatcher;
end;

procedure TAtlasIdeDockWindow.FrameCreated(AFrame: TCustomFrame);
var
  mParentForm: TCustomForm;
begin
  if AFrame = nil then
  begin
    Exit;
  end;
  if (FFrame <> nil) and (FFrame <> AFrame) then
  begin
    FFrame.RemoveFreeNotification(Self);
  end;
  if (FFrame <> AFrame) and Assigned(FFrameWatcher) and (FDock <> nil) then
  begin
    FFrameWatcher(FDock.GetIdentifier, AFrame);
  end;
  FFrame := AFrame;
  FFrame.FreeNotification(Self);
  // Legt die IDE die Form selbst an (Desktop laden), kennen wir sie nur über den Frame.
  if AFrame.Owner is TCustomForm then
  begin
    mParentForm := TCustomForm(AFrame.Owner);
  end
  else
  begin
    mParentForm := GetParentForm(AFrame, False);
  end;
  if mParentForm <> nil then
  begin
    SetForm(mParentForm);
  end;
end;

function TAtlasIdeDockWindow.Show(out ACreated: Boolean): Boolean;
var
  mServices: INTAServices;
  mHasServices: Boolean;
  mStep: TAtlasDockStep;
  mCreated: TCustomForm;
begin
  ACreated := False;
  mHasServices := Supports(BorlandIDEServices, INTAServices, mServices);
  mStep := TAtlasDockPlan.ShowStep(mHasServices, FForm <> nil, FFrame <> nil);
  if mStep = TAtlasDockStep.Unavailable then
  begin
    Exit(False);
  end;
  if mStep = TAtlasDockStep.RecreateForm then
  begin
    FreeForm;
  end;
  NoteOpening;
  if mStep <> TAtlasDockStep.RevealForm then
  begin
    // FrameCreated läuft schon während CreateDockableForm und setzt Frame und Form.
    mCreated := mServices.CreateDockableForm(FDock);
    if mCreated = nil then
    begin
      NoteClosed;
      Exit(False);
    end;
    SetForm(mCreated);
    ACreated := True;
    UpdateIcon(Self);
  end;
  Reveal;
  Result := Frame <> nil;
end;

procedure TAtlasIdeDockWindow.Present;
var
  mCreated: Boolean;
begin
  Show(mCreated);
end;

class function TAtlasIdeDockWindow.ProjectManager: TCustomForm;
const
  // Name der Projektverwaltung der IDE; sie steht in der Vorgabe-Anordnung rechts.
  cProjectManagerName = 'ProjectManagerForm';
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to Screen.CustomFormCount - 1 do
  begin
    if SameText(Screen.CustomForms[mIndex].Name, cProjectManagerName) then
    begin
      Exit(Screen.CustomForms[mIndex]);
    end;
  end;
end;

function TAtlasIdeDockWindow.PresentBesideProjectManager(APlaced: Boolean): Boolean;
var
  mCreated: Boolean;
  mForm, mTarget: TCustomForm;
begin
  Result := False;
  Show(mCreated);
  if not mCreated then
  begin
    Exit;
  end;
  mForm := Form;
  mTarget := ProjectManager;
  if (mForm <> nil) and TAtlasDockPlan.DockToDefault(True, mForm.HostDockSite = nil, APlaced,
    (mTarget <> nil) and (mTarget.HostDockSite <> nil)) then
  begin
    mForm.ManualDock(mTarget.HostDockSite, nil, alClient);
    Result := True;
  end;
  // Nach dem Andocken die Reiterseite wählen und Gastgeber zeigen.
  Show(mCreated);
end;

class function TAtlasIdeDockWindow.PresentFrame(var AHost: TAtlasIdeDockWindow;
  const AMake: TFunc<TAtlasIdeDockWindow>): TCustomFrame;
begin
  // Lebt die Form noch (X versteckt nur), wird sie samt Gastgebern gezeigt; sonst neu angelegt.
  if AHost = nil then
  begin
    AHost := AMake();
  end;
  AHost.Present;
  Result := AHost.Frame;
end;

function TAtlasIdeDockWindow.Form: TCustomForm;
begin
  Result := FForm;
end;

function TAtlasIdeDockWindow.Frame: TCustomFrame;
begin
  Result := nil;
  if TAtlasDockPlan.FrameUsable(FForm <> nil, FFrame <> nil) then
  begin
    Result := FFrame;
  end;
end;

function TAtlasIdeDockWindow.Shown: Boolean;
var
  mHosts: TArray<Boolean>;
  mHost: TWinControl;
begin
  if FForm = nil then
  begin
    Exit(False);
  end;
  mHosts := nil;
  mHost := FForm.Parent;
  while mHost <> nil do
  begin
    mHosts := mHosts + [mHost.Visible];
    mHost := mHost.Parent;
  end;
  Result := TAtlasDockPlan.Shown(FForm.Visible, mHosts);
end;

procedure TAtlasIdeDockWindow.Hide;
begin
  if FForm <> nil then
  begin
    FForm.Hide;
  end;
end;

class function TAtlasIdeDockWindow.IsShown(AHost: TAtlasIdeDockWindow): Boolean;
begin
  // Angedockt in verstecktem Gastgeber zählt nicht als sichtbar.
  Result := (AHost <> nil) and AHost.Shown;
end;

class procedure TAtlasIdeDockWindow.HideIfAny(AHost: TAtlasIdeDockWindow);
begin
  if AHost <> nil then
  begin
    AHost.Hide;
  end;
end;

class procedure TAtlasIdeDockWindow.DockToSide(AHost: TAtlasIdeDockWindow; ASide: TAtlasActivitySide);
begin
  if AHost <> nil then
  begin
    TAtlasIdeSideDock.DockTo(AHost.Form, ASide);
  end;
end;

class procedure TAtlasIdeDockWindow.ApplyIdeTheme(AControl: TWinControl);
var
  mTheming: IOTAIDEThemingServices;
  mStyle: TCustomStyleServices;

  procedure ResetColors(AParent: TWinControl);
  var
    mIndex: Integer;
    mChild: TControl;
  begin
    for mIndex := 0 to AParent.ControlCount - 1 do
    begin
      mChild := AParent.Controls[mIndex];
      if mChild is TListView then
      begin
        // Systemfarben, die der Stil beim Anwenden darunter auf seine abbildet.
        TListView(mChild).Color := clWindow; // window-ok
        TListView(mChild).Font.Color := clWindowText; // window-ok
      end
      else if mChild is TTreeView then
      begin
        TTreeView(mChild).Color := clWindow; // window-ok
        TTreeView(mChild).Font.Color := clWindowText; // window-ok
      end;
      if mChild is TWinControl then
      begin
        ResetColors(TWinControl(mChild));
      end;
    end;
  end;

  procedure Inherit(AParent: TWinControl);
  var
    mIndex: Integer;
    mChild: TControl;
  begin
    for mIndex := 0 to AParent.ControlCount - 1 do
    begin
      mChild := AParent.Controls[mIndex];
      mChild.StyleName := '';
      if mChild is TWinControl then
      begin
        Inherit(TWinControl(mChild));
      end;
    end;
  end;

  function Chain: string;
  var
    mControl: TControl;
  begin
    Result := '';
    mControl := AControl;
    while mControl <> nil do
    begin
      Result := Result + Format(' < %s "%s"', [mControl.ClassName, mControl.StyleName]);
      mControl := mControl.Parent;
    end;
  end;

begin
  if (AControl = nil) or not Supports(BorlandIDEServices, IOTAIDEThemingServices, mTheming) or
    not mTheming.IDEThemingEnabled then
  begin
    Exit;
  end;
  ResetColors(AControl);
  mTheming.ApplyTheme(AControl);
  mStyle := mTheming.StyleServices;
  if mStyle = nil then
  begin
    Exit;
  end;
  Inherit(AControl);
  if TStyleManager.Style[mStyle.Name] = mStyle then
  begin
    AControl.StyleName := mStyle.Name;
  end;
  if StyleServices(AControl) <> mStyle then
  begin
    TAtlasGuard.Log(Format('Thema: %s zeichnet mit Stil "%s" statt "%s";%s', [AControl.ClassName,
      StyleServices(AControl).Name, mStyle.Name, Chain]));
  end;
  // Auch die Form eines Atlas-Dockfensters (schwebend sonst Titelleiste und Grund im Systemstil).
  if not (AControl is TCustomForm) and IsDockForm(GetParentForm(AControl, False)) then
  begin
    ThemeForm(GetParentForm(AControl, False));
  end;
end;

{ TAtlasIdeDockWindows }

class procedure TAtlasIdeDockWindows.Add(AWindow: TAtlasIdeDockWindow);
begin
  FWindows := FWindows + [AWindow];
end;

class procedure TAtlasIdeDockWindows.Remove(AWindow: TAtlasIdeDockWindow);
var
  mIndex: Integer;
begin
  for mIndex := High(FWindows) downto 0 do
  begin
    if FWindows[mIndex] = AWindow then
    begin
      Delete(FWindows, mIndex, 1);
    end;
  end;
end;

class function TAtlasIdeDockWindows.ShownFrame(const AIdentifier: string): TCustomFrame;
var
  mWindow: TAtlasIdeDockWindow;
begin
  Result := nil;
  for mWindow in FWindows do
  begin
    if (mWindow.FDock <> nil) and SameText(mWindow.FDock.GetIdentifier, AIdentifier) and mWindow.Shown then
    begin
      Exit(mWindow.Frame);
    end;
  end;
end;

end.
