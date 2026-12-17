/// <summary>Andockbares Fenster „Atlas-Prüfung“ in der IDE.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Prüfung“ (#909): verankerbar wie das
/// Lesezeichen-Fenster (#622) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasProblemsFrame, IDE-Thema, Atlas-Symbol (#751) im Fenstertitel.
/// Die IDE speichert Lage und Andockung im Desktop; beim Speichern des
/// Desktops meldet OnSave, damit die Spalten in problems.window.columns
/// landen. OnFrame meldet einen neuen Frame, damit TAtlasIdeProblems ihn
/// verdrahtet und füllt.
/// F1 (#1886): mit gewähltem Atlas-Befund die Seite seiner Regel, sonst die Seite des Fensters.</remarks>
unit Atlas.IDE.Base.Platform.Problems.Window;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Base.Platform.Problems.Frame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeProblemsWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeProblems.</summary>
    OnFrame: TProc<TAtlasProblemsFrame>;
    /// <summary>Die IDE speichert den Desktop: Spalten des Frames sichern.</summary>
    OnSave: TProc;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasProblemsFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasProblemsFrame; static;
    /// <summary>True, wenn das Fenster zu sehen ist.</summary>
    class function Visible: Boolean; static;
    /// <summary>Blendet das Fenster aus, falls angelegt.</summary>
    class procedure Hide; static;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    class procedure DockTo(ASide: TAtlasActivitySide); static;
    /// <summary>Übernimmt die Farben des IDE-Themas in den Inhalt.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).</summary>
    class procedure Prepare; static;
    /// <summary>Meldet das Fenster ab und gibt es frei, falls die IDE es nicht schon zerstört hat.</summary>
    class procedure Release; static;
    /// <summary>Regel des ersten markierten Atlas-Befunds (#1886); False ohne Fenster oder ohne solchen Befund
    /// (Compilermeldungen haben keine Regelseite). Die Shell meldet sie als F1 des Fensters an.</summary>
    class function SelectedRule(out ARule: string): Boolean; static;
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
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Images.Symbol,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Problems.Findings,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TProblemsDock = class(TInterfacedObject, INTACustomDockableForm)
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

{ TProblemsDock }

function TProblemsDock.GetCaption: string;
begin
  Result := TAtlasStrings.Text(TAtlasTextId.ProblemsWindowCaption);
end;

function TProblemsDock.GetIdentifier: string;
begin
  Result := 'AtlasProblems';
end;

function TProblemsDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasProblemsFrame;
end;

procedure TProblemsDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasProblemsFrame;
begin
  if not (AFrame is TAtlasProblemsFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasProblemsFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(TAtlasIdeProblemsWindow.OnFrame) then
  begin
    TAtlasIdeProblemsWindow.OnFrame(mFrame);
  end;
end;

function TProblemsDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TProblemsDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TProblemsDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TProblemsDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TProblemsDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TProblemsDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TProblemsDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
  if Assigned(TAtlasIdeProblemsWindow.OnSave) then
  begin
    TAtlasIdeProblemsWindow.OnSave();
  end;
end;

procedure TProblemsDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TProblemsDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TProblemsDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TProblemsDock.Create, True);
  end;
end;

{ TAtlasIdeProblemsWindow }

class function TAtlasIdeProblemsWindow.Show: TAtlasProblemsFrame;
begin
  EnsureHost;
  Host.Present;
  Result := ExistingFrame;
end;

class function TAtlasIdeProblemsWindow.ExistingFrame: TAtlasProblemsFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasProblemsFrame) then
  begin
    Result := TAtlasProblemsFrame(Host.Frame);
  end;
end;

class function TAtlasIdeProblemsWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeProblemsWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeProblemsWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasIdeDockWindow.DockToSide(Host, ASide);
end;

class procedure TAtlasIdeProblemsWindow.ApplyTheme;
var
  mFrame: TAtlasProblemsFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeProblemsWindow.Prepare;
begin
  EnsureHost;
end;

class procedure TAtlasIdeProblemsWindow.Release;
begin
  OnFrame := nil;
  OnSave := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

class function TAtlasIdeProblemsWindow.SelectedRule(out ARule: string): Boolean;
var
  mFinding: TAtlasFinding;
begin
  Result := False;
  ARule := '';
  if (Host = nil) or not (Host.Frame is TAtlasProblemsFrame) then
  begin
    Exit;
  end;
  for mFinding in TAtlasProblemsFrame(Host.Frame).SelectedFindings do
  begin
    if (mFinding.Problem.Source <> TAtlasProblem.cCompilerSource) and (mFinding.Rule <> '') then
    begin
      ARule := mFinding.Rule;
      Exit(True);
    end;
  end;
end;

end.
