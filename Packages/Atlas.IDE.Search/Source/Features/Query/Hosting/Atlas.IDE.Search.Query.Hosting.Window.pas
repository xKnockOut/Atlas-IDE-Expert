/// <summary>Andockbares Fenster „Atlas-Abfrage“ mit IDE-Thema.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Abfrage“ (#1351): verankerbar wie die
/// Lesezeichen (#622) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasCodeQueryFrame, IDE-Thema, Atlas-Symbol (#751) im Fenstertitel.
/// OnFrame meldet einen neuen Frame, damit TAtlasIdeCodeQuery ihn verdrahtet.
/// Beim ersten Öffnen schwebt das Fenster; danach stellt die IDE die Lage aus
/// ihrem Desktop wieder her.</remarks>
unit Atlas.IDE.Search.Query.Hosting.Window;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Search.Query.Hosting.Frame;

type
  TAtlasIdeCodeQueryWindow = class
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasCodeQueryFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasCodeQueryFrame; static;
    /// <summary>Ist das Fenster gerade sichtbar?</summary>
    class function Visible: Boolean; static;
    /// <summary>Blendet das Fenster aus, falls es eines gibt.</summary>
    class procedure Hide; static;
    /// <summary>Gibt dem Inhalt und dem Symbol des Fensters das aktuelle Thema.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879). AOnFrame bekommt jeden neuen Frame, bis Release.</summary>
    class procedure Prepare(const AOnFrame: TProc<TAtlasCodeQueryFrame>); static;
    /// <summary>Gibt das Fenster frei und vergisst OnFrame.</summary>
    class procedure Release; static;
  end;

implementation

uses
  System.IniFiles,
  Vcl.Controls,
  Vcl.ActnList,
  Vcl.ImgList,
  Vcl.Menus,
  Vcl.ComCtrls,
  Vcl.Graphics,
  DesignIntf,
  ToolsAPI,
  Atlas.IDE.Search.Query.Hosting.Texts,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TCodeQueryDock = class(TInterfacedObject, INTACustomDockableForm)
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
  OnFrame: TProc<TAtlasCodeQueryFrame>;

procedure Theme(AFrame: TCustomFrame);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
end;

{ TCodeQueryDock }

function TCodeQueryDock.GetCaption: string;
begin
  Result := TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryCaption);
end;

function TCodeQueryDock.GetIdentifier: string;
begin
  Result := 'AtlasQuery';
end;

function TCodeQueryDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasCodeQueryFrame;
end;

procedure TCodeQueryDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasCodeQueryFrame;
begin
  if not (AFrame is TAtlasCodeQueryFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasCodeQueryFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(OnFrame) then
  begin
    OnFrame(mFrame);
  end;
end;

function TCodeQueryDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TCodeQueryDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TCodeQueryDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TCodeQueryDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TCodeQueryDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TCodeQueryDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TCodeQueryDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TCodeQueryDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TCodeQueryDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TCodeQueryDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TCodeQueryDock.Create, True);
  end;
end;

{ TAtlasIdeCodeQueryWindow }

class function TAtlasIdeCodeQueryWindow.Show: TAtlasCodeQueryFrame;
begin
  EnsureHost;
  Host.Present;
  Result := ExistingFrame;
end;

class function TAtlasIdeCodeQueryWindow.ExistingFrame: TAtlasCodeQueryFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasCodeQueryFrame) then
  begin
    Result := TAtlasCodeQueryFrame(Host.Frame);
  end;
end;

class function TAtlasIdeCodeQueryWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeCodeQueryWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeCodeQueryWindow.ApplyTheme;
var
  mFrame: TAtlasCodeQueryFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeCodeQueryWindow.Prepare(const AOnFrame: TProc<TAtlasCodeQueryFrame>);
begin
  OnFrame := AOnFrame;
  EnsureHost;
end;

class procedure TAtlasIdeCodeQueryWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
