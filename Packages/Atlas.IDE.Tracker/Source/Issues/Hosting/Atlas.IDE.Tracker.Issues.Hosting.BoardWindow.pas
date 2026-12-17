/// <summary>Andockbares Fenster „Atlas-Board“ in der IDE.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Board“ (#1272): verankerbar wie „Atlas-Issue“
/// (#1264) über INTAServices.CreateDockableForm, Inhalt TAtlasBoardFrame,
/// IDE-Thema, Atlas-Symbol (#751) im Fenstertitel; die IDE speichert es im
/// Desktop (#879). OnFrame meldet einen neuen Frame, damit TAtlasIdeBoard ihn
/// verdrahtet und füllt.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.BoardWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Hosting.BoardFrame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeBoardWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeBoard.</summary>
    OnFrame: TProc<TAtlasBoardFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasBoardFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasBoardFrame; static;
    /// <summary>Ist das Fenster sichtbar?</summary>
    class function Visible: Boolean; static;
    /// <summary>Fenster ausblenden, sofern vorhanden.</summary>
    class procedure Hide; static;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    class procedure DockTo(ASide: TAtlasActivitySide); static;
    /// <summary>Thema der IDE auf den Inhalt anwenden.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).</summary>
    class procedure Prepare; static;
    /// <summary>Fenster abmelden und freigeben, sofern die IDE es nicht schon zerstört hat.</summary>
    class procedure Release; static;
  end;

  /// <summary>Das Fenster als IAtlasBoardWindow für die Steuerung; die Shell legt es an.</summary>
  TAtlasBoardWindowView = class(TInterfacedObject, IAtlasBoardWindow)
  public
    /// <inheritdoc/>
    procedure SetOnView(const AEvent: TAtlasBoardViewCreated);
    /// <inheritdoc/>
    function Show: IAtlasBoardView;
    /// <inheritdoc/>
    function View: IAtlasBoardView;
    /// <inheritdoc/>
    function Visible: Boolean;
    /// <inheritdoc/>
    procedure Hide;
    /// <inheritdoc/>
    procedure ApplyTheme;
    /// <inheritdoc/>
    procedure Prepare;
    /// <inheritdoc/>
    procedure Release;
    /// <inheritdoc/>
    function AskMove(const AKey, AColumn: string; out AComment: string; out ADontAsk: Boolean): Boolean;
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
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.MoveDialog,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TBoardDock = class(TInterfacedObject, INTACustomDockableForm)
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

{ TBoardDock }

function TBoardDock.GetCaption: string;
begin
  Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardCaption);
end;

function TBoardDock.GetIdentifier: string;
begin
  Result := 'AtlasBoard';
end;

function TBoardDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasBoardFrame;
end;

procedure TBoardDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasBoardFrame;
begin
  if not (AFrame is TAtlasBoardFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasBoardFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(TAtlasIdeBoardWindow.OnFrame) then
  begin
    TAtlasIdeBoardWindow.OnFrame(mFrame);
  end;
end;

function TBoardDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TBoardDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TBoardDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TBoardDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TBoardDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TBoardDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TBoardDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TBoardDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TBoardDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TBoardDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TBoardDock.Create, True);
  end;
end;

{ TAtlasIdeBoardWindow }

class function TAtlasIdeBoardWindow.Show: TAtlasBoardFrame;
begin
  EnsureHost;
  Host.Present;
  Result := ExistingFrame;
end;

class function TAtlasIdeBoardWindow.ExistingFrame: TAtlasBoardFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasBoardFrame) then
  begin
    Result := TAtlasBoardFrame(Host.Frame);
  end;
end;

class function TAtlasIdeBoardWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeBoardWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeBoardWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasIdeDockWindow.DockToSide(Host, ASide);
end;

class procedure TAtlasIdeBoardWindow.ApplyTheme;
var
  mFrame: TAtlasBoardFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeBoardWindow.Prepare;
begin
  EnsureHost;
end;

class procedure TAtlasIdeBoardWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

{ TAtlasBoardWindowView }

/// <summary>Meldet einen neuen Frame als Ansicht an AEvent.</summary>
function FrameEvent(const AEvent: TAtlasBoardViewCreated): TProc<TAtlasBoardFrame>;
begin
  Result := nil;
  if not Assigned(AEvent) then
  begin
    Exit;
  end;
  Result :=
    procedure(AFrame: TAtlasBoardFrame)
    begin
      AEvent(AFrame);
    end;
end;

procedure TAtlasBoardWindowView.SetOnView(const AEvent: TAtlasBoardViewCreated);
begin
  TAtlasIdeBoardWindow.OnFrame := FrameEvent(AEvent);
end;

function TAtlasBoardWindowView.Show: IAtlasBoardView;
begin
  Result := TAtlasIdeBoardWindow.Show;
end;

function TAtlasBoardWindowView.View: IAtlasBoardView;
begin
  Result := TAtlasIdeBoardWindow.ExistingFrame;
end;

function TAtlasBoardWindowView.Visible: Boolean;
begin
  Result := TAtlasIdeBoardWindow.Visible;
end;

procedure TAtlasBoardWindowView.Hide;
begin
  TAtlasIdeBoardWindow.Hide;
end;

procedure TAtlasBoardWindowView.ApplyTheme;
begin
  TAtlasIdeBoardWindow.ApplyTheme;
end;

procedure TAtlasBoardWindowView.Prepare;
begin
  TAtlasIdeBoardWindow.Prepare;
end;

procedure TAtlasBoardWindowView.Release;
begin
  TAtlasIdeBoardWindow.Release;
end;

function TAtlasBoardWindowView.AskMove(const AKey, AColumn: string; out AComment: string;
  out ADontAsk: Boolean): Boolean;
begin
  Result := TAtlasBoardMoveDialog.Execute(AKey, AColumn, AComment, ADontAsk);
end;

end.
