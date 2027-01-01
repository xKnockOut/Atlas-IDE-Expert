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
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.IDE.Analysis.Hotspots.Hosting.Frame;

type
  TAtlasIdeHotspotsWindow = class
  private
    /// <summary>Verwaltet Form, Frame und Anmeldung bei der IDE (#879).</summary>
    FHost: TAtlasIdeDockWindow;
    /// <summary>Anmeldung bei der IDE zu FHost; der Destruktor löst sie vom Besitzer.</summary>
    FDock: IInterface;
    /// <summary>Verdrahtet einen neuen Frame.</summary>
    FOnFrame: TProc<TAtlasHotspotsFrame>;
    /// <summary>Legt das Dockfenster beim ersten Bedarf an.</summary>
    procedure EnsureHost;
  public
    /// <summary>Noch ohne Fenster; AOnFrame bekommt jeden neuen Frame.</summary>
    constructor Create(const AOnFrame: TProc<TAtlasHotspotsFrame>);
    /// <summary>Meldet ab und gibt das Fenster frei.</summary>
    destructor Destroy; override;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: TAtlasHotspotsFrame;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasHotspotsFrame;
    /// <summary>True, wenn das Fenster angelegt und sichtbar ist.</summary>
    function Visible: Boolean;
    /// <summary>Versteckt das Fenster, falls es angelegt ist.</summary>
    procedure Hide;
    /// <summary>Wendet das IDE-Thema auf den Frame an und erneuert das Symbol im Fenstertitel.</summary>
    procedure ApplyTheme;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).</summary>
    procedure Prepare;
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
  Atlas.Vcl.Images.Symbol;

type
  THotspotsDock = class(TInterfacedObject, INTACustomDockableForm)
  private
    FOwner: TAtlasIdeHotspotsWindow;
  public
    /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
    constructor Create(AOwner: TAtlasIdeHotspotsWindow);
    /// <summary>Löst den Besitzer: Hält die IDE das Dock länger, erreicht es nichts mehr.</summary>
    procedure Detach;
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

procedure Theme(AFrame: TCustomFrame);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
end;

{ THotspotsDock }

constructor THotspotsDock.Create(AOwner: TAtlasIdeHotspotsWindow);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure THotspotsDock.Detach;
begin
  FOwner := nil;
end;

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
  if (FOwner = nil) or not (AFrame is TAtlasHotspotsFrame) then
  begin
    Exit;
  end;
  if FOwner.FHost <> nil then
  begin
    FOwner.FHost.FrameCreated(AFrame);
  end;
  mFrame := TAtlasHotspotsFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(FOwner.FHost);
  Theme(mFrame);
  if Assigned(FOwner.FOnFrame) then
  begin
    FOwner.FOnFrame(mFrame);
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

{ TAtlasIdeHotspotsWindow }

constructor TAtlasIdeHotspotsWindow.Create(const AOnFrame: TProc<TAtlasHotspotsFrame>);
begin
  inherited Create;
  FOnFrame := AOnFrame;
end;

destructor TAtlasIdeHotspotsWindow.Destroy;
begin
  FOnFrame := nil;
  if FDock <> nil then
  begin
    (FDock as THotspotsDock).Detach;
  end;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FHost);
  FDock := nil;
  inherited Destroy;
end;

procedure TAtlasIdeHotspotsWindow.EnsureHost;
var
  mDock: THotspotsDock;
begin
  if FHost = nil then
  begin
    mDock := THotspotsDock.Create(Self);
    FDock := mDock;
    FHost := TAtlasIdeDockWindow.Create(mDock, True);
  end;
end;

function TAtlasIdeHotspotsWindow.Show: TAtlasHotspotsFrame;
var
  mNext: TAtlasHotspotsWindowValues;
begin
  // Lebt die Form noch (X versteckt nur), wird sie samt Gastgebern gezeigt; sonst neu angelegt.
  EnsureHost;
  if FHost.PresentBesideProjectManager(TAtlasHotspotsWindowSettings.Stored.HotspotsWindowPlaced) then
  begin
    mNext := TAtlasHotspotsWindowSettings.Stored;
    mNext.HotspotsWindowPlaced := True;
    TAtlasHotspotsWindowSettings.Update(mNext);
  end;
  Result := ExistingFrame;
end;

function TAtlasIdeHotspotsWindow.ExistingFrame: TAtlasHotspotsFrame;
begin
  Result := nil;
  if (FHost <> nil) and (FHost.Frame is TAtlasHotspotsFrame) then
  begin
    Result := TAtlasHotspotsFrame(FHost.Frame);
  end;
end;

function TAtlasIdeHotspotsWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(FHost);
end;

procedure TAtlasIdeHotspotsWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(FHost);
end;

procedure TAtlasIdeHotspotsWindow.ApplyTheme;
var
  mFrame: TAtlasHotspotsFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(FHost);
end;

procedure TAtlasIdeHotspotsWindow.Prepare;
begin
  EnsureHost;
end;

end.
