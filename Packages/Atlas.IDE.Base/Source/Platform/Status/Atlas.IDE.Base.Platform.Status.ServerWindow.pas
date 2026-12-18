/// <summary>Andockbares Fenster „Atlas-Server“; es fragt den Server nicht selbst ab.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Server“ (#1356) über TAtlasIdeDockWindow, Inhalt
/// TAtlasServerFrame. Es fragt den Server nicht selbst ab: Die Statuszeilen
/// (TAtlasIdeStatusLines) holen atlas.server.status ohnehin alle 5 s, solange
/// der Server läuft; das Fenster liest diese Antwort (Hook StatusJson) alle
/// 5 s, aber nur, solange es wirklich zu sehen ist (Host.Shown), und nur, wenn
/// sie sich geändert hat. „Aktualisieren“ stößt eine Abfrage sofort an (Hook
/// QueryNow) und zeigt danach. Neustarts der Sitzung kommen vom Code
/// Insight-Manager. Doppelklick auf eine Unit öffnet sie, auf eine Regel die
/// Regelseite der Prüfung (#909); „Index neu aufbauen“ und
/// „Diagnosepaket erstellen …“ gehen an die Composition. Den Reiter
/// „KI-Assistenten“ (#2611) füllt es im selben Takt aus den Statusdateien der
/// MCP-Prozesse (TMcpAssistantSessions, nur lesen). Mit
/// server.statusWindow aus öffnet Show nichts und ein offenes Fenster
/// schließt (ApplySettings). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Platform.Status.ServerWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Status.Server;

type
  TAtlasIdeServerWindow = class
  public type
    THooks = record
      /// <summary>Letzte Antwort von atlas.server.status; '' ohne.</summary>
      StatusJson: TFunc<string>;
      /// <summary>Läuft der Server?</summary>
      Running: TFunc<Boolean>;
      /// <summary>Neustarts in dieser Sitzung.</summary>
      Restarts: TFunc<Integer>;
      /// <summary>Status sofort abfragen, ADone danach im Hauptthread; False ohne Abfrage.</summary>
      QueryNow: TFunc<TProc, Boolean>;
      Rebuild: TProc;
      Package: TProc;
      OpenUnit: TProc<TAtlasServerSlowUnit>;
      OpenRule: TProc<string>;
    end;
  private class var
    FHooks: THooks;
  public
    /// <summary>Merkt die Haken AHooks und meldet das Fenster vor dem Laden des Desktops an.</summary>
    class procedure Install(const AHooks: THooks); static;
    /// <summary>Ist das Fenster eingeschaltet (server.statusWindow)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Fenster zeigen (bei Bedarf anlegen) und sofort füllen; nichts, wenn abgeschaltet.</summary>
    class procedure Show; static;
    /// <summary>True, wenn das Fenster zu sehen ist.</summary>
    class function Visible: Boolean; static;
    /// <summary>Einstellungen geändert: abgeschaltet schließt das Fenster.</summary>
    class procedure ApplySettings; static;
    /// <summary>Übernimmt die Farben des IDE-Themas in den Inhalt.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Meldet das Fenster ab und gibt es frei, falls die IDE es nicht schon zerstört hat.</summary>
    class procedure Release; static;
  end;

implementation

uses
  System.IniFiles,
  Vcl.ActnList,
  Vcl.ImgList,
  Vcl.Menus,
  Vcl.ComCtrls,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  Vcl.Forms,
  DesignIntf,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Text.McpStatistics,
  Atlas.Plugin.Status.Strings,
  Atlas.Vcl.Images.Symbol,
  Atlas.IDE.Base.Platform.Status.ServerFrame,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Windows.DockWindow;

const
  cRefreshMs = 5000;

type
  TServerDock = class(TInterfacedObject, INTACustomDockableForm)
  public
    function GetCaption: string;
    function GetIdentifier: string;
    function GetFrameClass: TCustomFrameClass;
    procedure FrameCreated(AFrame: TCustomFrame);
    function GetMenuActionList: TCustomActionList;
    function GetMenuImageList: TCustomImageList;
    procedure CustomizePopupMenu(PopupMenu: TPopupMenu);
    function GetToolbarActionList: TCustomActionList;
    function GetToolbarImageList: TCustomImageList;
    procedure CustomizeToolBar(ToolBar: TToolBar);
    procedure SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
    procedure LoadWindowState(Desktop: TCustomIniFile; const Section: string);
    function GetEditState: TEditState;
    function EditAction(Action: TEditAction): Boolean;
  end;

  /// <summary>Zeitgeber und zuletzt gezeigter Stand.</summary>
  TServerState = class
  private
    FTimer: TTimer;
    FShownJson: string;
    FShownRunning: Boolean;
    FShownRestarts: Integer;
    FShownAssistants: string;
    procedure TimerTick(Sender: TObject);
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Frame neu füllen; AForce auch ohne Änderung.</summary>
    procedure Refresh(AForce: Boolean);
  end;

var
  Host: TAtlasIdeDockWindow;
  State: TServerState;

function Frame: TAtlasServerFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasServerFrame) then
  begin
    Result := TAtlasServerFrame(Host.Frame);
  end;
end;

procedure Theme(AFrame: TAtlasServerFrame);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
  AFrame.SetColors(TAtlasIdeStyle.WindowColors);
end;

procedure ShowState;
begin
  if State <> nil then
  begin
    State.Refresh(True);
  end;
end;

/// <summary>Fragt den Server sofort ab und zeigt danach; läuft gerade eine Abfrage (oder kein Server), zeigt es,
/// was da ist.</summary>
procedure RefreshNow;
begin
  if Assigned(TAtlasIdeServerWindow.FHooks.QueryNow) and TAtlasIdeServerWindow.FHooks.QueryNow(ShowState) then
  begin
    Exit;
  end;
  ShowState;
end;

procedure Wire(AFrame: TAtlasServerFrame);
begin
  AFrame.Buttons.OnRefresh :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Status, RefreshNow);
    end;
  AFrame.Buttons.OnRebuild :=
    procedure
    begin
      if Assigned(TAtlasIdeServerWindow.FHooks.Rebuild) then
      begin
        TAtlasGuard.Run(TAtlasFeature.Status, TAtlasIdeServerWindow.FHooks.Rebuild);
      end;
    end;
  AFrame.Buttons.OnPackage :=
    procedure
    begin
      if Assigned(TAtlasIdeServerWindow.FHooks.Package) then
      begin
        TAtlasGuard.Run(TAtlasFeature.Status, TAtlasIdeServerWindow.FHooks.Package);
      end;
    end;
  AFrame.Tables.OnOpenUnit :=
    procedure(AUnit: TAtlasServerSlowUnit)
    var
      mUnit: TAtlasServerSlowUnit;
    begin
      mUnit := AUnit;
      if Assigned(TAtlasIdeServerWindow.FHooks.OpenUnit) then
      begin
        TAtlasGuard.Run(TAtlasFeature.Status,
          procedure
          begin
            TAtlasIdeServerWindow.FHooks.OpenUnit(mUnit);
          end);
      end;
    end;
  AFrame.Tables.OnOpenRule :=
    procedure(ARule: string)
    var
      mRule: string;
    begin
      mRule := ARule;
      if Assigned(TAtlasIdeServerWindow.FHooks.OpenRule) then
      begin
        TAtlasGuard.Run(TAtlasFeature.Status,
          procedure
          begin
            TAtlasIdeServerWindow.FHooks.OpenRule(mRule);
          end);
      end;
    end;
end;

{ TServerDock }

function TServerDock.GetCaption: string;
begin
  Result := TAtlasStatusStrings.Text(TAtlasStatusTextId.ServerWindowCaption);
end;

function TServerDock.GetIdentifier: string;
begin
  Result := 'AtlasServerStatus';
end;

function TServerDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasServerFrame;
end;

procedure TServerDock.FrameCreated(AFrame: TCustomFrame);
begin
  if not (AFrame is TAtlasServerFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(TAtlasServerFrame(AFrame));
  Wire(TAtlasServerFrame(AFrame));
  // Vom Desktop wiederhergestellt: Ohne Zeitgeber bliebe das Fenster leer bis zum nächsten Befehl.
  if State = nil then
  begin
    State := TServerState.Create;
  end;
  State.Refresh(True);
end;

function TServerDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TServerDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TServerDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TServerDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TServerDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TServerDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TServerDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TServerDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TServerDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TServerDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

{ TServerState }

constructor TServerState.Create;
begin
  inherited Create;
  FShownRestarts := -1;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cRefreshMs;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
end;

destructor TServerState.Destroy;
begin
  FreeAndNil(FTimer);
  inherited;
end;

procedure TServerState.TimerTick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Status,
    procedure
    begin
      // Geschlossen, verdeckt oder als Reiter im Hintergrund: nichts lesen, nichts zeichnen.
      if (Host = nil) or not Host.Shown then
      begin
        Exit;
      end;
      Refresh(False);
    end);
end;

procedure TServerState.Refresh(AForce: Boolean);
var
  mFrame: TAtlasServerFrame;
  mJson: string;
  mRunning: Boolean;
  mRestarts: Integer;
  mAssistants: TArray<TMcpAssistantSession>;
  mSignature: string;
begin
  mFrame := Frame;
  if mFrame = nil then
  begin
    Exit;
  end;
  // KI-Assistenten unabhängig vom IDE-Server: Ihre MCP-Prozesse schreiben eigene Statusdateien.
  mAssistants := TMcpAssistantSessions.ReadFolder(TMcpAssistantSessions.DefaultFolder, Now);
  mSignature := TMcpAssistantSessions.Signature(mAssistants);
  if AForce or (mSignature <> FShownAssistants) then
  begin
    FShownAssistants := mSignature;
    mFrame.SetAssistants(mAssistants);
  end;
  mJson := '';
  if Assigned(TAtlasIdeServerWindow.FHooks.StatusJson) then
  begin
    mJson := TAtlasIdeServerWindow.FHooks.StatusJson();
  end;
  mRunning := Assigned(TAtlasIdeServerWindow.FHooks.Running) and TAtlasIdeServerWindow.FHooks.Running();
  mRestarts := 0;
  if Assigned(TAtlasIdeServerWindow.FHooks.Restarts) then
  begin
    mRestarts := TAtlasIdeServerWindow.FHooks.Restarts();
  end;
  if not AForce and (mJson = FShownJson) and (mRunning = FShownRunning) and (mRestarts = FShownRestarts) then
  begin
    Exit;
  end;
  FShownJson := mJson;
  FShownRunning := mRunning;
  FShownRestarts := mRestarts;
  mFrame.SetSnapshot(TAtlasServerSnapshot.Parse(mJson), mRunning, mRestarts);
  mFrame.ShowNote(TAtlasStatusStrings.Fmt(TAtlasStatusTextId.ServerWindowUpdated, [FormatDateTime('hh":"nn":"ss',
    Now)]) +
    ' · ' + TAtlasStatusStrings.Text(TAtlasStatusTextId.ServerWindowHint));
end;

{ TAtlasIdeServerWindow }

procedure EnsureHost;
begin
  // Im Desktop angemeldet, damit es angedockt seinen Platz behält. Gelesen wird nur, solange es zu sehen ist
  // (TServerState.TimerTick).
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TServerDock.Create, True);
  end;
end;

class procedure TAtlasIdeServerWindow.Install(const AHooks: THooks);
begin
  FHooks := AHooks;
  // Vor dem Laden des Desktops anmelden, sonst verliert das angedockte Fenster seinen Platz.
  EnsureHost;
end;

class function TAtlasIdeServerWindow.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.ServerStatusWindow;
end;

class procedure TAtlasIdeServerWindow.Show;
begin
  if not Enabled then
  begin
    Exit;
  end;
  EnsureHost;
  if State = nil then
  begin
    State := TServerState.Create;
  end;
  Host.Present;
  State.Refresh(True);
end;

class function TAtlasIdeServerWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeServerWindow.ApplySettings;
begin
  if not Enabled and (Host <> nil) then
  begin
    Host.Hide;
  end;
end;

class procedure TAtlasIdeServerWindow.ApplyTheme;
var
  mFrame: TAtlasServerFrame;
begin
  mFrame := Frame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeServerWindow.Release;
begin
  FHooks := Default(THooks);
  FreeAndNil(State);
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
