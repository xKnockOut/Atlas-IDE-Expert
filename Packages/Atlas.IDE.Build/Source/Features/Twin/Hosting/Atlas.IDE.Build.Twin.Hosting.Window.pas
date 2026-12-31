/// <summary>Andockbares Fenster „Atlas-Bau-Zwilling“ mit TAtlasTwinFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Bau-Zwilling“ (#2303): verankerbar wie „Atlas Components“ (#3618) über
/// INTAServices.CreateDockableForm, Inhalt TAtlasTwinFrame, IDE-Thema, Atlas-Symbol im Fenstertitel. AOnFrame meldet
/// einen neuen Frame, damit Atlas.IDE.Build.Shell.TwinWindow ihn verdrahtet und füllt. Die Lage stellt die IDE aus
/// ihrem Desktop wieder her.</remarks>
unit Atlas.IDE.Build.Twin.Hosting.Window;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Twin.Hosting.Frame;

type
  /// <summary>Das Fenster als Ganzes: zeigen, vorbereiten, Thema, freigeben. Nur im Hauptthread.</summary>
  TAtlasIdeTwinWindow = class
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasTwinFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasTwinFrame; static;
    /// <summary>Wendet das IDE-Thema auf den Frame an, wenn es einen gibt.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh: bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt (#879).
    /// AOnFrame bekommt jeden neuen Frame, bis Release.</summary>
    class procedure Prepare(const AOnFrame: TProc<TAtlasTwinFrame>); static;
    /// <summary>Vergisst AOnFrame und gibt das Fenster frei.</summary>
    class procedure Release; static;
  end;

implementation

uses
  System.IniFiles,
  Vcl.ActnList,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ImgList,
  Vcl.Menus,
  DesignIntf,
  ToolsAPI,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.IDE.Build.Twin.Hosting.WindowTexts;

type
  /// <summary>Beschreibung des Fensters für die IDE. Menü, Werkzeugleiste und Bearbeiten-Befehle nutzt es nicht.
  /// </summary>
  TTwinDock = class(TInterfacedObject, INTACustomDockableForm)
  public
    /// <summary>Fenstertitel.</summary>
    function GetCaption: string;
    /// <summary>Feste Kennung, unter der der Desktop die Lage merkt.</summary>
    function GetIdentifier: string;
    /// <summary>Klasse des Inhalts.</summary>
    function GetFrameClass: TCustomFrameClass;
    /// <summary>Die IDE hat den Inhalt angelegt: merken, Symbol, Thema und OnFrame.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
    /// <summary>Keine eigenen Menübefehle.</summary>
    function GetMenuActionList: TCustomActionList;
    /// <summary>Keine Menüsymbole.</summary>
    function GetMenuImageList: TCustomImageList;
    /// <summary>Das Kontextmenü des Fensters bleibt, wie die IDE es liefert.</summary>
    procedure CustomizePopupMenu(PopupMenu: TPopupMenu);
    /// <summary>Keine Befehle für eine Werkzeugleiste.</summary>
    function GetToolbarActionList: TCustomActionList;
    /// <summary>Keine Symbole für eine Werkzeugleiste.</summary>
    function GetToolbarImageList: TCustomImageList;
    /// <summary>Keine Werkzeugleiste.</summary>
    procedure CustomizeToolBar(ToolBar: TToolBar);
    /// <summary>Nichts über die Lage hinaus zu merken.</summary>
    procedure SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
    /// <summary>Nichts über die Lage hinaus zu laden.</summary>
    procedure LoadWindowState(Desktop: TCustomIniFile; const Section: string);
    /// <summary>Kein Bearbeiten-Befehl der IDE gilt hier.</summary>
    function GetEditState: TEditState;
    /// <summary>Kein Bearbeiten-Befehl der IDE gilt hier.</summary>
    function EditAction(Action: TEditAction): Boolean;
  end;

var
  /// <summary>Verwaltet Form, Frame und Anmeldung bei der IDE (#879); nil vor Prepare.</summary>
  GHost: TAtlasIdeDockWindow;
  /// <summary>Bekommt jeden neuen Frame; nil vor Prepare und nach Release.</summary>
  GOnFrame: TProc<TAtlasTwinFrame>;

{ TTwinDock }

function TTwinDock.GetCaption: string;
begin
  Result := TAtlasTwinWindowStrings.Text(TAtlasTwinWindowTextId.Caption);
end;

function TTwinDock.GetIdentifier: string;
begin
  Result := 'AtlasBuildTwin';
end;

function TTwinDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasTwinFrame;
end;

procedure TTwinDock.FrameCreated(AFrame: TCustomFrame);
begin
  if not (AFrame is TAtlasTwinFrame) then
  begin
    Exit;
  end;
  if GHost <> nil then
  begin
    GHost.FrameCreated(AFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(GHost);
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
  if Assigned(GOnFrame) then
  begin
    GOnFrame(TAtlasTwinFrame(AFrame));
  end;
end;

function TTwinDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TTwinDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TTwinDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TTwinDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TTwinDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TTwinDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TTwinDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TTwinDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TTwinDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TTwinDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

/// <summary>Legt die Verwaltung des Fensters an und meldet es bei der IDE an, falls noch nicht geschehen.</summary>
procedure EnsureHost;
begin
  if GHost = nil then
  begin
    GHost := TAtlasIdeDockWindow.Create(TTwinDock.Create, True);
  end;
end;

{ TAtlasIdeTwinWindow }

class function TAtlasIdeTwinWindow.Show: TAtlasTwinFrame;
begin
  EnsureHost;
  GHost.Present;
  Result := ExistingFrame;
end;

class function TAtlasIdeTwinWindow.ExistingFrame: TAtlasTwinFrame;
begin
  Result := nil;
  if (GHost <> nil) and (GHost.Frame is TAtlasTwinFrame) then
  begin
    Result := TAtlasTwinFrame(GHost.Frame);
  end;
end;

class procedure TAtlasIdeTwinWindow.ApplyTheme;
var
  mFrame: TAtlasTwinFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    TAtlasIdeDockWindow.ApplyIdeTheme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(GHost);
end;

class procedure TAtlasIdeTwinWindow.Prepare(const AOnFrame: TProc<TAtlasTwinFrame>);
begin
  GOnFrame := AOnFrame;
  EnsureHost;
end;

class procedure TAtlasIdeTwinWindow.Release;
begin
  GOnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(GHost);
end;

end.
