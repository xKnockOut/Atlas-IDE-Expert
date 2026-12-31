/// <summary>Andockbares Seitenfenster „Atlas-Selbsttest“ mit IDE-Thema und Atlas-Symbol.</summary>
/// <remarks>
/// Andockbares Seitenfenster „Atlas-Selbsttest“ (#3638): verankerbar wie die Lecks (#1875) über TAtlasIdeDockWindow,
/// Inhalt TAtlasSelfTestFrame, IDE-Thema, Atlas-Symbol (#751) im Fenstertitel. OnFrame meldet einen neuen Frame, damit
/// die Sitzung ihn verdrahtet und füllt.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.Window;

interface

uses
  System.SysUtils,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Frame;

type
  TAtlasIdeSelfTestWindow = class
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasSelfTestFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasSelfTestFrame; static;
    /// <summary>Wird das Fenster gerade gezeigt? Angedockt in einem versteckten Gastgeber zählt nicht.</summary>
    class function Visible: Boolean; static;
    /// <summary>Fenster ausblenden, falls es existiert.</summary>
    class procedure Hide; static;
    /// <summary>Thema auf Frame und Fenstersymbol anwenden (nach einem Themenwechsel).</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879). AOnFrame bekommt jeden neuen Frame, bis Release.</summary>
    class procedure Prepare(const AOnFrame: TProc<TAtlasSelfTestFrame>); static;
    /// <summary>Beim Stoppen des Moduls: OnFrame lösen, bei der IDE abmelden und die Form freigeben, falls die IDE sie
    /// nicht schon zerstört hat.</summary>
    class procedure Release; static;
  end;

implementation

uses
  System.Classes,
  System.IniFiles,
  Vcl.Forms,
  Vcl.ActnList,
  Vcl.ImgList,
  Vcl.Menus,
  Vcl.ComCtrls,
  DesignIntf,
  ToolsAPI,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Texts,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TSelfTestDock = class(TInterfacedObject, INTACustomDockableForm)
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
  // Verdrahtet einen neuen Frame; gilt von Prepare bis Release.
  OnFrame: TProc<TAtlasSelfTestFrame>;

procedure Theme(AFrame: TCustomFrame);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
  if AFrame is TAtlasSelfTestFrame then
  begin
    TAtlasSelfTestFrame(AFrame).ThemeChanged;
  end;
end;

{ TSelfTestDock }

function TSelfTestDock.GetCaption: string;
begin
  Result := TAtlasSelfTestHostingTexts.Text(TAtlasSelfTestHostingTextId.Caption);
end;

function TSelfTestDock.GetIdentifier: string;
begin
  Result := 'AtlasSelfTest';
end;

function TSelfTestDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasSelfTestFrame;
end;

procedure TSelfTestDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasSelfTestFrame;
begin
  if not (AFrame is TAtlasSelfTestFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasSelfTestFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(OnFrame) then
  begin
    OnFrame(mFrame);
  end;
end;

function TSelfTestDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TSelfTestDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TSelfTestDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TSelfTestDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TSelfTestDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TSelfTestDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TSelfTestDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TSelfTestDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TSelfTestDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TSelfTestDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TSelfTestDock.Create, True);
  end;
end;

{ TAtlasIdeSelfTestWindow }

class function TAtlasIdeSelfTestWindow.Show: TAtlasSelfTestFrame;
begin
  EnsureHost;
  Host.Present;
  Result := ExistingFrame;
end;

class function TAtlasIdeSelfTestWindow.ExistingFrame: TAtlasSelfTestFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasSelfTestFrame) then
  begin
    Result := TAtlasSelfTestFrame(Host.Frame);
  end;
end;

class function TAtlasIdeSelfTestWindow.Visible: Boolean;
begin
  // Angedockt in verstecktem Gastgeber zählt nicht als sichtbar.
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeSelfTestWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeSelfTestWindow.ApplyTheme;
var
  mFrame: TAtlasSelfTestFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeSelfTestWindow.Prepare(const AOnFrame: TProc<TAtlasSelfTestFrame>);
begin
  OnFrame := AOnFrame;
  EnsureHost;
end;

class procedure TAtlasIdeSelfTestWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
