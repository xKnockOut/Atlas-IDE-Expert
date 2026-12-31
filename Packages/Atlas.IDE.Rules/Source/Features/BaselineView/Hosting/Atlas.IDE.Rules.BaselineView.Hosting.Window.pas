/// <summary>Andockbares Fenster „Atlas-Baseline“ mit Inhalt TAtlasBaselineFrame.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Baseline“ (#2606): verankerbar wie die Lesezeichen (#622) über
/// INTAServices.CreateDockableForm, Inhalt TAtlasBaselineFrame, IDE-Thema, Atlas-Symbol (#751) im Fenstertitel. Show
/// legt das Fenster bei Bedarf an und reicht ihm die Auswertung; wo es liegt, merkt sich der Desktop der IDE. Prepare
/// meldet es früh bei der IDE an, damit der Desktop es speichert und wiederherstellt (#879).</remarks>
unit Atlas.IDE.Rules.BaselineView.Hosting.Window;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Rules.BaselineView.Contract,
  Atlas.IDE.Rules.BaselineView.Hosting.Frame;

type
  TAtlasIdeBaselineWindow = class
  private class var
    /// <summary>Auswertung, die auf den Frame wartet (das Fenster entsteht erst mit dem ersten Show).</summary>
    FPending: TAtlasBaselineSession;
    FHasPending: Boolean;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen) und ASession darin zeigen; False, wenn die IDE keine andockbaren
    /// Fenster anbietet.</summary>
    class function Show(const ASession: TAtlasBaselineSession): Boolean; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasBaselineFrame; static;
    /// <summary>Ist das Fenster gezeigt?</summary>
    class function Visible: Boolean; static;
    /// <summary>Fenster verbergen, falls es eines gibt.</summary>
    class procedure Hide; static;
    /// <summary>IDE-Thema an Inhalt und Symbol des Fensters geben.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).</summary>
    class procedure Prepare; static;
    /// <summary>Wartende Auswertung verwerfen, Fenster abmelden und freigeben.</summary>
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
  DesignIntf,
  ToolsAPI,
  Atlas.IDE.Rules.BaselineView.Hosting.Texts,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TBaselineDock = class(TInterfacedObject, INTACustomDockableForm)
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

{ TBaselineDock }

function TBaselineDock.GetCaption: string;
begin
  Result := TAtlasBaselineWindowStrings.Text(TAtlasBaselineWindowTextId.Caption);
end;

function TBaselineDock.GetIdentifier: string;
begin
  Result := 'AtlasBaseline';
end;

function TBaselineDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasBaselineFrame;
end;

procedure TBaselineDock.FrameCreated(AFrame: TCustomFrame);
begin
  if not (AFrame is TAtlasBaselineFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(AFrame);
  // Die Auswertung, die das Fenster angefordert hat, bevor es da war.
  if TAtlasIdeBaselineWindow.FHasPending then
  begin
    TAtlasIdeBaselineWindow.FHasPending := False;
    TAtlasBaselineFrame(AFrame).ShowSession(TAtlasIdeBaselineWindow.FPending);
    TAtlasIdeBaselineWindow.FPending := Default(TAtlasBaselineSession);
  end;
end;

function TBaselineDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TBaselineDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TBaselineDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TBaselineDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TBaselineDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TBaselineDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TBaselineDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TBaselineDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TBaselineDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TBaselineDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TBaselineDock.Create, True);
  end;
end;

{ TAtlasIdeBaselineWindow }

class function TAtlasIdeBaselineWindow.Show(const ASession: TAtlasBaselineSession): Boolean;
var
  mFrame: TAtlasBaselineFrame;
begin
  // Lebt die Form noch (X versteckt nur), wird sie samt Gastgebern gezeigt; sonst neu angelegt.
  EnsureHost;
  FPending := ASession;
  FHasPending := True;
  Host.Present;
  mFrame := ExistingFrame;
  Result := mFrame <> nil;
  if Result then
  begin
    // Der Frame ist schon da (das Fenster lebte oder FrameCreated hat die Auswertung übernommen).
    if FHasPending then
    begin
      FHasPending := False;
      mFrame.ShowSession(ASession);
    end;
    FPending := Default(TAtlasBaselineSession);
  end;
end;

class function TAtlasIdeBaselineWindow.ExistingFrame: TAtlasBaselineFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasBaselineFrame) then
  begin
    Result := TAtlasBaselineFrame(Host.Frame);
  end;
end;

class function TAtlasIdeBaselineWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeBaselineWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeBaselineWindow.ApplyTheme;
var
  mFrame: TAtlasBaselineFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeBaselineWindow.Prepare;
begin
  EnsureHost;
end;

class procedure TAtlasIdeBaselineWindow.Release;
begin
  FHasPending := False;
  FPending := Default(TAtlasBaselineSession);
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
