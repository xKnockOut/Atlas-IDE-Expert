/// <summary>Schnellschalter für Atlas-Funktionen in der IDE: Fenster über dem Statusfeld oder per Taste.</summary>
/// <remarks>
/// Schnellschalter für Atlas-Funktionen (#604) in der IDE:
/// - Fenster TAtlasQuickToggleWindow über dem Atlas-Statusfeld (Rechtsklick
///   auf das Feld) oder über das Tastenkürzel (Vorgabe Strg+Umschalt+Alt+A,
///   änderbar auf der Seite „Tastenkonflikte“, #494).
/// - In der Befehlspalette je Schalter „Atlas: … ein/aus“, dazu „Alles aus
///   für diese Sitzung“ und „Schnellschalter öffnen“.
/// - Ein Schalter schreibt dieselbe globale Einstellung wie die Optionsseite
///   (Registry) und wirkt sofort. Setzt atlas.json des aktiven Projekts den
///   Wert, fragt Atlas, ob die Änderung nur für diese Sitzung oder im Projekt
///   gelten soll.
/// - „Alles aus für diese Sitzung“ schaltet alle Zeichnungen (x-drawing) ab,
///   ohne die gespeicherten Einstellungen zu ändern; der nächste Klick stellt
///   sie wieder her.</remarks>
unit Atlas.IDE.Base.Settings.Hosting.QuickToggles;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Atlas.Plugin.Settings.QuickToggles,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Base.Settings.Hosting.QuickTogglesDialog,
  Atlas.IDE.Base.Foundation.KeyBindings,
  Atlas.Plugin.Commands.Contract;

type
  /// <summary>Fenster, Taste und Palettenbefehle der Schnellschalter. Lesen und Umschalten selbst geht ohne Objekt
  /// (Klassenmethoden); wer umschaltet, frischt ein laufendes Objekt mit Refresh auf.</summary>
  TAtlasIdeQuickToggles = class(TAtlasPopupFormHolder<TAtlasQuickToggleWindow>)
  private
    /// <summary>Marke für Taste, Fenster und Befehle; gilt bis zur Freigabe.</summary>
    FAlive: IAtlasRequestAlive;
    FKey: IAtlasKeyBinding;
    FOnAnchor: TFunc<TPoint>;
    /// <summary>Show bzw. Refresh, solange das Objekt lebt; danach ohne Wirkung.</summary>
    function ShowWhileAlive: TProc;
    /// <summary>Siehe ShowWhileAlive.</summary>
    function RefreshWhileAlive: TProc;
    /// <summary>Palettenbefehl für den Schalter AKey; eigene Funktion, damit jeder Befehl seinen Schlüssel festhält.
    /// </summary>
    function SwitchCommand(const AKey: string): TProc;
    /// <summary>Schalter übernommen: Struktur der IDE abgleichen und neu zeichnen.</summary>
    class procedure Applied; static;
    /// <summary>Fragt, ob der Schalter AItem für die Sitzung oder dauerhaft gilt; False bei Abbruch.</summary>
    class function AskTarget(const AItem: TAtlasQuickToggleItem; out ATarget: TAtlasToggleTarget): Boolean; static;
    /// <summary>Schalter AToggles mit Zustand (liest atlas.json des aktiven Projekts).</summary>
    class function ItemsOf(const AToggles: TArray<TAtlasQuickToggle>): TArray<TAtlasQuickToggleItem>; static;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Schalter mit Zustand: gespeicherte Werte, atlas.json des aktiven Projekts, Sitzungswerte.</summary>
    class function Items: TArray<TAtlasQuickToggleItem>; static;
    /// <summary>Schalter AKey umschalten (Palette, Menü Atlas); bei Projektwert mit Nachfrage. True, wenn umgeschaltet
    /// wurde.</summary>
    class function Switch(const AKey: string): Boolean; static;
    /// <summary>Schaltet AItem um, für die Sitzung oder dauerhaft; False nach Abbruch oder Schreibfehler.</summary>
    class function SwitchItem(const AItem: TAtlasQuickToggleItem): Boolean; static;
    /// <summary>„Alles aus für diese Sitzung“ bzw. wieder an.</summary>
    class procedure ToggleAllOff; static;
    /// <summary>Wirksamer Zustand von AKey wie im Fenster (Sitzung, Projekt, gespeichert); ermittelt nur diesen
    /// Schalter. Für mehrere Schalter einmal Items holen und Checked(AItems, AKey) fragen.</summary>
    class function Checked(const AKey: string): Boolean; overload; static;
    /// <summary>Zustand von AKey in AItems (aus Items).</summary>
    class function Checked(const AItems: TArray<TAtlasQuickToggleItem>; const AKey: string): Boolean; overload;
      static;
    /// <summary>Frischt die Zeilen im offenen Fenster auf; nach jedem Umschalten.</summary>
    procedure Refresh;
    /// <summary>Tastenkürzel nach den Einstellungen (neu) belegen (#494).</summary>
    procedure Rebind;
    /// <summary>Fenster mit der linken unteren Ecke an AAnchor öffnen; offen: schließen.</summary>
    procedure Show(const AAnchor: TPoint); overload;
    /// <summary>Über dem Statusfeld (OnAnchor), sonst unten links im aktiven Fenster.</summary>
    procedure Show; overload;
    /// <summary>Befehle in der Palette anmelden; ARegistry nicht speichern.</summary>
    procedure RegisterCommands(const ARegistry: IAtlasCommandRegistry);
    /// <summary>Linke Oberkante des Statusfelds im obersten Editorfenster; (MaxInt, MaxInt) ohne Feld.</summary>
    property OnAnchor: TFunc<TPoint> read FOnAnchor write FOnAnchor;
  end;

implementation

uses
  Winapi.Windows,
  System.JSON,
  Vcl.Forms,
  Vcl.Dialogs,
  Vcl.Controls,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Settings.Hosting.Services,
  Atlas.IDE.Base.Settings.Hosting.Project,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.IDE.Base.Settings.Hosting.Options,
  Atlas.Text.Files,
  Atlas.Plugin.Files.Contract;

const
  cAnswerSession = 100;
  cAnswerProject = 101;

{ TAtlasIdeQuickToggles }

constructor TAtlasIdeQuickToggles.Create(AOwner: TComponent);
var
  mBindings: IAtlasKeyBindings;
begin
  inherited Create(AOwner);
  FAlive := TAtlasRequestAlive.Create;
  // Taste über den Vertrag von Base (IAtlasKeyBindings); ohne ihn öffnet nur das Statusfeld die Schnellschalter.
  if TAtlasSettingsHost.First(IAtlasKeyBindings, mBindings) then
  begin
    FKey := mBindings.NewBinding('Atlas.QuickToggles', 'Atlas-Schnellschalter',
      TAtlasGuard.Wrap(TAtlasFeature.Settings, ShowWhileAlive()));
  end;
  Rebind;
end;

destructor TAtlasIdeQuickToggles.Destroy;
begin
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  FKey := nil;
  FreeWindow;
  inherited;
end;

function TAtlasIdeQuickToggles.ShowWhileAlive: TProc;
var
  mOwner: TAtlasIdeQuickToggles;
  mAlive: IAtlasRequestAlive;
begin
  mOwner := Self;
  mAlive := FAlive;
  Result :=
    procedure
    begin
      if mAlive.Alive then
      begin
        mOwner.Show;
      end;
    end;
end;

function TAtlasIdeQuickToggles.RefreshWhileAlive: TProc;
var
  mOwner: TAtlasIdeQuickToggles;
  mAlive: IAtlasRequestAlive;
begin
  mOwner := Self;
  mAlive := FAlive;
  Result :=
    procedure
    begin
      if mAlive.Alive then
      begin
        mOwner.Refresh;
      end;
    end;
end;

procedure TAtlasIdeQuickToggles.Refresh;
begin
  if Window <> nil then
  begin
    Window.SetItems(Items, TAtlasSettingsHost.Session.AllOff);
  end;
end;

class procedure TAtlasIdeQuickToggles.Applied;
var
  mServices: INTACodeEditorServices;
begin
  // Wie beim Schließen der Optionsseite: Strukturhervorhebung der IDE abgleichen, dann neu zeichnen.
  TAtlasSettings.SyncIde;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    TAtlasIdeEditorRefresh.InvalidateTop(mServices);
  end;
end;

class function TAtlasIdeQuickToggles.AskTarget(const AItem: TAtlasQuickToggleItem;
  out ATarget: TAtlasToggleTarget): Boolean;
var
  mDialog: TTaskDialog;
  mButton: TTaskDialogBaseButtonItem;
begin
  ATarget := TAtlasToggleTarget.Session;
  mDialog := TTaskDialog.Create(nil);
  try
    mDialog.Caption := 'Atlas';
    mDialog.Title := AItem.Toggle.Caption;
    mDialog.Text := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.QuickToggleAskText, [AItem.Toggle.Caption]);
    mDialog.CommonButtons := [tcbCancel];
    mButton := mDialog.Buttons.Add;
    mButton.Caption := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.QuickToggleAskSession);
    mButton.ModalResult := cAnswerSession;
    mButton.Default := True;
    mButton := mDialog.Buttons.Add;
    mButton.Caption := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.QuickToggleAskProject);
    mButton.ModalResult := cAnswerProject;
    Result := mDialog.Execute;
    if not Result then
    begin
      Exit;
    end;
    case mDialog.ModalResult of
      cAnswerSession:
        ATarget := TAtlasToggleTarget.Session;
      cAnswerProject:
        ATarget := TAtlasToggleTarget.Project;
    else
      Result := False;
    end;
  finally
    mDialog.Free;
  end;
end;

class function TAtlasIdeQuickToggles.Items: TArray<TAtlasQuickToggleItem>;
begin
  Result := ItemsOf(TAtlasSettingsHost.QuickToggles);
end;

class function TAtlasIdeQuickToggles.ItemsOf(const AToggles: TArray<TAtlasQuickToggle>):
  TArray<TAtlasQuickToggleItem>;
var
  mProject: TJSONObject;
begin
  mProject := nil;
  try
    try
      mProject := TAtlasProjectSettings.ReadProject;
    except
      // Unlesbare Datei: Schalter ohne Projektwerte.
      on E: Exception do
      begin
        if not (TTextFiles.IsFileError(E) or (E is EAtlasTextFileError)) then
        begin
          raise;
        end;
        mProject := nil;
      end;
    end;
    Result := TAtlasQuickToggles.Items(AToggles, TAtlasSettings.Stored,
      TAtlasSettingsHost.Session, mProject);
  finally
    mProject.Free;
  end;
end;

class function TAtlasIdeQuickToggles.Switch(const AKey: string): Boolean;
var
  mItem: TAtlasQuickToggleItem;
begin
  Result := False;
  for mItem in Items do
  begin
    if SameText(mItem.Toggle.Key, AKey) then
    begin
      Exit(SwitchItem(mItem));
    end;
  end;
end;

class function TAtlasIdeQuickToggles.SwitchItem(const AItem: TAtlasQuickToggleItem): Boolean;
var
  mTarget: TAtlasToggleTarget;
  mStored: TAtlasPluginSettings;
  mSession: TAtlasToggleSession;
  mJson: string;
begin
  Result := False;
  mTarget := TAtlasToggleTarget.Global;
  // Sitzungswert über einem Projektwert: ein weiterer Klick gilt wieder nur für die Sitzung.
  if AItem.Session then
  begin
    mTarget := TAtlasToggleTarget.Session;
  end
  else if AItem.Project and not AskTarget(AItem, mTarget) then
  begin
    Exit;
  end;
  mStored := TAtlasSettings.Stored;
  mSession := TAtlasSettingsHost.Session;
  mJson := TAtlasQuickToggles.Toggle(AItem, mTarget, mStored, mSession);
  if mTarget = TAtlasToggleTarget.Project then
    try
      TAtlasProjectSettings.WriteValue(AItem.Toggle.ProjectPath, mJson);
    except
      on E: Exception do
      begin
        TAtlasGuard.Log(TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.QuickToggleWriteFailed, [E.ClassName]));
        MessageBox(Application.Handle, PChar(TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.QuickToggleWriteFailed,
          [E.Message])),
          'Atlas', MB_ICONWARNING or MB_OK);
        Exit;
      end;
    end;
  if mTarget = TAtlasToggleTarget.Global then
  begin
    TAtlasSettings.Update(mStored);
  end;
  TAtlasSettingsHost.SetSession(mSession);
  Applied;
  Result := True;
end;

class procedure TAtlasIdeQuickToggles.ToggleAllOff;
var
  mSession: TAtlasToggleSession;
begin
  mSession := TAtlasSettingsHost.Session;
  mSession.AllOff := not mSession.AllOff;
  TAtlasSettingsHost.SetSession(mSession);
  Applied;
end;

class function TAtlasIdeQuickToggles.Checked(const AKey: string): Boolean;
var
  mToggle: TAtlasQuickToggle;
begin
  // Nur dieser Schalter: Items rechnet alle aus und liest dafür sämtliche Einstellungen (Palette je Zeile).
  if not TAtlasQuickToggles.Find(TAtlasSettingsHost.QuickToggles, AKey, mToggle) then
  begin
    Exit(False);
  end;
  Result := Checked(ItemsOf(TArray<TAtlasQuickToggle>.Create(mToggle)), AKey);
end;

class function TAtlasIdeQuickToggles.Checked(const AItems: TArray<TAtlasQuickToggleItem>; const AKey: string): Boolean;
begin
  Result := TAtlasQuickToggles.Checked(AItems, AKey);
end;

procedure TAtlasIdeQuickToggles.Rebind;
var
  mSettings: TAtlasPluginSettings;
begin
  if FKey = nil then
  begin
    Exit;
  end;
  mSettings := TAtlasSettings.Current;
  FKey.Rebind(Word(mSettings.QuickToggleKey), mSettings.QuickToggleKeyPriority,
    TAtlasStrings.Text(TAtlasTextId.SettingsQuickToggleKey));
end;

procedure TAtlasIdeQuickToggles.Show(const AAnchor: TPoint);
var
  mRefresh: TProc;
begin
  // Zweiter Aufruf schließt.
  if Window <> nil then
  begin
    Window.Dismiss;
    Exit;
  end;
  Hold(TAtlasQuickToggleWindow.CreateToggles(Application, TAtlasIdeStyle.Colors));
  // Das Fenster gehört der Anwendung und kann länger leben als dieses Objekt (Nachfrage beim Umschalten).
  mRefresh := RefreshWhileAlive();
  Window.OnToggle :=
    procedure(AItem: TAtlasQuickToggleItem)
    begin
      TAtlasGuard.Run(TAtlasFeature.Settings,
        procedure
        begin
          if SwitchItem(AItem) then
          begin
            mRefresh();
          end;
        end);
    end;
  // Symbol rechts: Tools › Optionen › Atlas an dieser Einstellung öffnen und markieren (#628).
  Window.OnOpenSetting :=
    procedure(AItem: TAtlasQuickToggleItem)
    begin
      TAtlasGuard.Run(TAtlasFeature.Settings,
        procedure
        begin
          TAtlasOptionsRegistration.ShowSetting(AItem.Toggle.Key);
        end);
    end;
  Window.OnAllOff :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Settings,
        procedure
        begin
          ToggleAllOff;
          mRefresh();
        end);
    end;
  Window.SetItems(Items, TAtlasSettingsHost.Session.AllOff);
  Window.ShowAbove(AAnchor);
end;

procedure TAtlasIdeQuickToggles.Show;
begin
  Show(TAtlasSettingsHost.PopupAnchor(FOnAnchor));
end;

function TAtlasIdeQuickToggles.SwitchCommand(const AKey: string): TProc;
var
  mKey: string;
  mRefresh: TProc;
begin
  mKey := AKey;
  mRefresh := RefreshWhileAlive();
  Result :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Settings,
        procedure
        begin
          if Switch(mKey) then
          begin
            mRefresh();
          end;
        end);
    end;
end;

procedure TAtlasIdeQuickToggles.RegisterCommands(const ARegistry: IAtlasCommandRegistry);
var
  mToggle: TAtlasQuickToggle;
  mRefresh: TProc;
begin
  mRefresh := RefreshWhileAlive();
  ARegistry.RegisterCommand('Atlas.QuickToggles',
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.QuickTogglePaletteOpen), '', ShowWhileAlive());
  ARegistry.RegisterCommand('Atlas.QuickToggles.AllOff',
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.QuickTogglesAllOff),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.QuickTogglePaletteHint),
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Settings,
        procedure
        begin
          ToggleAllOff;
          mRefresh();
        end);
    end);
  for mToggle in TAtlasSettingsHost.QuickToggles do
  begin
    ARegistry.RegisterCommand('Atlas.QuickToggles.' + mToggle.Key,
      TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.QuickTogglePalette, [mToggle.Caption]),
      TAtlasSettingsStrings.Text(TAtlasSettingsTextId.QuickTogglePaletteHint), SwitchCommand(mToggle.Key));
  end;
end;

end.
