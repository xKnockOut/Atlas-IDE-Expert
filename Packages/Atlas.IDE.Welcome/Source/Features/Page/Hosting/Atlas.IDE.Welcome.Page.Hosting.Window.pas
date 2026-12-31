/// <summary>Andockbares Fenster „Atlas-Start“ mit der Atlas-Willkommensseite.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Start“ (#753, Menü Ansicht › Atlas-Start): die
/// Atlas-Willkommensseite mit allen Atlas-Bereichen, unabhängig von den
/// Atlas-Bereichen auf der Willkommensseite der IDE (welcomePage.ideWelcomePage,
/// #761). Es öffnet auf Wunsch (Menü, Palette, Desktop der IDE) bzw. mit
/// welcomePage.openOnStart beim Start. Aufbau wie das Ergebnisfenster (#400):
/// INTAServices.CreateDockableForm mit TAtlasWelcomeBoardFrame, IDE-Thema,
/// Atlas-Symbol (#751) im Fenstertitel. Die Steuerung erzeugt das Fenster mit
/// einem Rückruf, der jeden neuen Frame füllt.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.Window;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Welcome.Page.Hosting.Board,
  Atlas.ToolsApi.Windows.DockWindow;

type
  /// <summary>Verbindung vom Objekt, das die IDE hält, zum Fenster; Cut beim Freigeben des Fensters.</summary>
  IAtlasStartDockLink = interface
    ['{E1B3F7C2-0C1B-4B52-8B7F-3F0F6D2B9A15}']
    /// <summary>Fenster vergessen: Neue Frames meldet danach niemand mehr.</summary>
    procedure Cut;
  end;

  TAtlasIdeWelcomeWindow = class
  private
    // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
    FHost: TAtlasIdeDockWindow;
    FLink: IAtlasStartDockLink;
    FOnFrame: TProc<TAtlasWelcomeBoardFrame>;
    /// <summary>Die IDE hat den Frame AFrame angelegt: Thema und Symbol setzen und melden.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
  public
    /// <summary>Meldet das Fenster früh (Register) bei der IDE an, damit der Desktop es speichert und wiederherstellt
    /// (#879). AOnFrame füllt jeden neuen Frame, auch schon während der Anmeldung.</summary>
    constructor Create(const AOnFrame: TProc<TAtlasWelcomeBoardFrame>);
    /// <summary>Meldet das Fenster ab und gibt es frei, wenn die IDE es nicht schon zerstört hat.</summary>
    destructor Destroy; override;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: TAtlasWelcomeBoardFrame;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingBoard: TAtlasWelcomeBoardFrame;
    /// <summary>Ist das Fenster gerade sichtbar?</summary>
    function Visible: Boolean;
    /// <summary>Verbirgt das Fenster, falls es eins gibt.</summary>
    procedure Hide;
    /// <summary>Übernimmt das IDE-Thema in Tafel und Fenstersymbol.</summary>
    procedure ApplyTheme;
  end;

implementation

uses
  Winapi.Windows,
  System.IniFiles,
  Vcl.ActnList,
  Vcl.ImgList,
  Vcl.Menus,
  Vcl.ComCtrls,
  Vcl.Graphics,
  DesignIntf,
  ToolsAPI,
  Atlas.IDE.Welcome.Page.Hosting.Texts,
  Atlas.Vcl.Images.Symbol;

type
  TStartDock = class(TInterfacedObject, INTACustomDockableForm, IAtlasStartDockLink)
  private
    // Nur bis Cut: Die IDE darf dieses Objekt länger halten als das Fenster lebt.
    FWindow: TAtlasIdeWelcomeWindow;
  public
    constructor Create(AWindow: TAtlasIdeWelcomeWindow);
    /// <inheritdoc/>
    procedure Cut;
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

{ TStartDock }

constructor TStartDock.Create(AWindow: TAtlasIdeWelcomeWindow);
begin
  inherited Create;
  FWindow := AWindow;
end;

procedure TStartDock.Cut;
begin
  FWindow := nil;
end;

function TStartDock.GetCaption: string;
begin
  Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeStartCaption);
end;

function TStartDock.GetIdentifier: string;
begin
  Result := 'AtlasStart';
end;

function TStartDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasWelcomeBoardFrame;
end;

procedure TStartDock.FrameCreated(AFrame: TCustomFrame);
begin
  if FWindow <> nil then
  begin
    FWindow.FrameCreated(AFrame);
  end;
end;

function TStartDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TStartDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TStartDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TStartDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TStartDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TStartDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TStartDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TStartDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TStartDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TStartDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

const
  // Fenstergröße beim ersten Öffnen (logische Pixel).
  cDefaultWidth = 410;
  cDefaultHeight = 530;

{ TAtlasIdeWelcomeWindow }

constructor TAtlasIdeWelcomeWindow.Create(const AOnFrame: TProc<TAtlasWelcomeBoardFrame>);
var
  mDock: TStartDock;
  mKeep: INTACustomDockableForm;
begin
  inherited Create;
  FOnFrame := AOnFrame;
  mDock := TStartDock.Create(Self);
  mKeep := mDock;
  FLink := mDock;
  FHost := TAtlasIdeDockWindow.Create(mKeep, True);
end;

destructor TAtlasIdeWelcomeWindow.Destroy;
begin
  if FLink <> nil then
  begin
    FLink.Cut;
  end;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FHost);
  inherited Destroy;
end;

procedure TAtlasIdeWelcomeWindow.FrameCreated(AFrame: TCustomFrame);
var
  mBoard: TAtlasWelcomeBoardFrame;
begin
  if not (AFrame is TAtlasWelcomeBoardFrame) then
  begin
    Exit;
  end;
  // Während der Anmeldung gibt es das Dockfenster noch nicht.
  if FHost <> nil then
  begin
    FHost.FrameCreated(AFrame);
  end;
  mBoard := TAtlasWelcomeBoardFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(FHost);
  Theme(mBoard);
  if Assigned(FOnFrame) then
  begin
    FOnFrame(mBoard);
  end;
end;

function TAtlasIdeWelcomeWindow.Show: TAtlasWelcomeBoardFrame;
var
  mCreated: Boolean;
begin
  // Lebt die Form noch (X versteckt nur), wird sie samt Gastgebern gezeigt; sonst neu angelegt.
  FHost.Show(mCreated);
  if mCreated then
  begin
    // Vorgabe für das frei schwebende Fenster: alle Bereiche ohne Scrollen (410 × 530 bei 100 %).
    if FHost.Form.Floating then
    begin
      FHost.Form.Width := MulDiv(cDefaultWidth, Screen.PixelsPerInch, 96);
      FHost.Form.Height := MulDiv(cDefaultHeight, Screen.PixelsPerInch, 96);
    end;
  end;
  Result := ExistingBoard;
end;

function TAtlasIdeWelcomeWindow.ExistingBoard: TAtlasWelcomeBoardFrame;
begin
  Result := nil;
  if (FHost <> nil) and (FHost.Frame is TAtlasWelcomeBoardFrame) then
  begin
    Result := TAtlasWelcomeBoardFrame(FHost.Frame);
  end;
end;

function TAtlasIdeWelcomeWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(FHost);
end;

procedure TAtlasIdeWelcomeWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(FHost);
end;

procedure TAtlasIdeWelcomeWindow.ApplyTheme;
var
  mBoard: TAtlasWelcomeBoardFrame;
begin
  mBoard := ExistingBoard;
  if mBoard <> nil then
  begin
    Theme(mBoard);
    mBoard.UpdateContent;
  end;
  TAtlasIdeDockWindow.UpdateIcon(FHost);
end;

end.
