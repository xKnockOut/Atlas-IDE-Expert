/// <summary>Andockbares Fenster der Ereignis-Karte für die IDE.</summary>
/// <remarks>
/// Andockbares Fenster der Ereignis-Karte (#612) für die IDE
/// (INTACustomDockableForm): Titel, Kennung, Frame-Klasse; der neue Frame geht
/// an AOnFrame von NewHost und bekommt das Thema der IDE. Menüs,
/// Werkzeugleiste und Desktop-Zustand bleiben leer. NewHost meldet es über
/// TAtlasIdeDockWindow im Desktop an (angedockt behält es so seinen Platz).
/// Eigene Unit, damit Atlas.IDE.Designer.Forms.Hosting.EventMap nur den Ablauf der Karte
/// trägt. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.EventDock;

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
  Atlas.IDE.Designer.Forms.Hosting.EventFrame,
  Atlas.ToolsApi.Windows.DockWindow;

type
  /// <summary>Beschreibung des Fensters für TAtlasIdeDockWindow.</summary>
  TAtlasEventDock = class(TInterfacedObject, INTACustomDockableForm)
  private
    FOnFrame: TProc<TCustomFrame>;
  public
    /// <summary>Titel des Fensters.</summary>
    function GetCaption: string;
    /// <summary>Kennung des Fensters.</summary>
    function GetIdentifier: string;
    /// <summary>Klasse des Frames.</summary>
    function GetFrameClass: TCustomFrameClass;
    /// <summary>Der Frame ist angelegt: IDE-Thema übernehmen und melden.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
    /// <summary>Keine Aktionen im Kontextmenü.</summary>
    function GetMenuActionList: TCustomActionList;
    /// <summary>Keine Bilder im Kontextmenü.</summary>
    function GetMenuImageList: TCustomImageList;
    /// <summary>Ohne Wirkung.</summary>
    procedure CustomizePopupMenu(PopupMenu: TPopupMenu);
    /// <summary>Keine Aktionen in der Werkzeugleiste.</summary>
    function GetToolbarActionList: TCustomActionList;
    /// <summary>Keine Bilder in der Werkzeugleiste.</summary>
    function GetToolbarImageList: TCustomImageList;
    /// <summary>Ohne Wirkung.</summary>
    procedure CustomizeToolBar(ToolBar: TToolBar);
    /// <summary>Ohne Wirkung.</summary>
    procedure SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
    /// <summary>Ohne Wirkung.</summary>
    procedure LoadWindowState(Desktop: TCustomIniFile; const Section: string);
    /// <summary>Keine Bearbeitungsbefehle.</summary>
    function GetEditState: TEditState;
    /// <summary>Keine Bearbeitungsbefehle; immer False.</summary>
    function EditAction(Action: TEditAction): Boolean;
    /// <summary>Fenster bei der IDE anmelden (Desktop), noch ohne es anzulegen; AOnFrame: neuer Frame.</summary>
    class function NewHost(const AOnFrame: TProc<TCustomFrame>): TAtlasIdeDockWindow; static;
    /// <summary>IDE-Thema samt Farbe der Fehler für AFrame.</summary>
    class procedure ApplyTheme(AFrame: TAtlasEventFrame); static;
  end;

implementation

uses
  Vcl.Graphics,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.Designer.Forms.Hosting.ViewTexts;

{ TAtlasEventDock }

class function TAtlasEventDock.NewHost(const AOnFrame: TProc<TCustomFrame>): TAtlasIdeDockWindow;
var
  mDock: TAtlasEventDock;
begin
  mDock := TAtlasEventDock.Create;
  mDock.FOnFrame := AOnFrame;
  Result := TAtlasIdeDockWindow.Create(mDock, True);
end;

class procedure TAtlasEventDock.ApplyTheme(AFrame: TAtlasEventFrame);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
  AFrame.ErrorColor := TColor(TAtlasIdeStyle.Colors.Error);
end;

function TAtlasEventDock.GetCaption: string;
begin
  Result := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmCaption);
end;

function TAtlasEventDock.GetIdentifier: string;
begin
  Result := 'AtlasEventMap';
end;

function TAtlasEventDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasEventFrame;
end;

procedure TAtlasEventDock.FrameCreated(AFrame: TCustomFrame);
begin
  // Thema zuerst: Der Rückruf füllt die Liste der Karte schon.
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
  if Assigned(FOnFrame) then
  begin
    FOnFrame(AFrame);
  end;
end;

function TAtlasEventDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TAtlasEventDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TAtlasEventDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TAtlasEventDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TAtlasEventDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TAtlasEventDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TAtlasEventDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TAtlasEventDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TAtlasEventDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TAtlasEventDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

end.
