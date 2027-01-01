/// <summary>Andockbares Seitenfenster „Gliederung“ mit dem Inhalt TAtlasOutlineFrame.</summary>
/// <remarks>
/// Andockbares Seitenfenster „Gliederung“ (#537): verankerbar wie das
/// Diagnosefenster (#479) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasOutlineFrame, IDE-Thema, Atlas-Symbol (#751) im Fenstertitel.
/// Form, Frame, Wächter und Abbau verwaltet TAtlasIdeDockWindow wie bei allen
/// Atlas-Fenstern (#1248; Tools/Check-WindowHosts.ps1 prüft das).
/// Prepare nimmt den Empfänger neuer Frames, damit TAtlasIdeOutline sie
/// verdrahtet und füllt.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.Window;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Editor.Outline.Hosting.Frame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeOutlineWindow = class
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasOutlineFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasOutlineFrame; static;
    /// <summary>Ist das Fenster angezeigt?</summary>
    class function Visible: Boolean; static;
    /// <summary>Fenster ausblenden, falls es besteht.</summary>
    class procedure Hide; static;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    class procedure DockTo(ASide: TAtlasActivitySide); static;
    /// <summary>Thema der IDE auf das Fenster und sein Symbol anwenden.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Start der Gliederung): bei der IDE anmelden, damit der Desktop das Fenster samt Andockplatz
    /// speichert und beim Laden wiederherstellt (#879). AOnFrame bekommt jeden neuen Frame, bis Unwatch oder
    /// Release.</summary>
    class procedure Prepare(const AOnFrame: TProc<TAtlasOutlineFrame>); static;
    /// <summary>Den Empfänger neuer Frames aus Prepare vergessen; das Fenster bleibt.</summary>
    class procedure Unwatch; static;
    /// <summary>Fenster abmelden und freigeben, falls die IDE es nicht schon zerstört hat.</summary>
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
  Atlas.IDE.Editor.Outline.Hosting.Texts,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TOutlineDock = class(TInterfacedObject, INTACustomDockableForm)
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
  // Empfänger neuer Frames (Prepare).
  FrameReady: TProc<TAtlasOutlineFrame>;

procedure Theme(AFrame: TCustomFrame);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
end;

{ TOutlineDock }

function TOutlineDock.GetCaption: string;
begin
  Result := TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineCaption);
end;

function TOutlineDock.GetIdentifier: string;
begin
  Result := 'AtlasOutline';
end;

function TOutlineDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasOutlineFrame;
end;

procedure TOutlineDock.FrameCreated(AFrame: TCustomFrame);
begin
  if not (AFrame is TAtlasOutlineFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(AFrame);
  if Assigned(FrameReady) then
  begin
    FrameReady(TAtlasOutlineFrame(AFrame));
  end;
end;

function TOutlineDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TOutlineDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TOutlineDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TOutlineDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TOutlineDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TOutlineDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TOutlineDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TOutlineDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TOutlineDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TOutlineDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TOutlineDock.Create, True);
  end;
end;

{ TAtlasIdeOutlineWindow }

class function TAtlasIdeOutlineWindow.Show: TAtlasOutlineFrame;
begin
  EnsureHost;
  Host.Present;
  Result := ExistingFrame;
end;

class function TAtlasIdeOutlineWindow.ExistingFrame: TAtlasOutlineFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasOutlineFrame) then
  begin
    Result := TAtlasOutlineFrame(Host.Frame);
  end;
end;

class function TAtlasIdeOutlineWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeOutlineWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeOutlineWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasIdeDockWindow.DockToSide(Host, ASide);
end;

class procedure TAtlasIdeOutlineWindow.ApplyTheme;
var
  mFrame: TAtlasOutlineFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeOutlineWindow.Prepare(const AOnFrame: TProc<TAtlasOutlineFrame>);
begin
  FrameReady := AOnFrame;
  EnsureHost;
end;

class procedure TAtlasIdeOutlineWindow.Unwatch;
begin
  FrameReady := nil;
end;

class procedure TAtlasIdeOutlineWindow.Release;
begin
  FrameReady := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
