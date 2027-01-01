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
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.IDE.Analysis.Architecture.Hosting.Frame;

type
  TAtlasIdeArchitectureWindow = class
  private
    /// <summary>Verwaltet Form, Frame und Anmeldung bei der IDE (#879).</summary>
    FHost: TAtlasIdeDockWindow;
    /// <summary>Anmeldung bei der IDE zu FHost; der Destruktor löst sie vom Besitzer.</summary>
    FDock: IInterface;
    /// <summary>Verdrahtet einen neuen Frame.</summary>
    FOnFrame: TProc<TAtlasArchitectureFrame>;
    /// <summary>Legt das Dockfenster beim ersten Bedarf an.</summary>
    procedure EnsureHost;
  public
    /// <summary>Noch ohne Fenster; AOnFrame bekommt jeden neuen Frame.</summary>
    constructor Create(const AOnFrame: TProc<TAtlasArchitectureFrame>);
    /// <summary>Meldet ab und gibt das Fenster frei.</summary>
    destructor Destroy; override;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: TAtlasArchitectureFrame;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasArchitectureFrame;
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
  Atlas.IDE.Analysis.Architecture.Hosting.Settings,
  Atlas.IDE.Analysis.Architecture.Hosting.Texts,
  Atlas.Vcl.Images.Symbol;

type
  TArchitectureDock = class(TInterfacedObject, INTACustomDockableForm)
  private
    FOwner: TAtlasIdeArchitectureWindow;
  public
    /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
    constructor Create(AOwner: TAtlasIdeArchitectureWindow);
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

{ TArchitectureDock }

constructor TArchitectureDock.Create(AOwner: TAtlasIdeArchitectureWindow);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TArchitectureDock.Detach;
begin
  FOwner := nil;
end;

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
  if (FOwner = nil) or not (AFrame is TAtlasArchitectureFrame) then
  begin
    Exit;
  end;
  if FOwner.FHost <> nil then
  begin
    FOwner.FHost.FrameCreated(AFrame);
  end;
  mFrame := TAtlasArchitectureFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(FOwner.FHost);
  Theme(mFrame);
  if Assigned(FOwner.FOnFrame) then
  begin
    FOwner.FOnFrame(mFrame);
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

{ TAtlasIdeArchitectureWindow }

constructor TAtlasIdeArchitectureWindow.Create(const AOnFrame: TProc<TAtlasArchitectureFrame>);
begin
  inherited Create;
  FOnFrame := AOnFrame;
end;

destructor TAtlasIdeArchitectureWindow.Destroy;
begin
  FOnFrame := nil;
  if FDock <> nil then
  begin
    (FDock as TArchitectureDock).Detach;
  end;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FHost);
  FDock := nil;
  inherited Destroy;
end;

procedure TAtlasIdeArchitectureWindow.EnsureHost;
var
  mDock: TArchitectureDock;
begin
  if FHost = nil then
  begin
    mDock := TArchitectureDock.Create(Self);
    FDock := mDock;
    FHost := TAtlasIdeDockWindow.Create(mDock, True);
  end;
end;

function TAtlasIdeArchitectureWindow.Show: TAtlasArchitectureFrame;
var
  mNext: TAtlasArchitectureWindowValues;
begin
  // Lebt die Form noch (X versteckt nur), wird sie samt Gastgebern gezeigt; sonst neu angelegt.
  EnsureHost;
  if FHost.PresentBesideProjectManager(TAtlasArchitectureWindowSettings.Stored.ArchitectureWindowPlaced) then
  begin
    mNext := TAtlasArchitectureWindowSettings.Stored;
    mNext.ArchitectureWindowPlaced := True;
    TAtlasArchitectureWindowSettings.Update(mNext);
  end;
  Result := ExistingFrame;
end;

function TAtlasIdeArchitectureWindow.ExistingFrame: TAtlasArchitectureFrame;
begin
  Result := nil;
  if (FHost <> nil) and (FHost.Frame is TAtlasArchitectureFrame) then
  begin
    Result := TAtlasArchitectureFrame(FHost.Frame);
  end;
end;

function TAtlasIdeArchitectureWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(FHost);
end;

procedure TAtlasIdeArchitectureWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(FHost);
end;

procedure TAtlasIdeArchitectureWindow.ApplyTheme;
var
  mFrame: TAtlasArchitectureFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(FHost);
end;

procedure TAtlasIdeArchitectureWindow.Prepare;
begin
  EnsureHost;
end;

end.
