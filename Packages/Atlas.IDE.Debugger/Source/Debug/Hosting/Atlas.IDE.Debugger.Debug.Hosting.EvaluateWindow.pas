/// <summary>Andockbares Fenster „Auswerten“ mit TAtlasDebugEvaluateFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Auswerten“ (#784): verankerbar wie die Lesezeichen
/// (#622) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasDebugEvaluateFrame, IDE-Thema (hell und dunkel), Atlas-Symbol (#751)
/// im Fenstertitel. OnFrame meldet einen neuen Frame, damit
/// TAtlasIdeDebugEvaluate ihn verdrahtet und füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EvaluateWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateFrame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeDebugEvaluateWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugEvaluate.</summary>
    OnFrame: TProc<TAtlasDebugEvaluateFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasDebugEvaluateFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasDebugEvaluateFrame; static;
    /// <summary>Ist das Fenster zu sehen?</summary>
    class function Visible: Boolean; static;
    /// <summary>Verbirgt das Fenster, falls es existiert.</summary>
    class procedure Hide; static;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    class procedure DockTo(ASide: TAtlasActivitySide); static;
    /// <summary>Wendet das IDE-Thema auf Frame und Symbol an.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).</summary>
    class procedure Prepare; static;
    /// <summary>Vergisst OnFrame und gibt das Fenster frei.</summary>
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
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateTexts,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TEvaluateDock = class(TInterfacedObject, INTACustomDockableForm)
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

{ TEvaluateDock }

function TEvaluateDock.GetCaption: string;
begin
  Result := TAtlasEvaluateStrings.Text(TAtlasEvaluateTextId.DebugEvaluateCaption);
end;

function TEvaluateDock.GetIdentifier: string;
begin
  Result := 'AtlasEvaluate';
end;

function TEvaluateDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasDebugEvaluateFrame;
end;

procedure TEvaluateDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasDebugEvaluateFrame;
begin
  if not (AFrame is TAtlasDebugEvaluateFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasDebugEvaluateFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(TAtlasIdeDebugEvaluateWindow.OnFrame) then
  begin
    TAtlasIdeDebugEvaluateWindow.OnFrame(mFrame);
  end;
end;

function TEvaluateDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TEvaluateDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TEvaluateDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TEvaluateDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TEvaluateDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TEvaluateDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TEvaluateDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TEvaluateDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TEvaluateDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TEvaluateDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TEvaluateDock.Create, True);
  end;
end;

{ TAtlasIdeDebugEvaluateWindow }

class function TAtlasIdeDebugEvaluateWindow.Show: TAtlasDebugEvaluateFrame;
begin
  EnsureHost;
  Host.Present;
  Result := ExistingFrame;
end;

class function TAtlasIdeDebugEvaluateWindow.ExistingFrame: TAtlasDebugEvaluateFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasDebugEvaluateFrame) then
  begin
    Result := TAtlasDebugEvaluateFrame(Host.Frame);
  end;
end;

class function TAtlasIdeDebugEvaluateWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeDebugEvaluateWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeDebugEvaluateWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasIdeDockWindow.DockToSide(Host, ASide);
end;

class procedure TAtlasIdeDebugEvaluateWindow.ApplyTheme;
var
  mFrame: TAtlasDebugEvaluateFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeDebugEvaluateWindow.Prepare;
begin
  EnsureHost;
end;

class procedure TAtlasIdeDebugEvaluateWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
