/// <summary>Andockbares Fenster „Atlas-Tests“: im Desktop gespeichert, mit IDE-Thema und Frame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Tests“ (#1776): verankerbar wie die Lesezeichen
/// (#622) über TAtlasIdeDockWindow, im Desktop gespeichert und beim Laden
/// wiederhergestellt (#879), Inhalt TAtlasTestsExplorerFrame, IDE-Thema,
/// Atlas-Symbol (#751) im Fenstertitel. OnView meldet einen neuen Frame,
/// damit TAtlasIdeTestExplorer ihn verdrahtet und füllt. Die Abläufe sehen das
/// Fenster nur als IAtlasTestsExplorerWindow (TAtlasTestsExplorerWindowAccess,
/// von der Shell über TAtlasTestsHost gegeben).</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.ExplorerWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Tests.Testing.Contract.Explorer,
  Atlas.IDE.Tests.Testing.Hosting.ExplorerFrame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeTestsExplorerWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeTestExplorer.</summary>
    OnView: TProc<IAtlasTestsExplorerView>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasTestsExplorerFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasTestsExplorerFrame; static;
    /// <summary>Ist das Fenster zu sehen? Angedockt in verstecktem Gastgeber zählt nicht.</summary>
    class function Visible: Boolean; static;
    /// <summary>Fenster ausblenden, wenn es existiert.</summary>
    class procedure Hide; static;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    class procedure DockTo(ASide: TAtlasActivitySide); static;
    /// <summary>Frame an das aktuelle Thema der IDE anpassen, wenn das Fenster existiert.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).</summary>
    class procedure Prepare; static;
    /// <summary>Abmelden und die Form freigeben, sofern die IDE sie nicht schon zerstört hat.</summary>
    class procedure Release; static;
  end;

  /// <summary>Das Fenster als IAtlasTestsExplorerWindow.</summary>
  TAtlasTestsExplorerWindowAccess = class(TInterfacedObject, IAtlasTestsExplorerWindow)
  public
    /// <inheritdoc/>
    procedure Prepare;
    /// <inheritdoc/>
    procedure Release;
    /// <inheritdoc/>
    function Show: IAtlasTestsExplorerView;
    /// <inheritdoc/>
    function View: IAtlasTestsExplorerView;
    /// <inheritdoc/>
    function Visible: Boolean;
    /// <inheritdoc/>
    procedure Hide;
    /// <inheritdoc/>
    procedure ApplyTheme;
    /// <inheritdoc/>
    procedure SetOnView(const AOnView: TProc<IAtlasTestsExplorerView>);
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
  Atlas.IDE.Tests.Testing.Hosting.Texts,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TExplorerDock = class(TInterfacedObject, INTACustomDockableForm)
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

{ TExplorerDock }

function TExplorerDock.GetCaption: string;
begin
  Result := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerCommand);
end;

function TExplorerDock.GetIdentifier: string;
begin
  Result := 'AtlasTestsExplorer';
end;

function TExplorerDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasTestsExplorerFrame;
end;

procedure TExplorerDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasTestsExplorerFrame;
begin
  if not (AFrame is TAtlasTestsExplorerFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasTestsExplorerFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(TAtlasIdeTestsExplorerWindow.OnView) then
  begin
    TAtlasIdeTestsExplorerWindow.OnView(mFrame);
  end;
end;

function TExplorerDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TExplorerDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TExplorerDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TExplorerDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TExplorerDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TExplorerDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TExplorerDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TExplorerDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TExplorerDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TExplorerDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TExplorerDock.Create, True);
  end;
end;

{ TAtlasIdeTestsExplorerWindow }

class function TAtlasIdeTestsExplorerWindow.Show: TAtlasTestsExplorerFrame;
begin
  EnsureHost;
  Host.Present;
  Result := ExistingFrame;
end;

class function TAtlasIdeTestsExplorerWindow.ExistingFrame: TAtlasTestsExplorerFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasTestsExplorerFrame) then
  begin
    Result := TAtlasTestsExplorerFrame(Host.Frame);
  end;
end;

class function TAtlasIdeTestsExplorerWindow.Visible: Boolean;
begin
  // Angedockt in verstecktem Gastgeber zählt nicht als sichtbar.
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeTestsExplorerWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeTestsExplorerWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasIdeDockWindow.DockToSide(Host, ASide);
end;

class procedure TAtlasIdeTestsExplorerWindow.ApplyTheme;
var
  mFrame: TAtlasTestsExplorerFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeTestsExplorerWindow.Prepare;
begin
  EnsureHost;
end;

class procedure TAtlasIdeTestsExplorerWindow.Release;
begin
  OnView := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;


{ TAtlasTestsExplorerWindowAccess }

procedure TAtlasTestsExplorerWindowAccess.Prepare;
begin
  TAtlasIdeTestsExplorerWindow.Prepare;
end;

procedure TAtlasTestsExplorerWindowAccess.Release;
begin
  TAtlasIdeTestsExplorerWindow.Release;
end;

function TAtlasTestsExplorerWindowAccess.Show: IAtlasTestsExplorerView;
begin
  Result := TAtlasIdeTestsExplorerWindow.Show;
end;

function TAtlasTestsExplorerWindowAccess.View: IAtlasTestsExplorerView;
begin
  Result := TAtlasIdeTestsExplorerWindow.ExistingFrame;
end;

function TAtlasTestsExplorerWindowAccess.Visible: Boolean;
begin
  Result := TAtlasIdeTestsExplorerWindow.Visible;
end;

procedure TAtlasTestsExplorerWindowAccess.Hide;
begin
  TAtlasIdeTestsExplorerWindow.Hide;
end;

procedure TAtlasTestsExplorerWindowAccess.ApplyTheme;
begin
  TAtlasIdeTestsExplorerWindow.ApplyTheme;
end;

procedure TAtlasTestsExplorerWindowAccess.SetOnView(const AOnView: TProc<IAtlasTestsExplorerView>);
begin
  TAtlasIdeTestsExplorerWindow.OnView := AOnView;
end;

end.
