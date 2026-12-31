/// <summary>Andockbares Seitenfenster „Lesezeichen“ mit TAtlasBookmarksFrame, IDE-Thema und Atlas-Symbol.</summary>
/// <remarks>
/// Andockbares Seitenfenster „Lesezeichen“ (#622): verankerbar wie das
/// Diagnosefenster (#479) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasBookmarksFrame, IDE-Thema, Atlas-Symbol (#751) im Fenstertitel.
/// AOnFrame meldet einen neuen Frame, damit TAtlasMarksIde ihn verdrahtet
/// und füllt.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.Window;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Bookmarks.Marks.Hosting.Frame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeBookmarksWindow = class
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasBookmarksFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasBookmarksFrame; static;
    /// <summary>True, wenn das Fenster angelegt und sichtbar ist.</summary>
    class function Visible: Boolean; static;
    /// <summary>Versteckt das Fenster, falls es angelegt ist.</summary>
    class procedure Hide; static;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    class procedure DockTo(ASide: TAtlasActivitySide); static;
    /// <summary>Wendet das IDE-Thema auf den Frame an und erneuert das Symbol im Fenstertitel.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).
    /// AOnFrame bekommt jeden neuen Frame, bis Release.</summary>
    class procedure Prepare(const AOnFrame: TProc<TAtlasBookmarksFrame>); static;
    /// <summary>Löst AOnFrame und gibt das Fenster frei.</summary>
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
  Atlas.IDE.Bookmarks.Marks.Hosting.Texts,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TBookmarksDock = class(TInterfacedObject, INTACustomDockableForm)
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
  // Bekommt jeden neuen Frame; nil vor Prepare und nach Release.
  GOnFrame: TProc<TAtlasBookmarksFrame>;

procedure Theme(AFrame: TCustomFrame);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
end;

{ TBookmarksDock }

function TBookmarksDock.GetCaption: string;
begin
  Result := TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksCaption);
end;

function TBookmarksDock.GetIdentifier: string;
begin
  Result := 'AtlasBookmarks';
end;

function TBookmarksDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasBookmarksFrame;
end;

procedure TBookmarksDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasBookmarksFrame;
begin
  if not (AFrame is TAtlasBookmarksFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasBookmarksFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(GOnFrame) then
  begin
    GOnFrame(mFrame);
  end;
end;

function TBookmarksDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TBookmarksDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TBookmarksDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TBookmarksDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TBookmarksDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TBookmarksDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TBookmarksDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TBookmarksDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TBookmarksDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TBookmarksDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TBookmarksDock.Create, True);
  end;
end;

{ TAtlasIdeBookmarksWindow }

class function TAtlasIdeBookmarksWindow.Show: TAtlasBookmarksFrame;
begin
  EnsureHost;
  Host.Present;
  Result := ExistingFrame;
end;

class function TAtlasIdeBookmarksWindow.ExistingFrame: TAtlasBookmarksFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasBookmarksFrame) then
  begin
    Result := TAtlasBookmarksFrame(Host.Frame);
  end;
end;

class function TAtlasIdeBookmarksWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeBookmarksWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeBookmarksWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasIdeDockWindow.DockToSide(Host, ASide);
end;

class procedure TAtlasIdeBookmarksWindow.ApplyTheme;
var
  mFrame: TAtlasBookmarksFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeBookmarksWindow.Prepare(const AOnFrame: TProc<TAtlasBookmarksFrame>);
begin
  GOnFrame := AOnFrame;
  EnsureHost;
end;

class procedure TAtlasIdeBookmarksWindow.Release;
begin
  GOnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
