/// <summary>Andockbares Fenster „Atlas-Diagnose“ in der IDE.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Diagnose“ (#479): klein, verankerbar wie das
/// Ergebnisfenster (#400) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasDiagnosticsFrame (Reiter Hauptthread, Server, Hintergrund, Hänger und
/// Vervollständigung), IDE-Thema, Atlas-Symbol (#751) im Fenstertitel. OnFrame
/// meldet einen neuen Frame, damit TAtlasIdeDiagnosticMode ihn füllt.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.TimingWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Base.Platform.Diagnostics.PluginFrame;

type
  TAtlasIdeTimingWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt der Diagnosemodus.</summary>
    OnFrame: TProc<TAtlasDiagnosticsFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasDiagnosticsFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasDiagnosticsFrame; static;
    /// <summary>True, wenn das Fenster zu sehen ist.</summary>
    class function Visible: Boolean; static;
    /// <summary>Blendet das Fenster aus, falls angelegt.</summary>
    class procedure Hide; static;
    /// <summary>Übernimmt die Farben des IDE-Themas in den Inhalt.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Start): bei der IDE anmelden, damit der Desktop das Fenster samt Andockplatz speichert und
    /// beim Laden wiederherstellt (#879).</summary>
    class procedure Prepare; static;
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
  DesignIntf,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TTimingDock = class(TInterfacedObject, INTACustomDockableForm)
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

var
  // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
  Host: TAtlasIdeDockWindow;

procedure Theme(AFrame: TCustomFrame);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
end;

{ TTimingDock }

function TTimingDock.GetCaption: string;
begin
  Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagnosticCaption);
end;

function TTimingDock.GetIdentifier: string;
begin
  Result := 'AtlasDiagnostics';
end;

function TTimingDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasDiagnosticsFrame;
end;

procedure TTimingDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasDiagnosticsFrame;
begin
  if not (AFrame is TAtlasDiagnosticsFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasDiagnosticsFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(TAtlasIdeTimingWindow.OnFrame) then
  begin
    TAtlasIdeTimingWindow.OnFrame(mFrame);
  end;
end;

function TTimingDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TTimingDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TTimingDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TTimingDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TTimingDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TTimingDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TTimingDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TTimingDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TTimingDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TTimingDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  // Im Desktop angemeldet, damit es angedockt seinen Platz behält. Selbst öffnet der Diagnosemodus das Fenster
  // erst nach dem Build (TAtlasIdeBuildIdleGate): Ein Dockfenster während eines Builds anzulegen, lässt die IDE
  // abstürzen. Anmelden legt nichts an.
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TTimingDock.Create, True);
  end;
end;

{ TAtlasIdeTimingWindow }

class function TAtlasIdeTimingWindow.Show: TAtlasDiagnosticsFrame;
begin
  EnsureHost;
  Host.Present;
  Result := ExistingFrame;
end;

class function TAtlasIdeTimingWindow.ExistingFrame: TAtlasDiagnosticsFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasDiagnosticsFrame) then
  begin
    Result := TAtlasDiagnosticsFrame(Host.Frame);
  end;
end;

class function TAtlasIdeTimingWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeTimingWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeTimingWindow.ApplyTheme;
var
  mFrame: TAtlasDiagnosticsFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeTimingWindow.Prepare;
begin
  EnsureHost;
end;

class procedure TAtlasIdeTimingWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
