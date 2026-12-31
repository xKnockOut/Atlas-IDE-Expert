/// <summary>Andockbares Fenster „Atlas-Architektur“ mit TAtlasArchitectureFrame, IDE-Thema und Atlas-Symbol.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Architektur“ (#1118): verankerbar wie die
/// Lesezeichen (#622) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasArchitectureFrame, IDE-Thema, Atlas-Symbol (#751) im Fenstertitel.
/// OnFrame meldet einen neuen Frame, damit TAtlasIdeArchitecture ihn
/// verdrahtet und füllt. Vorgabeplatz ist rechts: Beim allerersten Anlegen
/// dockt das Fenster als Reiter neben der Projektverwaltung an (Entscheidung in
/// TAtlasIdeDockWindow.PresentBesideProjectManager, gemerkt in ArchitectureWindowPlaced); danach
/// stellt die IDE die Lage aus ihrem Desktop wieder her.</remarks>
unit Atlas.IDE.Analysis.Architecture.Hosting.Window;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Analysis.Architecture.Hosting.Frame;

type
  TAtlasIdeArchitectureWindow = class
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasArchitectureFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasArchitectureFrame; static;
    /// <summary>True, wenn das Fenster angelegt und sichtbar ist.</summary>
    class function Visible: Boolean; static;
    /// <summary>Versteckt das Fenster, falls es angelegt ist.</summary>
    class procedure Hide; static;
    /// <summary>Wendet das IDE-Thema auf den Frame an und erneuert das Symbol im Fenstertitel.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879). AOnFrame bekommt jeden neuen Frame, bis Release.</summary>
    class procedure Prepare(const AOnFrame: TProc<TAtlasArchitectureFrame>); static;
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
  Atlas.IDE.Analysis.Architecture.Hosting.Settings,
  Atlas.IDE.Analysis.Architecture.Hosting.Texts,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TArchitectureDock = class(TInterfacedObject, INTACustomDockableForm)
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
  OnFrame: TProc<TAtlasArchitectureFrame>;

procedure Theme(AFrame: TCustomFrame);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
end;

{ TArchitectureDock }

function TArchitectureDock.GetCaption: string;
begin
  Result := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureCaption);
end;

function TArchitectureDock.GetIdentifier: string;
begin
  Result := 'AtlasArchitecture';
end;

function TArchitectureDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasArchitectureFrame;
end;

procedure TArchitectureDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasArchitectureFrame;
begin
  if not (AFrame is TAtlasArchitectureFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasArchitectureFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(OnFrame) then
  begin
    OnFrame(mFrame);
  end;
end;

function TArchitectureDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TArchitectureDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TArchitectureDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TArchitectureDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TArchitectureDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TArchitectureDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TArchitectureDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TArchitectureDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TArchitectureDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TArchitectureDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TArchitectureDock.Create, True);
  end;
end;

{ TAtlasIdeArchitectureWindow }

class function TAtlasIdeArchitectureWindow.Show: TAtlasArchitectureFrame;
var
  mNext: TAtlasArchitectureWindowValues;
begin
  // Lebt die Form noch (X versteckt nur), wird sie samt Gastgebern gezeigt; sonst neu angelegt.
  EnsureHost;
  if Host.PresentBesideProjectManager(TAtlasArchitectureWindowSettings.Stored.ArchitectureWindowPlaced) then
  begin
    mNext := TAtlasArchitectureWindowSettings.Stored;
    mNext.ArchitectureWindowPlaced := True;
    TAtlasArchitectureWindowSettings.Update(mNext);
  end;
  Result := ExistingFrame;
end;

class function TAtlasIdeArchitectureWindow.ExistingFrame: TAtlasArchitectureFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasArchitectureFrame) then
  begin
    Result := TAtlasArchitectureFrame(Host.Frame);
  end;
end;

class function TAtlasIdeArchitectureWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeArchitectureWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeArchitectureWindow.ApplyTheme;
var
  mFrame: TAtlasArchitectureFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeArchitectureWindow.Prepare(const AOnFrame: TProc<TAtlasArchitectureFrame>);
begin
  OnFrame := AOnFrame;
  EnsureHost;
end;

class procedure TAtlasIdeArchitectureWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
