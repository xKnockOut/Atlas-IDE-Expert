/// <summary>Andockbares Fenster „Unit-Beziehungen“ mit TAtlasUnitRelationsFrame, IDE-Thema und Atlas-Symbol.</summary>
/// <remarks>
/// Andockbares Fenster „Unit-Beziehungen“ (#593): verankerbar wie das Fenster
/// „Atlas-Architektur“ (#1118) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasUnitRelationsFrame, IDE-Thema, Atlas-Symbol (#751) im Fenstertitel.
/// OnFrame meldet einen neuen Frame, damit TAtlasIdeUnitRelations ihn
/// verdrahtet und füllt. Vorgabeplatz ist rechts: Beim allerersten Anlegen
/// dockt das Fenster als Reiter neben der Projektverwaltung an (Entscheidung in
/// TAtlasIdeDockWindow.PresentBesideProjectManager, gemerkt in UnitRelationsWindowPlaced); danach
/// stellt die IDE die Lage aus ihrem Desktop wieder her.</remarks>
unit Atlas.IDE.Analysis.UnitRelations.Hosting.Window;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Frame;

type
  TAtlasIdeUnitRelationsWindow = class
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasUnitRelationsFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasUnitRelationsFrame; static;
    /// <summary>True, wenn das Fenster angelegt und sichtbar ist.</summary>
    class function Visible: Boolean; static;
    /// <summary>Versteckt das Fenster, falls es angelegt ist.</summary>
    class procedure Hide; static;
    /// <summary>Wendet das IDE-Thema auf den Frame an und erneuert das Symbol im Fenstertitel.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879). AOnFrame bekommt jeden neuen Frame, bis Release.</summary>
    class procedure Prepare(const AOnFrame: TProc<TAtlasUnitRelationsFrame>); static;
    /// <summary>Löst OnFrame und gibt das Fenster frei.</summary>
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
  Atlas.IDE.Analysis.UnitRelations.Hosting.Settings,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Texts,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TUnitRelationsDock = class(TInterfacedObject, INTACustomDockableForm)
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
  // Verdrahtet einen neuen Frame; gilt von Prepare bis Release.
  OnFrame: TProc<TAtlasUnitRelationsFrame>;

procedure Theme(AFrame: TCustomFrame);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
end;

{ TUnitRelationsDock }

function TUnitRelationsDock.GetCaption: string;
begin
  Result := TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.UnitRelationsCaption);
end;

function TUnitRelationsDock.GetIdentifier: string;
begin
  Result := 'AtlasUnitRelations';
end;

function TUnitRelationsDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasUnitRelationsFrame;
end;

procedure TUnitRelationsDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasUnitRelationsFrame;
begin
  if not (AFrame is TAtlasUnitRelationsFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasUnitRelationsFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(OnFrame) then
  begin
    OnFrame(mFrame);
  end;
end;

function TUnitRelationsDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TUnitRelationsDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TUnitRelationsDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TUnitRelationsDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TUnitRelationsDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TUnitRelationsDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TUnitRelationsDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TUnitRelationsDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TUnitRelationsDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TUnitRelationsDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TUnitRelationsDock.Create, True);
  end;
end;

{ TAtlasIdeUnitRelationsWindow }

class function TAtlasIdeUnitRelationsWindow.Show: TAtlasUnitRelationsFrame;
var
  mNext: TAtlasUnitRelationsValues;
begin
  // Lebt die Form noch (X versteckt nur), wird sie samt Gastgebern gezeigt; sonst neu angelegt.
  EnsureHost;
  if Host.PresentBesideProjectManager(TAtlasUnitRelationsSettings.Stored.UnitRelationsWindowPlaced) then
  begin
    mNext := TAtlasUnitRelationsSettings.Stored;
    mNext.UnitRelationsWindowPlaced := True;
    TAtlasUnitRelationsSettings.Update(mNext);
  end;
  Result := ExistingFrame;
end;

class function TAtlasIdeUnitRelationsWindow.ExistingFrame: TAtlasUnitRelationsFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasUnitRelationsFrame) then
  begin
    Result := TAtlasUnitRelationsFrame(Host.Frame);
  end;
end;

class function TAtlasIdeUnitRelationsWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeUnitRelationsWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeUnitRelationsWindow.ApplyTheme;
var
  mFrame: TAtlasUnitRelationsFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeUnitRelationsWindow.Prepare(const AOnFrame: TProc<TAtlasUnitRelationsFrame>);
begin
  OnFrame := AOnFrame;
  EnsureHost;
end;

class procedure TAtlasIdeUnitRelationsWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
