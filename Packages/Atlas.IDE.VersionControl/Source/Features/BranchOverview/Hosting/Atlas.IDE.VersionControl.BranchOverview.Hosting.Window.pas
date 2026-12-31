/// <summary>Andockbares Fenster „Atlas-Branches“ mit TAtlasBranchOverviewFrame, IDE-Thema und Atlas-Symbol.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Branches“ (#2586), wie die übrigen Fenster von Atlas über TAtlasIdeDockWindow. AOnFrame
/// meldet einen neuen Frame, damit der Ablauf (Hosting.Flow) ihn verdrahtet und füllt. Beim allerersten Anlegen dockt
/// das Fenster als Reiter neben der Projektverwaltung an, gemerkt in BranchesWindowPlaced; danach stellt die IDE die
/// Lage aus ihrem Desktop wieder her.</remarks>
unit Atlas.IDE.VersionControl.BranchOverview.Hosting.Window;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Frame;

type
  TAtlasIdeBranchesWindow = class
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasBranchOverviewFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasBranchOverviewFrame; static;
    /// <summary>True, wenn das Fenster angelegt und sichtbar ist.</summary>
    class function Visible: Boolean; static;
    /// <summary>Versteckt das Fenster, falls es angelegt ist.</summary>
    class procedure Hide; static;
    /// <summary>Wendet das IDE-Thema auf den Frame an und erneuert das Symbol im Fenstertitel.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).
    /// AOnFrame bekommt jeden neuen Frame, bis Release.</summary>
    class procedure Prepare(const AOnFrame: TProc<TAtlasBranchOverviewFrame>); static;
    /// <summary>Löst AOnFrame und gibt das Fenster frei.</summary>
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
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Settings,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Texts,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TBranchesDock = class(TInterfacedObject, INTACustomDockableForm)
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
  GOnFrame: TProc<TAtlasBranchOverviewFrame>;

procedure Theme(AFrame: TCustomFrame);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
end;

{ TBranchesDock }

function TBranchesDock.GetCaption: string;
begin
  Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.Caption);
end;

function TBranchesDock.GetIdentifier: string;
begin
  Result := 'AtlasBranches';
end;

function TBranchesDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasBranchOverviewFrame;
end;

procedure TBranchesDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasBranchOverviewFrame;
begin
  if not (AFrame is TAtlasBranchOverviewFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasBranchOverviewFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(GOnFrame) then
  begin
    GOnFrame(mFrame);
  end;
end;

function TBranchesDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TBranchesDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TBranchesDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TBranchesDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TBranchesDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TBranchesDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TBranchesDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TBranchesDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TBranchesDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TBranchesDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TBranchesDock.Create, True);
  end;
end;

{ TAtlasIdeBranchesWindow }

class function TAtlasIdeBranchesWindow.Show: TAtlasBranchOverviewFrame;
var
  mNext: TAtlasBranchOverviewValues;
begin
  // Lebt die Form noch (X versteckt nur), wird sie samt Gastgebern gezeigt; sonst neu angelegt.
  EnsureHost;
  if Host.PresentBesideProjectManager(TAtlasBranchOverviewSettings.Stored.BranchesWindowPlaced) then
  begin
    mNext := TAtlasBranchOverviewSettings.Stored;
    mNext.BranchesWindowPlaced := True;
    TAtlasBranchOverviewSettings.Update(mNext);
  end;
  Result := ExistingFrame;
end;

class function TAtlasIdeBranchesWindow.ExistingFrame: TAtlasBranchOverviewFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasBranchOverviewFrame) then
  begin
    Result := TAtlasBranchOverviewFrame(Host.Frame);
  end;
end;

class function TAtlasIdeBranchesWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeBranchesWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeBranchesWindow.ApplyTheme;
var
  mFrame: TAtlasBranchOverviewFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeBranchesWindow.Prepare(const AOnFrame: TProc<TAtlasBranchOverviewFrame>);
begin
  GOnFrame := AOnFrame;
  EnsureHost;
end;

class procedure TAtlasIdeBranchesWindow.Release;
begin
  GOnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
