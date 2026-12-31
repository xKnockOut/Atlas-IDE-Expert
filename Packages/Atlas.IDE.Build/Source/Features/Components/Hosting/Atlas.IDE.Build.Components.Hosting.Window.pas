/// <summary>Andockbares Fenster „Atlas Components“ mit TAtlasComponentsFrame als Inhalt, vorgegeben rechts neben der
/// Projektverwaltung.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas Components“ (#3618): verankerbar wie die Hotspots (#1354) über
/// INTAServices.CreateDockableForm, Inhalt TAtlasComponentsFrame, IDE-Thema, Atlas-Symbol im Fenstertitel. AOnFrame
/// meldet einen neuen Frame, damit TAtlasIdeComponents ihn verdrahtet und füllt. Vorgabeplatz ist rechts: Beim
/// ersten Zeigen einer Sitzung dockt das Fenster als Reiter neben der Projektverwaltung an (Entscheidung in
/// TAtlasIdeDockWindow.PresentBesideProjectManager); danach stellt die IDE die Lage aus ihrem Desktop wieder her.
/// </remarks>
unit Atlas.IDE.Build.Components.Hosting.Window;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Build.Components.Hosting.Frame;

type
  TAtlasIdeComponentsWindow = class
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasComponentsFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasComponentsFrame; static;
    /// <summary>Ist das Fenster gezeigt?</summary>
    class function Visible: Boolean; static;
    /// <summary>Blendet das Fenster aus, wenn es eines gibt.</summary>
    class procedure Hide; static;
    /// <summary>Wendet das IDE-Thema auf den Frame an, wenn es einen gibt.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).
    /// AOnFrame bekommt jeden neuen Frame, bis Release.</summary>
    class procedure Prepare(const AOnFrame: TProc<TAtlasComponentsFrame>); static;
    /// <summary>Vergisst AOnFrame und gibt das Fenster frei.</summary>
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
  Atlas.IDE.Build.Components.Hosting.Texts,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TComponentsDock = class(TInterfacedObject, INTACustomDockableForm)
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
  // Schon in dieser Sitzung neben der Projektverwaltung angedockt?
  GPlaced: Boolean;
  // Bekommt jeden neuen Frame; nil vor Prepare und nach Release.
  GOnFrame: TProc<TAtlasComponentsFrame>;

procedure Theme(AFrame: TCustomFrame);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
end;

{ TComponentsDock }

function TComponentsDock.GetCaption: string;
begin
  Result := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Caption);
end;

function TComponentsDock.GetIdentifier: string;
begin
  Result := 'AtlasComponents';
end;

function TComponentsDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasComponentsFrame;
end;

procedure TComponentsDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasComponentsFrame;
begin
  if not (AFrame is TAtlasComponentsFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasComponentsFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(GOnFrame) then
  begin
    GOnFrame(mFrame);
  end;
end;

function TComponentsDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TComponentsDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TComponentsDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TComponentsDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TComponentsDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TComponentsDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TComponentsDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TComponentsDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TComponentsDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TComponentsDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TComponentsDock.Create, True);
  end;
end;

{ TAtlasIdeComponentsWindow }

class function TAtlasIdeComponentsWindow.Show: TAtlasComponentsFrame;
begin
  // Lebt die Form noch (X versteckt nur), wird sie samt Gastgebern gezeigt; sonst neu angelegt.
  EnsureHost;
  if Host.PresentBesideProjectManager(GPlaced) then
  begin
    GPlaced := True;
  end;
  Result := ExistingFrame;
end;

class function TAtlasIdeComponentsWindow.ExistingFrame: TAtlasComponentsFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasComponentsFrame) then
  begin
    Result := TAtlasComponentsFrame(Host.Frame);
  end;
end;

class function TAtlasIdeComponentsWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeComponentsWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeComponentsWindow.ApplyTheme;
var
  mFrame: TAtlasComponentsFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeComponentsWindow.Prepare(const AOnFrame: TProc<TAtlasComponentsFrame>);
begin
  GOnFrame := AOnFrame;
  EnsureHost;
end;

class procedure TAtlasIdeComponentsWindow.Release;
begin
  GOnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
