/// <summary>Andockbares Fenster „Atlas-Struktur“ für die IDE.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Struktur“ (#609) für die IDE
/// (INTACustomDockableForm): Titel, Kennung, Frame-Klasse; der neue Frame geht
/// an OnFrame und bekommt das Thema der IDE. Menüs, Werkzeugleiste und
/// Desktop-Zustand bleiben leer. NewHost meldet es über TAtlasIdeDockWindow
/// im Desktop an (angedockt behält es so seinen Platz). Eigene Unit, damit
/// Atlas.IDE.Designer.Forms.Hosting.Structure nur den Ablauf des Fensters trägt.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.StructureDock;

interface

uses
  System.SysUtils,
  System.Classes,
  System.IniFiles,
  System.Actions,
  Vcl.ActnList,
  Vcl.ImgList,
  Vcl.ComCtrls,
  Vcl.Menus,
  Vcl.Forms,
  ToolsAPI,
  DesignIntf,
  Atlas.ToolsApi.Windows.DockWindow;

type
  /// <summary>Beschreibung des Fensters für TAtlasIdeDockWindow; OnFrame: der Frame ist angelegt.</summary>
  TAtlasStructureDock = class(TInterfacedObject, INTACustomDockableForm)
  private
    FOnFrame: TProc<TCustomFrame>;
  public
    /// <summary>Titel des Fensters.</summary>
    function GetCaption: string;
    /// <summary>Kennung des Fensters für den Desktop der IDE.</summary>
    function GetIdentifier: string;
    /// <summary>Klasse des Frames im Fenster.</summary>
    function GetFrameClass: TCustomFrameClass;
    /// <summary>Meldet den neuen Frame AFrame an OnFrame und übernimmt die Farben der IDE.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
    /// <summary>Keine Aktionen im Menü; liefert nil.</summary>
    function GetMenuActionList: TCustomActionList;
    /// <summary>Keine Bilder im Menü; liefert nil.</summary>
    function GetMenuImageList: TCustomImageList;
    /// <summary>Ohne Wirkung.</summary>
    procedure CustomizePopupMenu(PopupMenu: TPopupMenu);
    /// <summary>Keine Aktionen in der Werkzeugleiste; liefert nil.</summary>
    function GetToolbarActionList: TCustomActionList;
    /// <summary>Keine Bilder in der Werkzeugleiste; liefert nil.</summary>
    function GetToolbarImageList: TCustomImageList;
    /// <summary>Ohne Wirkung.</summary>
    procedure CustomizeToolBar(ToolBar: TToolBar);
    /// <summary>Ohne Wirkung.</summary>
    procedure SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
    /// <summary>Ohne Wirkung.</summary>
    procedure LoadWindowState(Desktop: TCustomIniFile; const Section: string);
    /// <summary>Kein Bearbeitungszustand; liefert eine leere Menge.</summary>
    function GetEditState: TEditState;
    /// <summary>Keine Bearbeitungsaktionen; liefert False.</summary>
    function EditAction(Action: TEditAction): Boolean;
    /// <summary>Wird mit dem neuen Frame gerufen.</summary>
    property OnFrame: TProc<TCustomFrame> read FOnFrame write FOnFrame;
    /// <summary>Fenster bei der IDE anmelden (Desktop), noch ohne es anzulegen; AOnFrame: neuer Frame.</summary>
    class function NewHost(const AOnFrame: TProc<TCustomFrame>): TAtlasIdeDockWindow; static;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.Hosting.StructureFrame,
  Atlas.IDE.Designer.Forms.Hosting.ViewTexts;

{ TAtlasStructureDock }

class function TAtlasStructureDock.NewHost(const AOnFrame: TProc<TCustomFrame>): TAtlasIdeDockWindow;
var
  mDock: TAtlasStructureDock;
begin
  mDock := TAtlasStructureDock.Create;
  mDock.OnFrame := AOnFrame;
  Result := TAtlasIdeDockWindow.Create(mDock, True);
end;

function TAtlasStructureDock.GetCaption: string;
begin
  Result := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StCaption);
end;

function TAtlasStructureDock.GetIdentifier: string;
begin
  Result := 'AtlasStructure';
end;

function TAtlasStructureDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasStructureFrame;
end;

procedure TAtlasStructureDock.FrameCreated(AFrame: TCustomFrame);
begin
  if Assigned(FOnFrame) then
  begin
    FOnFrame(AFrame);
  end;
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
end;

function TAtlasStructureDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TAtlasStructureDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TAtlasStructureDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TAtlasStructureDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TAtlasStructureDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TAtlasStructureDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TAtlasStructureDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TAtlasStructureDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TAtlasStructureDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TAtlasStructureDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

end.
