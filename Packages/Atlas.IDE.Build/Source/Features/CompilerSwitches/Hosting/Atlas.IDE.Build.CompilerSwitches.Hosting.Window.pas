/// <summary>Andockbares Seitenfenster „Compiler-Schalter“ mit TAtlasBuildSwitchesFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Seitenfenster „Compiler-Schalter“ (#558): verankerbar wie die
/// Lesezeichen (#622) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasBuildSwitchesFrame, IDE-Thema, Atlas-Symbol (#751) im Fenstertitel.
/// AOnFrame meldet einen neuen Frame, damit TAtlasIdeCompilerSwitches ihn
/// verdrahtet und füllt.</remarks>
unit Atlas.IDE.Build.CompilerSwitches.Hosting.Window;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Build.CompilerSwitches.Hosting.Frame;

type
  TAtlasIdeBuildSwitchesWindow = class
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasBuildSwitchesFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasBuildSwitchesFrame; static;
    /// <summary>Ist das Fenster gezeigt?</summary>
    class function Visible: Boolean; static;
    /// <summary>Blendet das Fenster aus, wenn es eines gibt.</summary>
    class procedure Hide; static;
    /// <summary>Wendet das IDE-Thema auf den Frame an, wenn es einen gibt.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert
    /// und wiederherstellt (#879).
    /// AOnFrame bekommt jeden neuen Frame, bis Release.</summary>
    class procedure Prepare(const AOnFrame: TProc<TAtlasBuildSwitchesFrame>); static;
    /// <summary>Vergisst AOnFrame und gibt das Fenster frei.</summary>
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
  Atlas.IDE.Build.CompilerSwitches.Hosting.Texts,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TSwitchesDock = class(TInterfacedObject, INTACustomDockableForm)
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
  GOnFrame: TProc<TAtlasBuildSwitchesFrame>;

procedure Theme(AFrame: TCustomFrame);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
end;

{ TSwitchesDock }

function TSwitchesDock.GetCaption: string;
begin
  Result := TAtlasCompilerSwitchesTexts.Text(TAtlasCompilerSwitchesTextId.Caption);
end;

function TSwitchesDock.GetIdentifier: string;
begin
  Result := 'AtlasCompilerSwitches';
end;

function TSwitchesDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasBuildSwitchesFrame;
end;

procedure TSwitchesDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasBuildSwitchesFrame;
begin
  if not (AFrame is TAtlasBuildSwitchesFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasBuildSwitchesFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(GOnFrame) then
  begin
    GOnFrame(mFrame);
  end;
end;

function TSwitchesDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TSwitchesDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TSwitchesDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TSwitchesDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TSwitchesDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TSwitchesDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TSwitchesDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TSwitchesDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TSwitchesDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TSwitchesDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TSwitchesDock.Create, True);
  end;
end;

{ TAtlasIdeBuildSwitchesWindow }

class function TAtlasIdeBuildSwitchesWindow.Show: TAtlasBuildSwitchesFrame;
begin
  EnsureHost;
  Host.Present;
  Result := ExistingFrame;
end;

class function TAtlasIdeBuildSwitchesWindow.ExistingFrame: TAtlasBuildSwitchesFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasBuildSwitchesFrame) then
  begin
    Result := TAtlasBuildSwitchesFrame(Host.Frame);
  end;
end;

class function TAtlasIdeBuildSwitchesWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeBuildSwitchesWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeBuildSwitchesWindow.ApplyTheme;
var
  mFrame: TAtlasBuildSwitchesFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeBuildSwitchesWindow.Prepare(const AOnFrame: TProc<TAtlasBuildSwitchesFrame>);
begin
  GOnFrame := AOnFrame;
  EnsureHost;
end;

class procedure TAtlasIdeBuildSwitchesWindow.Release;
begin
  GOnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
