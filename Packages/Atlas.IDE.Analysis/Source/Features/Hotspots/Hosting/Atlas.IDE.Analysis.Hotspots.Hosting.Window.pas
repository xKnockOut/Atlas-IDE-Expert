/// <summary>Andockbares Fenster „Atlas-Hotspots“ mit TAtlasHotspotsFrame, IDE-Thema und Atlas-Symbol.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Hotspots“ (#1354): verankerbar wie die
/// Lesezeichen (#622) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasHotspotsFrame, IDE-Thema, Atlas-Symbol (#751) im Fenstertitel.
/// OnFrame meldet einen neuen Frame, damit TAtlasIdeHotspots ihn
/// verdrahtet und füllt. Vorgabeplatz ist rechts: Beim allerersten Anlegen
/// dockt das Fenster als Reiter neben der Projektverwaltung an (Entscheidung in
/// TAtlasIdeDockWindow.PresentBesideProjectManager, gemerkt in HotspotsWindowPlaced); danach
/// stellt die IDE die Lage aus ihrem Desktop wieder her.</remarks>
unit Atlas.IDE.Analysis.Hotspots.Hosting.Window;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Analysis.Hotspots.Hosting.Frame;

type
  TAtlasIdeHotspotsWindow = class
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasHotspotsFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasHotspotsFrame; static;
    /// <summary>True, wenn das Fenster angelegt und sichtbar ist.</summary>
    class function Visible: Boolean; static;
    /// <summary>Versteckt das Fenster, falls es angelegt ist.</summary>
    class procedure Hide; static;
    /// <summary>Wendet das IDE-Thema auf den Frame an und erneuert das Symbol im Fenstertitel.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879). AOnFrame bekommt jeden neuen Frame, bis Release.</summary>
    class procedure Prepare(const AOnFrame: TProc<TAtlasHotspotsFrame>); static;
    /// <summary>Löst OnFrame und gibt das Fenster frei.</summary>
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
  Atlas.IDE.Analysis.Hotspots.Hosting.Settings,
  Atlas.IDE.Analysis.Hotspots.Hosting.Texts,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Windows.DockWindow;

type
  THotspotsDock = class(TInterfacedObject, INTACustomDockableForm)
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
  OnFrame: TProc<TAtlasHotspotsFrame>;

procedure Theme(AFrame: TCustomFrame);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
end;

{ THotspotsDock }

function THotspotsDock.GetCaption: string;
begin
  Result := TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsCaption);
end;

function THotspotsDock.GetIdentifier: string;
begin
  Result := 'AtlasHotspots';
end;

function THotspotsDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasHotspotsFrame;
end;

procedure THotspotsDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasHotspotsFrame;
begin
  if not (AFrame is TAtlasHotspotsFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasHotspotsFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(OnFrame) then
  begin
    OnFrame(mFrame);
  end;
end;

function THotspotsDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function THotspotsDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure THotspotsDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function THotspotsDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function THotspotsDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure THotspotsDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure THotspotsDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure THotspotsDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function THotspotsDock.GetEditState: TEditState;
begin
  Result := [];
end;

function THotspotsDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(THotspotsDock.Create, True);
  end;
end;

{ TAtlasIdeHotspotsWindow }

class function TAtlasIdeHotspotsWindow.Show: TAtlasHotspotsFrame;
var
  mNext: TAtlasHotspotsWindowValues;
begin
  // Lebt die Form noch (X versteckt nur), wird sie samt Gastgebern gezeigt; sonst neu angelegt.
  EnsureHost;
  if Host.PresentBesideProjectManager(TAtlasHotspotsWindowSettings.Stored.HotspotsWindowPlaced) then
  begin
    mNext := TAtlasHotspotsWindowSettings.Stored;
    mNext.HotspotsWindowPlaced := True;
    TAtlasHotspotsWindowSettings.Update(mNext);
  end;
  Result := ExistingFrame;
end;

class function TAtlasIdeHotspotsWindow.ExistingFrame: TAtlasHotspotsFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasHotspotsFrame) then
  begin
    Result := TAtlasHotspotsFrame(Host.Frame);
  end;
end;

class function TAtlasIdeHotspotsWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeHotspotsWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeHotspotsWindow.ApplyTheme;
var
  mFrame: TAtlasHotspotsFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeHotspotsWindow.Prepare(const AOnFrame: TProc<TAtlasHotspotsFrame>);
begin
  OnFrame := AOnFrame;
  EnsureHost;
end;

class procedure TAtlasIdeHotspotsWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
