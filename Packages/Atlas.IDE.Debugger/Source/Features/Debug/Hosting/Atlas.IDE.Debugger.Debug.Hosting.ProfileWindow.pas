/// <summary>Andockbares Fenster „Atlas: Profil“ (#2057) mit TAtlasDebugProfileFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas: Profil“ (#2057) wie „Schrittfilter“ (#850):
/// verankerbar über INTACustomDockableForm, Inhalt TAtlasDebugProfileFrame,
/// IDE-Thema (hell und dunkel), Atlas-Symbol im Fenstertitel. OnFrame meldet
/// einen neuen Frame, damit TAtlasIdeDebugProfiler ihn verdrahtet und
/// füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ProfileWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.ProfileFrame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeDebugProfileWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugProfiler.</summary>
    OnFrame: TProc<TAtlasDebugProfileFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasDebugProfileFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasDebugProfileFrame; static;
    /// <summary>Fenster sichtbar?</summary>
    class function Visible: Boolean; static;
    /// <summary>Verbirgt das Fenster, falls vorhanden.</summary>
    class procedure Hide; static;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    class procedure DockTo(ASide: TAtlasActivitySide); static;
    /// <summary>Übernimmt das IDE-Thema in Inhalt und Symbol.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).</summary>
    class procedure Prepare; static;
    /// <summary>Gibt das Fenster frei.</summary>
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
  Atlas.IDE.Debugger.Debug.Hosting.ProfileTexts,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TProfileDock = class(TInterfacedObject, INTACustomDockableForm)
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

{ TProfileDock }

function TProfileDock.GetCaption: string;
begin
  Result := TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileCaption);
end;

function TProfileDock.GetIdentifier: string;
begin
  Result := 'AtlasProfiler';
end;

function TProfileDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasDebugProfileFrame;
end;

procedure TProfileDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasDebugProfileFrame;
begin
  if not (AFrame is TAtlasDebugProfileFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasDebugProfileFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(TAtlasIdeDebugProfileWindow.OnFrame) then
  begin
    TAtlasIdeDebugProfileWindow.OnFrame(mFrame);
  end;
end;

function TProfileDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TProfileDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TProfileDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TProfileDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TProfileDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TProfileDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TProfileDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TProfileDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TProfileDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TProfileDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TProfileDock.Create, True);
  end;
end;

{ TAtlasIdeDebugProfileWindow }

class function TAtlasIdeDebugProfileWindow.Show: TAtlasDebugProfileFrame;
begin
  EnsureHost;
  Host.Present;
  Result := ExistingFrame;
end;

class function TAtlasIdeDebugProfileWindow.ExistingFrame: TAtlasDebugProfileFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasDebugProfileFrame) then
  begin
    Result := TAtlasDebugProfileFrame(Host.Frame);
  end;
end;

class function TAtlasIdeDebugProfileWindow.Visible: Boolean;
begin
  // Angedockt in verstecktem Gastgeber zählt nicht als sichtbar.
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeDebugProfileWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeDebugProfileWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasIdeDockWindow.DockToSide(Host, ASide);
end;

class procedure TAtlasIdeDebugProfileWindow.ApplyTheme;
var
  mFrame: TAtlasDebugProfileFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeDebugProfileWindow.Prepare;
begin
  EnsureHost;
end;

class procedure TAtlasIdeDebugProfileWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
