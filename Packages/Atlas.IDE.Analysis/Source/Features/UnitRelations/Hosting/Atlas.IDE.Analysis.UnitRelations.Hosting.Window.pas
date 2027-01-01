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
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Frame;

type
  TAtlasIdeUnitRelationsWindow = class
  private
    /// <summary>Verwaltet Form, Frame und Anmeldung bei der IDE (#879).</summary>
    FHost: TAtlasIdeDockWindow;
    /// <summary>Anmeldung bei der IDE zu FHost; der Destruktor löst sie vom Besitzer.</summary>
    FDock: IInterface;
    /// <summary>Verdrahtet einen neuen Frame.</summary>
    FOnFrame: TProc<TAtlasUnitRelationsFrame>;
    /// <summary>Legt das Dockfenster beim ersten Bedarf an.</summary>
    procedure EnsureHost;
  public
    /// <summary>Noch ohne Fenster; AOnFrame bekommt jeden neuen Frame.</summary>
    constructor Create(const AOnFrame: TProc<TAtlasUnitRelationsFrame>);
    /// <summary>Meldet ab und gibt das Fenster frei.</summary>
    destructor Destroy; override;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: TAtlasUnitRelationsFrame;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasUnitRelationsFrame;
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
  Atlas.IDE.Analysis.UnitRelations.Hosting.Settings,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Texts,
  Atlas.Vcl.Images.Symbol;

type
  TUnitRelationsDock = class(TInterfacedObject, INTACustomDockableForm)
  private
    FOwner: TAtlasIdeUnitRelationsWindow;
  public
    /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
    constructor Create(AOwner: TAtlasIdeUnitRelationsWindow);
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

{ TUnitRelationsDock }

constructor TUnitRelationsDock.Create(AOwner: TAtlasIdeUnitRelationsWindow);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TUnitRelationsDock.Detach;
begin
  FOwner := nil;
end;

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
  if (FOwner = nil) or not (AFrame is TAtlasUnitRelationsFrame) then
  begin
    Exit;
  end;
  if FOwner.FHost <> nil then
  begin
    FOwner.FHost.FrameCreated(AFrame);
  end;
  mFrame := TAtlasUnitRelationsFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(FOwner.FHost);
  Theme(mFrame);
  if Assigned(FOwner.FOnFrame) then
  begin
    FOwner.FOnFrame(mFrame);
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

{ TAtlasIdeUnitRelationsWindow }

constructor TAtlasIdeUnitRelationsWindow.Create(const AOnFrame: TProc<TAtlasUnitRelationsFrame>);
begin
  inherited Create;
  FOnFrame := AOnFrame;
end;

destructor TAtlasIdeUnitRelationsWindow.Destroy;
begin
  FOnFrame := nil;
  if FDock <> nil then
  begin
    (FDock as TUnitRelationsDock).Detach;
  end;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FHost);
  FDock := nil;
  inherited Destroy;
end;

procedure TAtlasIdeUnitRelationsWindow.EnsureHost;
var
  mDock: TUnitRelationsDock;
begin
  if FHost = nil then
  begin
    mDock := TUnitRelationsDock.Create(Self);
    FDock := mDock;
    FHost := TAtlasIdeDockWindow.Create(mDock, True);
  end;
end;

function TAtlasIdeUnitRelationsWindow.Show: TAtlasUnitRelationsFrame;
var
  mNext: TAtlasUnitRelationsValues;
begin
  // Lebt die Form noch (X versteckt nur), wird sie samt Gastgebern gezeigt; sonst neu angelegt.
  EnsureHost;
  if FHost.PresentBesideProjectManager(TAtlasUnitRelationsSettings.Stored.UnitRelationsWindowPlaced) then
  begin
    mNext := TAtlasUnitRelationsSettings.Stored;
    mNext.UnitRelationsWindowPlaced := True;
    TAtlasUnitRelationsSettings.Update(mNext);
  end;
  Result := ExistingFrame;
end;

function TAtlasIdeUnitRelationsWindow.ExistingFrame: TAtlasUnitRelationsFrame;
begin
  Result := nil;
  if (FHost <> nil) and (FHost.Frame is TAtlasUnitRelationsFrame) then
  begin
    Result := TAtlasUnitRelationsFrame(FHost.Frame);
  end;
end;

function TAtlasIdeUnitRelationsWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(FHost);
end;

procedure TAtlasIdeUnitRelationsWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(FHost);
end;

procedure TAtlasIdeUnitRelationsWindow.ApplyTheme;
var
  mFrame: TAtlasUnitRelationsFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(FHost);
end;

procedure TAtlasIdeUnitRelationsWindow.Prepare;
begin
  EnsureHost;
end;

end.
