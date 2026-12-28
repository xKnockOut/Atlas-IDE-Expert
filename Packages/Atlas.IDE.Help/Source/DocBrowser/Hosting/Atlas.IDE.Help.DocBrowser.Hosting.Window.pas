/// <summary>Andockbares Fenster „Atlas-Doku“ mit dem Frame TAtlasDocBrowserFrame.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Doku“ (#2430): verankerbar wie die
/// Lesezeichen (#622) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasDocBrowserFrame, IDE-Thema, Atlas-Symbol (#751) im Fenstertitel.
/// OnFrame meldet einen neuen Frame, damit TAtlasIdeDocBrowser ihn
/// verdrahtet und füllt. Vorgabeplatz ist rechts: Beim allerersten Anlegen
/// dockt das Fenster als Reiter neben der Projektverwaltung an (Entscheidung in
/// TAtlasIdeDockWindow.PresentBesideProjectManager, gemerkt in DocBrowserWindowPlaced); danach
/// stellt die IDE die Lage aus ihrem Desktop wieder her.</remarks>
unit Atlas.IDE.Help.DocBrowser.Hosting.Window;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Help.DocBrowser.Hosting.Frame;

type
  TAtlasIdeDocBrowserWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt der Dienst (TAtlasIdeDocBrowser).</summary>
    OnFrame: TProc<TAtlasDocBrowserFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasDocBrowserFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasDocBrowserFrame; static;
    /// <summary>Ist das Fenster erzeugt und sichtbar?</summary>
    class function Visible: Boolean; static;
    /// <summary>Blendet das Fenster aus, ohne es freizugeben.</summary>
    class procedure Hide; static;
    /// <summary>Überträgt das IDE-Thema auf Fenster und Frame.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).</summary>
    class procedure Prepare; static;
    /// <summary>Löst OnFrame und gibt das Fenster frei, sofern die IDE es nicht schon zerstört hat (beim Abmelden des
    /// Dienstes).</summary>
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
  Atlas.IDE.Help.DocBrowser.Hosting.Settings,
  Atlas.IDE.Help.DocBrowser.Hosting.Texts,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TDocBrowserDock = class(TInterfacedObject, INTACustomDockableForm)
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

{ TDocBrowserDock }

function TDocBrowserDock.GetCaption: string;
begin
  Result := TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.Caption);
end;

function TDocBrowserDock.GetIdentifier: string;
begin
  Result := 'AtlasDocBrowser';
end;

function TDocBrowserDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasDocBrowserFrame;
end;

procedure TDocBrowserDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasDocBrowserFrame;
begin
  if not (AFrame is TAtlasDocBrowserFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasDocBrowserFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(TAtlasIdeDocBrowserWindow.OnFrame) then
  begin
    TAtlasIdeDocBrowserWindow.OnFrame(mFrame);
  end;
end;

function TDocBrowserDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TDocBrowserDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TDocBrowserDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TDocBrowserDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TDocBrowserDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TDocBrowserDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TDocBrowserDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TDocBrowserDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TDocBrowserDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TDocBrowserDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TDocBrowserDock.Create, True);
  end;
end;

{ TAtlasIdeDocBrowserWindow }

class function TAtlasIdeDocBrowserWindow.Show: TAtlasDocBrowserFrame;
var
  mNext: TAtlasDocBrowserValues;
begin
  // Lebt die Form noch (X versteckt nur), wird sie samt Gastgebern gezeigt; sonst neu angelegt.
  EnsureHost;
  if Host.PresentBesideProjectManager(TAtlasDocBrowserSettings.Stored.DocBrowserWindowPlaced) then
  begin
    mNext := TAtlasDocBrowserSettings.Stored;
    mNext.DocBrowserWindowPlaced := True;
    TAtlasDocBrowserSettings.Update(mNext);
  end;
  Result := ExistingFrame;
end;

class function TAtlasIdeDocBrowserWindow.ExistingFrame: TAtlasDocBrowserFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasDocBrowserFrame) then
  begin
    Result := TAtlasDocBrowserFrame(Host.Frame);
  end;
end;

class function TAtlasIdeDocBrowserWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeDocBrowserWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeDocBrowserWindow.ApplyTheme;
var
  mFrame: TAtlasDocBrowserFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeDocBrowserWindow.Prepare;
begin
  EnsureHost;
end;

class procedure TAtlasIdeDocBrowserWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
