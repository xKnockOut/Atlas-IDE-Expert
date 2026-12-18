/// <summary>Andockbares Fenster „Atlas-Suche: Ersetzen“ mit IDE-Thema.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Suche: Ersetzen“ (#893): die Treffer einer Suche
/// über Dateien mit Häkchen und „Ausgewählte ersetzen“ (Inhalt
/// TAtlasSearchReplaceFrame). Das Register „Atlas-Suche“ der Meldungen kann
/// keine Häkchen zeigen; deshalb dieses Fenster, verankerbar wie das
/// Diagnosefenster (#479) über INTAServices.CreateDockableForm, mit IDE-Thema
/// und Atlas-Symbol (#751). Die Suchleiste öffnet es mit „Auswählen …“; im
/// Desktop angemeldet, damit es angedockt seinen Platz behält. OnFrame meldet
/// einen neuen Frame, damit die Suche ihn füllt.</remarks>
unit Atlas.IDE.Search.Find.Hosting.ReplaceWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Search.Find.Hosting.ReplaceFrame;

type
  TAtlasIdeSearchReplaceWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt die Suche.</summary>
    OnFrame: TProc<TAtlasSearchReplaceFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasSearchReplaceFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasSearchReplaceFrame; static;
    /// <summary>Ist das Fenster gerade sichtbar?</summary>
    class function Visible: Boolean; static;
    /// <summary>Blendet das Fenster aus, falls es eines gibt.</summary>
    class procedure Hide; static;
    /// <summary>Gibt dem Inhalt und dem Symbol des Fensters das aktuelle Thema.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Start): bei der IDE anmelden, damit der Desktop das Fenster samt Andockplatz speichert und
    /// beim Laden wiederherstellt (#879).</summary>
    class procedure Prepare; static;
    /// <summary>Gibt das Fenster frei und vergisst OnFrame.</summary>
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
  Atlas.IDE.Search.Find.Hosting.Texts,
  Atlas.Vcl.Images.Symbol,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TReplaceDock = class(TInterfacedObject, INTACustomDockableForm)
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

{ TReplaceDock }

function TReplaceDock.GetCaption: string;
begin
  Result := TAtlasFindStrings.Text(TAtlasFindTextId.SearchReplaceCaption);
end;

function TReplaceDock.GetIdentifier: string;
begin
  Result := 'AtlasSearchReplace';
end;

function TReplaceDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasSearchReplaceFrame;
end;

procedure TReplaceDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasSearchReplaceFrame;
begin
  if not (AFrame is TAtlasSearchReplaceFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasSearchReplaceFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(TAtlasIdeSearchReplaceWindow.OnFrame) then
  begin
    TAtlasIdeSearchReplaceWindow.OnFrame(mFrame);
  end;
end;

function TReplaceDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TReplaceDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TReplaceDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TReplaceDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TReplaceDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TReplaceDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TReplaceDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TReplaceDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TReplaceDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TReplaceDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TReplaceDock.Create, True);
  end;
end;

{ TAtlasIdeSearchReplaceWindow }

class function TAtlasIdeSearchReplaceWindow.Show: TAtlasSearchReplaceFrame;
begin
  EnsureHost;
  Host.Present;
  Result := ExistingFrame;
end;

class function TAtlasIdeSearchReplaceWindow.ExistingFrame: TAtlasSearchReplaceFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasSearchReplaceFrame) then
  begin
    Result := TAtlasSearchReplaceFrame(Host.Frame);
  end;
end;

class function TAtlasIdeSearchReplaceWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeSearchReplaceWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeSearchReplaceWindow.ApplyTheme;
var
  mFrame: TAtlasSearchReplaceFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeSearchReplaceWindow.Prepare;
begin
  EnsureHost;
end;

class procedure TAtlasIdeSearchReplaceWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

end.
